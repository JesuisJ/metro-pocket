/*
 * Local settings only (GKeyFile). The home address never leaves the machine, is never logged and is never written
 * to the repository. File: $XDG_CONFIG_HOME/metro-pocket/settings.ini, mode 0600, folder 0700.
 */
#include "mp_core.h"

#include <errno.h>
#include <glib/gstdio.h>
#include <string.h>

#define K_HOME "homeAddress"
#define K_LOC "useLocation"
#define K_MANUAL "manualStation"
#define K_LANG "language"

void mp_user_settings_init(MpUserSettings *s, MpLang lang) {
    *s = (MpUserSettings){ g_strdup(""), TRUE, g_strdup(""), lang };
}

void mp_user_settings_clear(MpUserSettings *s) {
    g_clear_pointer(&s->home_address, g_free);
    g_clear_pointer(&s->manual_station, g_free);
}

void mp_user_settings_copy(MpUserSettings *dst, const MpUserSettings *src) {
    mp_user_settings_clear(dst);
    *dst = (MpUserSettings){ g_strdup(src->home_address), src->use_location, g_strdup(src->manual_station), src->language };
}

gboolean mp_user_settings_same_form(const MpUserSettings *a, const MpUserSettings *b) {
    return g_strcmp0(a->home_address, b->home_address) == 0 && a->use_location == b->use_location &&
           g_strcmp0(a->manual_station, b->manual_station) == 0;
}

char *mp_settings_default_path(void) {
    return g_build_filename(g_get_user_config_dir(), "metro-pocket", "settings.ini", NULL);
}

static GKeyFile *open_file(const char *path) {
    GKeyFile *k = g_key_file_new();
    /* A missing or broken file simply means "nothing saved yet". */
    if (!g_key_file_load_from_file(k, path, G_KEY_FILE_NONE, NULL)) {
        g_key_file_free(k);
        k = g_key_file_new();
    }
    return k;
}

void mp_settings_load(const char *path, MpLang default_lang, MpUserSettings *out) {
    g_autoptr(GKeyFile) k = open_file(path);
    mp_user_settings_init(out, default_lang);
    char *v = g_key_file_get_string(k, MP_SETTINGS_GROUP, K_HOME, NULL);
    if (v) { g_free(out->home_address); out->home_address = v; }
    v = g_key_file_get_string(k, MP_SETTINGS_GROUP, K_MANUAL, NULL);
    if (v) { g_free(out->manual_station); out->manual_station = v; }
    GError *e = NULL;
    gboolean loc = g_key_file_get_boolean(k, MP_SETTINGS_GROUP, K_LOC, &e);
    if (!e) out->use_location = loc;
    g_clear_error(&e);
    g_autofree char *lang = g_key_file_get_string(k, MP_SETTINGS_GROUP, K_LANG, NULL);
    MpLang l;
    if (mp_lang_of(lang, &l)) out->language = l;
}

static gboolean write_file(const char *path, GKeyFile *k, GError **error) {
    g_autofree char *dir = g_path_get_dirname(path);
    if (g_mkdir_with_parents(dir, 0700) != 0) {
        g_set_error(error, MP_ERROR, MP_ERROR_IO, "cannot create the settings folder (%s)", g_strerror(errno));
        return FALSE;
    }
    gsize n = 0;
    g_autofree char *data = g_key_file_to_data(k, &n, NULL);
    /* Temporary file + rename (atomic, fsync'd): a crash never leaves half a file. Owner-only permissions. */
    return g_file_set_contents_full(path, data, (gssize)n,
                                    G_FILE_SET_CONTENTS_CONSISTENT | G_FILE_SET_CONTENTS_DURABLE, 0600, error);
}

gboolean mp_settings_save(const char *path, const MpUserSettings *s, GError **error) {
    g_autoptr(GKeyFile) k = open_file(path);
    g_autofree char *home = g_strstrip(g_strdup(s->home_address ? s->home_address : ""));
    g_autofree char *manual = g_strstrip(g_strdup(s->manual_station ? s->manual_station : ""));
    g_key_file_set_string(k, MP_SETTINGS_GROUP, K_HOME, home);
    g_key_file_set_string(k, MP_SETTINGS_GROUP, K_MANUAL, manual);
    g_key_file_set_string(k, MP_SETTINGS_GROUP, K_LANG, mp_lang_code(s->language));
    g_key_file_set_boolean(k, MP_SETTINGS_GROUP, K_LOC, s->use_location);
    return write_file(path, k, error);
}

gboolean mp_settings_save_language(const char *path, MpLang lang, GError **error) {
    g_autoptr(GKeyFile) k = open_file(path);
    g_key_file_set_string(k, MP_SETTINGS_GROUP, K_LANG, mp_lang_code(lang));
    return write_file(path, k, error);
}

gboolean mp_settings_reset(const char *path, GError **error) {
    if (g_unlink(path) != 0 && errno != ENOENT) {
        g_set_error(error, MP_ERROR, MP_ERROR_IO, "cannot remove the settings file (%s)", g_strerror(errno));
        return FALSE;
    }
    return TRUE;
}
