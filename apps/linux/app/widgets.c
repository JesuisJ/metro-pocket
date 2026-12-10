/* Concept D building blocks: cards, chips, badges, pixel icons, Mochi, simulated track (cairo + Pango). */
#include "app.h"

#include <math.h>

static void rgb(cairo_t *cr, const char *token) {
    guint32 c = mp_color(token);
    cairo_set_source_rgb(cr, ((c >> 16) & 0xFF) / 255.0, ((c >> 8) & 0xFF) / 255.0, (c & 0xFF) / 255.0);
}

void w_set_label(GtkWidget *w, const char *label) {
    gtk_accessible_update_property(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_PROPERTY_LABEL, label, -1);
}

GtkWidget *w_label(const char *text, const char *css_class) {
    GtkWidget *l = gtk_label_new(text);
    gtk_label_set_wrap(GTK_LABEL(l), TRUE);
    gtk_label_set_wrap_mode(GTK_LABEL(l), PANGO_WRAP_WORD_CHAR);
    gtk_label_set_xalign(GTK_LABEL(l), 0);
    if (css_class) gtk_widget_add_css_class(l, css_class);
    return l;
}

GtkWidget *w_markup(const char *markup, const char *css_class) {
    GtkWidget *l = w_label(NULL, css_class);
    gtk_label_set_markup(GTK_LABEL(l), markup);
    return l;
}

GtkWidget *w_box(GtkOrientation o, int spacing, const char *css_class) {
    GtkWidget *b = gtk_box_new(o, spacing);
    if (css_class) gtk_widget_add_css_class(b, css_class);
    return b;
}

GtkWidget *w_card(const char *name) {
    GtkWidget *c = w_box(GTK_ORIENTATION_VERTICAL, 0, "card");
    if (name) gtk_widget_set_name(c, name);
    return c;
}

GtkWidget *w_card_title(const char *text) {
    GtkWidget *l = w_label(text, "card-title");
    gtk_accessible_update_property(GTK_ACCESSIBLE(l), GTK_ACCESSIBLE_PROPERTY_LEVEL, 2, -1);
    return l;
}

GtkWidget *w_note(const char *text, const char *name) {
    GtkWidget *l = w_label(text, "note");
    if (name) gtk_widget_set_name(l, name);
    return l;
}

GtkWidget *w_alert(const char *text, const char *name) {
    GtkWidget *b = w_box(GTK_ORIENTATION_HORIZONTAL, 0, "alert-note");
    GtkWidget *l = w_label(text, NULL);
    /* wrapped labels ask for their whole text width: cap the natural width so a long note never widens the LCD
       device column (it still fills whatever width it gets) */
    gtk_label_set_max_width_chars(GTK_LABEL(l), 28);
    gtk_widget_set_hexpand(l, TRUE);
    gtk_box_append(GTK_BOX(b), l);
    gtk_widget_set_name(b, name ? name : "alert-note");
    return b;
}

GtkWidget *w_stat(const char *label, const char *value_markup) {
    GtkWidget *b = w_box(GTK_ORIENTATION_VERTICAL, 0, "stat");
    gtk_box_append(GTK_BOX(b), w_label(label, "stat-label"));
    gtk_box_append(GTK_BOX(b), w_markup(value_markup, "stat-value"));
    gtk_widget_set_hexpand(b, TRUE);
    return b;
}

char *time_markup(gint64 t, gint64 now, int px, gboolean bold, gboolean strike) {
    g_autofree char *hm = mp_time_hm(t);
    /* Pango sizes are in 1024ths of a point; 1 px = 0.75 pt at 96 dpi. */
    int size = px * 768;
    g_autofree char *main = g_strdup_printf("<span size=\"%d\" weight=\"%s\">%s%s%s</span>", size, bold ? "bold" : "normal",
                                            strike ? "<s>" : "", hm, strike ? "</s>" : "");
    if (!mp_is_next_day(t, now)) return g_steal_pointer(&main);
    int small = (int)(MAX(9.0, px * 0.55) * 768);
    return g_strdup_printf("%s<span size=\"%d\" weight=\"bold\" rise=\"%d\">+1</span>", main, small, (int)(px * 0.45 * 768));
}

/* ---------------------------------------------------------------- pixel canvas */

typedef struct {
    const MpCell *cells;
    guint n;
    int ox, oy, gw, gh;
    const char *ink_color[3]; /* outline, shade, fill */
    /* Mochi animation */
    const App *app;
    MpMochi state;
    gboolean mochi;
    int frame;
} Pixels;

static const char *ink_token(const Pixels *p, MpInk ink) {
    return ink == MP_INK_OUTLINE ? p->ink_color[0] : ink == MP_INK_SHADE ? p->ink_color[1] : p->ink_color[2];
}

static void draw_pixels(GtkDrawingArea *area, cairo_t *cr, int w, int h, gpointer data) {
    (void)area;
    Pixels *p = data;
    const MpCell *cells = p->cells;
    guint n = p->n;
    if (p->mochi) cells = mp_mochi_cells(p->state, p->frame, &n);
    /* Squares snapped to whole pixels: crisp edges, no blurry scaling. */
    double cell = MAX(1.0, floor(MIN((double)w / p->gw, (double)h / p->gh)));
    double ox = floor((w - cell * p->gw) / 2), oy = floor((h - cell * p->gh) / 2);
    const MpInk order[] = { MP_INK_FILL, MP_INK_SHADE, MP_INK_OUTLINE };
    for (int k = 0; k < 3; k++) {
        const char *tok = ink_token(p, order[k]);
        if (!tok) continue;
        rgb(cr, tok);
        for (guint i = 0; i < n; i++)
            if (cells[i].ink == order[k]) cairo_rectangle(cr, ox + (cells[i].x - p->ox) * cell, oy + (cells[i].y - p->oy) * cell, cell, cell);
        cairo_fill(cr);
    }
}

static gboolean mochi_tick(GtkWidget *w, GdkFrameClock *clock, gpointer data) {
    (void)clock;
    Pixels *p = data;
    int f = mp_mochi_frame(mp_real_now(), mp_mochi_frame_period(p->state));
    if (f != p->frame) {
        p->frame = f;
        gtk_widget_queue_draw(w);
    }
    return G_SOURCE_CONTINUE;
}

GtkWidget *w_icon(const char *name, int size, const char *color_token) {
    Pixels *p = g_new0(Pixels, 1);
    p->cells = mp_icon_cells(name, &p->n);
    p->gw = p->gh = 7;
    p->ink_color[0] = color_token ? color_token : "pixelPrimary";
    GtkWidget *d = gtk_drawing_area_new();
    gtk_drawing_area_set_content_width(GTK_DRAWING_AREA(d), size);
    gtk_drawing_area_set_content_height(GTK_DRAWING_AREA(d), size);
    gtk_drawing_area_set_draw_func(GTK_DRAWING_AREA(d), draw_pixels, p, g_free);
    gtk_widget_set_valign(d, GTK_ALIGN_CENTER);
    gtk_widget_set_halign(d, GTK_ALIGN_CENTER);
    gtk_accessible_update_state(GTK_ACCESSIBLE(d), GTK_ACCESSIBLE_STATE_HIDDEN, TRUE, -1); /* decorative */
    return d;
}

/** Mochi with its 2-frame animation (period from the shared tokens). Static first frame when animations are off. */
GtkWidget *w_mochi(const App *a, MpMochi s, int width, const char *label) {
    Pixels *p = g_new0(Pixels, 1);
    p->mochi = TRUE;
    p->state = s;
    p->app = a;
    p->ox = MP_VB_MIN_X;
    p->oy = MP_VB_MIN_Y;
    p->gw = MP_VB_WIDTH;
    p->gh = MP_VB_HEIGHT;
    /* Prototype: on the LCD the body is lcd-hi with lcd-2 shading, outline pixel primary. */
    p->ink_color[0] = "pixelPrimary";
    p->ink_color[1] = "lcdSecondary";
    p->ink_color[2] = "lcdHighlight";
    gboolean anim = app_animations(a);
    p->frame = anim ? mp_mochi_frame(mp_real_now(), mp_mochi_frame_period(s)) : 0;
    GtkWidget *d = gtk_drawing_area_new();
    gtk_drawing_area_set_content_width(GTK_DRAWING_AREA(d), width);
    gtk_drawing_area_set_content_height(GTK_DRAWING_AREA(d), width * MP_VB_HEIGHT / MP_VB_WIDTH);
    gtk_drawing_area_set_draw_func(GTK_DRAWING_AREA(d), draw_pixels, p, g_free);
    gtk_widget_set_valign(d, GTK_ALIGN_CENTER);
    g_autofree char *name = g_strdup_printf("mochi-%s", mp_mochi_raw(s));
    gtk_widget_set_name(d, name);
    gtk_accessible_update_property(GTK_ACCESSIBLE(d), GTK_ACCESSIBLE_PROPERTY_LABEL, label, -1);
    if (anim) gtk_widget_add_tick_callback(d, mochi_tick, p, NULL);
    return d;
}

static void draw_tail(GtkDrawingArea *area, cairo_t *cr, int w, int h, gpointer data) {
    (void)area;
    gboolean left = GPOINTER_TO_INT(data);
    rgb(cr, "lcdHighlight");
    if (left) { cairo_move_to(cr, w, 0); cairo_line_to(cr, 0, h / 2.0); cairo_line_to(cr, w, h); }
    else { cairo_move_to(cr, 0, h); cairo_line_to(cr, w / 2.0, 0); cairo_line_to(cr, w, h); }
    cairo_close_path(cr);
    cairo_fill(cr);
}

/** Speech-bubble tail: pointing left (row layout) or up (column layout). */
GtkWidget *w_tail(gboolean left) {
    GtkWidget *d = gtk_drawing_area_new();
    gtk_drawing_area_set_content_width(GTK_DRAWING_AREA(d), left ? 8 : 12);
    gtk_drawing_area_set_content_height(GTK_DRAWING_AREA(d), left ? 12 : 8);
    gtk_drawing_area_set_draw_func(GTK_DRAWING_AREA(d), draw_tail, GINT_TO_POINTER(left), NULL);
    gtk_widget_set_valign(d, GTK_ALIGN_CENTER);
    gtk_widget_set_halign(d, GTK_ALIGN_CENTER);
    gtk_accessible_update_state(GTK_ACCESSIBLE(d), GTK_ACCESSIBLE_STATE_HIDDEN, TRUE, -1);
    return d;
}

/** Line chip: M6 dark on LCD green, RER on pixel secondary with paper text. */
GtkWidget *w_chip(const char *line) {
    gboolean rer = g_ascii_strncasecmp(line, "RER", 3) == 0;
    GtkWidget *l = gtk_label_new(line);
    gtk_widget_add_css_class(l, rer ? "chip-rer" : "chip");
    gtk_widget_set_valign(l, GTK_ALIGN_CENTER);
    gtk_widget_set_halign(l, GTK_ALIGN_START);
    return l;
}

/** Catch badge: shape + text, never colour alone. */
GtkWidget *w_badge(MpCatch c, const MpL10n *l) {
    GtkWidget *b = gtk_label_new(mp_l10n_catch(l, c));
    gtk_widget_add_css_class(b, c == MP_CATCH_CATCHABLE ? "badge-ok" : c == MP_CATCH_TIGHT ? "badge-tight" : "badge-late");
    gtk_widget_set_name(b, "catch-badge");
    gtk_widget_set_valign(b, GTK_ALIGN_CENTER);
    return b;
}

/** DEMO chip. Always visible for Mock data. */
GtkWidget *w_demo_chip(const MpL10n *l) {
    GtkWidget *d = gtk_label_new(mp_t(l, "demo"));
    gtk_widget_add_css_class(d, "demo-chip");
    gtk_widget_set_name(d, "demo-badge");
    gtk_widget_set_valign(d, GTK_ALIGN_CENTER);
    w_set_label(d, mp_t(l, "demoData"));
    return d;
}

GtkWidget *w_button(const char *text, const char *name, const char *css_class, GCallback cb, gpointer data) {
    GtkWidget *b = gtk_button_new_with_label(text);
    GtkWidget *child = gtk_button_get_child(GTK_BUTTON(b));
    if (GTK_IS_LABEL(child)) gtk_label_set_wrap(GTK_LABEL(child), TRUE);
    if (css_class) gtk_widget_add_css_class(b, css_class);
    if (name) gtk_widget_set_name(b, name);
    if (cb) g_signal_connect(b, "clicked", cb, data);
    return b;
}

/** Origin → Home row. */
GtkWidget *w_origin_row(const char *origin, const char *dest) {
    GtkWidget *r = w_box(GTK_ORIENTATION_HORIZONTAL, 6, "origin-row");
    gtk_box_append(GTK_BOX(r), w_icon("pin", 18, NULL));
    GtkWidget *o = w_label(origin, "place");
    gtk_widget_set_name(o, "origin-label");
    gtk_box_append(GTK_BOX(r), o);
    GtkWidget *arrow = w_label("→", "place-arrow");
    gtk_accessible_update_state(GTK_ACCESSIBLE(arrow), GTK_ACCESSIBLE_STATE_HIDDEN, TRUE, -1);
    gtk_box_append(GTK_BOX(r), arrow);
    gtk_box_append(GTK_BOX(r), w_label(dest, "place"));
    return r;
}

/* ---------------------------------------------------------------- simulated track */

typedef struct {
    char **stops;
    guint n;
    int index, in_minutes;
    gboolean animated;
    int step;
} Track;

static void track_free(gpointer p) {
    Track *t = p;
    g_strfreev(t->stops);
    g_free(t);
}

static double track_pos(const Track *t, double i) { return 0.10 + i * 0.266 * (3.0 / MAX(1, (int)t->n - 1)); }

static void draw_track(GtkDrawingArea *area, cairo_t *cr, int w, int h, gpointer data) {
    Track *t = data;
    (void)h;
    /* dashed rail */
    rgb(cr, "pixelPrimary");
    cairo_set_line_width(cr, 3);
    double dash[] = { 3, 3 };
    cairo_set_dash(cr, dash, 2, 0);
    cairo_move_to(cr, w * 0.06, 23.5);
    cairo_line_to(cr, w * 0.94, 23.5);
    cairo_stroke(cr);
    cairo_set_dash(cr, NULL, 0, 0);
    /* stops: filled square = the boarding stop */
    PangoLayout *lay = gtk_widget_create_pango_layout(GTK_WIDGET(area), NULL);
    for (guint i = 0; i < t->n; i++) {
        double cx = round(w * track_pos(t, i));
        if ((int)i == t->index) {
            rgb(cr, "pixelPrimary");
            cairo_rectangle(cr, cx - 6, 18, 12, 12);
            cairo_fill(cr);
        } else {
            rgb(cr, "lcd");
            cairo_rectangle(cr, cx - 6, 18, 12, 12);
            cairo_fill(cr);
            rgb(cr, "pixelPrimary");
            cairo_set_line_width(cr, 3);
            cairo_rectangle(cr, cx - 4.5, 19.5, 9, 9);
            cairo_stroke(cr);
        }
        g_autofree char *m = g_markup_printf_escaped("<span size=\"%d\" weight=\"%s\">%s</span>", 10 * 768,
                                                    (int)i == t->index ? "bold" : "normal", t->stops[i]);
        pango_layout_set_markup(lay, m, -1);
        int tw, th;
        pango_layout_get_pixel_size(lay, &tw, &th);
        rgb(cr, "pixelPrimary");
        cairo_move_to(cr, cx - tw / 2.0, 33);
        pango_cairo_show_layout(cr, lay);
    }
    g_object_unref(lay);
    /* train: position SIMULATED from the minutes left (2 min between stops, mock assumption) */
    if (t->in_minutes != MP_NONE) {
        double from = MAX(0.0, t->index - t->in_minutes / 2.0), to = t->index;
        double phase = t->animated ? (t->step % 24) / 24.0 : 1.0;
        double x = round(w * track_pos(t, from + (to - from) * floor(phase * 24) / 24));
        rgb(cr, "lcd");
        cairo_rectangle(cr, x - 10, 2, 20, 20);
        cairo_fill(cr);
        guint n;
        const MpCell *c = mp_icon_cells("metro", &n);
        rgb(cr, "pixelPrimary");
        for (guint i = 0; i < n; i++) cairo_rectangle(cr, x - 9 + c[i].x * 2.5, 3 + c[i].y * 2.5, 2.5, 2.5);
        cairo_fill(cr);
    }
}

static gboolean track_tick(GtkWidget *w, GdkFrameClock *clock, gpointer data) {
    (void)clock;
    Track *t = data;
    int s = mp_anim_step(mp_real_now(), 250); /* 24 steps of 250 ms = 6 s cycle, like the prototype */
    if (s != t->step) {
        t->step = s;
        gtk_widget_queue_draw(w);
    }
    return G_SOURCE_CONTINUE;
}

/** Pixel track. The train position is SIMULATED (Mock only) and always labelled as such. */
GtkWidget *w_track(const App *a, char **stops, guint n, int index, int in_minutes, const char *label) {
    Track *t = g_new0(Track, 1);
    t->stops = g_strdupv(stops);
    t->n = n;
    t->index = index;
    t->in_minutes = in_minutes;
    t->animated = in_minutes != MP_NONE && app_animations(a);
    t->step = t->animated ? mp_anim_step(mp_real_now(), 250) : 0;
    GtkWidget *d = gtk_drawing_area_new();
    gtk_drawing_area_set_content_height(GTK_DRAWING_AREA(d), 54);
    gtk_widget_set_hexpand(d, TRUE);
    gtk_drawing_area_set_draw_func(GTK_DRAWING_AREA(d), draw_track, t, track_free);
    gtk_widget_add_css_class(d, "track");
    gtk_widget_set_name(d, "track");
    w_set_label(d, label);
    if (t->animated) gtk_widget_add_tick_callback(d, track_tick, t, NULL);
    return d;
}
