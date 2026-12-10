/* Rules, home status engine, DEMO clock, animation clock, countdown, route timeline (port of Android :core). */
#include "mp_core.h"

/* ---------------------------------------------------------------- Rules */

gint64 mp_recommended_departure(const MpJourney *j) {
    return j->departure - (gint64)MP_RECOMMENDED_MARGIN_MINUTES * 60000;
}

MpMochi mp_mochi_state(int remaining, gboolean route_has_left) {
    if (route_has_left) return MP_MOCHI_MISSED;
    if (remaining < 0) return MP_MOCHI_DEADLINE_PASSED;
    if (remaining < MP_RUN_BELOW_MINUTES) return MP_MOCHI_RUN;
    if (remaining <= MP_IDLE_ABOVE_MINUTES) return MP_MOCHI_READY;
    return MP_MOCHI_IDLE;
}

MpCatch mp_catch_status(int in_minutes, int walk_minutes) {
    int spare = in_minutes - walk_minutes;
    if (spare < 0) return MP_CATCH_TOO_LATE;
    if (spare < MP_CATCH_MARGIN_MINUTES) return MP_CATCH_TIGHT;
    return MP_CATCH_CATCHABLE;
}

MpIssue mp_journey_validate(const MpJourney *j) {
    MpIssue ok = { MP_ISSUE_NONE, -1 };
    if (!j || j->n_legs == 0) return (MpIssue){ MP_ISSUE_EMPTY, -1 };
    for (guint i = 0; i < j->n_legs; i++)
        if (j->legs[i].arrival < j->legs[i].departure) return (MpIssue){ MP_ISSUE_LEG_ENDS_BEFORE_START, (int)i };
    for (guint i = 0; i + 1 < j->n_legs; i++)
        if (j->legs[i].arrival > j->legs[i + 1].departure) return (MpIssue){ MP_ISSUE_GAP, (int)i };
    if (j->legs[0].departure != j->departure || j->legs[j->n_legs - 1].arrival != j->arrival)
        return (MpIssue){ MP_ISSUE_BOUNDS_MISMATCH, -1 };
    return ok;
}

/* ---------------------------------------------------------------- Home status */

static int cmp_time(gconstpointer a, gconstpointer b) {
    gint64 x = *(const gint64 *)a, y = *(const gint64 *)b;
    return x < y ? -1 : x > y;
}

void mp_home_status_compute(const MpScenario *s, gint64 now, gint64 fetched_override, MpHomeStatus *st) {
    gint64 fetched = fetched_override != MP_NO_TIME ? fetched_override : s->fetched_at;
    *st = (MpHomeStatus){
        .now = now, .source = s->source, .fetched_at = fetched, .mochi = MP_MOCHI_UNKNOWN,
        .reason = MP_REASON_NONE, .recommended_departure = MP_NO_TIME, .remaining_minutes = MP_NONE,
        .data_age_minutes = MP_NONE,
    };
    if (now == MP_NO_TIME) { st->reason = MP_REASON_NO_DATA; return; }
    switch (s->condition) {
    case MP_COND_OK: break;
    case MP_COND_NO_DATA: st->reason = MP_REASON_NO_DATA; return;
    case MP_COND_API_ERROR: st->reason = MP_REASON_API_ERROR; return;
    case MP_COND_NO_ROUTE: st->reason = MP_REASON_NO_ROUTE; return;
    case MP_COND_LOCATION_DENIED: st->reason = MP_REASON_LOCATION_DENIED; return;
    }
    const MpJourney *j = s->journey;
    if (!j) { st->reason = MP_REASON_NO_ROUTE; return; }
    if (mp_journey_validate(j).kind != MP_ISSUE_NONE) { st->reason = MP_REASON_TRANSFER_INVALID; return; }

    if (fetched != MP_NO_TIME) {
        int age = mp_whole_minutes(fetched, now);
        st->data_age_minutes = MAX(0, age);
        st->stale = age > MP_STALE_AFTER_MINUTES;
    }
    gboolean left = now > j->departure;
    /* We cannot claim "last ride missed" without confirmation: unknown, ask for fresh data. */
    if (left && !j->is_last_of_service) { st->reason = MP_REASON_NOT_LAST; return; }
    st->journey = j;
    st->next = s->next;
    if (left) { st->mochi = MP_MOCHI_MISSED; return; }

    st->recommended_departure = mp_recommended_departure(j);
    st->remaining_minutes = mp_whole_minutes(now, st->recommended_departure);
    st->mochi = mp_mochi_state(st->remaining_minutes, FALSE);
    const MpNextDepartures *d = s->next;
    if (!d || d->n_times == 0) return;
    const MpLeg *board = mp_journey_last_boarding(j);
    g_autofree gint64 *sorted = g_memdup2(d->times, d->n_times * sizeof(gint64));
    qsort(sorted, d->n_times, sizeof(gint64), cmp_time);
    for (guint i = 0; i < d->n_times && st->n_upcoming < 2; i++) {
        if (sorted[i] <= now) continue;
        MpUpcoming *u = &st->upcoming[st->n_upcoming++];
        u->time = sorted[i];
        u->in_minutes = mp_whole_minutes(now, sorted[i]);
        u->catch_status = mp_catch_status(u->in_minutes, d->walk_minutes);
        u->is_last_boarding = board && sorted[i] == board->departure;
    }
}

gboolean mp_status_is_next_day(const MpHomeStatus *st, gint64 t) { return mp_is_next_day(t, st->now); }

gboolean mp_status_shows_plus_one(const MpHomeStatus *st) {
    if (!st->journey || st->now == MP_NO_TIME) return FALSE;
    return mp_is_next_day(st->journey->departure, st->now) || mp_is_next_day(st->journey->arrival, st->now);
}

/* ---------------------------------------------------------------- DEMO clock */

void mp_demo_clock_start(MpDemoClock *c, gint64 base, gint64 real, gboolean paused) {
    *c = (MpDemoClock){ base, real, paused ? 0 : -1 };
}
gboolean mp_demo_clock_is_paused(const MpDemoClock *c) { return c->paused_elapsed >= 0; }
gint64 mp_demo_clock_elapsed(const MpDemoClock *c, gint64 real) {
    return c->paused_elapsed >= 0 ? c->paused_elapsed : MAX(0, real - c->started_at);
}
gint64 mp_demo_clock_now(const MpDemoClock *c, gint64 real) {
    return c->base == MP_NO_TIME ? MP_NO_TIME : c->base + mp_demo_clock_elapsed(c, real);
}
void mp_demo_clock_pause(MpDemoClock *c, gint64 real) {
    if (!mp_demo_clock_is_paused(c)) c->paused_elapsed = mp_demo_clock_elapsed(c, real);
}
void mp_demo_clock_resume(MpDemoClock *c, gint64 real) {
    if (!mp_demo_clock_is_paused(c)) return;
    c->started_at = real - c->paused_elapsed;
    c->paused_elapsed = -1;
}

/* ---------------------------------------------------------------- Animation clock */

#define ANIM_PERIOD ((gint64)24 * 1000)

static gint64 floor_div(gint64 a, gint64 b) {
    gint64 q = a / b;
    if ((a % b != 0) && ((a < 0) != (b < 0))) q--;
    return q;
}
static gint64 floor_mod(gint64 a, gint64 b) { return a - floor_div(a, b) * b; }

int mp_anim_step(gint64 epoch_ms, gint64 step_ms) {
    g_return_val_if_fail(step_ms > 0, 0);
    return (int)floor_mod(floor_div(epoch_ms, step_ms), ANIM_PERIOD);
}

int mp_mochi_frame(gint64 epoch_ms, double period) {
    return mp_anim_step(epoch_ms, (gint64)(period * 500)) % 2;
}

/* ---------------------------------------------------------------- Countdown */

void mp_countdown_of(const MpHomeStatus *st, const MpL10n *l, MpCountdown *c) {
    c->unit = "";
    if (st->mochi == MP_MOCHI_UNKNOWN || st->remaining_minutes == MP_NONE) {
        c->big = g_strdup("--");
        c->label = mp_t(l, st->mochi == MP_MOCHI_MISSED ? "missedLbl" : "unknownLbl");
        return;
    }
    int r = st->remaining_minutes;
    c->unit = mp_t(l, "min");
    if (r < 0) {
        c->big = g_strdup_printf("+%d", -r);
        c->label = mp_t(l, "lateBy");
    } else {
        c->big = g_strdup_printf("%d", r);
        c->label = mp_t(l, "leaveIn");
    }
}

void mp_countdown_clear(MpCountdown *c) { g_clear_pointer(&c->big, g_free); }

char *mp_countdown_detail(const MpHomeStatus *st, const MpL10n *l) {
    switch (st->mochi) {
    case MP_MOCHI_DEADLINE_PASSED: {
        if (!st->journey) return NULL;
        g_autofree char *t = mp_time_hm(st->journey->departure);
        return mp_tf(l, "d_DEADLINE_PASSED", "t", t, NULL);
    }
    case MP_MOCHI_MISSED: return g_strdup(mp_t(l, "d_MISSED"));
    case MP_MOCHI_UNKNOWN:
        return g_strdup(st->reason != MP_REASON_NONE ? mp_l10n_reason(l, st->reason) : mp_t(l, "d_UNKNOWN"));
    default: return NULL;
    }
}

/* ---------------------------------------------------------------- Timeline */

gboolean mp_row_is_leg(const MpTimelineRow *r) {
    return r->kind == MP_ROW_WALK || r->kind == MP_ROW_RIDE || r->kind == MP_ROW_TRANSFER;
}

static void row_clear(gpointer p) {
    MpTimelineRow *r = p;
    g_free(r->title);
    g_free(r->subtitle);
}

static void add(GArray *a, MpRowKind kind, gint64 time, const char *icon, char *title, char *subtitle,
                const char *line, gboolean chip) {
    MpTimelineRow r = { kind, time, icon, title, subtitle, line, chip };
    g_array_append_val(a, r);
}

static char *minutes(const MpL10n *l, int n) { return g_strdup_printf("%d %s", n, mp_t(l, "min")); }

GArray *mp_timeline_build(const MpJourney *j, const MpL10n *l, const char *origin) {
    GArray *rows = g_array_new(FALSE, TRUE, sizeof(MpTimelineRow));
    g_array_set_clear_func(rows, row_clear);
    if (!j || j->n_legs == 0) return rows;
    add(rows, MP_ROW_NODE, j->legs[0].departure, "pin", g_strdup(origin), NULL, NULL, FALSE);
    for (guint i = 0; i < j->n_legs; i++) {
        const MpLeg *leg = &j->legs[i];
        g_autofree char *dur = minutes(l, mp_leg_duration(leg));
        switch (leg->mode) {
        case MP_MODE_WALK:
            add(rows, MP_ROW_WALK, MP_NO_TIME, "walk", g_strdup_printf("%s · %s", mp_t(l, "walk"), dur),
                leg->distance_meters != MP_NONE ? g_strdup_printf("%d m", leg->distance_meters) : NULL, NULL, FALSE);
            break;
        case MP_MODE_TRANSFER: {
            g_autofree char *w = minutes(l, leg->walk_minutes != MP_NONE ? leg->walk_minutes : 0);
            g_autofree char *t = minutes(l, leg->wait_minutes != MP_NONE ? leg->wait_minutes : 0);
            add(rows, MP_ROW_TRANSFER, MP_NO_TIME, "transfer", g_strdup_printf("%s · %s", mp_t(l, "transfer"), dur),
                g_strdup_printf("%s %s + %s %s", mp_t(l, "walk"), w, mp_t(l, "wait"), t), NULL, FALSE);
            break;
        }
        default: {
            g_autofree char *stops = leg->stops != MP_NONE
                ? g_strdup_printf("%d %s · ", leg->stops, mp_t(l, leg->stops == 1 ? "stop1" : "stops")) : g_strdup("");
            add(rows, MP_ROW_NODE, leg->departure, "station", g_strdup(leg->from.name ? leg->from.name : ""),
                g_strdup(mp_t(l, "board")), leg->line, TRUE);
            add(rows, MP_ROW_RIDE, MP_NO_TIME, leg->mode == MP_MODE_RER ? "rer" : "metro",
                g_strdup_printf("%s %s", mp_t(l, "dir"), leg->direction ? leg->direction : ""),
                g_strdup_printf("%s%s", stops, dur), leg->line, FALSE);
            add(rows, MP_ROW_NODE, leg->arrival, "station", g_strdup(leg->to.name ? leg->to.name : ""),
                g_strdup(mp_t(l, "alight")), NULL, FALSE);
        }
        }
    }
    const char *town = j->legs[j->n_legs - 1].to.name;
    add(rows, MP_ROW_END, j->arrival, "home", g_strdup(mp_t(l, "arrivalHome")),
        town ? g_strdup_printf("%s · %s", mp_t(l, "home"), town) : g_strdup(mp_t(l, "home")), NULL, FALSE);
    return rows;
}
