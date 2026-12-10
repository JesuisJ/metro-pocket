/*
 * Test-only log (MP_TEST_LOG=<file>): screen, layout, language, Mochi state, countdown and the bounds of
 * named widgets, so scripts can click and check without OCR. Never writes addresses, stations or other
 * text the user typed — at most whether an address is set.
 */
#include "app.h"

#include <stdio.h>

void tlog(App *a, const char *key, const char *fmt, ...) {
    if (!a->test_log) return;
    FILE *f = fopen(a->test_log, "a");
    if (!f) return;
    va_list ap;
    va_start(ap, fmt);
    fprintf(f, "%s=", key);
    vfprintf(f, fmt, ap);
    fputc('\n', f);
    va_end(ap);
    fclose(f);
}

void tlog_state(App *a) {
    if (!a->test_log) return;
    MpHomeStatus st;
    app_status(a, &st);
    MpL10n l = app_l(a);
    MpCountdown cd;
    mp_countdown_of(&st, &l, &cd);
    static const char *layouts[] = { "narrow", "regular", "wide" };
    tlog(a, "state", "screen=%s layout=%s lang=%s scenario=%s mochi=%s countdown=%s paused=%d width=%d", screen_key(a->screen),
         layouts[a->layout], mp_lang_code(a->settings.language), a->scenario->id, mp_mochi_raw(st.mochi), cd.big,
         mp_demo_clock_is_paused(&a->clock), gtk_widget_get_width(a->window));
    mp_countdown_clear(&cd);
}

/* Widgets with a name set by the app (not the default "GtkBox" style names).
 * Line format: w=<name>=x,y,width,height,<1 if inside the scrolled content, 0 for the fixed top bar / bottom tabs> */
static void walk(App *a, GtkWidget *w, GtkWidget *root, gboolean scrolled) {
    const char *name = gtk_widget_get_name(w);
    if (name && g_ascii_islower(name[0]) && gtk_widget_get_mapped(w)) {
        graphene_rect_t r;
        if (gtk_widget_compute_bounds(w, root, &r))
            tlog(a, "w", "%s=%d,%d,%d,%d,%d", name, (int)r.origin.x, (int)r.origin.y, (int)r.size.width, (int)r.size.height,
                 scrolled);
    }
    gboolean inner = scrolled || w == a->scroller;
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) walk(a, c, root, inner);
}

/* Positions are written after a frame has been laid out and painted, never on a timer: on a slow machine
 * (or under Valgrind) a timer could fire before the first layout and log wrong positions. */
static void after_paint(GdkFrameClock *clock, gpointer data) {
    (void)clock;
    App *a = data;
    if (!a->log_pending || !a->window || gtk_widget_get_width(a->window) <= 0) return;
    a->log_pending = FALSE;
    tlog(a, "widgets", "begin screen=%s", screen_key(a->screen));
    walk(a, a->window, a->window, FALSE);
    tlog(a, "widgets", "end");
}

static gboolean retry_later(gpointer data) {
    App *a = data;
    a->log_widgets_id = 0;
    tlog_widgets_later(a);
    return G_SOURCE_REMOVE;
}

void tlog_widgets_later(App *a) {
    if (!a->test_log || !a->window) return;
    a->log_pending = TRUE;
    GdkFrameClock *fc = gtk_widget_get_realized(a->window) ? gtk_widget_get_frame_clock(a->window) : NULL;
    if (!fc) { /* window not shown yet */
        if (!a->log_widgets_id) a->log_widgets_id = g_timeout_add(100, retry_later, a);
        return;
    }
    if (fc != a->paint_clock) {
        tlog_widgets_stop(a);
        a->paint_clock = g_object_ref(fc);
        a->paint_handler = g_signal_connect(fc, "after-paint", G_CALLBACK(after_paint), a);
    }
    gtk_widget_queue_draw(a->window); /* make sure a frame comes */
}

void tlog_widgets_stop(App *a) {
    g_clear_handle_id(&a->log_widgets_id, g_source_remove);
    if (a->paint_clock) {
        g_clear_signal_handler(&a->paint_handler, a->paint_clock);
        g_clear_object(&a->paint_clock);
    }
}
