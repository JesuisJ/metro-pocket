/* FR/EN strings from shared/translations/strings.json (same file for all 5 platforms). */
#include "mp_core.h"

#include <stdarg.h>
#include <string.h>

static const char *const LANG_CODE[] = { "fr", "en" };

const char *mp_lang_code(MpLang l) { return LANG_CODE[l]; }

gboolean mp_lang_of(const char *code, MpLang *out) {
    for (int i = 0; code && i < MP_LANG_COUNT; i++)
        if (strcmp(code, LANG_CODE[i]) == 0) { *out = (MpLang)i; return TRUE; }
    return FALSE;
}

MpLang mp_lang_system_default(const char *const *tags) {
    for (; tags && *tags; tags++) {
        if (g_str_has_prefix(*tags, "fr")) return MP_LANG_FR;
        if (g_str_has_prefix(*tags, "en")) return MP_LANG_EN;
    }
    return MP_LANG_FR;
}

struct MpStrings { GHashTable *table[MP_LANG_COUNT]; };

MpStrings *mp_strings_load(const char *json_text, GError **error) {
    g_autoptr(JsonNode) root = mp_json_parse(json_text, -1, error);
    if (!root) return NULL;
    if (!JSON_NODE_HOLDS_OBJECT(root)) {
        g_set_error_literal(error, MP_ERROR, MP_ERROR_DECODE, "strings.json root is not an object");
        return NULL;
    }
    JsonObject *o = json_node_get_object(root);
    MpStrings *s = g_new0(MpStrings, 1);
    for (int l = 0; l < MP_LANG_COUNT; l++) {
        s->table[l] = g_hash_table_new_full(g_str_hash, g_str_equal, g_free, g_free);
        JsonNode *n = json_object_has_member(o, LANG_CODE[l]) ? json_object_get_member(o, LANG_CODE[l]) : NULL;
        if (!n || !JSON_NODE_HOLDS_OBJECT(n)) continue;
        JsonObject *t = json_node_get_object(n);
        JsonObjectIter it;
        const char *k;
        JsonNode *v;
        json_object_iter_init(&it, t);
        while (json_object_iter_next(&it, &k, &v)) {
            if (!JSON_NODE_HOLDS_VALUE(v) || json_node_get_value_type(v) != G_TYPE_STRING) {
                g_set_error(error, MP_ERROR, MP_ERROR_DECODE, "strings.json %s.%s is not a string", LANG_CODE[l], k);
                mp_strings_free(s);
                return NULL;
            }
            g_hash_table_insert(s->table[l], g_strdup(k), g_strdup(json_node_get_string(v)));
        }
    }
    return s;
}

void mp_strings_free(MpStrings *s) {
    if (!s) return;
    for (int l = 0; l < MP_LANG_COUNT; l++) g_clear_pointer(&s->table[l], g_hash_table_unref);
    g_free(s);
}

GHashTable *mp_strings_table(const MpStrings *s, MpLang lang) { return s->table[lang]; }

const char *mp_t(const MpL10n *l, const char *key) {
    const char *v = l->table ? g_hash_table_lookup(l->table, key) : NULL;
    return v ? v : key;
}

gboolean mp_l10n_has(const MpL10n *l, const char *key) {
    return l->table && g_hash_table_contains(l->table, key);
}

char *mp_tf(const MpL10n *l, const char *key, ...) {
    GString *s = g_string_new(mp_t(l, key));
    va_list ap;
    va_start(ap, key);
    for (const char *name; (name = va_arg(ap, const char *));) {
        const char *value = va_arg(ap, const char *);
        g_autofree char *ph = g_strdup_printf("{%s}", name);
        g_string_replace(s, ph, value ? value : "", 0);
    }
    va_end(ap);
    return g_string_free(s, FALSE);
}

/* Looks up prefix + raw; the composed key is only needed for the lookup. */
static const char *prefixed(const MpL10n *l, const char *prefix, const char *raw) {
    g_autofree char *key = g_strconcat(prefix, raw, NULL);
    const char *v = l->table ? g_hash_table_lookup(l->table, key) : NULL;
    return v ? v : raw;
}

const char *mp_l10n_bubble(const MpL10n *l, MpMochi s) { return prefixed(l, "b_", mp_mochi_raw(s)); }
const char *mp_l10n_reason(const MpL10n *l, MpReason r) { return prefixed(l, "r_", mp_reason_raw(r)); }

const char *mp_l10n_catch(const MpL10n *l, MpCatch c) {
    switch (c) {
    case MP_CATCH_CATCHABLE: return mp_t(l, "catchOk");
    case MP_CATCH_TIGHT: return mp_t(l, "catchTight");
    case MP_CATCH_TOO_LATE: return mp_t(l, "catchNo");
    default: return "";
    }
}

char *mp_l10n_transfers(const MpL10n *l, int n) {
    if (n == 0) return g_strdup(mp_t(l, "transfers0"));
    if (n == 1) return g_strdup(mp_t(l, "transfers1"));
    g_autofree char *num = g_strdup_printf("%d", n);
    return mp_tf(l, "transfersN", "n", num, NULL);
}
