/* Strict JSON (RFC 8259) validation in front of json-glib, and bounded file reading. */
#include "mp_core.h"

#include <glib/gstdio.h>
#include <string.h>

G_DEFINE_QUARK(metro-pocket-error-quark, mp_error)

typedef struct {
    const char *s;
    gsize n, i;
    int depth;
    const char *err;
} V;

static gboolean fail(V *v, const char *msg) {
    if (!v->err) v->err = msg;
    return FALSE;
}

static void ws(V *v) {
    while (v->i < v->n) {
        char c = v->s[v->i];
        if (c != ' ' && c != '\t' && c != '\r' && c != '\n') break;
        v->i++;
    }
}

static int hex4(V *v) { /* reads 4 hex digits at v->i, returns the value or −1 */
    if (v->n - v->i < 4) return -1;
    int x = 0;
    for (int k = 0; k < 4; k++) {
        int d = g_ascii_xdigit_value(v->s[v->i + k]);
        if (d < 0) return -1;
        x = x * 16 + d;
    }
    v->i += 4;
    return x;
}

static gboolean string(V *v) {
    v->i++; /* opening quote */
    while (v->i < v->n) {
        unsigned char c = (unsigned char)v->s[v->i++];
        if (c == '"') return TRUE;
        if (c < 0x20) return fail(v, "control character in string");
        if (c != '\\') continue;
        if (v->i >= v->n) break;
        char e = v->s[v->i++];
        switch (e) {
        case '"': case '\\': case '/': case 'b': case 'f': case 'n': case 'r': case 't':
            break;
        case 'u': {
            int u = hex4(v);
            if (u < 0) return fail(v, "\\u escape needs 4 hex digits");
            if (u == 0) return fail(v, "\\u0000 is not supported");
            if (u >= 0xDC00 && u <= 0xDFFF) return fail(v, "lone low surrogate");
            if (u >= 0xD800 && u <= 0xDBFF) {
                if (v->n - v->i < 2 || v->s[v->i] != '\\' || v->s[v->i + 1] != 'u')
                    return fail(v, "high surrogate without low surrogate");
                v->i += 2;
                int lo = hex4(v);
                if (lo < 0xDC00 || lo > 0xDFFF) return fail(v, "high surrogate without low surrogate");
            }
            break;
        }
        default:
            return fail(v, "bad escape");
        }
    }
    return fail(v, "unterminated string");
}

static gboolean digits(V *v) {
    gsize start = v->i;
    while (v->i < v->n && g_ascii_isdigit(v->s[v->i])) v->i++;
    return v->i > start;
}

static gboolean number(V *v) {
    if (v->s[v->i] == '-') v->i++;
    if (v->i >= v->n) return fail(v, "bad number");
    if (v->s[v->i] == '0') v->i++;
    else if (!digits(v)) return fail(v, "bad number");
    if (v->i < v->n && v->s[v->i] == '.') {
        v->i++;
        if (!digits(v)) return fail(v, "bad number");
    }
    if (v->i < v->n && (v->s[v->i] == 'e' || v->s[v->i] == 'E')) {
        v->i++;
        if (v->i < v->n && (v->s[v->i] == '+' || v->s[v->i] == '-')) v->i++;
        if (!digits(v)) return fail(v, "bad number");
    }
    return TRUE;
}

static gboolean literal(V *v, const char *w) {
    gsize k = strlen(w);
    if (v->n - v->i < k || memcmp(v->s + v->i, w, k) != 0) return fail(v, "bad literal");
    v->i += k;
    return TRUE;
}

static gboolean value(V *v);

static gboolean container(V *v, char close, gboolean is_object) {
    if (++v->depth > MP_JSON_MAX_DEPTH) return fail(v, "nesting too deep");
    v->i++;
    ws(v);
    if (v->i < v->n && v->s[v->i] == close) { v->i++; v->depth--; return TRUE; }
    for (;;) {
        ws(v);
        if (is_object) {
            if (v->i >= v->n || v->s[v->i] != '"') return fail(v, "expected key");
            if (!string(v)) return FALSE;
            ws(v);
            if (v->i >= v->n || v->s[v->i] != ':') return fail(v, "expected ':'");
            v->i++;
            ws(v);
        }
        if (!value(v)) return FALSE;
        ws(v);
        if (v->i >= v->n) return fail(v, "unexpected end");
        char c = v->s[v->i++];
        if (c == ',') continue;
        if (c == close) { v->depth--; return TRUE; }
        return fail(v, is_object ? "expected ',' or '}'" : "expected ',' or ']'");
    }
}

static gboolean value(V *v) {
    if (v->i >= v->n) return fail(v, "unexpected end");
    char c = v->s[v->i];
    switch (c) {
    case '{': return container(v, '}', TRUE);
    case '[': return container(v, ']', FALSE);
    case '"': return string(v);
    case 't': return literal(v, "true");
    case 'f': return literal(v, "false");
    case 'n': return literal(v, "null");
    default:
        if (c == '-' || g_ascii_isdigit(c)) return number(v);
        return fail(v, "unexpected character");
    }
}

gboolean mp_json_validate(const char *text, gsize len, GError **error) {
    if (!text) {
        g_set_error_literal(error, MP_ERROR, MP_ERROR_JSON, "no JSON text");
        return FALSE;
    }
    if (!g_utf8_validate_len(text, len, NULL)) {
        g_set_error_literal(error, MP_ERROR, MP_ERROR_JSON, "JSON is not valid UTF-8");
        return FALSE;
    }
    V v = { text, len, 0, 0, NULL };
    ws(&v);
    if (v.i == v.n) {
        g_set_error_literal(error, MP_ERROR, MP_ERROR_JSON, "empty JSON");
        return FALSE;
    }
    if (value(&v)) {
        ws(&v);
        if (v.i != v.n) fail(&v, "trailing data");
    }
    if (v.err) {
        g_set_error(error, MP_ERROR, MP_ERROR_JSON, "invalid JSON at byte %" G_GSIZE_FORMAT ": %s", v.i, v.err);
        return FALSE;
    }
    return TRUE;
}

JsonNode *mp_json_parse(const char *text, gssize len, GError **error) {
    gsize n = len < 0 ? (text ? strlen(text) : 0) : (gsize)len;
    if (!mp_json_validate(text, n, error)) return NULL;
    g_autoptr(JsonParser) p = json_parser_new_immutable();
    GError *e = NULL;
    if (!json_parser_load_from_data(p, text, (gssize)n, &e)) {
        g_set_error(error, MP_ERROR, MP_ERROR_JSON, "invalid JSON: %s", e->message);
        g_error_free(e);
        return NULL;
    }
    JsonNode *root = json_parser_get_root(p);
    if (!root) { /* cannot happen after validation, kept as a guard */
        g_set_error_literal(error, MP_ERROR, MP_ERROR_JSON, "empty JSON");
        return NULL;
    }
    return json_node_ref(root);
}

char *mp_read_text(const char *path, GError **error) {
    GStatBuf st;
    if (g_stat(path, &st) != 0) {
        g_set_error(error, MP_ERROR, MP_ERROR_NOT_FOUND, "cannot read %s", path);
        return NULL;
    }
    if (st.st_size < 0 || (guint64)st.st_size > MP_MAX_FILE_BYTES) {
        g_set_error(error, MP_ERROR, MP_ERROR_IO, "%s is larger than %u bytes", path, MP_MAX_FILE_BYTES);
        return NULL;
    }
    char *data = NULL;
    gsize n = 0;
    if (!g_file_get_contents(path, &data, &n, NULL)) {
        g_set_error(error, MP_ERROR, MP_ERROR_NOT_FOUND, "cannot read %s", path);
        return NULL;
    }
    if (n > MP_MAX_FILE_BYTES || !g_utf8_validate_len(data, n, NULL)) {
        g_free(data);
        g_set_error(error, MP_ERROR, MP_ERROR_IO, "%s is not UTF-8 text", path);
        return NULL;
    }
    return data;
}
