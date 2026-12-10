/* Route detail: summary card + timeline (nodes and legs alternate), and the wide-window route strip. */
#include "app.h"

typedef struct { gboolean first, end, ride; } Rail;

static void draw_rail(GtkDrawingArea *area, cairo_t *cr, int w, int h, gpointer data) {
    (void)area;
    const Rail *r = data;
    double top = r->first ? h / 2.0 : 0, bottom = r->end ? h / 2.0 : h;
    guint32 c = mp_color(r->ride ? "pixelPrimary" : "pixelSecondary");
    cairo_set_source_rgb(cr, ((c >> 16) & 0xFF) / 255.0, ((c >> 8) & 0xFF) / 255.0, (c & 0xFF) / 255.0);
    cairo_set_line_width(cr, r->ride ? 4 : 3);
    double dash[] = { 3, 3 };
    if (!r->ride) cairo_set_dash(cr, dash, 2, 0);
    cairo_move_to(cr, w / 2.0, top);
    cairo_line_to(cr, w / 2.0, bottom);
    cairo_stroke(cr);
}

static GtkWidget *timeline_row(const MpTimelineRow *row, gboolean first, gint64 now, gboolean struck) {
    GtkWidget *r = w_box(GTK_ORIENTATION_HORIZONTAL, 8, "timeline-row");
    gtk_widget_set_name(r, "timeline-row");
    /* time column: "00:12+1" at 16 px needs about 60 px */
    GtkWidget *tcol = w_box(GTK_ORIENTATION_VERTICAL, 0, NULL);
    gtk_widget_set_size_request(tcol, 64, -1);
    if (row->time != MP_NO_TIME) {
        g_autofree char *t = time_markup(row->time, now, 16, TRUE, struck);
        GtkWidget *tl = w_markup(t, "row-time");
        gtk_label_set_wrap(GTK_LABEL(tl), FALSE);
        gtk_box_append(GTK_BOX(tcol), tl);
    }
    gtk_box_append(GTK_BOX(r), tcol);

    /* icon column with the vertical rail: dotted for walking / transfers, solid for rides */
    GtkWidget *ov = gtk_overlay_new();
    gtk_widget_set_size_request(ov, 30, -1);
    GtkWidget *rail = gtk_drawing_area_new();
    Rail *rd = g_new(Rail, 1);
    *rd = (Rail){ first, row->kind == MP_ROW_END, row->kind == MP_ROW_RIDE };
    gtk_drawing_area_set_draw_func(GTK_DRAWING_AREA(rail), draw_rail, rd, g_free);
    gtk_widget_set_vexpand(rail, TRUE);
    gtk_overlay_set_child(GTK_OVERLAY(ov), rail);
    GtkWidget *ib = w_box(GTK_ORIENTATION_VERTICAL, 0, mp_row_is_leg(row) ? "leg-icon" : "node-icon");
    gtk_box_append(GTK_BOX(ib), w_icon(row->icon, 18, NULL));
    gtk_widget_set_halign(ib, GTK_ALIGN_CENTER);
    gtk_widget_set_valign(ib, GTK_ALIGN_START);
    gtk_widget_set_margin_top(ib, 7);
    gtk_overlay_add_overlay(GTK_OVERLAY(ov), ib);
    gtk_box_append(GTK_BOX(r), ov);

    gboolean transfer = row->kind == MP_ROW_TRANSFER;
    GtkWidget *text = w_box(GTK_ORIENTATION_VERTICAL, 2, transfer ? "transfer-box" : "row-text");
    gtk_widget_set_hexpand(text, TRUE);
    GtkWidget *tr = w_box(GTK_ORIENTATION_HORIZONTAL, 6, NULL);
    if (row->kind == MP_ROW_RIDE && row->line) gtk_box_append(GTK_BOX(tr), w_chip(row->line));
    GtkWidget *title = w_label(row->title, mp_row_is_leg(row) ? "leg-title" : "node-title");
    gtk_widget_set_hexpand(title, TRUE);
    gtk_box_append(GTK_BOX(tr), title);
    gtk_box_append(GTK_BOX(text), tr);
    if (row->subtitle) {
        GtkWidget *sr = w_box(GTK_ORIENTATION_HORIZONTAL, 6, NULL);
        gtk_box_append(GTK_BOX(sr), w_label(row->subtitle, "secondary"));
        if (row->chip_in_subtitle && row->line) gtk_box_append(GTK_BOX(sr), w_chip(row->line));
        gtk_box_append(GTK_BOX(text), sr);
    }
    gtk_box_append(GTK_BOX(r), text);
    return r;
}

static GtkWidget *summary(App *a, const MpHomeStatus *st, const MpJourney *j, const MpL10n *l) {
    gboolean gone = st->mochi == MP_MOCHI_MISSED;
    GtkWidget *c = w_card("route-summary");
    gtk_box_append(GTK_BOX(c), w_card_title(mp_t(l, "lastRide")));
    gtk_box_append(GTK_BOX(c), w_origin_row(app_origin(a), mp_t(l, "home")));
    GtkWidget *row = w_box(GTK_ORIENTATION_HORIZONTAL, 8, "stat-row");
    gtk_box_set_homogeneous(GTK_BOX(row), TRUE);
    g_autofree char *start = time_markup(j->departure, st->now, 20, TRUE, gone);
    g_autofree char *arr = time_markup(j->arrival, st->now, 20, TRUE, gone);
    g_autofree char *dur = g_strdup_printf("<span size=\"%d\" weight=\"bold\">%s%d %s%s</span>", 20 * 768, gone ? "<s>" : "",
                                           mp_journey_duration(j), mp_t(l, "min"), gone ? "</s>" : "");
    gtk_box_append(GTK_BOX(row), w_stat(mp_t(l, "routeStart"), start));
    gtk_box_append(GTK_BOX(row), w_stat(mp_t(l, "arrival"), arr));
    GtkWidget *d = w_stat(mp_t(l, "duration"), dur);
    gtk_widget_set_name(d, "route-duration");
    gtk_box_append(GTK_BOX(row), d);
    gtk_box_append(GTK_BOX(c), row);
    g_autofree char *transfers = mp_l10n_transfers(l, mp_journey_transfer_count(j));
    g_autofree char *rec = time_markup(mp_recommended_departure(j), st->now, 14, FALSE, FALSE);
    g_autofree char *head = g_markup_printf_escaped("%s · %s %d %s · %s ", transfers, mp_t(l, "walking"),
                                                    mp_journey_walking_minutes(j), mp_t(l, "min"), mp_t(l, "leaveBy"));
    g_autofree char *tail = g_markup_printf_escaped(" (%s)", mp_t(l, "margin"));
    g_autofree char *totals = g_strconcat(head, rec, tail, NULL);
    GtkWidget *tl = w_markup(totals, "secondary");
    gtk_widget_set_name(tl, "route-totals");
    gtk_box_append(GTK_BOX(c), tl);
    if (mp_status_shows_plus_one(st)) gtk_box_append(GTK_BOX(c), w_note(mp_t(l, "nextDay"), "next-day-note"));
    if (gone) gtk_box_append(GTK_BOX(c), w_alert(mp_t(l, "routeMissed"), "route-missed"));
    return c;
}

GtkWidget *build_route(App *a, const MpHomeStatus *st) {
    MpL10n l = app_l(a);
    GtkWidget *v = w_box(GTK_ORIENTATION_VERTICAL, 10, NULL);
    const MpJourney *j = st->journey;
    if (!j) {
        GtkWidget *c = w_card("route-unknown");
        gtk_box_append(GTK_BOX(c), w_card_title(mp_t(&l, "lastRide")));
        gtk_box_append(GTK_BOX(c), w_label(mp_t(&l, "routeUnknown"), "body-large"));
        if (st->reason != MP_REASON_NONE) gtk_box_append(GTK_BOX(c), w_note(mp_l10n_reason(&l, st->reason), "route-reason"));
        gtk_box_append(GTK_BOX(v), c);
        return v;
    }
    gtk_box_append(GTK_BOX(v), summary(a, st, j, &l));
    gboolean gone = st->mochi == MP_MOCHI_MISSED;
    GtkWidget *c = w_card("route-timeline");
    g_autoptr(GArray) rows = mp_timeline_build(j, &l, app_origin(a));
    GtkWidget *list = w_box(GTK_ORIENTATION_VERTICAL, 0, NULL);
    if (gone) gtk_widget_set_opacity(list, 0.85);
    for (guint i = 0; i < rows->len; i++)
        gtk_box_append(GTK_BOX(list), timeline_row(&g_array_index(rows, MpTimelineRow, i), i == 0, st->now, gone));
    gtk_box_append(GTK_BOX(c), list);
    gtk_box_append(GTK_BOX(c), w_note(mp_t(&l, "demoData"), "route-demo-note"));
    gtk_box_append(GTK_BOX(v), c);
    return v;
}

/** Wide windows (≥ 1100): the whole route as one strip under the two home cards. */
GtkWidget *build_route_strip(App *a, const MpHomeStatus *st) {
    MpL10n l = app_l(a);
    GtkWidget *c = w_card("route-strip");
    gtk_box_append(GTK_BOX(c), w_card_title(mp_t(&l, "summary")));
    const MpJourney *j = st->journey;
    if (!j) {
        gtk_box_append(GTK_BOX(c), w_note(mp_t(&l, "routeUnknown"), NULL));
        return c;
    }
    gboolean gone = st->mochi == MP_MOCHI_MISSED;
    GtkWidget *flow = gtk_flow_box_new();
    gtk_flow_box_set_selection_mode(GTK_FLOW_BOX(flow), GTK_SELECTION_NONE);
    gtk_flow_box_set_max_children_per_line(GTK_FLOW_BOX(flow), 20);
    gtk_flow_box_set_column_spacing(GTK_FLOW_BOX(flow), 4);
    gtk_flow_box_set_row_spacing(GTK_FLOW_BOX(flow), 6);
    g_autoptr(GArray) rows = mp_timeline_build(j, &l, app_origin(a));
    for (guint i = 0; i < rows->len; i++) {
        const MpTimelineRow *r = &g_array_index(rows, MpTimelineRow, i);
        GtkWidget *item = w_box(GTK_ORIENTATION_VERTICAL, 2, mp_row_is_leg(r) ? "strip-leg" : "strip-node");
        if (mp_row_is_leg(r)) {
            GtkWidget *h = w_box(GTK_ORIENTATION_HORIZONTAL, 4, NULL);
            gtk_box_append(GTK_BOX(h), w_icon(r->icon, 16, "pixelSecondary"));
            if (r->kind == MP_ROW_RIDE && r->line) gtk_box_append(GTK_BOX(h), w_chip(r->line));
            gtk_box_append(GTK_BOX(item), h);
        } else {
            g_autofree char *t = time_markup(r->time, st->now, 14, TRUE, gone);
            GtkWidget *tl = w_markup(t, NULL);
            gtk_label_set_wrap(GTK_LABEL(tl), FALSE);
            gtk_box_append(GTK_BOX(item), tl);
            GtkWidget *name = w_label(r->kind == MP_ROW_END ? mp_t(&l, "home") : r->title, "strip-name");
            gtk_label_set_max_width_chars(GTK_LABEL(name), 14);
            gtk_box_append(GTK_BOX(item), name);
        }
        gtk_widget_set_valign(item, GTK_ALIGN_CENTER);
        gtk_flow_box_append(GTK_FLOW_BOX(flow), item);
    }
    gtk_box_append(GTK_BOX(c), flow);
    if (mp_status_shows_plus_one(st)) gtk_box_append(GTK_BOX(c), w_note(mp_t(&l, "plusOne"), NULL));
    return c;
}
