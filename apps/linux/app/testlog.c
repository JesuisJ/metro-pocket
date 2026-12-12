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

/* Accessibility audit (TASK 011-E): every mapped, non-hidden control a user can operate must have an accessible name
 * — an explicit non-empty label property, a labelled-by relation, or visible label text inside it (what GTK reads
 * out for a button with a text child). Line format: a11y=<role>|<widget name, or type if unnamed>|<1 named, 0 not>.
 * Uses only GTK's own test API (gtk_test_accessible_*) with its test backend, GTK_A11Y=test: the properties an
 * AT-SPI bus would publish, read without a bus or a screen reader. Without GTK_A11Y=test there is no accessibility
 * context to read here (the container has no AT-SPI bus), so the audit writes nothing. */
static gboolean is_control(GtkAccessibleRole r) {
    switch (r) {
    case GTK_ACCESSIBLE_ROLE_BUTTON: case GTK_ACCESSIBLE_ROLE_TOGGLE_BUTTON: case GTK_ACCESSIBLE_ROLE_CHECKBOX:
    case GTK_ACCESSIBLE_ROLE_SWITCH: case GTK_ACCESSIBLE_ROLE_RADIO: case GTK_ACCESSIBLE_ROLE_TEXT_BOX:
    case GTK_ACCESSIBLE_ROLE_SEARCH_BOX: case GTK_ACCESSIBLE_ROLE_COMBO_BOX: case GTK_ACCESSIBLE_ROLE_LINK:
    case GTK_ACCESSIBLE_ROLE_SPIN_BUTTON: case GTK_ACCESSIBLE_ROLE_SLIDER: case GTK_ACCESSIBLE_ROLE_TAB:
    case GTK_ACCESSIBLE_ROLE_MENU_ITEM:
        return TRUE;
    default:
        return FALSE;
    }
}
static gboolean has_label_text(GtkWidget *w) {
    if (GTK_IS_LABEL(w) && gtk_widget_get_visible(w)) {
        const char *t = gtk_label_get_text(GTK_LABEL(w));
        if (t && *t) return TRUE;
    }
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c))
        if (has_label_text(c)) return TRUE;
    return FALSE;
}
static gboolean has_name(GtkWidget *w) {
    GtkAccessible *acc = GTK_ACCESSIBLE(w);
    if (gtk_test_accessible_has_property(acc, GTK_ACCESSIBLE_PROPERTY_LABEL)) {
        char *diff = gtk_test_accessible_check_property(acc, GTK_ACCESSIBLE_PROPERTY_LABEL, "");
        gboolean nonempty = diff != NULL;   /* NULL = the label equals "" */
        g_free(diff);
        if (nonempty) return TRUE;
    }
    if (gtk_test_accessible_has_relation(acc, GTK_ACCESSIBLE_RELATION_LABELLED_BY)) return TRUE;
    return has_label_text(w);
}
static void audit(App *a, GtkWidget *w) {
    if (!gtk_widget_get_mapped(w)) return;
    GtkAccessible *acc = GTK_ACCESSIBLE(w);
    if (gtk_test_accessible_has_state(acc, GTK_ACCESSIBLE_STATE_HIDDEN)) {
        char *diff = gtk_test_accessible_check_state(acc, GTK_ACCESSIBLE_STATE_HIDDEN, TRUE);
        gboolean hidden = diff == NULL;
        g_free(diff);
        if (hidden) return;   /* hidden from assistive technologies, with everything inside it */
    }
    GtkAccessibleRole role = gtk_accessible_get_accessible_role(acc);
    if (is_control(role)) {
        const char *name = gtk_widget_get_name(w);
        GEnumClass *ec = g_type_class_ref(GTK_TYPE_ACCESSIBLE_ROLE);
        GEnumValue *ev = g_enum_get_value(ec, role);
        tlog(a, "a11y", "%s|%s|%d", ev ? ev->value_nick : "?", name && g_ascii_islower(name[0]) ? name : G_OBJECT_TYPE_NAME(w),
             has_name(w));
        g_type_class_unref(ec);
        return;   /* a control's own children (its label, an icon) are not separate controls */
    }
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) audit(a, c);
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
    if (g_strcmp0(g_getenv("GTK_A11Y"), "test") == 0) audit(a, a->window);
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

/* Pointer diagnostics (TASK 011-E), capture phase on the window, so they are seen before any button:
 *   press= / release=   the window's click gesture, with the named widget under the pointer
 *   raw=down / raw=up   the GDK button events themselves
 *   gesture=cancel / gesture=unpaired-release   GTK cancelled the click between press and release
 * A lost test click showed raw=down, raw=up and gesture=cancel but no release=: the app received the whole click
 * and GTK dropped it, so a test can tell an input problem from an app that ignored a click. */
static const char *named_ancestor(GtkWidget *w) {
    for (; w; w = gtk_widget_get_parent(w)) {
        const char *n = gtk_widget_get_name(w);
        if (n && g_ascii_islower(n[0])) return n;
    }
    return "-";
}
static void on_press(GtkGestureClick *g, int n, double x, double y, gpointer data) {
    App *a = data;
    GtkWidget *w = gtk_widget_pick(a->window, x, y, GTK_PICK_DEFAULT);
    tlog(a, "press", "%d,%d %s n=%d", (int)x, (int)y, named_ancestor(w), n);
    (void)g;
}
static void on_release(GtkGestureClick *g, int n, double x, double y, gpointer data) {
    (void)n; (void)g;
    App *a = data;
    GtkWidget *w = gtk_widget_pick(a->window, x, y, GTK_PICK_DEFAULT);
    tlog(a, "release", "%d,%d %s", (int)x, (int)y, named_ancestor(w));
}
static gboolean on_raw(GtkEventControllerLegacy *c, GdkEvent *e, gpointer data) {
    (void)c;
    App *a = data;
    GdkEventType t = gdk_event_get_event_type(e);
    if (t == GDK_BUTTON_PRESS || t == GDK_BUTTON_RELEASE) {
        double x = 0, y = 0;
        gdk_event_get_position(e, &x, &y);
        tlog(a, "raw", "%s %d,%d t=%u", t == GDK_BUTTON_PRESS ? "down" : "up", (int)x, (int)y, gdk_event_get_time(e));
    } else if (t == GDK_GRAB_BROKEN) {
        tlog(a, "raw", "grab-broken");
    }
    return FALSE;
}
static void on_cancel(GtkGesture *g, GdkEventSequence *seq, gpointer data) { (void)g; (void)seq; tlog(data, "gesture", "cancel"); }
static void on_unpaired(GtkGestureClick *g, double x, double y, guint b, GdkEventSequence *seq, gpointer data) {
    (void)g; (void)b; (void)seq; tlog(data, "gesture", "unpaired-release %d,%d", (int)x, (int)y);
}
/* hover=<named widget under the pointer>, written when it changes: the app has processed the pointer motion and
 * knows which widget a press would go to. Tests press only after this line names their target. */
static void on_motion(GtkEventControllerMotion *m, double x, double y, gpointer data) {
    (void)m;
    App *a = data;
    if (!a->window) return;
    GString *chain = g_string_new("|");   /* every named widget from the one under the pointer up to the window */
    for (GtkWidget *w = gtk_widget_pick(a->window, x, y, GTK_PICK_DEFAULT); w; w = gtk_widget_get_parent(w)) {
        const char *n = gtk_widget_get_name(w);
        if (n && g_ascii_islower(n[0])) g_string_append_printf(chain, "%s|", n);
    }
    if (g_strcmp0(chain->str, a->hover) == 0) { g_string_free(chain, TRUE); return; }
    g_free(a->hover);
    a->hover = g_string_free(chain, FALSE);
    tlog(a, "hover", "%s", a->hover);
}
void tlog_watch_pointer(App *a) {
    if (!a->test_log || !a->window) return;
    GtkEventController *mo = gtk_event_controller_motion_new();
    gtk_event_controller_set_propagation_phase(mo, GTK_PHASE_CAPTURE);
    g_signal_connect(mo, "motion", G_CALLBACK(on_motion), a);
    g_signal_connect(mo, "enter", G_CALLBACK(on_motion), a);
    gtk_widget_add_controller(a->window, mo);
    GtkEventController *raw = gtk_event_controller_legacy_new();
    gtk_event_controller_set_propagation_phase(raw, GTK_PHASE_CAPTURE);
    g_signal_connect(raw, "event", G_CALLBACK(on_raw), a);
    gtk_widget_add_controller(a->window, raw);
    GtkGesture *g = gtk_gesture_click_new();
    g_signal_connect(g, "cancel", G_CALLBACK(on_cancel), a);
    g_signal_connect(g, "unpaired-release", G_CALLBACK(on_unpaired), a);
    gtk_event_controller_set_propagation_phase(GTK_EVENT_CONTROLLER(g), GTK_PHASE_CAPTURE);
    g_signal_connect(g, "pressed", G_CALLBACK(on_press), a);
    g_signal_connect(g, "released", G_CALLBACK(on_release), a);
    gtk_widget_add_controller(a->window, GTK_EVENT_CONTROLLER(g));
}
