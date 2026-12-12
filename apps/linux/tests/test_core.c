/*
 * Core tests (GLib g_test). Same cases as the Android :core tests and the Swift tests, plus the C-specific ones:
 * strict JSON (empty input, bad \u escapes), file size limit, allocation failure policy, settings file permissions.
 * Reads shared/ directly (single source of truth). Only fictional test addresses are used.
 */
#include "mp_core.h"

#include <glib/gstdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <time.h>

#if defined(__SANITIZE_ADDRESS__)
#define UNDER_ASAN 1
#elif defined(__has_feature)
#if __has_feature(address_sanitizer)
#define UNDER_ASAN 1
#endif
#endif

/* ---------------------------------------------------------------- helpers */

static char *shared_reader(const char *rel, gpointer data, GError **error) {
    (void)data;
    g_autofree char *path = NULL;
    if (g_str_has_prefix(rel, "fixtures/")) path = g_build_filename(MP_SHARED_DIR, "test-fixtures", rel + 9, NULL);
    else if (strcmp(rel, "translations/strings.json") == 0) path = g_build_filename(MP_SHARED_DIR, "translations", "strings.json", NULL);
    else if (strcmp(rel, "tokens/tokens.json") == 0) path = g_build_filename(MP_SHARED_DIR, "design-tokens", "tokens.json", NULL);
    else { g_set_error(error, MP_ERROR, MP_ERROR_NOT_FOUND, "unknown resource %s", rel); return NULL; }
    return mp_read_text(path, error);
}

static char *shared_text(const char *rel) {
    g_autofree char *path = g_build_filename(MP_SHARED_DIR, rel, NULL);
    g_autoptr(GError) e = NULL;
    char *t = mp_read_text(path, &e);
    g_assert_no_error(e);
    return t;
}

static MpScenario *fx(const char *name) {
    g_autoptr(GError) e = NULL;
    MpScenario *s = mp_load_fixture(shared_reader, NULL, name, &e);
    g_assert_no_error(e);
    g_assert_nonnull(s);
    return s;
}

static gint64 paris(const char *iso) {
    gint64 t = mp_time_parse_iso(iso);
    g_assert_cmpint(t, !=, MP_NO_TIME);
    return t;
}

static void assert_hm(gint64 t, const char *expected) {
    g_autofree char *hm = mp_time_hm(t);
    g_assert_cmpstr(hm, ==, expected);
}

static MpStrings *STRINGS;
static MpL10n L(MpLang lang) { return (MpL10n){ lang, mp_strings_table(STRINGS, lang) }; }

static JsonNode *parse_file(const char *rel) {
    g_autofree char *t = shared_text(rel);
    g_autoptr(GError) e = NULL;
    JsonNode *n = mp_json_parse(t, -1, &e);
    g_assert_no_error(e);
    return n;
}

static MpHomeStatus compute(const MpScenario *s, gint64 now, gint64 fetched) {
    MpHomeStatus st;
    mp_home_status_compute(s, now, fetched, &st);
    return st;
}

/* ---------------------------------------------------------------- JSON */

static void test_json_parses_escapes(void) {
    g_autoptr(GError) e = NULL;
    g_autoptr(JsonNode) n = mp_json_parse("{\"a\":[1,2.5,true,null],\"b\":\"\xc3\xa9\\n\\\"x\\\"\",\"c\":\"\\u00e9\\ud83d\\ude00\"}", -1, &e);
    g_assert_no_error(e);
    JsonObject *o = json_node_get_object(n);
    JsonArray *a = json_object_get_array_member(o, "a");
    g_assert_cmpint(json_array_get_length(a), ==, 4);
    g_assert_cmpint(json_node_get_value_type(json_array_get_element(a, 0)), ==, G_TYPE_INT64);
    g_assert_cmpint(json_array_get_int_element(a, 0), ==, 1);
    g_assert_cmpfloat(json_array_get_double_element(a, 1), ==, 2.5);
    g_assert_true(json_array_get_boolean_element(a, 2));
    g_assert_true(JSON_NODE_HOLDS_NULL(json_array_get_element(a, 3)));
    g_assert_cmpstr(json_object_get_string_member(o, "b"), ==, "é\n\"x\"");
    g_assert_cmpstr(json_object_get_string_member(o, "c"), ==, "é😀");
}

static void test_json_rejects_garbage(void) {
    const char *bad[] = {
        "", "   ", "\n\t ",                                   /* empty JSON (json-glib alone accepts it) */
        "\"\\uZZZZ\"", "\"\\u12\"", "\"\\u\"", "\"\\u00e\"",  /* bad \u escapes (json-glib alone accepts \uZZZZ) */
        "\"\\ud800\"", "\"\\udc00\"", "\"\\ud800\\u0041\"",   /* lone / unpaired surrogates */
        "\"\\u0000\"", "\"\\x\"", "\"a\tb\"",                 /* NUL, unknown escape, raw control character */
        "{", "[1,]", "{\"a\" 1}", "tru", "\"x", "1 2", "[1 2]", "{\"a\":1,}", "01", "1.", "-", ".5", "1e", "+1",
        "{'a':1}", "[1]x", "\xef\xbb\xbf{}", "\"\xc3\x28\"",  /* single quotes, trailing data, BOM, invalid UTF-8 */
    };
    for (guint i = 0; i < G_N_ELEMENTS(bad); i++) {
        g_autoptr(GError) e = NULL;
        g_autoptr(JsonNode) n = mp_json_parse(bad[i], -1, &e);
        if (n) g_error("accepted bad JSON #%u: %s", i, bad[i]);
        g_assert_error(e, MP_ERROR, MP_ERROR_JSON);
    }
    /* Nesting limit: 64 levels OK, 65 refused (no unbounded recursion). */
    GString *deep = g_string_new(NULL);
    for (int i = 0; i < MP_JSON_MAX_DEPTH; i++) g_string_append_c(deep, '[');
    for (int i = 0; i < MP_JSON_MAX_DEPTH; i++) g_string_append_c(deep, ']');
    g_assert_true(mp_json_validate(deep->str, deep->len, NULL));
    g_string_prepend_c(deep, '[');
    g_string_append_c(deep, ']');
    g_assert_false(mp_json_validate(deep->str, deep->len, NULL));
    g_string_free(deep, TRUE);
    /* Embedded NUL inside the given length is refused. */
    g_assert_false(mp_json_validate("{\"a\":1}\0", 8, NULL));
    g_assert_false(mp_json_validate(NULL, 0, NULL));
}

static void test_scenario_decode_errors_are_clean(void) {
    const char *cases[] = {
        "",                                   /* empty */
        "[]",                                 /* root not an object */
        "{\"id\":",                           /* truncated */
        "{\"schemaVersion\":1}",              /* missing id */
        "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"fake\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\"}",
        "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\",\"now\":\"23:49\"}",
        "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\","
        "\"journey\":{\"departure\":\"2026-11-28T00:12:00+01:00\",\"arrival\":\"2026-11-28T00:46:00+01:00\",\"isLastOfService\":true,"
        "\"legs\":[{\"mode\":\"walk\",\"from\":{\"kind\":\"origin\",\"name\":\"A\"},\"to\":{\"kind\":\"stop\",\"name\":\"B\"},"
        "\"departure\":\"2026-11-28T00:12:00+01:00\",\"arrival\":\"bad\"}]}}", /* fails half-way through a leg */
        "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\","
        "\"nextDepartures\":{\"line\":\"M6\",\"mode\":\"metro\",\"stop\":\"A\",\"direction\":\"B\",\"walkMinutes\":3,"
        "\"track\":[\"A\",\"B\"],\"times\":[\"2026-11-28T00:12:00+01:00\",\"nope\"]}}",
        "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\","
        "\"checkpoints\":[{\"mochi\":\"READY\"},{\"mochi\":\"HAPPY\"}]}",
    };
    for (guint i = 0; i < G_N_ELEMENTS(cases); i++) {
        g_autoptr(GError) e = NULL;
        g_autoptr(MpScenario) s = mp_scenario_decode(cases[i], -1, &e);
        if (s) g_error("decoded bad scenario #%u", i);
        g_assert_nonnull(e);
        g_assert_true(e->code == MP_ERROR_JSON || e->code == MP_ERROR_DECODE);
    }
    /* Under ASan/LeakSanitizer and Valgrind this test also proves that every half-built object is freed. */
}

static void test_file_size_limit_and_utf8(void) {
    g_autoptr(GError) e = NULL;
    g_autofree char *dir = g_dir_make_tmp("mp-test-XXXXXX", &e);
    g_assert_no_error(e);
    g_autofree char *big = g_build_filename(dir, "big.json", NULL);
    g_autofree char *latin1 = g_build_filename(dir, "latin1.json", NULL);
    gsize n = MP_MAX_FILE_BYTES + 1;
    g_autofree char *buf = g_malloc(n);
    memset(buf, ' ', n);
    g_assert_true(g_file_set_contents(big, buf, (gssize)n, NULL));
    g_assert_true(g_file_set_contents(latin1, "{\"a\":\"\xe9\"}", -1, NULL));
    g_assert_null(mp_read_text(big, &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_IO);
    g_clear_error(&e);
    g_assert_null(mp_read_text(latin1, &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_IO);
    g_clear_error(&e);
    g_autofree char *missing = g_build_filename(dir, "missing.json", NULL);
    g_assert_null(mp_read_text(missing, &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_FOUND);
    g_remove(big);
    g_remove(latin1);
    g_rmdir(dir);
}

/* Allocation failure: GLib's policy is to stop the process at once with a clear message (no half-built state). */
static void test_allocation_failure_aborts_cleanly(void) {
#ifdef UNDER_ASAN
    g_test_skip("ASan reports oversized allocations itself (its own allocator)");
#else
    if (g_test_subprocess()) {
        struct rlimit rl = { 512u * 1024u * 1024u, 512u * 1024u * 1024u };
        setrlimit(RLIMIT_AS, &rl);
        volatile gsize huge = (gsize)1024u * 1024u * 1024u; /* 1 GiB > the 512 MiB limit */
        char *p = g_malloc(huge);
        p[0] = 1; /* never reached */
        g_free(p);
        return;
    }
    g_test_trap_subprocess(NULL, 0, G_TEST_SUBPROCESS_DEFAULT);
    g_test_trap_assert_failed();
    g_test_trap_assert_stderr("*failed to allocate*");
#endif
}

/* ---------------------------------------------------------------- Fixtures & contract */

typedef struct { JsonObject *root; } Schema;
static void validate(Schema *sc, JsonNode *value, JsonObject *schema, const char *path, GPtrArray *errs);

static gboolean type_matches(JsonNode *v, const char *type) {
    gboolean is_val = v && JSON_NODE_HOLDS_VALUE(v);
    GType t = is_val ? json_node_get_value_type(v) : G_TYPE_INVALID;
    if (!strcmp(type, "null")) return v == NULL;
    if (!strcmp(type, "string")) return t == G_TYPE_STRING;
    if (!strcmp(type, "boolean")) return t == G_TYPE_BOOLEAN;
    if (!strcmp(type, "integer")) return t == G_TYPE_INT64;
    if (!strcmp(type, "number")) return t == G_TYPE_INT64 || t == G_TYPE_DOUBLE;
    if (!strcmp(type, "object")) return v && JSON_NODE_HOLDS_OBJECT(v);
    if (!strcmp(type, "array")) return v && JSON_NODE_HOLDS_ARRAY(v);
    return FALSE;
}

static gboolean values_equal(JsonNode *a, JsonNode *b) {
    if (!a || !b || !JSON_NODE_HOLDS_VALUE(a) || !JSON_NODE_HOLDS_VALUE(b)) return FALSE;
    if (json_node_get_value_type(a) != json_node_get_value_type(b)) return FALSE;
    switch (json_node_get_value_type(a)) {
    case G_TYPE_STRING: return !strcmp(json_node_get_string(a), json_node_get_string(b));
    case G_TYPE_INT64: return json_node_get_int(a) == json_node_get_int(b);
    case G_TYPE_BOOLEAN: return json_node_get_boolean(a) == json_node_get_boolean(b);
    default: return json_node_get_double(a) == json_node_get_double(b);
    }
}

static JsonNode *nn(JsonNode *n) { return n && JSON_NODE_HOLDS_NULL(n) ? NULL : n; }

/* Minimal JSON Schema (2020-12 subset), same rules as the Swift / Kotlin test helper. */
static void validate(Schema *sc, JsonNode *value, JsonObject *schema, const char *path, GPtrArray *errs) {
    if (json_object_has_member(schema, "$ref")) {
        const char *ref = json_object_get_string_member(schema, "$ref");
        const char *name = g_str_has_prefix(ref, "#/$defs/") ? ref + 8 : ref;
        JsonObject *defs = json_object_get_object_member(sc->root, "$defs");
        if (!defs || !json_object_has_member(defs, name)) { g_ptr_array_add(errs, g_strdup_printf("%s: bad ref", path)); return; }
        validate(sc, value, json_object_get_object_member(defs, name), path, errs);
        return;
    }
    if (json_object_has_member(schema, "oneOf")) {
        JsonArray *one = json_object_get_array_member(schema, "oneOf");
        guint ok = 0;
        for (guint i = 0; i < json_array_get_length(one); i++) {
            g_autoptr(GPtrArray) sub = g_ptr_array_new_with_free_func(g_free);
            validate(sc, value, json_array_get_object_element(one, i), path, sub);
            if (sub->len == 0) ok++;
        }
        if (ok != 1) g_ptr_array_add(errs, g_strdup_printf("%s: oneOf matched %u", path, ok));
        return;
    }
    if (json_object_has_member(schema, "const") && !values_equal(json_object_get_member(schema, "const"), value))
        g_ptr_array_add(errs, g_strdup_printf("%s: const", path));
    if (json_object_has_member(schema, "enum")) {
        JsonArray *e = json_object_get_array_member(schema, "enum");
        gboolean found = FALSE;
        for (guint i = 0; i < json_array_get_length(e); i++) found |= values_equal(json_array_get_element(e, i), value);
        if (!found) g_ptr_array_add(errs, g_strdup_printf("%s: not in enum", path));
    }
    if (json_object_has_member(schema, "type")) {
        JsonNode *t = json_object_get_member(schema, "type");
        gboolean ok = FALSE;
        if (JSON_NODE_HOLDS_ARRAY(t)) {
            JsonArray *ts = json_node_get_array(t);
            for (guint i = 0; i < json_array_get_length(ts); i++) ok |= type_matches(value, json_array_get_string_element(ts, i));
        } else {
            ok = type_matches(value, json_node_get_string(t));
        }
        if (!ok) { g_ptr_array_add(errs, g_strdup_printf("%s: wrong type", path)); return; }
    }
    if (type_matches(value, "string")) {
        const char *s = json_node_get_string(value);
        if (json_object_has_member(schema, "format") && !strcmp(json_object_get_string_member(schema, "format"), "date-time") &&
            mp_time_parse_iso(s) == MP_NO_TIME)
            g_ptr_array_add(errs, g_strdup_printf("%s: bad date-time", path));
        if (json_object_has_member(schema, "pattern") &&
            !g_regex_match_simple(json_object_get_string_member(schema, "pattern"), s, 0, 0))
            g_ptr_array_add(errs, g_strdup_printf("%s: pattern", path));
    }
    if (json_object_has_member(schema, "minimum") && type_matches(value, "number") &&
        json_node_get_double(value) < json_object_get_double_member(schema, "minimum"))
        g_ptr_array_add(errs, g_strdup_printf("%s: minimum", path));
    if (value && JSON_NODE_HOLDS_OBJECT(value)) {
        JsonObject *o = json_node_get_object(value);
        JsonArray *req = json_object_has_member(schema, "required") ? json_object_get_array_member(schema, "required") : NULL;
        for (guint i = 0; req && i < json_array_get_length(req); i++)
            if (!json_object_has_member(o, json_array_get_string_element(req, i)))
                g_ptr_array_add(errs, g_strdup_printf("%s: missing %s", path, json_array_get_string_element(req, i)));
        JsonObject *props = json_object_has_member(schema, "properties") ? json_object_get_object_member(schema, "properties") : NULL;
        JsonObjectIter it;
        const char *k;
        JsonNode *v;
        json_object_iter_init(&it, o);
        while (props && json_object_iter_next(&it, &k, &v)) {
            if (!json_object_has_member(props, k)) continue;
            g_autofree char *p = g_strdup_printf("%s.%s", path, k);
            validate(sc, nn(v), json_object_get_object_member(props, k), p, errs);
        }
    }
    if (value && JSON_NODE_HOLDS_ARRAY(value)) {
        JsonArray *a = json_node_get_array(value);
        if (json_object_has_member(schema, "minItems") && json_array_get_length(a) < (guint)json_object_get_int_member(schema, "minItems"))
            g_ptr_array_add(errs, g_strdup_printf("%s: minItems", path));
        if (json_object_has_member(schema, "items")) {
            for (guint i = 0; i < json_array_get_length(a); i++) {
                g_autofree char *p = g_strdup_printf("%s[%u]", path, i);
                validate(sc, nn(json_array_get_element(a, i)), json_object_get_object_member(schema, "items"), p, errs);
            }
        }
    }
}

static void test_ten_fixtures_exist(void) {
    g_autofree char *dir = g_build_filename(MP_SHARED_DIR, "test-fixtures", NULL);
    g_autoptr(GDir) d = g_dir_open(dir, 0, NULL);
    g_assert_nonnull(d);
    g_autoptr(GPtrArray) files = g_ptr_array_new_with_free_func(g_free);
    for (const char *f; (f = g_dir_read_name(d));)
        if (g_str_has_suffix(f, ".json")) g_ptr_array_add(files, g_strdup(f));
    g_assert_cmpuint(files->len, ==, MP_FIXTURE_COUNT);
    for (const char *const *n = mp_fixture_names(); *n; n++) {
        g_autofree char *f = g_strdup_printf("%s.json", *n);
        g_assert_true(g_ptr_array_find_with_equal_func(files, f, g_str_equal, NULL));
    }
}

static void test_fixtures_match_schema(void) {
    g_autoptr(JsonNode) schema = parse_file("api-contracts/journey.schema.json");
    Schema sc = { json_node_get_object(schema) };
    for (const char *const *n = mp_fixture_names(); *n; n++) {
        g_autofree char *rel = g_strdup_printf("test-fixtures/%s.json", *n);
        g_autoptr(JsonNode) j = parse_file(rel);
        g_autoptr(GPtrArray) errs = g_ptr_array_new_with_free_func(g_free);
        validate(&sc, j, sc.root, "$", errs);
        if (errs->len) g_error("%s: %s", *n, (char *)errs->pdata[0]);
    }
    /* Negative control: the validator must actually catch errors. */
    g_autoptr(JsonNode) bad = parse_file("test-fixtures/normal.json");
    JsonObject *o = json_node_get_object(bad);
    json_object_set_string_member(o, "source", "fake");
    json_object_remove_member(o, "condition");
    json_object_set_string_member(json_object_get_object_member(o, "journey"), "departure", "00:12");
    g_autoptr(GPtrArray) errs = g_ptr_array_new_with_free_func(g_free);
    validate(&sc, bad, sc.root, "$", errs);
    g_assert_cmpuint(errs->len, >=, 3);
}

static void test_fixtures_decode_and_are_demo(void) {
    for (const char *const *n = mp_fixture_names(); *n; n++) {
        g_autoptr(MpScenario) s = fx(*n);
        g_assert_cmpstr(s->id, ==, *n);
        g_assert_cmpint(s->source, ==, MP_SOURCE_DEMO);
        g_assert_cmpstr(s->time_zone, ==, "Europe/Paris");
        g_assert_cmpuint(s->n_checkpoints, >, 0);
    }
}

static void test_tokens_match_rules_and_palette(void) {
    g_autoptr(JsonNode) t = parse_file("design-tokens/tokens.json");
    JsonObject *o = json_node_get_object(t);
    JsonObject *r = json_object_get_object_member(o, "rules");
    g_assert_cmpint(json_object_get_int_member(r, "recommendedMarginMinutes"), ==, MP_RECOMMENDED_MARGIN_MINUTES);
    g_assert_cmpint(json_object_get_int_member(r, "catchMarginMinutes"), ==, MP_CATCH_MARGIN_MINUTES);
    g_assert_cmpint(json_object_get_int_member(r, "staleAfterMinutes"), ==, MP_STALE_AFTER_MINUTES);
    g_assert_cmpint(json_object_get_int_member(r, "mochiIdleAboveMinutes"), ==, MP_IDLE_ABOVE_MINUTES);
    g_assert_cmpint(json_object_get_int_member(r, "mochiRunBelowMinutes"), ==, MP_RUN_BELOW_MINUTES);
    JsonObject *fr = json_object_get_object_member(o, "mochiFrameSeconds");
    for (int s = 0; s < MP_MOCHI_COUNT; s++)
        g_assert_cmpfloat(json_object_get_double_member(fr, mp_mochi_raw(s)), ==, mp_mochi_frame_period(s));
    JsonObject *c = json_object_get_object_member(o, "color");
    guint n;
    const MpColorToken *colors = mp_color_tokens(&n);
    g_assert_cmpuint(json_object_get_size(c), ==, n);
    for (guint i = 0; i < n; i++) {
        const char *hex = json_object_get_string_member(c, colors[i].name);
        g_assert_nonnull(hex);
        g_assert_cmpuint(g_ascii_strtoull(hex + 1, NULL, 16), ==, colors[i].rgb);
    }
    JsonObject *rad = json_object_get_object_member(o, "radius");
    const MpIntToken *rt = mp_radius_tokens(&n);
    g_assert_cmpuint(json_object_get_size(rad), ==, n);
    for (guint i = 0; i < n; i++) g_assert_cmpint(json_object_get_int_member(rad, rt[i].name), ==, rt[i].value);
    JsonObject *ty = json_object_get_object_member(o, "type");
    const MpIntToken *tt = mp_type_tokens(&n);
    g_assert_cmpuint(json_object_get_size(ty), ==, n);
    for (guint i = 0; i < n; i++) g_assert_cmpint(json_object_get_int_member(ty, tt[i].name), ==, tt[i].value);
    g_assert_cmpint(json_object_get_int_member(o, "minTarget"), ==, MP_MIN_TARGET);
    g_assert_cmpint(json_object_get_int_member(o, "bottomTabHeight"), ==, MP_BOTTOM_TAB_HEIGHT);
    JsonObject *bp = json_object_get_object_member(o, "breakpoints");
    g_assert_cmpint(json_object_get_int_member(bp, "twoColumn"), ==, MP_BREAK_TWO_COLUMN);
    g_assert_cmpint(json_object_get_int_member(bp, "wide"), ==, MP_BREAK_WIDE);
}

static void test_valid_journeys_contiguous(void) {
    const char *names[] = { "normal", "after-midnight", "dst-spring", "dst-autumn", "stale-data" };
    for (guint i = 0; i < G_N_ELEMENTS(names); i++) {
        g_autoptr(MpScenario) s = fx(names[i]);
        g_assert_cmpint(mp_journey_validate(s->journey).kind, ==, MP_ISSUE_NONE);
        int sum = 0;
        for (guint k = 0; k < s->journey->n_legs; k++) sum += mp_leg_duration(&s->journey->legs[k]);
        g_assert_cmpint(mp_journey_duration(s->journey), ==, sum);
    }
}

static void test_fixtures_no_personal_data(void) {
    for (const char *const *n = mp_fixture_names(); *n; n++) {
        g_autofree char *rel = g_strdup_printf("test-fixtures/%s.json", *n);
        g_autofree char *t = shared_text(rel);
        g_autofree char *low = g_utf8_strdown(t, -1);
        g_assert_null(strstr(low, "rue "));
        g_assert_null(strstr(t, "latitude"));
    }
}

/* ---------------------------------------------------------------- Time */

static void test_midnight_countdown(void) {
    g_assert_cmpint(mp_whole_minutes(paris("2026-11-27T23:49:00+01:00"), paris("2026-11-28T00:07:00+01:00")), ==, 18);
}

static void test_whole_minutes_floor(void) {
    gint64 t = paris("2026-11-28T00:07:00+01:00");
    g_assert_cmpint(mp_whole_minutes(t, t + 59000), ==, 0);
    g_assert_cmpint(mp_whole_minutes(t, t - 1000), ==, -1);
    g_assert_cmpint(mp_whole_minutes(t, t - 61000), ==, -2);
}

static void test_display_is_paris_time(void) {
    const char *saved = g_getenv("TZ");
    g_autofree char *keep = g_strdup(saved);
    g_setenv("TZ", "Asia/Seoul", TRUE);
    tzset();
    assert_hm(paris("2026-11-27T22:49:00Z"), "23:49");
    assert_hm(paris("2026-07-01T21:30:00Z"), "23:30"); /* summer, +02:00 */
    if (keep) g_setenv("TZ", keep, TRUE); else g_unsetenv("TZ");
    tzset();
}

static void test_plus_one_rule(void) {
    gint64 before = paris("2026-11-27T23:49:00+01:00"), after = paris("2026-11-28T00:01:00+01:00");
    gint64 t = paris("2026-11-28T00:07:00+01:00");
    g_assert_true(mp_is_next_day(t, before));
    g_assert_false(mp_is_next_day(t, after));
    g_assert_false(mp_is_next_day(paris("2026-11-27T23:55:00+01:00"), before));
    g_assert_false(mp_is_next_day(t, MP_NO_TIME));
}

static void test_service_day(void) {
    g_assert_cmpint(mp_service_day(paris("2026-11-28T00:46:00+01:00")), ==, 20261127);
    g_assert_cmpint(mp_service_day(paris("2026-11-28T04:00:00+01:00")), ==, 20261128);
}

static void test_dst_spring(void) {
    g_autoptr(MpScenario) s = fx("dst-spring");
    const MpJourney *j = s->journey;
    assert_hm(j->departure, "01:50");
    assert_hm(j->arrival, "03:16");
    g_assert_cmpint(mp_journey_duration(j), ==, 26); /* not 86: the clock jumped from 02:00 to 03:00 */
    g_assert_cmpint(mp_leg_duration(&j->legs[1]), ==, 15);
    g_assert_cmpint(mp_utc_offset_hours(j->departure), ==, 1);
    g_assert_cmpint(mp_utc_offset_hours(j->arrival), ==, 2);
}

static void test_dst_autumn(void) {
    g_autoptr(MpScenario) s = fx("dst-autumn");
    const MpJourney *j = s->journey;
    assert_hm(j->departure, "02:50");
    assert_hm(j->arrival, "02:15");
    g_assert_cmpint(mp_journey_duration(j), ==, 25); /* not −35 and not 85 */
    g_assert_cmpint(mp_journey_validate(j).kind, ==, MP_ISSUE_NONE);
    g_assert_false(mp_is_next_day(j->arrival, s->now));
    /* 02:05 CET is after 02:50 CEST: the route has left although 02:05 < 02:50 on the wall clock. */
    MpHomeStatus st = compute(s, paris("2026-10-25T02:05:00+01:00"), MP_NO_TIME);
    g_assert_cmpint(st.mochi, ==, MP_MOCHI_MISSED);
    const MpNextDepartures *d = s->next;
    assert_hm(d->times[0], "02:25");
    assert_hm(d->times[2], "02:25");
    g_assert_cmpint(d->times[2] - d->times[0], ==, 3600 * 1000);
}

static void test_iso_parser(void) {
    g_assert_cmpint(mp_time_parse_iso("2026-11-27T23:49:00.000+01:00"), !=, MP_NO_TIME);
    g_assert_cmpint(mp_time_parse_iso("2026-11-27T22:49:00Z"), !=, MP_NO_TIME);
    g_assert_cmpint(mp_time_parse_iso("2026-11-27T22:49:00.5Z"), ==, paris("2026-11-27T22:49:00Z") + 500);
    const char *bad[] = { "23:49", "2026-11-27T23:49:00", "2026-13-27T23:49:00+01:00", "2026-11-27 23:49:00+01:00",
                          "2026-11-27T23:49+01:00", "2026-11-27T23:49:00+0100", "2026-11-27T23:49:00.+01:00",
                          "2026-11-27T23:49:00Zx", "", "2026-02-30T10:00:00Z" };
    for (guint i = 0; i < G_N_ELEMENTS(bad); i++) g_assert_cmpint(mp_time_parse_iso(bad[i]), ==, MP_NO_TIME);
    g_assert_cmpint(mp_time_parse_iso(NULL), ==, MP_NO_TIME);
}

/* ---------------------------------------------------------------- Rules */

static void test_mochi_boundaries(void) {
    struct { int r; MpMochi e; } cases[] = { { 31, MP_MOCHI_IDLE }, { 30, MP_MOCHI_READY }, { 10, MP_MOCHI_READY },
        { 9, MP_MOCHI_RUN }, { 0, MP_MOCHI_RUN }, { -1, MP_MOCHI_DEADLINE_PASSED }, { -30, MP_MOCHI_DEADLINE_PASSED } };
    for (guint i = 0; i < G_N_ELEMENTS(cases); i++) g_assert_cmpint(mp_mochi_state(cases[i].r, FALSE), ==, cases[i].e);
    g_assert_cmpint(mp_mochi_state(50, TRUE), ==, MP_MOCHI_MISSED);
    g_assert_cmpint(mp_mochi_state(-6, TRUE), ==, MP_MOCHI_MISSED);
}

static void test_catch_boundaries(void) {
    struct { int in, walk; MpCatch e; } cases[] = { { 5, 3, MP_CATCH_CATCHABLE }, { 4, 3, MP_CATCH_TIGHT }, { 3, 3, MP_CATCH_TIGHT },
        { 2, 3, MP_CATCH_TOO_LATE }, { 0, 0, MP_CATCH_TIGHT }, { 12, 3, MP_CATCH_CATCHABLE } };
    for (guint i = 0; i < G_N_ELEMENTS(cases); i++) g_assert_cmpint(mp_catch_status(cases[i].in, cases[i].walk), ==, cases[i].e);
    g_assert_cmpint(MP_RECOMMENDED_MARGIN_MINUTES, ==, 5);
    g_assert_cmpint(MP_CATCH_MARGIN_MINUTES, ==, 2);
}

static void test_recommended_departure(void) {
    g_autoptr(MpScenario) s = fx("normal");
    gint64 rec = mp_recommended_departure(s->journey);
    assert_hm(rec, "00:07");
    g_assert_cmpint(mp_whole_minutes(rec, s->journey->departure), ==, 5);
    assert_hm(s->journey->departure, "00:12");
    assert_hm(mp_journey_last_boarding(s->journey)->departure, "00:15");
    MpHomeStatus st = compute(s, paris("2026-11-27T23:49:00+01:00"), MP_NO_TIME);
    g_assert_cmpint(st.recommended_departure, <, st.journey->departure);
    g_assert_cmpint(st.journey->departure, <, mp_journey_last_boarding(st.journey)->departure);
}

static void test_journey_totals(void) {
    g_autoptr(MpScenario) s = fx("normal");
    g_assert_cmpint(mp_journey_duration(s->journey), ==, 34);
    g_assert_cmpint(mp_journey_transfer_count(s->journey), ==, 1);
    g_assert_cmpint(mp_journey_walking_minutes(s->journey), ==, 13); /* 3 + 4 (transfer walk) + 6 */
    g_assert_cmpstr(mp_journey_last_boarding(s->journey)->line, ==, "M6");
}

static void test_journey_issues(void) {
    g_autoptr(MpScenario) tf = fx("transfer-fail");
    MpIssue i = mp_journey_validate(tf->journey);
    g_assert_cmpint(i.kind, ==, MP_ISSUE_GAP);
    g_assert_cmpint(i.index, ==, 2);
    g_autoptr(MpScenario) s = fx("normal");
    MpJourney *j = s->journey;
    guint n = j->n_legs;
    j->n_legs = 0;
    g_assert_cmpint(mp_journey_validate(j).kind, ==, MP_ISSUE_EMPTY);
    j->n_legs = n;
    gint64 saved = j->legs[1].arrival;
    j->legs[1].arrival = j->legs[1].departure - 60000;
    i = mp_journey_validate(j);
    g_assert_cmpint(i.kind, ==, MP_ISSUE_LEG_ENDS_BEFORE_START);
    g_assert_cmpint(i.index, ==, 1);
    j->legs[1].arrival = saved;
    j->departure -= 60000;
    g_assert_cmpint(mp_journey_validate(j).kind, ==, MP_ISSUE_BOUNDS_MISMATCH);
}

/* ---------------------------------------------------------------- Home status */

static void test_all_fixture_checkpoints(void) {
    int checked = 0;
    for (const char *const *n = mp_fixture_names(); *n; n++) {
        g_autoptr(MpScenario) s = fx(*n);
        for (guint k = 0; k < s->n_checkpoints; k++) {
            const MpCheckpoint *cp = &s->checkpoints[k];
            MpHomeStatus st = compute(s, cp->now, cp->fetched_at != MP_NO_TIME ? cp->fetched_at : cp->now);
            g_test_message("%s checkpoint %u", *n, k);
            g_assert_cmpint(st.mochi, ==, cp->mochi);
            g_assert_cmpint(st.remaining_minutes, ==, cp->remaining_minutes);
            g_autofree char *rec = st.recommended_departure != MP_NO_TIME ? mp_time_hm(st.recommended_departure) : NULL;
            g_assert_cmpstr(rec, ==, cp->recommended_departure);
            gboolean next_day = st.recommended_departure != MP_NO_TIME && mp_status_is_next_day(&st, st.recommended_departure);
            g_assert_cmpint(next_day, ==, cp->recommended_next_day);
            g_assert_cmpint(st.stale, ==, cp->stale == 1);
            g_assert_cmpint(st.n_upcoming ? st.upcoming[0].in_minutes : MP_NONE, ==, cp->next_in_minutes);
            g_assert_cmpint(st.n_upcoming ? st.upcoming[0].catch_status : MP_CATCH_NONE, ==, cp->next_catch);
            checked++;
        }
    }
    g_assert_cmpint(checked, >=, 20);
    g_test_message("checkpoints checked: %d", checked);
}

/* TASK 011-B: dense sweep (every fixture, every minute from -60 to +90 around its now) compared line by line with
 * shared/expected/sweep.txt, produced by the independent Python reference (scripts/reference-sweep.py).
 * The same file is checked by the Swift, Kotlin and C# cores. */
static char *tagged_hm(const MpHomeStatus *st, gint64 t) {
    g_autofree char *hm = mp_time_hm(t);
    return g_strconcat(hm, mp_status_is_next_day(st, t) ? "+1" : "", NULL);
}

static void test_sweep_matches_reference(void) {
    GString *b = g_string_new(NULL);
    for (const char *const *n = mp_fixture_names(); *n; n++) {
        g_autoptr(MpScenario) s = fx(*n);
        if (s->now == MP_NO_TIME) continue;
        for (int m = -60; m <= 90; m++) {
            gint64 t = s->now + (gint64)m * 60000;
            MpHomeStatus st = compute(s, t, t);
            g_autoptr(GDateTime) u = g_date_time_new_from_unix_utc(t / 1000);
            g_autofree char *utc = g_date_time_format(u, "%Y-%m-%dT%H:%MZ");
            g_autofree char *now_hm = mp_time_hm(t);
            g_autofree char *rem = st.remaining_minutes != MP_NONE ? g_strdup_printf("%d", st.remaining_minutes) : g_strdup("-");
            g_autofree char *rec = st.recommended_departure != MP_NO_TIME ? tagged_hm(&st, st.recommended_departure) : g_strdup("-");
            g_autofree char *start = st.journey ? mp_time_hm(st.journey->departure) : g_strdup("-");
            g_autofree char *arr = st.journey ? tagged_hm(&st, st.journey->arrival) : g_strdup("-");
            g_autofree char *next = NULL;
            if (st.n_upcoming) {
                g_autofree char *nhm = mp_time_hm(st.upcoming[0].time);
                next = g_strdup_printf("%s/%d/%s/%s", nhm, st.upcoming[0].in_minutes, mp_catch_raw(st.upcoming[0].catch_status),
                                       st.upcoming[0].is_last_boarding ? "last" : "");
            } else next = g_strdup("-");
            int d = mp_service_day(t);
            g_string_append_printf(b, "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%04d-%02d-%02d\n", *n, utc, now_hm, mp_mochi_raw(st.mochi),
                                   st.reason != MP_REASON_NONE ? mp_reason_raw(st.reason) : "-", rem, rec, start, arr, next,
                                   mp_status_shows_plus_one(&st) ? "legend" : "", d / 10000, d / 100 % 100, d % 100);
        }
    }
    const char *out = g_getenv("MP_SWEEP_OUT");
    if (out) g_assert_true(g_file_set_contents(out, b->str, (gssize)b->len, NULL));
    g_autofree char *expected = shared_text("expected/sweep.txt");
    g_auto(GStrv) a = g_strsplit(b->str, "\n", -1);
    g_auto(GStrv) e = g_strsplit(expected, "\n", -1);
    guint diffs = 0;
    for (guint i = 0; a[i] && e[i]; i++) {
        if (strcmp(a[i], e[i]) == 0) continue;
        if (++diffs <= 10) g_test_message("line %u\n  c:         %s\n  reference: %s", i + 1, a[i], e[i]);
    }
    g_test_message("sweep: %u lines, %u differing", g_strv_length(a), diffs);
    g_assert_cmpuint(diffs, ==, 0);
    g_assert_cmpuint(g_strv_length(a), ==, g_strv_length(e));
    g_assert_cmpuint(g_strv_length(a), >, 1300);
    g_string_free(b, TRUE);
}

static void test_six_states_reachable(void) {
    gboolean seen[MP_MOCHI_COUNT] = { FALSE };
    for (int i = 0; i < MP_DEMO_STATE_COUNT; i++) {
        const MpDemoScenario *sc = &mp_demo_scenarios()[i];
        g_autoptr(GError) e = NULL;
        g_autoptr(MpScenario) snap = mp_load_snapshot(shared_reader, NULL, sc, &e);
        g_assert_no_error(e);
        MpHomeStatus st = compute(snap, snap->now, MP_NO_TIME);
        g_assert_cmpstr(mp_mochi_raw(st.mochi), ==, sc->id);
        seen[st.mochi] = TRUE;
    }
    for (int s = 0; s < MP_MOCHI_COUNT; s++) g_assert_true(seen[s]);
}

static void test_unknown_never_exposes_time(void) {
    struct { const char *name; MpReason r; } cases[] = { { "unknown", MP_REASON_NO_DATA }, { "no-route", MP_REASON_NO_ROUTE },
        { "permission-denied", MP_REASON_LOCATION_DENIED }, { "api-error", MP_REASON_API_ERROR },
        { "transfer-fail", MP_REASON_TRANSFER_INVALID } };
    for (guint i = 0; i < G_N_ELEMENTS(cases); i++) {
        g_autoptr(MpScenario) s = fx(cases[i].name);
        MpHomeStatus st = compute(s, s->now, MP_NO_TIME);
        g_assert_cmpint(st.mochi, ==, MP_MOCHI_UNKNOWN);
        g_assert_cmpint(st.reason, ==, cases[i].r);
        g_assert_null(st.journey);
        g_assert_cmpint(st.recommended_departure, ==, MP_NO_TIME);
        g_assert_cmpint(st.remaining_minutes, ==, MP_NONE);
        g_assert_cmpuint(st.n_upcoming, ==, 0);
        g_assert_false(mp_status_shows_plus_one(&st));
    }
}

static void test_missed_only_when_confirmed(void) {
    g_autoptr(MpScenario) s = fx("normal");
    gint64 after = paris("2026-11-28T00:13:00+01:00");
    g_assert_cmpint(compute(s, after, MP_NO_TIME).mochi, ==, MP_MOCHI_MISSED);
    s->journey->is_last_of_service = FALSE;
    MpHomeStatus st = compute(s, after, MP_NO_TIME);
    g_assert_cmpint(st.mochi, ==, MP_MOCHI_UNKNOWN);
    g_assert_cmpint(st.reason, ==, MP_REASON_NOT_LAST);
}

static void test_missed_keeps_route(void) {
    g_autoptr(MpScenario) s = fx("normal");
    MpHomeStatus st = compute(s, paris("2026-11-28T00:17:00+01:00"), MP_NO_TIME);
    g_assert_cmpint(st.mochi, ==, MP_MOCHI_MISSED);
    g_assert_nonnull(st.journey);
    g_assert_cmpint(st.remaining_minutes, ==, MP_NONE);
    g_assert_cmpint(st.recommended_departure, ==, MP_NO_TIME);
    g_assert_cmpuint(st.n_upcoming, ==, 0);
}

static void test_last_boarding_flagged(void) {
    g_autoptr(MpScenario) s = fx("normal");
    MpHomeStatus st = compute(s, paris("2026-11-28T00:09:00+01:00"), MP_NO_TIME);
    g_assert_cmpuint(st.n_upcoming, ==, 1);
    g_assert_true(st.upcoming[0].is_last_boarding);
    assert_hm(st.upcoming[0].time, "00:15");
}

static void test_plus_one_legend(void) {
    g_autoptr(MpScenario) s = fx("normal");
    MpHomeStatus a = compute(s, paris("2026-11-27T23:49:00+01:00"), MP_NO_TIME);
    MpHomeStatus b = compute(s, paris("2026-11-28T00:01:00+01:00"), MP_NO_TIME);
    g_assert_true(mp_status_shows_plus_one(&a));
    g_assert_false(mp_status_shows_plus_one(&b));
    g_autoptr(MpScenario) am = fx("after-midnight");
    MpHomeStatus c = compute(am, am->now, MP_NO_TIME);
    g_assert_false(mp_status_shows_plus_one(&c));
}

static void test_stale_data(void) {
    g_autoptr(MpScenario) s = fx("stale-data");
    MpHomeStatus st = compute(s, s->now, MP_NO_TIME);
    g_assert_true(st.stale);
    g_assert_cmpint(st.data_age_minutes, ==, 20);
    g_assert_cmpint(st.mochi, ==, MP_MOCHI_READY);
    g_assert_false(compute(s, s->now, s->now).stale);
    g_assert_false(compute(s, s->now, s->now - 600000).stale); /* exactly 10 min: not yet */
    g_assert_true(compute(s, s->now, s->now - 660000).stale);
}

static void test_missing_now_unknown(void) {
    g_autoptr(MpScenario) s = fx("normal");
    MpHomeStatus st = compute(s, MP_NO_TIME, MP_NO_TIME);
    g_assert_cmpint(st.mochi, ==, MP_MOCHI_UNKNOWN);
    g_assert_cmpint(st.reason, ==, MP_REASON_NO_DATA);
}

static void test_same_clock_when_time_advances(void) {
    g_autoptr(MpScenario) s = fx("normal");
    for (gint64 t = paris("2026-11-27T23:30:00+01:00"); t <= paris("2026-11-28T00:20:00+01:00"); t += 20000) {
        MpHomeStatus st = compute(s, t, MP_NO_TIME);
        if (st.remaining_minutes != MP_NONE) g_assert_cmpint(mp_mochi_state(st.remaining_minutes, FALSE), ==, st.mochi);
        else g_assert_cmpint(st.mochi, ==, MP_MOCHI_MISSED);
    }
}

static void test_demo_clock(void) {
    gint64 base = paris("2026-11-27T23:49:00+01:00"), real0 = paris("2026-12-01T10:00:00Z");
    MpDemoClock c;
    mp_demo_clock_start(&c, base, real0, FALSE);
    g_assert_cmpint(mp_demo_clock_now(&c, real0 + 90000), ==, base + 90000);
    mp_demo_clock_pause(&c, real0 + 90000);
    g_assert_true(mp_demo_clock_is_paused(&c));
    g_assert_cmpint(mp_demo_clock_now(&c, real0 + 500000), ==, base + 90000);
    mp_demo_clock_resume(&c, real0 + 500000);
    g_assert_cmpint(mp_demo_clock_now(&c, real0 + 510000), ==, base + 100000);
    g_autoptr(MpScenario) s = fx("normal");
    MpDemoClock run;
    mp_demo_clock_start(&run, base, real0, FALSE);
    g_assert_cmpint(compute(s, mp_demo_clock_now(&run, real0), MP_NO_TIME).remaining_minutes, ==, 18);
    g_assert_cmpint(compute(s, mp_demo_clock_now(&run, real0 + 60000), MP_NO_TIME).remaining_minutes, ==, 17);
    MpDemoClock none;
    mp_demo_clock_start(&none, MP_NO_TIME, real0, TRUE);
    g_assert_cmpint(mp_demo_clock_now(&none, real0), ==, MP_NO_TIME);
}

static void test_countdown_texts(void) {
    MpL10n fr = L(MP_LANG_FR);
    g_autoptr(MpScenario) s = fx("normal");
    MpHomeStatus st = compute(s, s->now, MP_NO_TIME);
    MpCountdown c;
    mp_countdown_of(&st, &fr, &c);
    g_assert_cmpstr(c.big, ==, "18");
    g_assert_cmpstr(c.unit, ==, "min");
    g_assert_cmpstr(c.label, ==, mp_t(&fr, "leaveIn"));
    mp_countdown_clear(&c);
    g_assert_null(mp_countdown_detail(&st, &fr));
    MpHomeStatus late = compute(s, paris("2026-11-28T00:09:00+01:00"), MP_NO_TIME);
    mp_countdown_of(&late, &fr, &c);
    g_assert_cmpstr(c.big, ==, "+2");
    mp_countdown_clear(&c);
    g_autofree char *d = mp_countdown_detail(&late, &fr);
    g_assert_nonnull(strstr(d, "00:12"));
    MpHomeStatus missed = compute(s, paris("2026-11-28T00:17:00+01:00"), MP_NO_TIME);
    mp_countdown_of(&missed, &fr, &c);
    g_assert_cmpstr(c.big, ==, "--");
    g_assert_cmpstr(c.label, ==, mp_t(&fr, "missedLbl"));
    mp_countdown_clear(&c);
}

static void test_animation_clock(void) {
    gint64 now = paris("2026-12-08T12:02:53+01:00");
    for (int s = 0; s < MP_MOCHI_COUNT; s++)
        for (int k = 0; k < 50; k++) {
            int f = mp_mochi_frame(now + k * 97, mp_mochi_frame_period(s));
            g_assert_true(f == 0 || f == 1);
        }
    g_assert_cmpint(mp_anim_step(G_MAXINT64, 250), >=, 0);
    g_assert_cmpint(mp_anim_step(-1, 250), >=, 0);
    int st = mp_anim_step(now, 250);
    g_assert_true(st >= 0 && st < 24000);
    gint64 t0 = 1000000020000LL;
    for (int s = 0; s < MP_MOCHI_COUNT; s++) {
        gint64 half = (gint64)(mp_mochi_frame_period(s) * 500), base = t0 - t0 % half;
        g_assert_cmpint(mp_mochi_frame(base, mp_mochi_frame_period(s)), !=, mp_mochi_frame(base + half, mp_mochi_frame_period(s)));
        g_assert_cmpint(mp_mochi_frame(base, mp_mochi_frame_period(s)), ==, mp_mochi_frame(base + 2 * half, mp_mochi_frame_period(s)));
    }
    g_assert_cmpint(mp_anim_step(0, 250) % 24, ==, mp_anim_step(6000, 250) % 24);
}

/* ---------------------------------------------------------------- Providers */

static void test_provider_factory(void) {
    g_assert_cmpint(mp_provider_choose(NULL, NULL), ==, MP_PROVIDER_MOCK);
    g_assert_cmpint(mp_provider_choose("  ", NULL), ==, MP_PROVIDER_MOCK);
    g_assert_cmpint(mp_provider_choose("x", "1"), ==, MP_PROVIDER_MOCK);
    g_assert_cmpint(mp_provider_choose("x", NULL), ==, MP_PROVIDER_PRIM);
}

static void test_prim_stub_and_unconnected_search(void) {
    g_autoptr(GError) e = NULL;
    g_assert_null(mp_prim_home_scenario(&e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_CONFIGURED);
    g_clear_error(&e);
    g_assert_false(mp_provider_search_places(MP_PROVIDER_PRIM, "Nation", &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_CONFIGURED);
    g_clear_error(&e);
    g_assert_false(mp_provider_search_places(MP_PROVIDER_MOCK, "Vincennes", &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_SUPPORTED);
    g_clear_error(&e);
    g_assert_false(mp_provider_nearby_stops(MP_PROVIDER_MOCK, 0, 0, &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_SUPPORTED);
}

static char *missing_reader(const char *rel, gpointer d, GError **error) {
    (void)rel; (void)d;
    g_set_error_literal(error, MP_ERROR, MP_ERROR_NOT_FOUND, "no file");
    return NULL;
}
static char *broken_reader(const char *rel, gpointer d, GError **error) {
    (void)rel; (void)d; (void)error;
    return g_strdup("{\"id\":");
}

static void test_broken_fixture_is_error(void) {
    g_autoptr(GError) e = NULL;
    g_assert_null(mp_load_snapshot(missing_reader, NULL, mp_demo_default(), &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_FOUND);
    g_clear_error(&e);
    g_assert_null(mp_load_snapshot(broken_reader, NULL, mp_demo_default(), &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_DECODE);
}

static void test_demo_scenarios(void) {
    const MpDemoScenario *all = mp_demo_scenarios();
    g_autoptr(GHashTable) ids = g_hash_table_new(g_str_hash, g_str_equal);
    for (int i = 0; i < MP_DEMO_COUNT; i++) {
        g_hash_table_add(ids, (gpointer)all[i].id);
        g_autoptr(GError) e = NULL;
        g_autoptr(MpScenario) s = mp_load_snapshot(shared_reader, NULL, &all[i], &e);
        g_assert_no_error(e);
        g_assert_cmpint(s->source, ==, MP_SOURCE_DEMO);
    }
    g_assert_cmpuint(g_hash_table_size(ids), ==, 14);
    g_assert_true(mp_demo_named("ready") == mp_demo_default());
    g_assert_cmpstr(mp_demo_named("dst-autumn")->fixture, ==, "dst-autumn");
    g_assert_null(mp_demo_named("nope"));
    g_assert_null(mp_demo_named(NULL));
}

static void test_dir_reader_stays_inside(void) {
    g_autoptr(GError) e = NULL;
    g_assert_null(mp_dir_reader("../secret", (gpointer)MP_SHARED_DIR, &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_FOUND);
    g_clear_error(&e);
    g_assert_null(mp_dir_reader("/etc/passwd", (gpointer)MP_SHARED_DIR, &e));
    g_assert_error(e, MP_ERROR, MP_ERROR_NOT_FOUND);
    g_clear_error(&e);
    /* The app's data folder (copied from shared/ at build time) has the same layout as the app expects. */
    g_autofree char *t = mp_dir_reader("fixtures/normal.json", (gpointer)MP_BUILD_DATA_DIR, &e);
    g_assert_no_error(e);
    g_autofree char *orig = shared_text("test-fixtures/normal.json");
    g_assert_cmpstr(t, ==, orig);
}

/* Static check: no networking API anywhere in the Linux sources (tests excluded: they list the words). */
static void scan_dir(const char *dir, int *checked) {
    const char *banned[] = { "socket(", "connect(", "getaddrinfo", "gethostbyname", "GSocket", "SoupSession",
                             "libsoup", "curl", "http://", "https://", "g_network", "GNetwork", "WebKit" };
    g_autoptr(GDir) d = g_dir_open(dir, 0, NULL);
    g_assert_nonnull(d);
    for (const char *f; (f = g_dir_read_name(d));) {
        g_autofree char *p = g_build_filename(dir, f, NULL);
        if (g_file_test(p, G_FILE_TEST_IS_DIR)) {
            if (strcmp(f, "tests") && f[0] != '.') scan_dir(p, checked);
            continue;
        }
        if (!g_str_has_suffix(f, ".c") && !g_str_has_suffix(f, ".h") && !g_str_has_suffix(f, ".txt") && !g_str_has_suffix(f, ".css")) continue;
        g_autofree char *t = mp_read_text(p, NULL);
        g_assert_nonnull(t);
        for (guint i = 0; i < G_N_ELEMENTS(banned); i++)
            for (const char *h = t; (h = strstr(h, banned[i])); h++) {
                /* "connect(" as a whole word only: g_signal_connect( is GTK signals, not networking */
                gboolean word = h == t || !(g_ascii_isalnum(h[-1]) || h[-1] == '_');
                if (word || !g_str_has_suffix(banned[i], "(")) g_error("%s contains %s", p, banned[i]);
            }
        (*checked)++;
    }
}

static void test_sources_do_not_use_network(void) {
    int checked = 0;
    scan_dir(MP_SOURCE_DIR, &checked);
    g_assert_cmpint(checked, >=, 10);
}

/* ---------------------------------------------------------------- Settings */

static char *temp_settings(char **dir_out) {
    g_autoptr(GError) e = NULL;
    *dir_out = g_dir_make_tmp("mp-settings-XXXXXX", &e);
    g_assert_no_error(e);
    return g_build_filename(*dir_out, "metro-pocket", "settings.ini", NULL);
}
static void remove_settings(const char *path, const char *dir) {
    g_remove(path);
    g_autofree char *sub = g_path_get_dirname(path);
    g_rmdir(sub);
    g_rmdir(dir);
}

static void test_settings_defaults(void) {
    g_autofree char *dir = NULL;
    g_autofree char *path = temp_settings(&dir);
    MpUserSettings s;
    mp_settings_load(path, MP_LANG_FR, &s);
    g_assert_cmpstr(s.home_address, ==, "");
    g_assert_true(s.use_location);
    g_assert_cmpstr(s.manual_station, ==, "");
    g_assert_cmpint(s.language, ==, MP_LANG_FR);
    mp_user_settings_clear(&s);
    remove_settings(path, dir);
}

static void test_settings_save_and_restore(void) {
    g_autofree char *dir = NULL;
    g_autofree char *path = temp_settings(&dir);
    /* A new load on the same file = app relaunch. Fictional test address only. */
    MpUserSettings in = { "  1 rue Test, 75000 Paris ", FALSE, "Nation", MP_LANG_EN };
    g_autoptr(GError) e = NULL;
    g_assert_true(mp_settings_save(path, &in, &e));
    MpUserSettings r;
    mp_settings_load(path, MP_LANG_FR, &r);
    g_assert_cmpstr(r.home_address, ==, "1 rue Test, 75000 Paris");
    g_assert_false(r.use_location);
    g_assert_cmpstr(r.manual_station, ==, "Nation");
    g_assert_cmpint(r.language, ==, MP_LANG_EN);
    mp_user_settings_clear(&r);
    /* Owner-only permissions: file 0600, folder 0700. */
    GStatBuf st;
    g_assert_cmpint(g_stat(path, &st), ==, 0);
    g_assert_cmpint(st.st_mode & 0777, ==, 0600);
    g_autofree char *sub = g_path_get_dirname(path);
    g_assert_cmpint(g_stat(sub, &st), ==, 0);
    g_assert_cmpint(st.st_mode & 0777, ==, 0700);
    /* Language alone, then reset. */
    g_assert_true(mp_settings_save_language(path, MP_LANG_FR, &e));
    mp_settings_load(path, MP_LANG_EN, &r);
    g_assert_cmpint(r.language, ==, MP_LANG_FR);
    g_assert_cmpstr(r.manual_station, ==, "Nation");
    mp_user_settings_clear(&r);
    g_assert_true(mp_settings_reset(path, &e));
    g_assert_true(mp_settings_reset(path, &e)); /* nothing to remove: still fine */
    mp_settings_load(path, MP_LANG_FR, &r);
    g_assert_cmpstr(r.home_address, ==, "");
    g_assert_true(r.use_location);
    mp_user_settings_clear(&r);
    remove_settings(path, dir);
}

static void test_settings_broken_file_gives_defaults(void) {
    g_autofree char *dir = NULL;
    g_autofree char *path = temp_settings(&dir);
    g_autofree char *sub = g_path_get_dirname(path);
    g_mkdir_with_parents(sub, 0700);
    g_assert_true(g_file_set_contents(path, "[settings\nlanguage=xx\n\x01\x02", -1, NULL));
    MpUserSettings r;
    mp_settings_load(path, MP_LANG_EN, &r);
    g_assert_cmpint(r.language, ==, MP_LANG_EN);
    g_assert_cmpstr(r.home_address, ==, "");
    mp_user_settings_clear(&r);
    g_assert_true(g_file_set_contents(path, "[settings]\nlanguage=de\nuseLocation=maybe\n", -1, NULL));
    mp_settings_load(path, MP_LANG_FR, &r);
    g_assert_cmpint(r.language, ==, MP_LANG_FR);
    g_assert_true(r.use_location);
    mp_user_settings_clear(&r);
    remove_settings(path, dir);
}

static void test_system_language(void) {
    const char *en[] = { "en_GB.UTF-8", NULL }, *frk[] = { "ko_KR", "fr_FR", NULL }, *ko[] = { "ko_KR", NULL };
    g_assert_cmpint(mp_lang_system_default(en), ==, MP_LANG_EN);
    g_assert_cmpint(mp_lang_system_default(frk), ==, MP_LANG_FR);
    g_assert_cmpint(mp_lang_system_default(ko), ==, MP_LANG_FR);
    g_assert_cmpint(mp_lang_system_default(NULL), ==, MP_LANG_FR);
}

static void test_form_comparison(void) {
    MpUserSettings a = { "A", TRUE, "", MP_LANG_FR }, b = { "A", TRUE, "", MP_LANG_EN };
    g_assert_true(mp_user_settings_same_form(&a, &b));
    b.manual_station = "Nation";
    g_assert_false(mp_user_settings_same_form(&a, &b));
}

/* ---------------------------------------------------------------- L10n */

static void test_l10n_same_keys(void) {
    GHashTable *f = mp_strings_table(STRINGS, MP_LANG_FR), *e = mp_strings_table(STRINGS, MP_LANG_EN);
    g_assert_cmpuint(g_hash_table_size(f), >, 100);
    g_assert_cmpuint(g_hash_table_size(f), ==, g_hash_table_size(e));
    GHashTableIter it;
    gpointer k, v;
    g_autoptr(GRegex) re = g_regex_new("\\{\\w+\\}", 0, 0, NULL);
    g_hash_table_iter_init(&it, f);
    while (g_hash_table_iter_next(&it, &k, &v)) {
        const char *ev = g_hash_table_lookup(e, k);
        g_assert_nonnull(ev);
        g_assert_cmpuint(strlen(v), >, 0);
        g_assert_cmpuint(strlen(ev), >, 0);
        /* Same placeholders in both languages. */
        g_autoptr(GMatchInfo) mf = NULL, me = NULL;
        g_autoptr(GPtrArray) pf = g_ptr_array_new_with_free_func(g_free), pe = g_ptr_array_new_with_free_func(g_free);
        for (g_regex_match(re, v, 0, &mf); g_match_info_matches(mf); g_match_info_next(mf, NULL)) g_ptr_array_add(pf, g_match_info_fetch(mf, 0));
        for (g_regex_match(re, ev, 0, &me); g_match_info_matches(me); g_match_info_next(me, NULL)) g_ptr_array_add(pe, g_match_info_fetch(me, 0));
        for (guint i = 0; i < pf->len; i++) g_assert_true(g_ptr_array_find_with_equal_func(pe, pf->pdata[i], g_str_equal, NULL));
        for (guint i = 0; i < pe->len; i++) g_assert_true(g_ptr_array_find_with_equal_func(pf, pe->pdata[i], g_str_equal, NULL));
    }
}

static void test_l10n_texts(void) {
    MpL10n fr = L(MP_LANG_FR), en = L(MP_LANG_EN);
    g_assert_cmpstr(mp_t(&fr, "sSettings"), ==, "Réglages");
    g_assert_cmpstr(mp_t(&fr, "b_READY"), ==, "Prépare-toi !");
    g_assert_nonnull(strstr(mp_t(&fr, "lateBy"), "Départ conseillé dépassé"));
    g_assert_cmpstr(mp_t(&fr, "appName"), ==, "Métro Pocket");
    for (int i = 0; i < 2; i++) {
        MpL10n *l = i ? &en : &fr;
        for (int s = 0; s < MP_MOCHI_COUNT; s++) {
            g_autofree char *k = g_strconcat("b_", mp_mochi_raw(s), NULL);
            g_assert_true(mp_l10n_has(l, k));
        }
        for (int r = 0; r < MP_REASON_COUNT; r++) {
            g_autofree char *k = g_strconcat("r_", mp_reason_raw(r), NULL);
            g_assert_true(mp_l10n_has(l, k));
        }
        for (int d = 0; d < MP_DEMO_COUNT; d++) {
            g_autofree char *k = g_strconcat("sc_", mp_demo_scenarios()[d].id, NULL);
            g_assert_true(mp_l10n_has(l, k));
        }
    }
    g_assert_cmpstr(mp_l10n_catch(&fr, MP_CATCH_CATCHABLE), ==, "Attrapable");
    g_assert_cmpstr(mp_l10n_catch(&en, MP_CATCH_TIGHT), ==, "Tight");
    g_assert_cmpstr(mp_l10n_catch(&fr, MP_CATCH_TOO_LATE), ==, "Trop tard");
    g_assert_nonnull(strstr(mp_t(&fr, "margin"), "5 min"));
    g_assert_nonnull(strstr(mp_t(&en, "margin"), "5-min"));
    g_autofree char *rule = mp_tf(&en, "catchRule", "m", "2", NULL);
    g_assert_cmpstr(rule, ==, "Catchable = walk + 2-min margin.");
    g_assert_cmpstr(mp_t(&fr, "searchUnavailable"), ==, "Recherche indisponible");
    g_assert_cmpstr(mp_t(&en, "searchUnavailable"), ==, "Search unavailable");
    g_assert_nonnull(strstr(mp_t(&fr, "searchHow"), "pas encore connectée"));
    g_assert_nonnull(strstr(mp_t(&en, "searchHow"), "then save"));
    g_autofree char *t1 = mp_l10n_transfers(&fr, 1), *t2 = mp_l10n_transfers(&en, 2), *t0 = mp_l10n_transfers(&en, 0);
    g_assert_cmpstr(t1, ==, "1 correspondance");
    g_assert_cmpstr(t2, ==, "2 transfers");
    g_assert_cmpstr(t0, ==, "Direct");
    g_assert_cmpstr(mp_t(&fr, "no_such_key"), ==, "no_such_key");
    g_assert_cmpstr(mp_t(&fr, "sHome"), !=, mp_t(&en, "sHome"));
}

static void test_strings_reject_bad_files(void) {
    const char *bad[] = { "", "[]x", "{\"fr\":{\"a\":1}}", "{\"fr\":{\"a\":\"\\uZZZZ\"}}" };
    for (guint i = 0; i < G_N_ELEMENTS(bad); i++) {
        g_autoptr(GError) e = NULL;
        g_autoptr(MpStrings) s = mp_strings_load(bad[i], &e);
        g_assert_null(s);
        g_assert_nonnull(e);
    }
}

/* ---------------------------------------------------------------- Timeline */

static void test_timeline_rows(void) {
    MpL10n en = L(MP_LANG_EN);
    g_autoptr(MpScenario) s = fx("normal");
    g_autoptr(GArray) rows = mp_timeline_build(s->journey, &en, "Current location");
    const char *icons[] = { "pin", "walk", "station", "metro", "station", "transfer", "station", "rer", "station", "walk", "home" };
    g_assert_cmpuint(rows->len, ==, G_N_ELEMENTS(icons));
    for (guint i = 0; i < rows->len; i++) g_assert_cmpstr(g_array_index(rows, MpTimelineRow, i).icon, ==, icons[i]);
    MpTimelineRow *r = (MpTimelineRow *)rows->data;
    assert_hm(r[0].time, "00:12");
    assert_hm(r[rows->len - 1].time, "00:46");
    g_assert_cmpstr(r[5].title, ==, "Transfer · 7 min");
    g_assert_cmpstr(r[5].subtitle, ==, "Walk 4 min + wait 3 min");
    g_assert_cmpstr(r[3].subtitle, ==, "9 stops · 15 min");
    g_assert_cmpstr(r[7].subtitle, ==, "1 stop · 3 min");
    g_assert_cmpstr(r[rows->len - 1].subtitle, ==, "Home · Vincennes");
    g_assert_true(r[2].chip_in_subtitle);
    g_assert_cmpstr(r[2].line, ==, "M6");
    g_assert_true(mp_row_is_leg(&r[1]));
    g_assert_false(mp_row_is_leg(&r[0]));
}

/* ---------------------------------------------------------------- Mochi sprite */

static void test_sprite_matches_golden(void) {
    g_autofree char *text = mp_read_text(MP_GOLDEN_FILE, NULL);
    g_assert_nonnull(text);
    g_autoptr(JsonNode) n = mp_json_parse(text, -1, NULL);
    JsonObject *g = json_node_get_object(n);
    g_assert_cmpuint(json_object_get_size(g), ==, 6);
    for (int s = 0; s < MP_MOCHI_COUNT; s++) {
        JsonArray *frames = json_object_get_array_member(g, mp_mochi_raw(s));
        g_assert_cmpuint(json_array_get_length(frames), ==, 2);
        for (int f = 0; f < 2; f++) {
            JsonArray *want = json_array_get_array_element(frames, f);
            g_autoptr(GHashTable) theirs = g_hash_table_new(g_str_hash, g_str_equal);
            for (guint i = 0; i < json_array_get_length(want); i++) g_hash_table_add(theirs, (gpointer)json_array_get_string_element(want, i));
            guint count;
            const MpCell *c = mp_mochi_cells(s, f, &count);
            g_assert_cmpuint(count, ==, g_hash_table_size(theirs));
            for (guint i = 0; i < count; i++) {
                g_autofree char *k = g_strdup_printf("%d,%d,%c", c[i].x, c[i].y, (char)c[i].ink);
                if (!g_hash_table_contains(theirs, k)) g_error("%s frame %d: extra cell %s", mp_mochi_raw(s), f, k);
            }
        }
    }
}

static void test_sprite_frames_differ_and_fit(void) {
    for (int s = 0; s < MP_MOCHI_COUNT; s++) {
        guint n0, n1;
        const MpCell *a = mp_mochi_cells(s, 0, &n0), *b = mp_mochi_cells(s, 1, &n1);
        g_assert_true(n0 != n1 || memcmp(a, b, n0 * sizeof(MpCell)) != 0);
        for (int f = 0; f < 2; f++) {
            guint n;
            const MpCell *c = mp_mochi_cells(s, f, &n);
            for (guint i = 0; i < n; i++) {
                g_assert_true(c[i].x >= MP_VB_MIN_X && c[i].x < MP_VB_MIN_X + MP_VB_WIDTH);
                g_assert_true(c[i].y >= MP_VB_MIN_Y && c[i].y < MP_VB_MIN_Y + MP_VB_HEIGHT);
            }
        }
        for (int t = 0; t < s; t++) {
            guint m;
            const MpCell *o = mp_mochi_cells(t, 0, &m);
            g_assert_true(m != n0 || memcmp(o, a, m * sizeof(MpCell)) != 0); /* every state looks different */
        }
    }
}

static void test_icons(void) {
    int count = 0;
    for (const char *const *n = mp_icon_names(); *n; n++, count++) {
        const char *const *g = mp_icon_grid(*n);
        g_assert_nonnull(g);
        for (int y = 0; y < 7; y++) g_assert_cmpuint(strlen(g[y]), ==, 7);
        guint cells;
        g_assert_nonnull(mp_icon_cells(*n, &cells));
        g_assert_cmpuint(cells, >, 0);
    }
    g_assert_cmpint(count, ==, 10);
    guint none;
    g_assert_null(mp_icon_cells("nope", &none));
    g_assert_cmpuint(none, ==, 0);
}

int main(int argc, char **argv) {
    g_test_init(&argc, &argv, NULL);
    g_autofree char *strings = shared_text("translations/strings.json");
    STRINGS = mp_strings_load(strings, NULL);
    g_assert_nonnull(STRINGS);

    g_test_add_func("/rules/sweep-matches-reference", test_sweep_matches_reference);
    g_test_add_func("/json/parses-escapes", test_json_parses_escapes);
    g_test_add_func("/json/rejects-garbage-empty-bad-unicode", test_json_rejects_garbage);
    g_test_add_func("/json/decode-errors-free-everything", test_scenario_decode_errors_are_clean);
    g_test_add_func("/json/file-size-limit-utf8", test_file_size_limit_and_utf8);
    g_test_add_func("/memory/allocation-failure-aborts-cleanly", test_allocation_failure_aborts_cleanly);
    g_test_add_func("/fixtures/ten-exist", test_ten_fixtures_exist);
    g_test_add_func("/fixtures/match-schema", test_fixtures_match_schema);
    g_test_add_func("/fixtures/decode-demo", test_fixtures_decode_and_are_demo);
    g_test_add_func("/fixtures/tokens", test_tokens_match_rules_and_palette);
    g_test_add_func("/fixtures/contiguous", test_valid_journeys_contiguous);
    g_test_add_func("/fixtures/no-personal-data", test_fixtures_no_personal_data);
    g_test_add_func("/time/midnight", test_midnight_countdown);
    g_test_add_func("/time/floor", test_whole_minutes_floor);
    g_test_add_func("/time/paris-display", test_display_is_paris_time);
    g_test_add_func("/time/plus-one", test_plus_one_rule);
    g_test_add_func("/time/service-day", test_service_day);
    g_test_add_func("/time/dst-spring", test_dst_spring);
    g_test_add_func("/time/dst-autumn", test_dst_autumn);
    g_test_add_func("/time/iso-parser", test_iso_parser);
    g_test_add_func("/rules/mochi", test_mochi_boundaries);
    g_test_add_func("/rules/catch", test_catch_boundaries);
    g_test_add_func("/rules/recommended", test_recommended_departure);
    g_test_add_func("/rules/totals", test_journey_totals);
    g_test_add_func("/rules/issues", test_journey_issues);
    g_test_add_func("/status/all-checkpoints", test_all_fixture_checkpoints);
    g_test_add_func("/status/six-states", test_six_states_reachable);
    g_test_add_func("/status/unknown-no-time", test_unknown_never_exposes_time);
    g_test_add_func("/status/missed-confirmed", test_missed_only_when_confirmed);
    g_test_add_func("/status/missed-keeps-route", test_missed_keeps_route);
    g_test_add_func("/status/last-boarding", test_last_boarding_flagged);
    g_test_add_func("/status/plus-one-legend", test_plus_one_legend);
    g_test_add_func("/status/stale", test_stale_data);
    g_test_add_func("/status/missing-now", test_missing_now_unknown);
    g_test_add_func("/status/same-clock", test_same_clock_when_time_advances);
    g_test_add_func("/status/demo-clock", test_demo_clock);
    g_test_add_func("/status/countdown", test_countdown_texts);
    g_test_add_func("/status/animation-clock", test_animation_clock);
    g_test_add_func("/provider/factory", test_provider_factory);
    g_test_add_func("/provider/prim-stub-search", test_prim_stub_and_unconnected_search);
    g_test_add_func("/provider/broken-fixture", test_broken_fixture_is_error);
    g_test_add_func("/provider/demo-scenarios", test_demo_scenarios);
    g_test_add_func("/provider/dir-reader", test_dir_reader_stays_inside);
    g_test_add_func("/provider/no-network", test_sources_do_not_use_network);
    g_test_add_func("/settings/defaults", test_settings_defaults);
    g_test_add_func("/settings/save-restore-0600", test_settings_save_and_restore);
    g_test_add_func("/settings/broken-file", test_settings_broken_file_gives_defaults);
    g_test_add_func("/settings/system-language", test_system_language);
    g_test_add_func("/settings/form-compare", test_form_comparison);
    g_test_add_func("/l10n/same-keys-placeholders", test_l10n_same_keys);
    g_test_add_func("/l10n/texts", test_l10n_texts);
    g_test_add_func("/l10n/bad-files", test_strings_reject_bad_files);
    g_test_add_func("/timeline/rows", test_timeline_rows);
    g_test_add_func("/sprite/golden", test_sprite_matches_golden);
    g_test_add_func("/sprite/frames", test_sprite_frames_differ_and_fit);
    g_test_add_func("/sprite/icons", test_icons);
    int r = g_test_run();
    mp_strings_free(STRINGS);
    return r;
}
