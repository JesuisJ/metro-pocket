/* Home: ① LCD (countdown + Leave by) → ② last ride home → ③ next departure (DESIGN.md order). */
#include "app.h"

static void on_see_route(GtkButton *b, gpointer data) {
    (void)b;
    app_go(data, SCREEN_ROUTE);
}

static GtkWidget *leave_by(const MpHomeStatus *st, const MpL10n *l) {
    if (st->recommended_departure == MP_NO_TIME || st->mochi == MP_MOCHI_MISSED) return w_label(" ", "leave-by");
    g_autofree char *t = time_markup(st->recommended_departure, st->now, 16, TRUE, FALSE);
    g_autofree char *a = g_markup_escape_text(mp_t(l, "leaveBy"), -1);
    g_autofree char *m = g_markup_escape_text(mp_t(l, "margin"), -1);
    g_autofree char *markup = g_strdup_printf("%s %s<span size=\"%d\"> · %s</span>", a, t, 12 * 768, m);
    GtkWidget *w = w_markup(markup, "leave-by");
    gtk_widget_set_name(w, "leave-by");
    return w;
}

/** Cream device → dark bezel → green LCD with Mochi, bubble, countdown and "Leave by". column = desktop style. */
static GtkWidget *lcd_device(App *a, const MpHomeStatus *st, const MpL10n *l, gboolean column) {
    MpCountdown cd;
    mp_countdown_of(st, l, &cd);
    GtkWidget *device = w_box(GTK_ORIENTATION_VERTICAL, 8, "device");
    gtk_widget_set_name(device, "lcd-device");
    GtkWidget *bezel = w_box(GTK_ORIENTATION_VERTICAL, 0, "bezel");
    GtkWidget *overlay = gtk_overlay_new();
    GtkWidget *lcd = w_box(column ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL, 10, "lcd");
    gtk_overlay_set_child(GTK_OVERLAY(overlay), lcd);

    g_autofree char *mlabel = g_strdup_printf("Mochi : %s", mp_l10n_bubble(l, st->mochi));
    GtkWidget *mochi = w_mochi(a, st->mochi, column ? 208 : 112, mlabel);
    gtk_box_append(GTK_BOX(lcd), mochi);

    GtkWidget *col = w_box(GTK_ORIENTATION_VERTICAL, 4, NULL);
    gtk_widget_set_valign(col, GTK_ALIGN_CENTER);
    if (column) gtk_widget_set_halign(col, GTK_ALIGN_CENTER);
    GtkWidget *bubble_row = w_box(column ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL, 0, NULL);
    gtk_box_append(GTK_BOX(bubble_row), w_tail(!column));
    GtkWidget *bubble = w_label(mp_l10n_bubble(l, st->mochi), "bubble");
    gtk_widget_set_name(bubble, "mochi-bubble");
    gtk_box_append(GTK_BOX(bubble_row), bubble);
    if (column) gtk_widget_set_halign(bubble_row, GTK_ALIGN_CENTER);
    gtk_box_append(GTK_BOX(col), bubble_row);

    GtkWidget *label = w_label(cd.label, "countdown-label");
    gtk_widget_set_name(label, "countdown-label");
    gtk_box_append(GTK_BOX(col), label);
    GtkWidget *cdrow = w_box(GTK_ORIENTATION_HORIZONTAL, 6, NULL);
    gtk_widget_set_name(cdrow, "countdown");
    GtkWidget *big = w_label(cd.big, column ? "countdown-desktop" : "countdown-mobile");
    gtk_label_set_wrap(GTK_LABEL(big), FALSE);
    gtk_widget_set_valign(big, GTK_ALIGN_BASELINE_FILL);
    gtk_box_append(GTK_BOX(cdrow), big);
    if (cd.unit[0]) {
        GtkWidget *unit = w_label(cd.unit, "countdown-unit");
        gtk_label_set_wrap(GTK_LABEL(unit), FALSE);
        gtk_widget_set_valign(unit, GTK_ALIGN_BASELINE_FILL);
        gtk_box_append(GTK_BOX(cdrow), unit);
    }
    g_autofree char *cd_a11y = g_strdup_printf("%s %s %s", cd.label, cd.big, cd.unit);
    w_set_label(cdrow, cd_a11y);
    if (column) {
        gtk_widget_set_halign(label, GTK_ALIGN_CENTER);
        gtk_widget_set_halign(cdrow, GTK_ALIGN_CENTER);
    }
    gtk_box_append(GTK_BOX(col), cdrow);
    GtkWidget *lb = leave_by(st, l);
    if (column) gtk_widget_set_halign(lb, GTK_ALIGN_CENTER);
    gtk_box_append(GTK_BOX(col), lb);
    gtk_box_append(GTK_BOX(lcd), col);
    if (column) gtk_widget_set_halign(mochi, GTK_ALIGN_CENTER);

    GtkWidget *demo = gtk_label_new(mp_t(l, "demo"));
    gtk_widget_add_css_class(demo, "lcd-demo");
    gtk_widget_set_name(demo, "lcd-demo");
    w_set_label(demo, mp_t(l, "demoData"));
    gtk_widget_set_halign(demo, GTK_ALIGN_END);
    gtk_widget_set_valign(demo, GTK_ALIGN_START);
    gtk_overlay_add_overlay(GTK_OVERLAY(overlay), demo);
    gtk_box_append(GTK_BOX(bezel), overlay);
    gtk_box_append(GTK_BOX(device), bezel);

    g_autofree char *detail = mp_countdown_detail(st, l);
    if (detail) gtk_box_append(GTK_BOX(device), w_alert(detail, "alert-note"));
    if (st->stale && st->data_age_minutes != MP_NONE) {
        g_autofree char *n = g_strdup_printf("%d", st->data_age_minutes);
        g_autofree char *s = mp_tf(l, "stale", "n", n, NULL);
        gtk_box_append(GTK_BOX(device), w_alert(s, "stale-note"));
    }
    mp_countdown_clear(&cd);
    return device;
}

static GtkWidget *line_chips(const MpJourney *j) {
    GtkWidget *r = w_box(GTK_ORIENTATION_HORIZONTAL, 6, "chips");
    gboolean first = TRUE;
    for (guint i = 0; i < j->n_legs; i++) {
        const MpLeg *leg = &j->legs[i];
        if (!mp_mode_is_transit(leg->mode)) continue;
        if (!first) {
            GtkWidget *sep = gtk_label_new("›");
            gtk_accessible_update_state(GTK_ACCESSIBLE(sep), GTK_ACCESSIBLE_STATE_HIDDEN, TRUE, -1);
            gtk_box_append(GTK_BOX(r), sep);
        }
        gtk_box_append(GTK_BOX(r), w_chip(leg->line ? leg->line : mp_mode_json(leg->mode)));
        first = FALSE;
    }
    return r;
}

/** "Dernier trajet / Last ride home": route start, last boarding, arrival (+1 legend). */
static GtkWidget *last_ride_card(App *a, const MpHomeStatus *st, const MpL10n *l) {
    gboolean gone = st->mochi == MP_MOCHI_MISSED;
    GtkWidget *c = w_card("card-last-ride");
    gtk_box_append(GTK_BOX(c), w_card_title(mp_t(l, "lastRide")));
    gtk_box_append(GTK_BOX(c), w_origin_row(app_origin(a), mp_t(l, "home")));
    const MpJourney *j = st->journey;
    if (j) {
        gtk_box_append(GTK_BOX(c), line_chips(j));
        GtkWidget *row = w_box(GTK_ORIENTATION_HORIZONTAL, 8, "stat-row");
        gtk_box_set_homogeneous(GTK_BOX(row), TRUE);
        g_autofree char *start = time_markup(j->departure, st->now, 20, TRUE, gone);
        gtk_box_append(GTK_BOX(row), w_stat(mp_t(l, "routeStart"), start));
        const MpLeg *board = mp_journey_last_boarding(j);
        if (board) {
            g_autofree char *lbl = mp_tf(l, "lastBoard", "l", board->line ? board->line : "", NULL);
            g_autofree char *t = time_markup(board->departure, st->now, 20, TRUE, gone);
            gtk_box_append(GTK_BOX(row), w_stat(lbl, t));
        }
        g_autofree char *arr = time_markup(j->arrival, st->now, 20, TRUE, gone);
        gtk_box_append(GTK_BOX(row), w_stat(mp_t(l, "arrival"), arr));
        gtk_widget_set_name(row, "last-ride-times");
        gtk_box_append(GTK_BOX(c), row);
        if (mp_status_shows_plus_one(st)) gtk_box_append(GTK_BOX(c), w_note(mp_t(l, "plusOne"), "plus-one-note"));
    } else {
        gtk_box_append(GTK_BOX(c), w_note(mp_t(l, "noData"), "no-data-note"));
    }
    GtkWidget *b = w_button(mp_t(l, "seeRoute"), "see-route", "primary", G_CALLBACK(on_see_route), a);
    gtk_widget_set_margin_top(b, 8);
    gtk_box_append(GTK_BOX(c), b);
    return c;
}

/** "Prochain passage / Next departure" with the separate 2-min catch margin and the SIMULATED track. */
static GtkWidget *next_card(App *a, const MpHomeStatus *st, const MpL10n *l) {
    GtkWidget *c = w_card("card-next");
    gtk_box_append(GTK_BOX(c), w_card_title(mp_t(l, "nextTitle")));
    const MpNextDepartures *d = st->next;
    if (d) {
        GtkWidget *r = w_box(GTK_ORIENTATION_HORIZONTAL, 6, "origin-row");
        gtk_box_append(GTK_BOX(r), w_chip(d->line));
        gtk_box_append(GTK_BOX(r), w_label(d->stop, "place"));
        GtkWidget *arrow = w_label("→", "place-arrow");
        gtk_accessible_update_state(GTK_ACCESSIBLE(arrow), GTK_ACCESSIBLE_STATE_HIDDEN, TRUE, -1);
        gtk_box_append(GTK_BOX(r), arrow);
        gtk_box_append(GTK_BOX(r), w_label(d->direction, "place"));
        gtk_box_append(GTK_BOX(c), r);
    }
    gboolean known = st->mochi != MP_MOCHI_UNKNOWN;
    g_autofree char *sim = g_strdup(mp_t(l, "simPos"));
    if (!known) {
        gtk_box_append(GTK_BOX(c), w_note(mp_t(l, "noData"), "next-unknown"));
    } else if (st->n_upcoming > 0 && d) {
        const MpUpcoming *n = &st->upcoming[0];
        GtkWidget *r = w_box(GTK_ORIENTATION_HORIZONTAL, 8, NULL);
        g_autofree char *num = g_strdup_printf("%d", n->in_minutes);
        g_autofree char *in = mp_tf(l, "inMin", "n", num, NULL);
        GtkWidget *inl = w_label(in, "next-in");
        gtk_label_set_wrap(GTK_LABEL(inl), FALSE);
        gtk_widget_set_name(inl, "next-in");
        gtk_box_append(GTK_BOX(r), inl);
        gtk_box_append(GTK_BOX(r), w_badge(n->catch_status, l));
        gtk_box_append(GTK_BOX(c), r);
        GtkWidget *walk = w_box(GTK_ORIENTATION_HORIZONTAL, 6, "walk-row");
        gtk_box_append(GTK_BOX(walk), w_icon("walk", 20, NULL));
        g_autofree char *wm = g_strdup_printf("%d", d->walk_minutes);
        g_autofree char *wt = mp_tf(l, "walkTo", "n", wm, NULL);
        gtk_box_append(GTK_BOX(walk), w_label(wt, "body"));
        gtk_box_append(GTK_BOX(c), walk);
        if (d->track && d->track_stop_index != MP_NONE) {
            gtk_box_append(GTK_BOX(c), w_track(a, d->track, d->n_track, d->track_stop_index, n->in_minutes, sim));
            gtk_box_append(GTK_BOX(c), w_note(sim, "sim-note"));
        }
        if (st->n_upcoming > 1) {
            const MpUpcoming *n2 = &st->upcoming[1];
            g_autofree char *t = time_markup(n2->time, st->now, 14, FALSE, FALSE);
            g_autofree char *num2 = g_strdup_printf("%d", n2->in_minutes);
            g_autofree char *in2 = mp_tf(l, "inMin", "n", num2, NULL);
            g_autofree char *then = g_markup_escape_text(mp_t(l, "then"), -1);
            g_autofree char *in2e = g_markup_escape_text(in2, -1);
            g_autofree char *mk = g_strdup_printf("%s %s (%s)", then, t, in2e);
            GtkWidget *tl = w_markup(mk, "secondary");
            gtk_widget_set_name(tl, "next-then");
            gtk_box_append(GTK_BOX(c), tl);
        }
        g_autofree char *m = g_strdup_printf("%d", MP_CATCH_MARGIN_MINUTES);
        g_autofree char *rule = mp_tf(l, "catchRule", "m", m, NULL);
        gtk_box_append(GTK_BOX(c), w_note(rule, "catch-rule"));
    } else {
        gtk_box_append(GTK_BOX(c), w_note(mp_t(l, "serviceEnded"), "service-ended"));
        if (d && d->track && d->track_stop_index != MP_NONE)
            gtk_box_append(GTK_BOX(c), w_track(a, d->track, d->n_track, d->track_stop_index, MP_NONE, sim));
    }
    return c;
}

GtkWidget *build_home(App *a, const MpHomeStatus *st) {
    MpL10n l = app_l(a);
    if (a->layout == LAYOUT_NARROW) {
        GtkWidget *v = w_box(GTK_ORIENTATION_VERTICAL, 10, NULL);
        gtk_box_append(GTK_BOX(v), lcd_device(a, st, &l, FALSE));
        gtk_box_append(GTK_BOX(v), last_ride_card(a, st, &l));
        gtk_box_append(GTK_BOX(v), next_card(a, st, &l));
        return v;
    }
    gboolean wide = a->layout == LAYOUT_WIDE;
    GtkWidget *h = w_box(GTK_ORIENTATION_HORIZONTAL, 10, NULL);
    GtkWidget *device = lcd_device(a, st, &l, TRUE);
    gtk_widget_set_size_request(device, wide ? 400 : 340, -1);
    /* fixed-width column: without this, GTK passes "expand" up from the alert note inside the device, and the LCD
       would take half of the free width whenever a note is shown (MISSED, DEADLINE_PASSED, stale data) */
    gtk_widget_set_hexpand(device, FALSE);
    gtk_widget_set_valign(device, GTK_ALIGN_START);
    gtk_box_append(GTK_BOX(h), device);
    GtkWidget *cards = w_box(GTK_ORIENTATION_VERTICAL, 10, NULL);
    gtk_widget_set_hexpand(cards, TRUE);
    if (wide) {
        GtkWidget *two = w_box(GTK_ORIENTATION_HORIZONTAL, 10, NULL);
        gtk_box_set_homogeneous(GTK_BOX(two), TRUE);
        gtk_box_append(GTK_BOX(two), last_ride_card(a, st, &l));
        gtk_box_append(GTK_BOX(two), next_card(a, st, &l));
        gtk_box_append(GTK_BOX(cards), two);
        gtk_box_append(GTK_BOX(cards), build_route_strip(a, st));
    } else {
        gtk_box_append(GTK_BOX(cards), last_ride_card(a, st, &l));
        gtk_box_append(GTK_BOX(cards), next_card(a, st, &l));
    }
    gtk_box_append(GTK_BOX(h), cards);
    return h;
}
