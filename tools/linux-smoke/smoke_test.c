/*
 * Environment checks for the Linux toolchain (TASK 009-B). Not Métro Pocket logic.
 * Run with ctest; also built with AddressSanitizer + UndefinedBehaviorSanitizer and run under Valgrind.
 */
#include <glib.h>
#include <json-glib/json-glib.h>

/* tzdata present and Europe/Paris DST rules correct (the app depends on this). */
static void test_paris_dst(void) {
    GTimeZone *tz = g_time_zone_new_identifier("Europe/Paris");
    g_assert_nonnull(tz);
    /* 2026-03-29 01:30 UTC = 03:30 CEST (+2); 2026-03-28 12:00 UTC = 13:00 CET (+1). */
    GDateTime *summer = g_date_time_new_utc(2026, 3, 29, 1, 30, 0);
    GDateTime *winter = g_date_time_new_utc(2026, 3, 28, 12, 0, 0);
    GDateTime *s_local = g_date_time_to_timezone(summer, tz);
    GDateTime *w_local = g_date_time_to_timezone(winter, tz);
    g_assert_cmpint(g_date_time_get_utc_offset(s_local) / G_TIME_SPAN_HOUR, ==, 2);
    g_assert_cmpint(g_date_time_get_utc_offset(w_local) / G_TIME_SPAN_HOUR, ==, 1);
    g_assert_cmpint(g_date_time_get_hour(s_local), ==, 3);
    /* Autumn: 2026-10-25 01:30 UTC = 02:30 CET (+1). */
    GDateTime *autumn = g_date_time_new_utc(2026, 10, 25, 1, 30, 0);
    GDateTime *a_local = g_date_time_to_timezone(autumn, tz);
    g_assert_cmpint(g_date_time_get_utc_offset(a_local) / G_TIME_SPAN_HOUR, ==, 1);
    g_date_time_unref(summer); g_date_time_unref(winter); g_date_time_unref(autumn);
    g_date_time_unref(s_local); g_date_time_unref(w_local); g_date_time_unref(a_local);
    g_time_zone_unref(tz);
}

/* ISO 8601 with offset, the format of shared/test-fixtures. */
static void test_iso8601(void) {
    GDateTime *t = g_date_time_new_from_iso8601("2026-11-27T00:12:00+01:00", NULL);
    g_assert_nonnull(t);
    g_assert_cmpint(g_date_time_get_hour(t), ==, 0);
    g_assert_cmpint(g_date_time_get_minute(t), ==, 12);
    g_date_time_unref(t);
    g_assert_null(g_date_time_new_from_iso8601("not a date", NULL));
}

/* json-glib parses UTF-8, nested objects, integers and rejects broken input without crashing. */
static void test_json_glib(void) {
    JsonParser *p = json_parser_new();
    GError *err = NULL;
    g_assert_true(json_parser_load_from_data(p,
        "{\"station\":\"Opéra\",\"legs\":[{\"minutes\":15},{\"minutes\":3}],\"ok\":true}", -1, &err));
    g_assert_no_error(err);
    JsonObject *o = json_node_get_object(json_parser_get_root(p));
    g_assert_cmpstr(json_object_get_string_member(o, "station"), ==, "Opéra");
    JsonArray *legs = json_object_get_array_member(o, "legs");
    g_assert_cmpuint(json_array_get_length(legs), ==, 2);
    g_assert_cmpint(json_object_get_int_member(json_array_get_object_element(legs, 0), "minutes"), ==, 15);
    g_assert_true(json_object_get_boolean_member(o, "ok"));
    const char *bad[] = {"{", "[1,", "{\"a\":}", "{\"a\":1,}", "[1 2]"};
    for (gsize i = 0; i < G_N_ELEMENTS(bad); i++) {
        g_assert_false(json_parser_load_from_data(p, bad[i], -1, &err));
        g_assert_nonnull(err);
        g_clear_error(&err);
    }
    /* Measured json-glib 1.8.0 leniencies the app must handle itself (TASK 009-C):
     * 1. empty or blank input "succeeds" with NO root node → the caller must treat a NULL root as an error. */
    g_assert_true(json_parser_load_from_data(p, "  ", -1, &err));
    g_assert_no_error(err);
    g_assert_null(json_parser_get_root(p));
    /* 2. an invalid \u escape is accepted and dropped ("\uZZZZ" → "ZZZZ") → still valid UTF-8, never a crash. */
    g_assert_true(json_parser_load_from_data(p, "\"\\uZZZZ\"", -1, &err));
    g_assert_no_error(err);
    const char *s = json_node_get_string(json_parser_get_root(p));
    g_assert_true(g_utf8_validate(s, -1, NULL));
    g_assert_cmpstr(s, ==, "ZZZZ");
    g_object_unref(p);
}

/* Accents survive as UTF-8 (character count vs byte count). */
static void test_utf8(void) {
    const char *s = "Châtelet é è ê à ç";
    g_assert_true(g_utf8_validate(s, -1, NULL));
    g_assert_cmpint(g_utf8_strlen(s, -1), ==, 18);
    char *up = g_utf8_strup("opéra", -1);
    g_assert_cmpstr(up, ==, "OPÉRA");
    g_free(up);
}

int main(int argc, char **argv) {
    g_test_init(&argc, &argv, NULL);
    g_test_add_func("/env/paris-dst", test_paris_dst);
    g_test_add_func("/env/iso8601", test_iso8601);
    g_test_add_func("/env/json-glib", test_json_glib);
    g_test_add_func("/env/utf8", test_utf8);
    return g_test_run();
}
