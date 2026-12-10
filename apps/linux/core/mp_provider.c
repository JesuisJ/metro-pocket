/* DEMO provider: shared fixtures only, never the network. PRIM is a stub that never sends a request. */
#include "mp_core.h"

#include <string.h>

static const MpDemoScenario DEMO[MP_DEMO_COUNT] = {
    /* The six Mochi states come from the `normal` fixture (different now), except UNKNOWN. */
    { "IDLE", "normal", "IDLE" }, { "READY", "normal", "READY" }, { "RUN", "normal", "RUN" },
    { "DEADLINE_PASSED", "normal", "DEADLINE_PASSED" }, { "MISSED", "normal", "MISSED" },
    { "UNKNOWN", "unknown", "UNKNOWN" },
    { "after-midnight", "after-midnight", NULL }, { "dst-spring", "dst-spring", NULL },
    { "dst-autumn", "dst-autumn", NULL }, { "transfer-fail", "transfer-fail", NULL },
    { "no-route", "no-route", NULL }, { "permission-denied", "permission-denied", NULL },
    { "api-error", "api-error", NULL }, { "stale-data", "stale-data", NULL },
};

static const char *const FIXTURES[MP_FIXTURE_COUNT + 1] = {
    "normal", "after-midnight", "dst-spring", "dst-autumn", "transfer-fail",
    "no-route", "permission-denied", "api-error", "stale-data", "unknown", NULL,
};

const MpDemoScenario *mp_demo_scenarios(void) { return DEMO; }
const MpDemoScenario *mp_demo_default(void) { return &DEMO[1]; }
const char *const *mp_fixture_names(void) { return FIXTURES; }

const MpDemoScenario *mp_demo_named(const char *id) {
    for (int i = 0; id && i < MP_DEMO_COUNT; i++)
        if (g_ascii_strcasecmp(DEMO[i].id, id) == 0) return &DEMO[i];
    return NULL;
}

char *mp_dir_reader(const char *rel_path, gpointer data_dir, GError **error) {
    /* Only plain relative names inside the data directory. */
    if (!rel_path || g_path_is_absolute(rel_path) || strstr(rel_path, "..")) {
        g_set_error(error, MP_ERROR, MP_ERROR_NOT_FOUND, "bad resource path");
        return NULL;
    }
    g_autofree char *path = g_build_filename((const char *)data_dir, rel_path, NULL);
    return mp_read_text(path, error);
}

MpScenario *mp_load_fixture(MpResourceReader reader, gpointer data, const char *name, GError **error) {
    g_autofree char *rel = g_strdup_printf("fixtures/%s.json", name);
    GError *e = NULL;
    g_autofree char *text = reader(rel, data, &e);
    if (!text) {
        g_set_error(error, MP_ERROR, MP_ERROR_NOT_FOUND, "scenario not found: %s", name);
        g_clear_error(&e);
        return NULL;
    }
    MpScenario *s = mp_scenario_decode(text, -1, &e);
    if (!s) {
        g_set_error(error, MP_ERROR, MP_ERROR_DECODE, "decoding %s: %s", name, e->message);
        g_error_free(e);
        return NULL;
    }
    s->source = MP_SOURCE_DEMO; /* Mock data is DEMO by definition, whatever the file says. */
    return s;
}

MpScenario *mp_load_snapshot(MpResourceReader reader, gpointer data, const MpDemoScenario *sc, GError **error) {
    MpScenario *s = mp_load_fixture(reader, data, sc->fixture, error);
    if (!s || !sc->checkpoint_label) return s;
    for (guint i = 0; i < s->n_checkpoints; i++) {
        const MpCheckpoint *cp = &s->checkpoints[i];
        if (g_strcmp0(cp->label, sc->checkpoint_label) != 0) continue;
        s->now = cp->now;
        if (s->fetched_at != MP_NO_TIME && strcmp(s->id, "normal") == 0) s->fetched_at = cp->now;
        break;
    }
    return s;
}

MpProviderChoice mp_provider_choose(const char *prim_api_key, const char *demo_flag) {
    g_autofree char *key = g_strstrip(g_strdup(prim_api_key ? prim_api_key : ""));
    return g_strcmp0(demo_flag, "1") == 0 || key[0] == '\0' ? MP_PROVIDER_MOCK : MP_PROVIDER_PRIM;
}

MpScenario *mp_prim_home_scenario(GError **error) {
    g_set_error_literal(error, MP_ERROR, MP_ERROR_NOT_CONFIGURED, "notConfigured");
    return NULL;
}

static gboolean unavailable(MpProviderChoice p, GError **error) {
    if (p == MP_PROVIDER_PRIM) g_set_error_literal(error, MP_ERROR, MP_ERROR_NOT_CONFIGURED, "notConfigured");
    else g_set_error_literal(error, MP_ERROR, MP_ERROR_NOT_SUPPORTED, "notSupported");
    return FALSE;
}

gboolean mp_provider_search_places(MpProviderChoice p, const char *query, GError **error) {
    (void)query;
    return unavailable(p, error);
}

gboolean mp_provider_nearby_stops(MpProviderChoice p, double latitude, double longitude, GError **error) {
    (void)latitude;
    (void)longitude;
    return unavailable(p, error);
}
