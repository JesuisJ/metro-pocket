/*
 * Métro Pocket for Linux — entry point, window, top bar / tabs, responsive layout and the 1 s refresh.
 *
 * Usage: metro-pocket [--scenario=ID] [--lang=fr|en] [--screen=home|route|settings] [--pause] [--reset]
 *                     [--size=WxH] [--no-animation] [--data-dir=DIR] [--settings=FILE]
 * On a startup problem it prints one "ERROR: ..." line on stderr and exits with 1 (2 = bad option).
 */
#include "app.h"

#include <fontconfig/fontconfig.h>
#include <stdlib.h>
#include <string.h>

static const char *SCREEN_KEYS[] = { "home", "route", "settings" };
static const char *SCREEN_LABELS[] = { "sHome", "sRoute", "sSettings" };
static const char *SCREEN_ICONS[] = { "home", "route", "settings" };
static const char *LAYOUT_KEYS[] = { "narrow", "regular", "wide" };

typedef struct {
    char *scenario, *lang, *screen, *size, *data_dir, *settings;
    gboolean pause, reset, no_animation;
} Options;

static guint refresh_idle_id;
static gboolean refresh_force;

const char *screen_key(Screen s) { return SCREEN_KEYS[s]; }

static G_NORETURN void die(int code, const char *fmt, ...) G_GNUC_PRINTF(2, 3);
static void die(int code, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    g_autofree char *m = g_strdup_vprintf(fmt, ap);
    va_end(ap);
    g_printerr("ERROR: %s\n", m);
    exit(code);
}

/* ---------------------------------------------------------------- options */

static gboolean opt_value(const char *arg, const char *name, char **out) {
    gsize n = strlen(name);
    if (strncmp(arg, name, n) != 0 || arg[n] != '=') return FALSE;
    g_free(*out);
    *out = g_strdup(arg + n + 1);
    return TRUE;
}

static void parse_options(int argc, char **argv, Options *o) {
    for (int i = 1; i < argc; i++) {
        const char *a = argv[i];
        if (opt_value(a, "--scenario", &o->scenario) || opt_value(a, "--lang", &o->lang) ||
            opt_value(a, "--screen", &o->screen) || opt_value(a, "--size", &o->size) ||
            opt_value(a, "--data-dir", &o->data_dir) || opt_value(a, "--settings", &o->settings))
            continue;
        if (strcmp(a, "--pause") == 0) o->pause = TRUE;
        else if (strcmp(a, "--reset") == 0) o->reset = TRUE;
        else if (strcmp(a, "--no-animation") == 0) o->no_animation = TRUE;
        else if (strcmp(a, "--help") == 0 || strcmp(a, "-h") == 0) {
            g_print("Usage: metro-pocket [--scenario=ID] [--lang=fr|en] [--screen=home|route|settings] [--pause]\n"
                    "                    [--reset] [--size=WxH] [--no-animation] [--data-dir=DIR] [--settings=FILE]\n"
                    "DEMO scenarios:");
            for (int k = 0; k < MP_DEMO_COUNT; k++) g_print(" %s", mp_demo_scenarios()[k].id);
            g_print("\n");
            exit(0);
        } else die(2, "unknown option '%s' (see --help)", a);
    }
}

static void options_clear(Options *o) {
    g_free(o->scenario); g_free(o->lang); g_free(o->screen); g_free(o->size); g_free(o->data_dir); g_free(o->settings);
}

/* ---------------------------------------------------------------- theme */

/** Registers the bundled OFL fonts for this process only (nothing is installed on the system). */
static void register_fonts(const char *data_dir) {
    const char *files[] = { "PixelifySans-wght.ttf", "PressStart2P-Regular.ttf" };
    for (guint i = 0; i < G_N_ELEMENTS(files); i++) {
        g_autofree char *p = g_build_filename(data_dir, "fonts", files[i], NULL);
        if (!g_file_test(p, G_FILE_TEST_IS_REGULAR)) die(1, "font file missing: fonts/%s (rebuild the app)", files[i]);
        if (!FcConfigAppFontAddFile(FcConfigGetCurrent(), (const FcChar8 *)p)) die(1, "cannot load font fonts/%s", files[i]);
    }
}

/** Colour tokens from shared/design-tokens become @define-color names, then app/style.css. */
static void load_css(App *a) {
    GString *css = g_string_new("/* generated from the shared design tokens */\n");
    guint n;
    const MpColorToken *c = mp_color_tokens(&n);
    for (guint i = 0; i < n; i++) g_string_append_printf(css, "@define-color %s #%06X;\n", c[i].name, c[i].rgb);
    g_autofree char *path = g_build_filename(a->data_dir, "style.css", NULL);
    g_autoptr(GError) e = NULL;
    g_autofree char *text = mp_read_text(path, &e);
    if (!text) die(1, "cannot read style.css: %s", e->message);
    g_string_append(css, text);
    GtkCssProvider *p = gtk_css_provider_new();
    gtk_css_provider_load_from_string(p, css->str);
    gtk_style_context_add_provider_for_display(gdk_display_get_default(), GTK_STYLE_PROVIDER(p),
                                               GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
    g_object_unref(p);
    g_string_free(css, TRUE);
}

/* ---------------------------------------------------------------- chrome */

static void on_tab(GtkButton *b, gpointer data) {
    app_go(data, (Screen)GPOINTER_TO_INT(g_object_get_data(G_OBJECT(b), "screen")));
}

static GtkWidget *tab_button(App *a, Screen s, gboolean bottom) {
    MpL10n l = app_l(a);
    gboolean on = a->screen == s;
    GtkWidget *b = gtk_button_new();
    GtkWidget *inner = w_box(bottom ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL, bottom ? 2 : 6, NULL);
    gtk_widget_set_halign(inner, GTK_ALIGN_CENTER);
    gtk_box_append(GTK_BOX(inner), w_icon(SCREEN_ICONS[s], 18, on ? "paper" : "pixelPrimary"));
    GtkWidget *lab = gtk_label_new(mp_t(&l, SCREEN_LABELS[s]));
    gtk_box_append(GTK_BOX(inner), lab);
    gtk_button_set_child(GTK_BUTTON(b), inner);
    gtk_widget_add_css_class(b, on ? "tab-on" : "tab");
    if (bottom) gtk_widget_add_css_class(b, "tab-bottom");
    g_autofree char *id = g_strdup_printf("tab-%s", SCREEN_KEYS[s]);
    gtk_widget_set_name(b, id);
    w_set_label(b, mp_t(&l, SCREEN_LABELS[s]));
    gtk_accessible_update_state(GTK_ACCESSIBLE(b), GTK_ACCESSIBLE_STATE_SELECTED, on, -1);
    g_object_set_data(G_OBJECT(b), "screen", GINT_TO_POINTER(s));
    g_signal_connect(b, "clicked", G_CALLBACK(on_tab), a);
    return b;
}

static char *clock_text(App *a) {
    gint64 now = app_demo_now(a);
    if (now == MP_NO_TIME) return g_strdup("--:--:--");
    g_autofree char *hm = mp_time_hm(now);
    int sec = (int)(((now / 1000) % 60 + 60) % 60);
    return g_strdup_printf("%s:%02d%s", hm, sec, mp_demo_clock_is_paused(&a->clock) ? " II" : "");
}

static GtkWidget *build_topbar(App *a) {
    MpL10n l = app_l(a);
    GtkWidget *bar = w_box(GTK_ORIENTATION_HORIZONTAL, 10, "topbar");
    gtk_widget_set_name(bar, "topbar");
    GtkWidget *logo = w_box(GTK_ORIENTATION_HORIZONTAL, 8, NULL);
    gtk_box_append(GTK_BOX(logo), w_icon("metro", 22, NULL));
    GtkWidget *name = gtk_label_new(mp_t(&l, "appName"));
    gtk_widget_add_css_class(name, "logo");
    gtk_accessible_update_property(GTK_ACCESSIBLE(name), GTK_ACCESSIBLE_PROPERTY_LEVEL, 1, -1);
    gtk_box_append(GTK_BOX(logo), name);
    gtk_box_append(GTK_BOX(bar), logo);
    GtkWidget *spacer = w_box(GTK_ORIENTATION_HORIZONTAL, 0, NULL);
    gtk_widget_set_hexpand(spacer, TRUE);
    gtk_box_append(GTK_BOX(bar), spacer);
    if (a->layout != LAYOUT_NARROW) {
        GtkWidget *tabs = w_box(GTK_ORIENTATION_HORIZONTAL, 4, "tabs");
        gtk_widget_set_name(tabs, "top-tabs");
        for (int s = 0; s < SCREEN_COUNT; s++) gtk_box_append(GTK_BOX(tabs), tab_button(a, s, FALSE));
        gtk_box_append(GTK_BOX(bar), tabs);
    }
    g_autofree char *ct = clock_text(a);
    a->clock_label = gtk_label_new(ct);
    gtk_widget_add_css_class(a->clock_label, "clock");
    gtk_widget_set_name(a->clock_label, "demo-clock");
    w_set_label(a->clock_label, mp_t(&l, "now"));
    gtk_widget_set_tooltip_text(a->clock_label, mp_t(&l, "now"));
    gtk_box_append(GTK_BOX(bar), a->clock_label);
    if (app_shows_demo(a)) gtk_box_append(GTK_BOX(bar), w_demo_chip(&l));
    return bar;
}

static GtkWidget *build_bottom_tabs(App *a) {
    GtkWidget *bar = w_box(GTK_ORIENTATION_HORIZONTAL, 0, "bottom-tabs");
    gtk_widget_set_name(bar, "bottom-tabs");
    gtk_box_set_homogeneous(GTK_BOX(bar), TRUE);
    gtk_widget_set_size_request(bar, -1, MP_BOTTOM_TAB_HEIGHT);
    for (int s = 0; s < SCREEN_COUNT; s++) gtk_box_append(GTK_BOX(bar), tab_button(a, s, TRUE));
    return bar;
}

/* ---------------------------------------------------------------- refresh */

static Layout layout_for(int width) {
    return width >= MP_BREAK_WIDE ? LAYOUT_WIDE : width >= MP_BREAK_TWO_COLUMN ? LAYOUT_REGULAR : LAYOUT_NARROW;
}

/** What the screen shows. Settings ignores the clock so typing is never interrupted by a rebuild. */
static char *signature(App *a, const MpHomeStatus *st) {
    GString *s = g_string_new(NULL);
    g_string_append_printf(s, "%d|%d|%d|%s|%d|%s", a->screen, a->layout, a->settings.language, a->scenario->id,
                           mp_demo_clock_is_paused(&a->clock), a->load_error ? "err" : "");
    if (a->screen != SCREEN_SETTINGS) {
        g_string_append_printf(s, "|%d|%d|%d|%" G_GINT64_FORMAT "|%u|%d", st->mochi, st->reason, st->remaining_minutes,
                               st->recommended_departure, st->n_upcoming, st->stale);
        for (guint i = 0; i < st->n_upcoming; i++)
            g_string_append_printf(s, "|%d:%d", st->upcoming[i].in_minutes, st->upcoming[i].catch_status);
        g_string_append_printf(s, "|%d|%d", st->data_age_minutes, mp_local_date(st->now == MP_NO_TIME ? 0 : st->now));
    }
    return g_string_free(s, FALSE);
}

static GtkWidget *find_named(GtkWidget *w, const char *name) {
    if (g_strcmp0(gtk_widget_get_name(w), name) == 0 && gtk_widget_get_focusable(w)) return w;
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) {
        GtkWidget *f = find_named(c, name);
        if (f) return f;
    }
    return NULL;
}

typedef struct { GtkAdjustment *adj; double value; } ScrollRestore;

static gboolean restore_scroll(gpointer data) {
    ScrollRestore *r = data;
    double max = gtk_adjustment_get_upper(r->adj) - gtk_adjustment_get_page_size(r->adj);
    gtk_adjustment_set_value(r->adj, MIN(r->value, MAX(0, max)));
    g_object_unref(r->adj);
    g_free(r);
    return G_SOURCE_REMOVE;
}

static void refresh_now(App *a, gboolean force) {
    int width = gtk_widget_get_width(a->window);
    if (width <= 0) gtk_window_get_default_size(GTK_WINDOW(a->window), &width, NULL);
    Layout layout = layout_for(width);
    gboolean layout_changed = layout != a->layout || !a->built;
    a->layout = layout;

    MpHomeStatus st;
    app_status(a, &st);
    g_autofree char *sig = signature(a, &st);
    if (!force && !layout_changed && g_strcmp0(sig, a->signature) == 0) {
        g_autofree char *ct = clock_text(a);
        gtk_label_set_text(GTK_LABEL(a->clock_label), ct);
        return;
    }
    g_free(a->signature);
    a->signature = g_steal_pointer(&sig);

    GtkAdjustment *adj = gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(a->scroller));
    double keep = a->built ? gtk_adjustment_get_value(adj) : 0;
    /* keyboard focus survives the rebuild: given back to the new widget with the same name */
    GtkWidget *focus = gtk_root_get_focus(GTK_ROOT(a->window));
    g_autofree char *focus_name = focus && g_ascii_islower(gtk_widget_get_name(focus)[0]) ? g_strdup(gtk_widget_get_name(focus)) : NULL;

    /* Top bar and tabs are replaced only when what they show changes — never on a minute tick, so a click or the
     * keyboard focus on a tab is never lost because the countdown changed. */
    g_autofree char *chrome = g_strdup_printf("%d|%d|%d|%d", a->screen, layout, a->settings.language, app_shows_demo(a));
    gboolean chrome_changed = g_strcmp0(chrome, a->chrome_signature) != 0;
    if (chrome_changed) {
        g_free(a->chrome_signature);
        a->chrome_signature = g_steal_pointer(&chrome);
        tlog(a, "chrome", "rebuilt");
        GtkWidget *bar = build_topbar(a);
        if (a->topbar) gtk_box_remove(GTK_BOX(a->root), a->topbar);
        gtk_box_prepend(GTK_BOX(a->root), bar);
        a->topbar = bar;
    } else {
        g_autofree char *ct = clock_text(a);
        gtk_label_set_text(GTK_LABEL(a->clock_label), ct);
    }

    a->settings_status = NULL;
    GtkWidget *content;
    switch (a->screen) {
    case SCREEN_ROUTE: content = build_route(a, &st); break;
    case SCREEN_SETTINGS: content = build_settings(a); break;
    default: content = build_home(a, &st); break;
    }
    GtkWidget *page = w_box(GTK_ORIENTATION_VERTICAL, 0, "page");
    g_autofree char *pname = g_strdup_printf("screen-%s", SCREEN_KEYS[a->screen]);
    gtk_widget_set_name(page, pname);
    gtk_box_append(GTK_BOX(page), content);
    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(a->scroller), page);

    if (chrome_changed) {
        if (a->bottom_tabs) {
            gtk_box_remove(GTK_BOX(a->root), a->bottom_tabs);
            a->bottom_tabs = NULL;
        }
        if (layout == LAYOUT_NARROW) {
            a->bottom_tabs = build_bottom_tabs(a);
            gtk_box_append(GTK_BOX(a->root), a->bottom_tabs);
        }
    }
    if (focus_name) {
        GtkWidget *same = find_named(a->root, focus_name);
        if (same) gtk_widget_grab_focus(same);
    }
    gtk_widget_remove_css_class(a->root, "narrow");
    gtk_widget_remove_css_class(a->root, "regular");
    gtk_widget_remove_css_class(a->root, "wide");
    gtk_widget_add_css_class(a->root, LAYOUT_KEYS[layout]);

    if (a->built && !layout_changed) {
        ScrollRestore *r = g_new(ScrollRestore, 1);
        r->adj = g_object_ref(adj);
        r->value = keep;
        g_idle_add(restore_scroll, r);
    }
    a->built = TRUE;
    tlog_state(a);
    tlog_widgets_later(a);
}

static gboolean refresh_idle(gpointer data) {
    App *a = data;
    refresh_idle_id = 0;
    gboolean f = refresh_force;
    refresh_force = FALSE;
    refresh_now(a, f);
    return G_SOURCE_REMOVE;
}

/* Rebuilds after the current event (a button may not be destroyed inside its own "clicked" handler). */
void app_refresh(App *a, gboolean force) {
    refresh_force |= force;
    if (!refresh_idle_id) refresh_idle_id = g_idle_add(refresh_idle, a);
}

void app_go(App *a, Screen s) {
    if (a->screen == s) return;
    a->screen = s;
    gtk_adjustment_set_value(gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(a->scroller)), 0);
    app_refresh(a, TRUE);
}

static gboolean tick(gpointer data) {
    refresh_now(data, FALSE);
    return G_SOURCE_CONTINUE;
}

static void on_size(GObject *o, GParamSpec *p, gpointer data) {
    (void)o; (void)p;
    app_refresh(data, FALSE);
}

static guint tick_id;

/* Window closed (Ctrl+Q or the window manager): stop every timer before the widgets go away. */
static void on_destroy(GtkWidget *w, gpointer data) {
    (void)w;
    App *a = data;
    g_clear_handle_id(&tick_id, g_source_remove);
    g_clear_handle_id(&refresh_idle_id, g_source_remove);
    tlog_widgets_stop(a);
    a->window = NULL;
    a->clock_label = NULL;
    a->settings_status = NULL;
    tlog(a, "exit", "1");
}

static void on_quit(GSimpleAction *act, GVariant *p, gpointer data) {
    (void)act; (void)p;
    App *a = data;
    if (a->window) gtk_window_destroy(GTK_WINDOW(a->window));
}

/* ---------------------------------------------------------------- startup */

typedef struct { App *app; Options *opt; } Boot;

static void on_activate(GtkApplication *gapp, gpointer data) {
    Boot *b = data;
    App *a = b->app;
    if (a->window) {
        gtk_window_present(GTK_WINDOW(a->window));
        return;
    }
    load_css(a);
    a->window = gtk_application_window_new(gapp);
    gtk_window_set_title(GTK_WINDOW(a->window), "Métro Pocket");
    int w = 1000, h = 720;
    if (b->opt->size && sscanf(b->opt->size, "%dx%d", &w, &h) != 2) die(2, "--size must look like 1000x720");
    if (w < 320 || h < 400 || w > 4000 || h > 4000) die(2, "--size out of range (320x400 .. 4000x4000)");
    gtk_window_set_default_size(GTK_WINDOW(a->window), w, h);
    gtk_widget_set_size_request(a->window, 320, 400);
    a->layout = layout_for(w);

    a->root = w_box(GTK_ORIENTATION_VERTICAL, 0, "app-root");
    a->scroller = gtk_scrolled_window_new();
    gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(a->scroller), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_widget_set_vexpand(a->scroller, TRUE);
    gtk_widget_set_name(a->scroller, "content");
    /* test log: widget positions change when the user scrolls */
    g_signal_connect_swapped(gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(a->scroller)), "value-changed",
                             G_CALLBACK(tlog_widgets_later), a);
    gtk_box_append(GTK_BOX(a->root), a->scroller);
    gtk_window_set_child(GTK_WINDOW(a->window), a->root);
    g_signal_connect(a->window, "notify::default-width", G_CALLBACK(on_size), a);
    g_signal_connect(a->window, "notify::maximized", G_CALLBACK(on_size), a);
    g_signal_connect(a->window, "destroy", G_CALLBACK(on_destroy), a);
    GSimpleAction *quit = g_simple_action_new("quit", NULL);
    g_signal_connect(quit, "activate", G_CALLBACK(on_quit), a);
    g_action_map_add_action(G_ACTION_MAP(gapp), G_ACTION(quit));
    g_object_unref(quit);
    const char *quit_keys[] = { "<Control>q", NULL };
    gtk_application_set_accels_for_action(gapp, "app.quit", quit_keys);
    tlog_watch_pointer(a);
    refresh_now(a, TRUE);
    tick_id = g_timeout_add(500, tick, a);
    gtk_window_present(GTK_WINDOW(a->window));
    tlog(a, "ready", "1");
}

int main(int argc, char **argv) {
    Options opt = { 0 };
    parse_options(argc, argv, &opt);
    App app = { 0 };
    app.test_log = g_strdup(g_getenv("MP_TEST_LOG"));
    const char *data_dir = opt.data_dir ? opt.data_dir : g_getenv("MP_DATA_DIR") ? g_getenv("MP_DATA_DIR") : MP_DATA_DIR_DEFAULT;
    if (!g_file_test(data_dir, G_FILE_TEST_IS_DIR)) die(1, "data folder not found: %s (build with CMake first)", data_dir);
    g_autofree char *settings = opt.settings ? g_strdup(opt.settings)
                              : g_getenv("MP_SETTINGS_FILE") ? g_strdup(g_getenv("MP_SETTINGS_FILE"))
                                                             : mp_settings_default_path();
    if (opt.reset) {
        g_autoptr(GError) e = NULL;
        if (!mp_settings_reset(settings, &e)) die(1, "cannot reset settings: %s", e->message);
    }
    register_fonts(data_dir);
    g_autoptr(GError) e = NULL;
    if (!app_state_init(&app, data_dir, settings, &e)) die(1, "cannot load the app data: %s", e->message);

    if (opt.scenario) {
        const MpDemoScenario *sc = mp_demo_named(opt.scenario);
        if (!sc) die(2, "unknown DEMO scenario '%s' (see --help)", opt.scenario);
        app_load_scenario(&app, sc, opt.pause);
    } else if (opt.pause) {
        app_load_scenario(&app, app.scenario, TRUE);
    }
    if (opt.lang) {
        MpLang l;
        if (!mp_lang_of(opt.lang, &l)) die(2, "--lang must be fr or en");
        app_set_language(&app, l, FALSE); /* this run only */
        app.session_language = TRUE;
    }
    if (opt.screen) {
        int s = -1;
        for (int i = 0; i < SCREEN_COUNT; i++)
            if (g_ascii_strcasecmp(opt.screen, SCREEN_KEYS[i]) == 0) s = i;
        if (s < 0) die(2, "--screen must be home, route or settings");
        app.screen = s;
    }
    app.no_animation = opt.no_animation;
    if (app.test_log) {
        /* new test log for each run; only test state, never addresses */
        g_autoptr(GError) we = NULL;
        if (!g_file_set_contents(app.test_log, "", 0, &we)) die(1, "cannot write MP_TEST_LOG: %s", we->message);
        tlog(&app, "address_set", "%d", app.settings.home_address && app.settings.home_address[0] ? 1 : 0);
    }

    GtkApplication *gapp = gtk_application_new("io.github.jesuisj.MetroPocket", G_APPLICATION_NON_UNIQUE);
    app.gapp = gapp;
    Boot boot = { &app, &opt };
    g_signal_connect(gapp, "activate", G_CALLBACK(on_activate), &boot);
    char *args[] = { argv[0], NULL };
    int status = g_application_run(G_APPLICATION(gapp), 1, args);
    g_clear_handle_id(&refresh_idle_id, g_source_remove);
    g_object_unref(gapp);
    app_state_free(&app);
    options_clear(&opt);
    return status;
}
