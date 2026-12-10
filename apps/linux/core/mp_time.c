/* Europe/Paris time. Durations come from absolute instants, so DST never adds or removes an hour. */
#include "mp_core.h"

#include <string.h>

static GTimeZone *paris(void) {
    static GTimeZone *tz;
    if (g_once_init_enter_pointer(&tz)) {
        GTimeZone *z = g_time_zone_new_identifier(MP_ZONE_ID);
        /* tzdata is part of the image; without it every displayed time would be wrong, so stop loudly. */
        if (!z) g_error("time zone %s not found (tzdata missing)", MP_ZONE_ID);
        g_once_init_leave_pointer(&tz, z);
    }
    return tz;
}

static gint64 floor_div(gint64 a, gint64 b) {
    gint64 q = a / b;
    if ((a % b != 0) && ((a < 0) != (b < 0))) q--;
    return q;
}

static GDateTime *paris_dt(gint64 t) {
    g_autoptr(GDateTime) utc = g_date_time_new_from_unix_utc(floor_div(t, 1000));
    return utc ? g_date_time_to_timezone(utc, paris()) : NULL;
}

/* Same acceptance as Swift's ISO8601 internet date-time: YYYY-MM-DDTHH:MM:SS(.f)?(Z|±HH:MM). */
static gboolean iso_shape(const char *s) {
    static const char shape[] = "dddd-dd-ddTdd:dd:dd";
    gsize n = strlen(s), i = 0;
    if (n < sizeof shape - 1) return FALSE;
    for (; i < sizeof shape - 1; i++) {
        if (shape[i] == 'd' ? !g_ascii_isdigit(s[i]) : s[i] != shape[i]) return FALSE;
    }
    if (s[i] == '.') {
        gsize start = ++i;
        while (g_ascii_isdigit(s[i])) i++;
        if (i == start) return FALSE;
    }
    if (s[i] == 'Z') return s[i + 1] == '\0';
    if (s[i] != '+' && s[i] != '-') return FALSE;
    return g_ascii_isdigit(s[i + 1]) && g_ascii_isdigit(s[i + 2]) && s[i + 3] == ':' && g_ascii_isdigit(s[i + 4]) &&
           g_ascii_isdigit(s[i + 5]) && s[i + 6] == '\0';
}

gint64 mp_time_parse_iso(const char *s) {
    if (!s || !iso_shape(s)) return MP_NO_TIME;
    g_autoptr(GDateTime) dt = g_date_time_new_from_iso8601(s, NULL);
    if (!dt) return MP_NO_TIME;
    return floor_div(g_date_time_to_unix_usec(dt), 1000);
}

char *mp_time_hm(gint64 t) {
    g_autoptr(GDateTime) dt = paris_dt(t);
    if (!dt) return g_strdup("--:--");
    return g_strdup_printf("%02d:%02d", g_date_time_get_hour(dt), g_date_time_get_minute(dt));
}

int mp_whole_minutes(gint64 from, gint64 to) {
    return (int)floor_div(to - from, 60000);
}

int mp_local_date(gint64 t) {
    g_autoptr(GDateTime) dt = paris_dt(t);
    if (!dt) return 0;
    return g_date_time_get_year(dt) * 10000 + g_date_time_get_month(dt) * 100 + g_date_time_get_day_of_month(dt);
}

gboolean mp_is_next_day(gint64 t, gint64 now) {
    if (now == MP_NO_TIME || t == MP_NO_TIME) return FALSE;
    return mp_local_date(t) > mp_local_date(now);
}

int mp_service_day(gint64 t) {
    g_autoptr(GDateTime) dt = paris_dt(t);
    if (!dt) return 0;
    if (g_date_time_get_hour(dt) < MP_SERVICE_DAY_END_HOUR) {
        g_autoptr(GDateTime) prev = g_date_time_add_days(dt, -1);
        return g_date_time_get_year(prev) * 10000 + g_date_time_get_month(prev) * 100 +
               g_date_time_get_day_of_month(prev);
    }
    return g_date_time_get_year(dt) * 10000 + g_date_time_get_month(dt) * 100 + g_date_time_get_day_of_month(dt);
}

int mp_utc_offset_hours(gint64 t) {
    g_autoptr(GDateTime) dt = paris_dt(t);
    if (!dt) return 0;
    return (int)(g_date_time_get_utc_offset(dt) / G_TIME_SPAN_HOUR);
}

gint64 mp_real_now(void) {
    return g_get_real_time() / 1000;
}
