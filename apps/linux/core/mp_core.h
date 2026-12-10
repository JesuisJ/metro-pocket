/*
 * Métro Pocket — Linux core (C11 + GLib + json-glib). Pure logic, no GTK.
 * Line-by-line port of the Android :core module (itself a port of the Swift core), same constants,
 * same boundaries, checked against the shared fixtures in shared/test-fixtures.
 *
 * Conventions:
 *  - Instants are gint64 milliseconds since the Unix epoch. MP_NO_TIME means "absent".
 *  - Optional integers use MP_NONE.
 *  - Functions returning char * give a newly allocated string (g_free); const char * is borrowed.
 *  - Memory: GLib's g_malloc aborts the process with a message if memory runs out (GLib policy), so there is
 *    no half-built object to clean up after an allocation failure. Every other failure returns NULL/FALSE with
 *    a GError and frees what was already built (checked with ASan/LeakSanitizer and Valgrind).
 */
#pragma once
#include <glib.h>
#include <json-glib/json-glib.h>

G_BEGIN_DECLS

#define MP_NO_TIME G_MININT64
#define MP_NONE G_MININT

GQuark mp_error_quark(void);
#define MP_ERROR (mp_error_quark())
typedef enum {
    MP_ERROR_JSON,          /* not valid JSON (strict RFC 8259) */
    MP_ERROR_DECODE,        /* valid JSON, but not the shared data contract */
    MP_ERROR_NOT_FOUND,     /* scenario / fixture file missing */
    MP_ERROR_NOT_CONFIGURED,/* PRIM on hold: no key, no request */
    MP_ERROR_NOT_SUPPORTED, /* DEMO: address search / location not connected */
    MP_ERROR_IO,            /* file too large, unreadable, not UTF-8 */
} MpErrorCode;

/* ---------------------------------------------------------------- JSON */

/** Largest shared file we accept (the biggest fixture is ~8 KB). Bigger files are refused before reading. */
#define MP_MAX_FILE_BYTES (4u * 1024u * 1024u)
/** Nesting limit of the strict validator (the contract needs 5). */
#define MP_JSON_MAX_DEPTH 64

/**
 * Strict RFC 8259 check, run before json-glib (which accepts an empty document and "\uZZZZ").
 * Rejects: empty or blank input, trailing data, bad escapes, \u without 4 hex digits, lone or reversed
 * surrogates, \u0000 (C strings), control characters, invalid UTF-8, bad numbers, nesting > MP_JSON_MAX_DEPTH.
 */
gboolean mp_json_validate(const char *text, gsize len, GError **error);
/** mp_json_validate, then json-glib. Returns an owned root node (json_node_unref). */
JsonNode *mp_json_parse(const char *text, gssize len, GError **error);
/** Whole file as UTF-8 text, at most MP_MAX_FILE_BYTES. */
char *mp_read_text(const char *path, GError **error);

/* ---------------------------------------------------------------- Time (Europe/Paris) */

#define MP_ZONE_ID "Europe/Paris"
/** A transit "service day" runs until this local hour of the next calendar day. */
#define MP_SERVICE_DAY_END_HOUR 4

/** ISO 8601 with seconds and an explicit offset (Z or ±HH:MM), optional fraction. MP_NO_TIME if invalid. */
gint64 mp_time_parse_iso(const char *s);
/** "HH:MM" wall clock in Europe/Paris, whatever the process time zone. */
char *mp_time_hm(gint64 t);
/** Whole minutes from → to, rounded toward −∞ (30 s late counts as −1 min). */
int mp_whole_minutes(gint64 from, gint64 to);
/** Paris calendar date as YYYYMMDD. */
int mp_local_date(gint64 t);
/** `+1` rule: t is on a later Paris calendar day than now. FALSE when now is absent. */
gboolean mp_is_next_day(gint64 t, gint64 now);
/** Service day (Paris) as YYYYMMDD: times before 04:00 belong to the previous day. */
int mp_service_day(gint64 t);
/** UTC offset of Paris at t, in hours (1 winter, 2 summer). */
int mp_utc_offset_hours(gint64 t);
/** Current real time (ms). */
gint64 mp_real_now(void);

/* ---------------------------------------------------------------- Model (contract v1) */

typedef enum { MP_SOURCE_DEMO, MP_SOURCE_PRIM } MpSource;
typedef enum { MP_COND_OK, MP_COND_NO_DATA, MP_COND_API_ERROR, MP_COND_NO_ROUTE, MP_COND_LOCATION_DENIED } MpCondition;
typedef enum { MP_PLACE_ORIGIN, MP_PLACE_STOP, MP_PLACE_HOME } MpPlaceKind;
typedef enum {
    MP_MODE_WALK, MP_MODE_METRO, MP_MODE_RER, MP_MODE_BUS, MP_MODE_TRAM, MP_MODE_TRAIN, MP_MODE_TRANSFER
} MpLegMode;
typedef enum {
    MP_MOCHI_IDLE, MP_MOCHI_READY, MP_MOCHI_RUN, MP_MOCHI_DEADLINE_PASSED, MP_MOCHI_MISSED, MP_MOCHI_UNKNOWN,
    MP_MOCHI_COUNT
} MpMochi;
typedef enum { MP_CATCH_NONE = -1, MP_CATCH_CATCHABLE, MP_CATCH_TIGHT, MP_CATCH_TOO_LATE } MpCatch;
typedef enum {
    MP_REASON_NONE = -1, MP_REASON_NO_DATA, MP_REASON_API_ERROR, MP_REASON_NO_ROUTE,
    MP_REASON_LOCATION_DENIED, MP_REASON_TRANSFER_INVALID, MP_REASON_NOT_LAST, MP_REASON_COUNT
} MpReason;

const char *mp_mode_json(MpLegMode m);
gboolean mp_mode_is_transit(MpLegMode m);
const char *mp_mochi_raw(MpMochi s);
gboolean mp_mochi_of(const char *raw, MpMochi *out);
/** 2-frame animation period in seconds (shared tokens mochiFrameSeconds). */
double mp_mochi_frame_period(MpMochi s);
const char *mp_catch_raw(MpCatch c);
const char *mp_reason_raw(MpReason r);

typedef struct { MpPlaceKind kind; char *name; } MpPlace;

typedef struct {
    MpLegMode mode;
    char *line, *direction;
    MpPlace from, to;
    gint64 departure, arrival;
    int stops, distance_meters, walk_minutes, wait_minutes; /* MP_NONE when absent */
} MpLeg;

typedef struct {
    gint64 departure, arrival;   /* route start (first walk included) and arrival home */
    gboolean is_last_of_service; /* only when the provider confirmed there is no later route */
    gboolean realtime;
    MpLeg *legs;
    guint n_legs;
} MpJourney;

typedef struct {
    char *line;
    MpLegMode mode;
    char *stop, *direction;
    int walk_minutes;
    char **track;            /* stops drawn on the simulated track (Mock only), NULL-terminated, may be NULL */
    guint n_track;
    int track_stop_index;    /* MP_NONE when absent */
    gint64 *times;
    guint n_times;
} MpNextDepartures;

/** Expected results stored in fixtures (tests only). */
typedef struct {
    char *label;
    gint64 now, fetched_at;      /* fetched_at absent = fresh data */
    MpMochi mochi;
    int remaining_minutes;       /* MP_NONE */
    char *recommended_departure; /* "HH:MM" or NULL */
    gboolean recommended_next_day;
    int stale;                   /* -1 absent, 0, 1 */
    int next_in_minutes;         /* MP_NONE */
    MpCatch next_catch;
} MpCheckpoint;

typedef struct {
    int schema_version;
    char *id, *description;
    MpSource source;
    char *time_zone;
    gint64 fetched_at, now;
    MpCondition condition;
    MpPlace origin;
    MpJourney *journey;       /* NULL when absent */
    MpNextDepartures *next;   /* NULL when absent */
    MpCheckpoint *checkpoints;
    guint n_checkpoints;
} MpScenario;

MpScenario *mp_scenario_decode(const char *text, gssize len, GError **error);
void mp_scenario_free(MpScenario *s);
G_DEFINE_AUTOPTR_CLEANUP_FUNC(MpScenario, mp_scenario_free)

int mp_leg_duration(const MpLeg *l);
int mp_journey_duration(const MpJourney *j);
/** First public-transport leg ("Dernier M6"), or NULL. */
const MpLeg *mp_journey_last_boarding(const MpJourney *j);
int mp_journey_transfer_count(const MpJourney *j);
/** Walk legs plus the walking part of transfers. */
int mp_journey_walking_minutes(const MpJourney *j);

/* ---------------------------------------------------------------- Rules */

#define MP_RECOMMENDED_MARGIN_MINUTES 5 /* recommended departure = route start − 5 min */
#define MP_CATCH_MARGIN_MINUTES 2       /* separate margin, next-departure badge only */
#define MP_STALE_AFTER_MINUTES 10
#define MP_IDLE_ABOVE_MINUTES 30
#define MP_RUN_BELOW_MINUTES 10

gint64 mp_recommended_departure(const MpJourney *j);
MpMochi mp_mochi_state(int remaining_minutes, gboolean route_has_left);
/** spare = in − walk. ≥ 2 catchable, 0…1 tight, < 0 too late. */
MpCatch mp_catch_status(int in_minutes, int walk_minutes);

typedef enum { MP_ISSUE_NONE, MP_ISSUE_EMPTY, MP_ISSUE_LEG_ENDS_BEFORE_START, MP_ISSUE_GAP, MP_ISSUE_BOUNDS_MISMATCH } MpIssueKind;
typedef struct { MpIssueKind kind; int index; } MpIssue;
/** Checks that every leg and every transfer is actually possible. */
MpIssue mp_journey_validate(const MpJourney *j);

typedef struct {
    gint64 time;
    int in_minutes;
    MpCatch catch_status;
    gboolean is_last_boarding;
} MpUpcoming;

/**
 * Everything Home / Route show, from ONE scenario and ONE now (countdown, Mochi and badges never disagree).
 * journey / next point into the scenario (borrowed): keep the scenario alive while the status is used.
 */
typedef struct {
    gint64 now;
    MpSource source;
    gint64 fetched_at;
    MpMochi mochi;
    MpReason reason;
    const MpJourney *journey;          /* NULL whenever the route cannot be trusted (UNKNOWN) */
    gint64 recommended_departure;      /* MP_NO_TIME for MISSED / UNKNOWN */
    int remaining_minutes;             /* MP_NONE for MISSED / UNKNOWN */
    const MpNextDepartures *next;
    MpUpcoming upcoming[2];
    guint n_upcoming;
    gboolean stale;
    int data_age_minutes;              /* MP_NONE */
} MpHomeStatus;

/** fetched_override = MP_NO_TIME: use the scenario's fetchedAt. */
void mp_home_status_compute(const MpScenario *s, gint64 now, gint64 fetched_override, MpHomeStatus *out);
gboolean mp_status_is_next_day(const MpHomeStatus *st, gint64 t);
/** Show the "+1 = next day" legend only when a shown route time carries the tag. */
gboolean mp_status_shows_plus_one(const MpHomeStatus *st);

/** DEMO clock: starts at the scenario's own now and runs in real time, or stays paused. */
typedef struct {
    gint64 base;            /* MP_NO_TIME if the scenario has no now */
    gint64 started_at;      /* real ms */
    gint64 paused_elapsed;  /* -1 = running */
} MpDemoClock;
void mp_demo_clock_start(MpDemoClock *c, gint64 base, gint64 real, gboolean paused);
gboolean mp_demo_clock_is_paused(const MpDemoClock *c);
gint64 mp_demo_clock_elapsed(const MpDemoClock *c, gint64 real);
gint64 mp_demo_clock_now(const MpDemoClock *c, gint64 real);
void mp_demo_clock_pause(MpDemoClock *c, gint64 real);
void mp_demo_clock_resume(MpDemoClock *c, gint64 real);

/** Wall-clock animation step, always ≥ 0 (period 24 000 steps, multiple of every cycle). */
int mp_anim_step(gint64 epoch_ms, gint64 step_ms);
/** Frame 0/1 of a 2-frame Mochi animation with the given full period in seconds. */
int mp_mochi_frame(gint64 epoch_ms, double frame_period_seconds);

/* ---------------------------------------------------------------- Language */

typedef enum { MP_LANG_FR, MP_LANG_EN, MP_LANG_COUNT } MpLang;
const char *mp_lang_code(MpLang l);
gboolean mp_lang_of(const char *code, MpLang *out);
/** French unless the system prefers English (same rule as macOS / iOS / Android). tags: NULL-terminated. */
MpLang mp_lang_system_default(const char *const *tags);

/** FR/EN tables from shared/translations/strings.json. */
typedef struct MpStrings MpStrings;
MpStrings *mp_strings_load(const char *json_text, GError **error);
void mp_strings_free(MpStrings *s);
G_DEFINE_AUTOPTR_CLEANUP_FUNC(MpStrings, mp_strings_free)
GHashTable *mp_strings_table(const MpStrings *s, MpLang lang);

typedef struct { MpLang lang; GHashTable *table; } MpL10n;
/** Missing key → the key itself (tests check that no key is missing). */
const char *mp_t(const MpL10n *l, const char *key);
gboolean mp_l10n_has(const MpL10n *l, const char *key);
/** t(key) with {name} placeholders replaced: mp_tf(l, "inMin", "n", "5", NULL). */
char *mp_tf(const MpL10n *l, const char *key, ...) G_GNUC_NULL_TERMINATED;
const char *mp_l10n_bubble(const MpL10n *l, MpMochi s);
const char *mp_l10n_catch(const MpL10n *l, MpCatch c);
const char *mp_l10n_reason(const MpL10n *l, MpReason r);
char *mp_l10n_transfers(const MpL10n *l, int n);

/** Countdown block of the LCD. */
typedef struct { char *big; const char *unit; const char *label; } MpCountdown;
void mp_countdown_of(const MpHomeStatus *st, const MpL10n *l, MpCountdown *out);
void mp_countdown_clear(MpCountdown *c);
/** Note under the LCD (DEADLINE_PASSED / MISSED / UNKNOWN), or NULL. */
char *mp_countdown_detail(const MpHomeStatus *st, const MpL10n *l);

/* ---------------------------------------------------------------- Route timeline */

typedef enum { MP_ROW_NODE, MP_ROW_WALK, MP_ROW_RIDE, MP_ROW_TRANSFER, MP_ROW_END } MpRowKind;
typedef struct {
    MpRowKind kind;
    gint64 time;          /* MP_NO_TIME for legs */
    const char *icon;     /* pixel icon name */
    char *title, *subtitle;
    const char *line;     /* borrowed from the journey */
    gboolean chip_in_subtitle;
} MpTimelineRow;
gboolean mp_row_is_leg(const MpTimelineRow *r);
/** origin → walk → station (board) → ride → station (get off) → … → home. GArray of MpTimelineRow. */
GArray *mp_timeline_build(const MpJourney *j, const MpL10n *l, const char *origin);

/* ---------------------------------------------------------------- Settings (local only) */

typedef struct {
    char *home_address;    /* never logged, never leaves the machine */
    gboolean use_location;
    char *manual_station;
    MpLang language;
} MpUserSettings;
void mp_user_settings_init(MpUserSettings *s, MpLang lang);
void mp_user_settings_clear(MpUserSettings *s);
void mp_user_settings_copy(MpUserSettings *dst, const MpUserSettings *src);
/** Equal except for the language (the language applies at once, the rest needs Save). */
gboolean mp_user_settings_same_form(const MpUserSettings *a, const MpUserSettings *b);

#define MP_SETTINGS_GROUP "settings"
/** $XDG_CONFIG_HOME/metro-pocket/settings.ini */
char *mp_settings_default_path(void);
/** Missing or broken file → defaults (never fails). */
void mp_settings_load(const char *path, MpLang default_lang, MpUserSettings *out);
/** Writes all values at once (temporary file + rename, mode 0600, folder 0700). Address and station trimmed. */
gboolean mp_settings_save(const char *path, const MpUserSettings *s, GError **error);
gboolean mp_settings_save_language(const char *path, MpLang lang, GError **error);
/** Removes every saved setting. */
gboolean mp_settings_reset(const char *path, GError **error);

/* ---------------------------------------------------------------- Mochi v2 sprite, icons, tokens */

typedef enum { MP_INK_OUTLINE = 'o', MP_INK_SHADE = 's', MP_INK_FILL = 'f' } MpInk;
typedef struct { int x, y; MpInk ink; } MpCell;
/* SVG viewBox of the prototype: x −9…22, y −8…14. */
#define MP_VB_MIN_X (-9)
#define MP_VB_MIN_Y (-8)
#define MP_VB_WIDTH 32
#define MP_VB_HEIGHT 23
/** Cells of one frame (0/1) of a state. Static storage, do not free. */
const MpCell *mp_mochi_cells(MpMochi s, int frame, guint *n);
/** 7×7 icon names: home route settings pin walk metro rer transfer station mini. NULL-terminated list. */
const char *const *mp_icon_names(void);
const char *const *mp_icon_grid(const char *name); /* 7 rows of 7 chars, or NULL */
const MpCell *mp_icon_cells(const char *name, guint *n);

typedef struct { const char *name; guint32 rgb; } MpColorToken;
const MpColorToken *mp_color_tokens(guint *n);
guint32 mp_color(const char *name); /* 0 if unknown */
typedef struct { const char *name; int value; } MpIntToken;
const MpIntToken *mp_radius_tokens(guint *n);
const MpIntToken *mp_type_tokens(guint *n);
#define MP_MIN_TARGET 44
#define MP_BOTTOM_TAB_HEIGHT 56
#define MP_BREAK_TWO_COLUMN 720
#define MP_BREAK_WIDE 1100

/* ---------------------------------------------------------------- Providers (DEMO only) */

/** Reads a bundled shared file by relative path ("fixtures/normal.json", "translations/strings.json"). */
typedef char *(*MpResourceReader)(const char *rel_path, gpointer user_data, GError **error);
/** Reader for a data directory laid out like the build's share/metro-pocket (user_data = directory). */
char *mp_dir_reader(const char *rel_path, gpointer data_dir, GError **error);

typedef struct { const char *id, *fixture, *checkpoint_label; } MpDemoScenario;
#define MP_DEMO_COUNT 14
#define MP_DEMO_STATE_COUNT 6
const MpDemoScenario *mp_demo_scenarios(void);       /* 6 Mochi states, then 8 situations */
const MpDemoScenario *mp_demo_default(void);         /* READY 23:49, same as the approved prototype */
const MpDemoScenario *mp_demo_named(const char *id); /* case-insensitive, NULL if unknown */
#define MP_FIXTURE_COUNT 10
const char *const *mp_fixture_names(void);

/** Fixture as DEMO (whatever the file says). NOT_FOUND if unreadable, DECODE if broken. */
MpScenario *mp_load_fixture(MpResourceReader reader, gpointer data, const char *name, GError **error);
/** Scenario snapshot with its reference now (checkpoint time for the Mochi review states). */
MpScenario *mp_load_snapshot(MpResourceReader reader, gpointer data, const MpDemoScenario *sc, GError **error);

typedef enum { MP_PROVIDER_MOCK, MP_PROVIDER_PRIM } MpProviderChoice;
/** No key or METRO_POCKET_DEMO=1 → Mock. A PRIM failure is never replaced by Mock. Arguments may be NULL. */
MpProviderChoice mp_provider_choose(const char *prim_api_key, const char *demo_flag);
/** PRIM is on hold (Issues #21–#22): never sends a request, always NOT_CONFIGURED. */
MpScenario *mp_prim_home_scenario(GError **error);
/** Address search / nearby stops: NOT_CONFIGURED for PRIM, NOT_SUPPORTED for the DEMO Mock. Always FALSE. */
gboolean mp_provider_search_places(MpProviderChoice p, const char *query, GError **error);
gboolean mp_provider_nearby_stops(MpProviderChoice p, double latitude, double longitude, GError **error);

G_END_DECLS
