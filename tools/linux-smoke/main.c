/*
 * Métro Pocket — Linux GTK4 smoke app (TASK 009-B). NOT the Métro Pocket MVP.
 * Proves on real Linux: a native GTK4 window, text, a button, text input with French accents,
 * and a small animation. Concept D colours only for a familiar look.
 *
 * Privacy: by default the app prints nothing about what is typed. Only when MP_SMOKE_LOG is set
 * (the automated test sets it and types fictional text) it writes click counts and the field text
 * to that file, so the test can check what arrived.
 */
#include <gtk/gtk.h>

typedef struct {
    GtkWidget *count_label;
    GtkWidget *entry;
    GtkWidget *echo;
    GtkWidget *area;
    int clicks;
    double phase;
    gint64 start_us;
    FILE *log;
} Smoke;

static void log_line(Smoke *s, const char *key, const char *value) {
    if (!s->log) return;
    fprintf(s->log, "%s=%s\n", key, value);
    fflush(s->log);
}

/* Test mode only: where are the button and the text field on the X screen (so xdotool clicks them like a mouse). */
static void log_bounds(Smoke *s, const char *key, GtkWidget *w) {
    GtkNative *native = gtk_widget_get_native(w);
    graphene_rect_t r;
    if (!native || !gtk_widget_compute_bounds(w, GTK_WIDGET(native), &r)) return;
    double sx = 0, sy = 0;
    gtk_native_get_surface_transform(native, &sx, &sy);
    char v[96];
    g_snprintf(v, sizeof v, "%d,%d,%d,%d", (int)(r.origin.x + sx), (int)(r.origin.y + sy), (int)r.size.width, (int)r.size.height);
    log_line(s, key, v);
}

static GtkWidget *g_button, *g_quit;

static gboolean log_layout(gpointer data) {
    Smoke *s = data;
    log_bounds(s, "button", g_button);
    log_bounds(s, "field", s->entry);
    log_bounds(s, "quit", g_quit);
    log_line(s, "ready", "1");
    return G_SOURCE_REMOVE;
}

static void on_click(GtkButton *button, gpointer data) {
    (void)button;
    Smoke *s = data;
    s->clicks++;
    char text[64];
    g_snprintf(text, sizeof text, "Clics / Clicks : %d", s->clicks);
    gtk_label_set_text(GTK_LABEL(s->count_label), text);
    char n[16];
    g_snprintf(n, sizeof n, "%d", s->clicks);
    log_line(s, "clicks", n);
}

static void on_text(GtkEditable *editable, gpointer data) {
    Smoke *s = data;
    const char *t = gtk_editable_get_text(editable);
    char *msg = g_strdup_printf("%ld caractère(s) / character(s)", g_utf8_strlen(t, -1));
    gtk_label_set_text(GTK_LABEL(s->echo), msg);
    g_free(msg);
    log_line(s, "entry", t);
}

/* A pixel "train" square moving across an LCD-green strip. */
static void draw(GtkDrawingArea *area, cairo_t *cr, int w, int h, gpointer data) {
    (void)area;
    Smoke *s = data;
    cairo_set_source_rgb(cr, 0xb8 / 255.0, 0xc9 / 255.0, 0x9a / 255.0); /* lcd */
    cairo_paint(cr);
    cairo_set_source_rgb(cr, 0x2a / 255.0, 0x3b / 255.0, 0x29 / 255.0); /* pixel primary */
    int cell = h / 4 > 4 ? h / 4 : 4;
    double x = s->phase * (w - 2 * cell);
    for (int i = 0; i < w; i += cell * 2) cairo_rectangle(cr, i, h - cell / 2 - 2, cell, 2);
    cairo_rectangle(cr, (int)(x / cell) * cell, h / 2 - cell, 2 * cell, 2 * cell);
    cairo_fill(cr);
}

static gboolean tick(GtkWidget *widget, GdkFrameClock *clock, gpointer data) {
    Smoke *s = data;
    gint64 now = gdk_frame_clock_get_frame_time(clock);
    if (s->start_us == 0) s->start_us = now;
    /* Stepped like the other platforms (pixel look): 8 positions per second, 3 s loop. */
    gint64 step = (now - s->start_us) / 125000;
    s->phase = (double)(step % 24) / 23.0;
    gtk_widget_queue_draw(widget);
    return G_SOURCE_CONTINUE;
}

/* No window manager on the virtual display (no title bar), so the app has its own quit button. */
static void on_quit(GtkButton *button, gpointer data) {
    (void)button;
    g_application_quit(G_APPLICATION(data));
}

static void activate(GtkApplication *app, gpointer data) {
    Smoke *s = data;
    GtkCssProvider *css = gtk_css_provider_new();
    gtk_css_provider_load_from_string(css,
        "window { background: #e4e2d6; }"
        ".title { font-weight: 700; font-size: 20px; color: #2a3b29; }"
        ".lcd { background: #b8c99a; border: 6px solid #5b5a4c; border-radius: 12px; padding: 12px; }"
        "button { min-height: 44px; }");
    gtk_style_context_add_provider_for_display(gdk_display_get_default(), GTK_STYLE_PROVIDER(css),
                                               GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
    g_object_unref(css);

    GtkWidget *win = gtk_application_window_new(app);
    gtk_window_set_title(GTK_WINDOW(win), "Métro Pocket — Linux smoke (GTK4)");
    gtk_window_set_default_size(GTK_WINDOW(win), 420, 560);

    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 12);
    gtk_widget_set_margin_top(box, 20);
    gtk_widget_set_margin_bottom(box, 20);
    gtk_widget_set_margin_start(box, 20);
    gtk_widget_set_margin_end(box, 20);

    GtkWidget *title = gtk_label_new("Métro Pocket — test Linux");
    gtk_widget_add_css_class(title, "title");
    char *ver = g_strdup_printf("GTK %u.%u.%u · GLib %u.%u.%u · Linux natif / native",
                                gtk_get_major_version(), gtk_get_minor_version(), gtk_get_micro_version(),
                                glib_major_version, glib_minor_version, glib_micro_version);
    GtkWidget *info = gtk_label_new(ver);
    g_free(ver);

    GtkWidget *button = gtk_button_new_with_label("Appuyer / Press");
    gtk_widget_set_name(button, "smoke-button");
    s->count_label = gtk_label_new("Clics / Clicks : 0");

    GtkWidget *hint = gtk_label_new("Tape du texte avec accents (é è ê à ç) / Type text with accents:");
    gtk_label_set_wrap(GTK_LABEL(hint), TRUE);
    s->entry = gtk_entry_new();
    gtk_widget_set_name(s->entry, "smoke-entry");
    gtk_entry_set_placeholder_text(GTK_ENTRY(s->entry), "ex. Opéra, Châtelet");
    s->echo = gtk_label_new("0 caractère(s) / character(s)");

    s->area = gtk_drawing_area_new();
    gtk_widget_set_size_request(s->area, -1, 80);
    gtk_widget_add_css_class(s->area, "lcd");
    gtk_drawing_area_set_draw_func(GTK_DRAWING_AREA(s->area), draw, s, NULL);
    gtk_widget_add_tick_callback(s->area, tick, s, NULL);

    g_signal_connect(button, "clicked", G_CALLBACK(on_click), s);
    g_signal_connect(s->entry, "changed", G_CALLBACK(on_text), s);

    gtk_box_append(GTK_BOX(box), title);
    gtk_box_append(GTK_BOX(box), info);
    gtk_box_append(GTK_BOX(box), s->area);
    gtk_box_append(GTK_BOX(box), button);
    gtk_box_append(GTK_BOX(box), s->count_label);
    gtk_box_append(GTK_BOX(box), hint);
    gtk_box_append(GTK_BOX(box), s->entry);
    gtk_box_append(GTK_BOX(box), s->echo);
    GtkWidget *quit = gtk_button_new_with_label("Quitter / Quit");
    g_signal_connect(quit, "clicked", G_CALLBACK(on_quit), app);
    gtk_widget_set_margin_top(quit, 12);
    gtk_box_append(GTK_BOX(box), quit);
    gtk_window_set_child(GTK_WINDOW(win), box);
    gtk_window_present(GTK_WINDOW(win));
    g_button = button;
    g_quit = quit;
    if (s->log) g_timeout_add(700, log_layout, s);
}

int main(int argc, char **argv) {
    Smoke s = {0};
    const char *path = g_getenv("MP_SMOKE_LOG");
    if (path && *path) s.log = fopen(path, "w");
    GtkApplication *app = gtk_application_new("io.github.jesuisj.MetroPocketSmoke", G_APPLICATION_DEFAULT_FLAGS);
    g_signal_connect(app, "activate", G_CALLBACK(activate), &s);
    int status = g_application_run(G_APPLICATION(app), argc, argv);
    g_object_unref(app);
    if (s.log) fclose(s.log);
    return status;
}
