/* App state (port of the Android AppModel). One DEMO clock drives countdown, Mochi and badges. */
#include "app.h"

static MpScenario ERROR_SCENARIO = {
    .id = "error", .source = MP_SOURCE_PRIM, .fetched_at = MP_NO_TIME, .now = MP_NO_TIME, .condition = MP_COND_API_ERROR,
};

gboolean app_state_init(App *a, const char *data_dir, const char *settings_path, GError **error) {
    a->data_dir = g_strdup(data_dir);
    a->settings_path = g_strdup(settings_path);
    g_autofree char *strings = mp_dir_reader("translations/strings.json", a->data_dir, error);
    if (!strings) return FALSE;
    a->strings = mp_strings_load(strings, error);
    if (!a->strings) return FALSE;
    const char *const *langs = g_get_language_names();
    a->default_lang = mp_lang_system_default(langs);
    mp_settings_load(a->settings_path, a->default_lang, &a->settings);
    mp_user_settings_init(&a->draft, a->settings.language);
    mp_user_settings_copy(&a->draft, &a->settings);
    a->screen = SCREEN_HOME;
    app_load_scenario(a, mp_demo_default(), FALSE);
    return TRUE;
}

void app_state_free(App *a) {
    mp_strings_free(a->strings);
    mp_scenario_free(a->snapshot);
    mp_user_settings_clear(&a->settings);
    mp_user_settings_clear(&a->draft);
    g_free(a->toast);
    g_free(a->load_error);
    g_free(a->data_dir);
    g_free(a->settings_path);
    g_free(a->signature);
    g_free(a->chrome_signature);
    g_free(a->test_log);
    g_free(a->hover);
}

void app_load_scenario(App *a, const MpDemoScenario *sc, int paused) {
    gboolean keep = paused < 0 ? mp_demo_clock_is_paused(&a->clock) : paused;
    a->scenario = sc;
    g_clear_pointer(&a->snapshot, mp_scenario_free);
    g_clear_pointer(&a->load_error, g_free);
    GError *e = NULL;
    /* No PRIM key is ever read here: the factory gets the environment, PRIM is on hold, so DEMO is always used. */
    MpProviderChoice p = mp_provider_choose(g_getenv("PRIM_API_KEY"), g_getenv("METRO_POCKET_DEMO"));
    if (p == MP_PROVIDER_MOCK) a->snapshot = mp_load_snapshot(mp_dir_reader, a->data_dir, sc, &e);
    else mp_prim_home_scenario(&e);
    if (!a->snapshot) {
        /* PRIM stub or a broken fixture: show UNKNOWN, never fall back silently. */
        a->load_error = g_strdup(e ? e->message : "unknown error");
        g_printerr("ERROR: %s\n", a->load_error);
    }
    g_clear_error(&e);
    mp_demo_clock_start(&a->clock, a->snapshot ? a->snapshot->now : MP_NO_TIME, mp_real_now(), keep);
}

MpL10n app_l(const App *a) {
    return (MpL10n){ a->settings.language, mp_strings_table(a->strings, a->settings.language) };
}

gint64 app_demo_now(const App *a) { return mp_demo_clock_now(&a->clock, mp_real_now()); }

void app_status(const App *a, MpHomeStatus *out) {
    if (!a->snapshot) {
        mp_home_status_compute(&ERROR_SCENARIO, MP_NO_TIME, MP_NO_TIME, out);
        return;
    }
    gint64 real = mp_real_now();
    /* The Mock "refreshes" with the running clock, so its data age stays the one of the fixture. */
    gint64 fetched = a->snapshot->fetched_at == MP_NO_TIME ? MP_NO_TIME
                                                            : a->snapshot->fetched_at + mp_demo_clock_elapsed(&a->clock, real);
    mp_home_status_compute(a->snapshot, mp_demo_clock_now(&a->clock, real), fetched, out);
}

const char *app_origin(const App *a) {
    if (!a->settings.use_location && a->settings.manual_station && a->settings.manual_station[0])
        return a->settings.manual_station;
    MpL10n l = app_l(a);
    return mp_t(&l, "here");
}

gboolean app_unsaved(const App *a) { return !mp_user_settings_same_form(&a->draft, &a->settings); }

gboolean app_save(App *a, GError **error) {
    a->draft.language = a->settings.language;
    if (!mp_settings_save(a->settings_path, &a->draft, error)) return FALSE;
    mp_user_settings_clear(&a->settings);
    mp_settings_load(a->settings_path, a->default_lang, &a->settings);
    mp_user_settings_copy(&a->draft, &a->settings);
    MpL10n l = app_l(a);
    g_free(a->toast);
    a->toast = g_strdup(mp_t(&l, "saved"));
    return TRUE;
}

void app_set_language(App *a, MpLang lang, gboolean persist) {
    a->settings.language = lang;
    a->draft.language = lang;
    if (persist) {
        g_autoptr(GError) e = NULL;
        if (!mp_settings_save_language(a->settings_path, lang, &e)) g_printerr("ERROR: %s\n", e->message);
    }
    g_clear_pointer(&a->toast, g_free);
}

void app_toggle_pause(App *a) {
    gint64 real = mp_real_now();
    if (mp_demo_clock_is_paused(&a->clock)) mp_demo_clock_resume(&a->clock, real);
    else mp_demo_clock_pause(&a->clock, real);
}

void app_restart_time(App *a) { app_load_scenario(a, a->scenario, -1); }

/* The DEMO badge is mandatory for Mock data; no setting can hide it. */
gboolean app_shows_demo(const App *a) { return !a->snapshot || a->snapshot->source != MP_SOURCE_PRIM; }

/* System "animations off" (GTK setting gtk-enable-animations) → static first frame. */
gboolean app_animations(const App *a) {
    if (a->no_animation) return FALSE;
    gboolean on = TRUE;
    g_object_get(gtk_settings_get_default(), "gtk-enable-animations", &on, NULL);
    return on;
}
