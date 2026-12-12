/* Métro Pocket for Linux — GTK 4 app (native, no WebView). Logic lives in core/ (mp_core.h). */
#pragma once
#include <gtk/gtk.h>

#include "mp_core.h"

typedef enum { SCREEN_HOME, SCREEN_ROUTE, SCREEN_SETTINGS, SCREEN_COUNT } Screen;
/* DESIGN.md: < 720 single column + bottom tabs, ≥ 720 LCD | cards + top tabs, ≥ 1100 cards in 2 columns + route strip. */
typedef enum { LAYOUT_NARROW, LAYOUT_REGULAR, LAYOUT_WIDE } Layout;

typedef struct {
    /* state */
    char *data_dir, *settings_path;
    MpStrings *strings;
    MpLang default_lang;
    MpUserSettings settings;   /* saved settings (what the app uses) */
    MpUserSettings draft;      /* settings form being edited (Save); the language applies at once */
    char *toast;               /* "Saved" feedback */
    const MpDemoScenario *scenario;
    MpScenario *snapshot;      /* NULL when the fixture could not be loaded (shown as UNKNOWN) */
    char *load_error;
    MpDemoClock clock;
    Screen screen;
    gboolean session_language; /* --lang: this run only, not saved */
    gboolean no_animation;     /* --no-animation (screenshots) */

    /* UI */
    GtkApplication *gapp;
    GtkWidget *window, *root, *topbar, *clock_label, *scroller, *bottom_tabs;
    GtkWidget *settings_status; /* "unsaved / saved" line, updated while typing */
    Layout layout;
    char *signature;           /* what Home / Route show; rebuilt only when it changes */
    char *chrome_signature;    /* what the top bar / tabs show (not the minutes: tabs are not replaced every minute) */
    gboolean built;
    char *test_log;            /* MP_TEST_LOG: test-only log (no personal data) */
    char *hover;               /* test log: last named widget under the pointer */
    guint log_widgets_id;      /* retry until the window has a frame clock */
    gboolean log_pending;      /* widget positions to write after the next painted frame */
    GdkFrameClock *paint_clock;
    gulong paint_handler;
} App;

/* app_state.c */
gboolean app_state_init(App *a, const char *data_dir, const char *settings_path, GError **error);
void app_state_free(App *a);
void app_load_scenario(App *a, const MpDemoScenario *sc, int paused /* -1 keep */);
MpL10n app_l(const App *a);
gint64 app_demo_now(const App *a);
void app_status(const App *a, MpHomeStatus *out);
const char *app_origin(const App *a);
gboolean app_unsaved(const App *a);
gboolean app_save(App *a, GError **error);
void app_set_language(App *a, MpLang lang, gboolean persist);
void app_toggle_pause(App *a);
void app_restart_time(App *a);
gboolean app_shows_demo(const App *a);
gboolean app_animations(const App *a);

/* main.c */
void app_go(App *a, Screen s);
/** Rebuilds the current screen (keeps the scroll position). force = also when nothing visible changed. */
void app_refresh(App *a, gboolean force);
const char *screen_key(Screen s);

/* widgets.c — Concept D building blocks */
GtkWidget *w_label(const char *text, const char *css_class);
GtkWidget *w_markup(const char *markup, const char *css_class);
GtkWidget *w_box(GtkOrientation o, int spacing, const char *css_class);
GtkWidget *w_card(const char *name);
GtkWidget *w_card_title(const char *text);
GtkWidget *w_note(const char *text, const char *name);
GtkWidget *w_alert(const char *text, const char *name);
GtkWidget *w_icon(const char *name, int size, const char *color_token);
GtkWidget *w_mochi(const App *a, MpMochi s, int width, const char *label);
GtkWidget *w_chip(const char *line);
GtkWidget *w_badge(MpCatch c, const MpL10n *l);
GtkWidget *w_demo_chip(const MpL10n *l);
GtkWidget *w_button(const char *text, const char *name, const char *css_class, GCallback cb, gpointer data);
GtkWidget *w_origin_row(const char *origin, const char *dest);
GtkWidget *w_track(const App *a, char **stops, guint n, int index, int in_minutes, const char *label);
GtkWidget *w_tail(gboolean left);
/** "HH:MM" with a superscript +1 when t is on the next Paris day. px = text size in pixels. */
char *time_markup(gint64 t, gint64 now, int px, gboolean bold, gboolean strike);
void w_set_label(GtkWidget *w, const char *label);
GtkWidget *w_stat(const char *label, const char *value_markup);

/* home.c / route.c / settings_view.c */
GtkWidget *build_home(App *a, const MpHomeStatus *st);
GtkWidget *build_route(App *a, const MpHomeStatus *st);
GtkWidget *build_route_strip(App *a, const MpHomeStatus *st);
GtkWidget *build_settings(App *a);
void settings_update_status(App *a);

/* testlog.c — only when MP_TEST_LOG is set; never writes addresses or other personal data */
void tlog(App *a, const char *key, const char *fmt, ...) G_GNUC_PRINTF(3, 4);
void tlog_state(App *a);
void tlog_widgets_later(App *a);
void tlog_widgets_stop(App *a);
void tlog_watch_pointer(App *a);
