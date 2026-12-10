/* Shared data contract v1 (shared/api-contracts/journey.schema.json): enums, decoding, journey helpers. */
#include "mp_core.h"

#include <string.h>

static const char *const MODE_JSON[] = { "walk", "metro", "rer", "bus", "tram", "train", "transfer" };
static const char *const MOCHI_RAW[] = { "IDLE", "READY", "RUN", "DEADLINE_PASSED", "MISSED", "UNKNOWN" };
static const double MOCHI_PERIOD[] = { 1.6, 0.9, 0.36, 0.8, 1.3, 0.9 };
static const char *const CATCH_RAW[] = { "catchable", "tight", "tooLate" };
static const char *const REASON_RAW[] = { "noData", "apiError", "noRoute", "locationDenied", "transferInvalid", "notLast" };
static const char *const SOURCE_JSON[] = { "demo", "prim" };
static const char *const COND_JSON[] = { "ok", "noData", "apiError", "noRoute", "locationDenied" };
static const char *const PLACE_JSON[] = { "origin", "stop", "home" };

const char *mp_mode_json(MpLegMode m) { return MODE_JSON[m]; }
gboolean mp_mode_is_transit(MpLegMode m) { return m != MP_MODE_WALK && m != MP_MODE_TRANSFER; }
const char *mp_mochi_raw(MpMochi s) { return MOCHI_RAW[s]; }
double mp_mochi_frame_period(MpMochi s) { return MOCHI_PERIOD[s]; }
const char *mp_catch_raw(MpCatch c) { return c == MP_CATCH_NONE ? "none" : CATCH_RAW[c]; }
const char *mp_reason_raw(MpReason r) { return r == MP_REASON_NONE ? "none" : REASON_RAW[r]; }

static int index_of(const char *const *names, int n, const char *s) {
    if (!s) return -1;
    for (int i = 0; i < n; i++)
        if (strcmp(names[i], s) == 0) return i;
    return -1;
}

gboolean mp_mochi_of(const char *raw, MpMochi *out) {
    int i = index_of(MOCHI_RAW, MP_MOCHI_COUNT, raw);
    if (i < 0) return FALSE;
    *out = (MpMochi)i;
    return TRUE;
}

/* ---- typed accessors (a value of another type counts as absent, like the Kotlin `as?` casts) ---- */

static JsonNode *member(JsonObject *o, const char *k) {
    return o && json_object_has_member(o, k) ? json_object_get_member(o, k) : NULL;
}
static const char *opt_str(JsonObject *o, const char *k) {
    JsonNode *n = member(o, k);
    return n && JSON_NODE_HOLDS_VALUE(n) && json_node_get_value_type(n) == G_TYPE_STRING ? json_node_get_string(n) : NULL;
}
static int opt_int(JsonObject *o, const char *k) {
    JsonNode *n = member(o, k);
    if (!n || !JSON_NODE_HOLDS_VALUE(n) || json_node_get_value_type(n) != G_TYPE_INT64) return MP_NONE;
    gint64 v = json_node_get_int(n);
    return v > G_MININT && v <= G_MAXINT ? (int)v : MP_NONE;
}
static int opt_bool(JsonObject *o, const char *k) { /* −1 absent */
    JsonNode *n = member(o, k);
    if (!n || !JSON_NODE_HOLDS_VALUE(n) || json_node_get_value_type(n) != G_TYPE_BOOLEAN) return -1;
    return json_node_get_boolean(n) ? 1 : 0;
}
static JsonObject *opt_obj(JsonObject *o, const char *k) {
    JsonNode *n = member(o, k);
    return n && JSON_NODE_HOLDS_OBJECT(n) ? json_node_get_object(n) : NULL;
}
static JsonArray *opt_arr(JsonObject *o, const char *k) {
    JsonNode *n = member(o, k);
    return n && JSON_NODE_HOLDS_ARRAY(n) ? json_node_get_array(n) : NULL;
}

#define FAIL(...) do { g_set_error(error, MP_ERROR, MP_ERROR_DECODE, __VA_ARGS__); return FALSE; } while (0)

static gboolean req_str(JsonObject *o, const char *k, const char **out, GError **error) {
    *out = opt_str(o, k);
    if (!*out) FAIL("missing \"%s\"", k);
    return TRUE;
}
static gboolean req_enum(JsonObject *o, const char *k, const char *const *names, int n, int *out, GError **error) {
    const char *s;
    if (!req_str(o, k, &s, error)) return FALSE;
    *out = index_of(names, n, s);
    if (*out < 0) FAIL("bad %s \"%s\"", k, s);
    return TRUE;
}
/* Optional date: absent → MP_NO_TIME; present but invalid → error. */
static gboolean opt_date(JsonObject *o, const char *k, gint64 *out, GError **error) {
    const char *s = opt_str(o, k);
    *out = MP_NO_TIME;
    if (!s) return TRUE;
    *out = mp_time_parse_iso(s);
    if (*out == MP_NO_TIME) FAIL("invalid ISO 8601 date in \"%s\"", k);
    return TRUE;
}
static gboolean req_date(JsonObject *o, const char *k, gint64 *out, GError **error) {
    if (!opt_date(o, k, out, error)) return FALSE;
    if (*out == MP_NO_TIME) FAIL("missing \"%s\"", k);
    return TRUE;
}

static gboolean place(JsonObject *o, MpPlace *p, GError **error) {
    int kind;
    if (!o) FAIL("missing place");
    if (!req_enum(o, "kind", PLACE_JSON, G_N_ELEMENTS(PLACE_JSON), &kind, error)) return FALSE;
    p->kind = (MpPlaceKind)kind;
    p->name = g_strdup(opt_str(o, "name"));
    return TRUE;
}

static gboolean leg(JsonObject *o, MpLeg *l, GError **error) {
    int mode;
    if (!o) FAIL("leg is not an object");
    if (!req_enum(o, "mode", MODE_JSON, G_N_ELEMENTS(MODE_JSON), &mode, error)) return FALSE;
    l->mode = (MpLegMode)mode;
    l->line = g_strdup(opt_str(o, "line"));
    l->direction = g_strdup(opt_str(o, "direction"));
    if (!place(opt_obj(o, "from"), &l->from, error) || !place(opt_obj(o, "to"), &l->to, error)) return FALSE;
    if (!req_date(o, "departure", &l->departure, error) || !req_date(o, "arrival", &l->arrival, error)) return FALSE;
    l->stops = opt_int(o, "stops");
    l->distance_meters = opt_int(o, "distanceMeters");
    l->walk_minutes = opt_int(o, "walkMinutes");
    l->wait_minutes = opt_int(o, "waitMinutes");
    return TRUE;
}

static void place_clear(MpPlace *p) { g_clear_pointer(&p->name, g_free); }
static void leg_clear(MpLeg *l) {
    g_free(l->line);
    g_free(l->direction);
    place_clear(&l->from);
    place_clear(&l->to);
}

static void journey_free(MpJourney *j) {
    if (!j) return;
    for (guint i = 0; i < j->n_legs; i++) leg_clear(&j->legs[i]);
    g_free(j->legs);
    g_free(j);
}

static void next_free(MpNextDepartures *d) {
    if (!d) return;
    g_free(d->line);
    g_free(d->stop);
    g_free(d->direction);
    g_strfreev(d->track);
    g_free(d->times);
    g_free(d);
}

static gboolean journey(JsonObject *o, MpJourney **out, GError **error) {
    MpJourney *j = g_new0(MpJourney, 1);
    *out = j; /* freed by the caller's scenario free on failure */
    if (!req_date(o, "departure", &j->departure, error) || !req_date(o, "arrival", &j->arrival, error)) return FALSE;
    int last = opt_bool(o, "isLastOfService");
    if (last < 0) FAIL("missing \"journey.isLastOfService\"");
    j->is_last_of_service = last;
    j->realtime = opt_bool(o, "realtime") == 1;
    JsonArray *legs = opt_arr(o, "legs");
    if (!legs) FAIL("missing \"journey.legs\"");
    guint n = json_array_get_length(legs);
    j->legs = g_new0(MpLeg, n ? n : 1);
    for (guint i = 0; i < n; i++) {
        JsonNode *ln = json_array_get_element(legs, i);
        j->n_legs = i + 1; /* the leg being filled is cleared too if it fails half-way */
        if (!leg(JSON_NODE_HOLDS_OBJECT(ln) ? json_node_get_object(ln) : NULL, &j->legs[i], error)) return FALSE;
    }
    j->n_legs = n;
    return TRUE;
}

static gboolean next_departures(JsonObject *o, MpNextDepartures **out, GError **error) {
    MpNextDepartures *d = g_new0(MpNextDepartures, 1);
    *out = d;
    const char *s;
    int mode;
    if (!req_str(o, "line", &s, error)) return FALSE;
    d->line = g_strdup(s);
    if (!req_enum(o, "mode", MODE_JSON, G_N_ELEMENTS(MODE_JSON), &mode, error)) return FALSE;
    d->mode = (MpLegMode)mode;
    if (!req_str(o, "stop", &s, error)) return FALSE;
    d->stop = g_strdup(s);
    if (!req_str(o, "direction", &s, error)) return FALSE;
    d->direction = g_strdup(s);
    d->walk_minutes = opt_int(o, "walkMinutes");
    if (d->walk_minutes == MP_NONE) FAIL("missing \"walkMinutes\"");
    d->track_stop_index = opt_int(o, "trackStopIndex");
    JsonArray *track = opt_arr(o, "track");
    if (track) {
        guint n = json_array_get_length(track);
        d->track = g_new0(char *, n + 1);
        for (guint i = 0; i < n; i++) {
            JsonNode *e = json_array_get_element(track, i);
            if (!JSON_NODE_HOLDS_VALUE(e) || json_node_get_value_type(e) != G_TYPE_STRING) FAIL("track[%u] is not a string", i);
            d->track[i] = g_strdup(json_node_get_string(e));
            d->n_track = i + 1;
        }
    }
    JsonArray *times = opt_arr(o, "times");
    if (times) {
        guint n = json_array_get_length(times);
        d->times = g_new0(gint64, n ? n : 1);
        for (guint i = 0; i < n; i++) {
            JsonNode *e = json_array_get_element(times, i);
            const char *t = JSON_NODE_HOLDS_VALUE(e) && json_node_get_value_type(e) == G_TYPE_STRING ? json_node_get_string(e) : NULL;
            d->times[i] = mp_time_parse_iso(t);
            if (d->times[i] == MP_NO_TIME) FAIL("invalid ISO 8601 date in times[%u]", i);
            d->n_times = i + 1;
        }
    }
    return TRUE;
}

static gboolean checkpoint(JsonObject *o, MpCheckpoint *c, GError **error) {
    if (!o) FAIL("checkpoint is not an object");
    c->label = g_strdup(opt_str(o, "label"));
    if (!opt_date(o, "now", &c->now, error) || !opt_date(o, "fetchedAt", &c->fetched_at, error)) return FALSE;
    const char *m;
    if (!req_str(o, "mochi", &m, error)) return FALSE;
    if (!mp_mochi_of(m, &c->mochi)) FAIL("bad mochi \"%s\"", m);
    c->remaining_minutes = opt_int(o, "remainingMinutes");
    c->recommended_departure = g_strdup(opt_str(o, "recommendedDeparture"));
    c->recommended_next_day = opt_bool(o, "recommendedNextDay") == 1;
    c->stale = opt_bool(o, "stale");
    JsonObject *n = opt_obj(o, "next");
    c->next_in_minutes = n ? opt_int(n, "inMinutes") : MP_NONE;
    c->next_catch = MP_CATCH_NONE;
    const char *k = n ? opt_str(n, "catch") : NULL;
    if (k) {
        int i = index_of(CATCH_RAW, G_N_ELEMENTS(CATCH_RAW), k);
        if (i < 0) FAIL("bad catch \"%s\"", k);
        c->next_catch = (MpCatch)i;
    }
    return TRUE;
}

static gboolean scenario(JsonObject *o, MpScenario *s, GError **error) {
    const char *str;
    int e;
    s->schema_version = opt_int(o, "schemaVersion");
    if (s->schema_version == MP_NONE) FAIL("missing \"schemaVersion\"");
    if (!req_str(o, "id", &str, error)) return FALSE;
    s->id = g_strdup(str);
    s->description = g_strdup(opt_str(o, "description"));
    if (!req_enum(o, "source", SOURCE_JSON, G_N_ELEMENTS(SOURCE_JSON), &e, error)) return FALSE;
    s->source = (MpSource)e;
    if (!req_str(o, "timeZone", &str, error)) return FALSE;
    s->time_zone = g_strdup(str);
    if (!opt_date(o, "fetchedAt", &s->fetched_at, error) || !opt_date(o, "now", &s->now, error)) return FALSE;
    if (!req_enum(o, "condition", COND_JSON, G_N_ELEMENTS(COND_JSON), &e, error)) return FALSE;
    s->condition = (MpCondition)e;
    JsonObject *origin = opt_obj(o, "origin");
    if (origin) {
        if (!place(origin, &s->origin, error)) return FALSE;
    } else {
        s->origin.kind = MP_PLACE_ORIGIN;
    }
    JsonObject *j = opt_obj(o, "journey");
    if (j && !journey(j, &s->journey, error)) return FALSE;
    JsonObject *n = opt_obj(o, "nextDepartures");
    if (n && !next_departures(n, &s->next, error)) return FALSE;
    JsonArray *cps = opt_arr(o, "checkpoints");
    if (cps) {
        guint count = json_array_get_length(cps);
        s->checkpoints = g_new0(MpCheckpoint, count ? count : 1);
        for (guint i = 0; i < count; i++) {
            JsonNode *cn = json_array_get_element(cps, i);
            s->n_checkpoints = i + 1;
            if (!checkpoint(JSON_NODE_HOLDS_OBJECT(cn) ? json_node_get_object(cn) : NULL, &s->checkpoints[i], error))
                return FALSE;
        }
    }
    return TRUE;
}

MpScenario *mp_scenario_decode(const char *text, gssize len, GError **error) {
    g_autoptr(JsonNode) root = mp_json_parse(text, len, error);
    if (!root) return NULL;
    if (!JSON_NODE_HOLDS_OBJECT(root)) {
        g_set_error_literal(error, MP_ERROR, MP_ERROR_DECODE, "root is not an object");
        return NULL;
    }
    MpScenario *s = g_new0(MpScenario, 1);
    s->fetched_at = s->now = MP_NO_TIME;
    if (!scenario(json_node_get_object(root), s, error)) {
        mp_scenario_free(s);
        return NULL;
    }
    return s;
}

void mp_scenario_free(MpScenario *s) {
    if (!s) return;
    g_free(s->id);
    g_free(s->description);
    g_free(s->time_zone);
    place_clear(&s->origin);
    journey_free(s->journey);
    next_free(s->next);
    for (guint i = 0; i < s->n_checkpoints; i++) {
        g_free(s->checkpoints[i].label);
        g_free(s->checkpoints[i].recommended_departure);
    }
    g_free(s->checkpoints);
    g_free(s);
}

/* ---- journey helpers ---- */

int mp_leg_duration(const MpLeg *l) { return mp_whole_minutes(l->departure, l->arrival); }
int mp_journey_duration(const MpJourney *j) { return mp_whole_minutes(j->departure, j->arrival); }

const MpLeg *mp_journey_last_boarding(const MpJourney *j) {
    for (guint i = 0; j && i < j->n_legs; i++)
        if (mp_mode_is_transit(j->legs[i].mode)) return &j->legs[i];
    return NULL;
}

int mp_journey_transfer_count(const MpJourney *j) {
    int n = 0;
    for (guint i = 0; i < j->n_legs; i++)
        if (mp_mode_is_transit(j->legs[i].mode)) n++;
    return MAX(0, n - 1);
}

int mp_journey_walking_minutes(const MpJourney *j) {
    int m = 0;
    for (guint i = 0; i < j->n_legs; i++) {
        const MpLeg *l = &j->legs[i];
        if (l->mode == MP_MODE_WALK) m += mp_leg_duration(l);
        else if (l->mode == MP_MODE_TRANSFER && l->walk_minutes != MP_NONE) m += l->walk_minutes;
    }
    return m;
}
