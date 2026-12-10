/*
 * Settings (home address, location, manual station, FR/EN, data source) and the DEMO tools
 * (14 scenarios + clock controls, the Linux counterpart of the macOS "Démo" menu, same as iOS / Android).
 * The address is kept only in the local settings file; it is never logged.
 */
#include "app.h"

typedef struct { App *app; GtkWidget *manual_box; } Ctx;

void settings_update_status(App *a) {
    if (!a->settings_status) return;
    MpL10n l = app_l(a);
    const char *s = app_unsaved(a) ? mp_t(&l, "unsaved") : a->toast ? a->toast : " ";
    gtk_label_set_text(GTK_LABEL(a->settings_status), s);
    tlog(a, "settings_status", "%s", app_unsaved(a) ? "unsaved" : a->toast ? "saved" : "none");
}

static void on_address(GtkEditable *e, gpointer data) {
    App *a = data;
    g_free(a->draft.home_address);
    a->draft.home_address = g_strdup(gtk_editable_get_text(e));
    g_clear_pointer(&a->toast, g_free);
    settings_update_status(a);
}

static void on_manual(GtkEditable *e, gpointer data) {
    App *a = data;
    g_free(a->draft.manual_station);
    a->draft.manual_station = g_strdup(gtk_editable_get_text(e));
    g_clear_pointer(&a->toast, g_free);
    settings_update_status(a);
}

static gboolean on_location(GtkSwitch *sw, gboolean state, gpointer data) {
    Ctx *c = data;
    c->app->draft.use_location = state;
    g_clear_pointer(&c->app->toast, g_free);
    gtk_widget_set_visible(c->manual_box, !state);
    gtk_switch_set_state(sw, state);
    settings_update_status(c->app);
    tlog(c->app, "use_location", "%d", state);
    tlog_widgets_later(c->app);
    return TRUE;
}

static void on_lang(GtkButton *b, gpointer data) {
    App *a = data;
    MpLang lang = (MpLang)GPOINTER_TO_INT(g_object_get_data(G_OBJECT(b), "lang"));
    if (lang == a->settings.language) return;
    app_set_language(a, lang, TRUE);
    app_refresh(a, TRUE);
}

static void on_save(GtkButton *b, gpointer data) {
    (void)b;
    App *a = data;
    g_autoptr(GError) e = NULL;
    if (!app_save(a, &e)) {
        g_printerr("ERROR: %s\n", e->message);
        g_free(a->toast);
        a->toast = g_strdup(e->message);
        tlog(a, "save", "error");
    } else {
        tlog(a, "save", "ok");
    }
    app_refresh(a, TRUE);
}

static void on_scenario(GtkButton *b, gpointer data) {
    App *a = data;
    const MpDemoScenario *sc = g_object_get_data(G_OBJECT(b), "scenario");
    app_load_scenario(a, sc, -1);
    app_refresh(a, TRUE);
}

static void on_pause(GtkButton *b, gpointer data) {
    (void)b;
    app_toggle_pause(data);
    app_refresh(data, TRUE);
}

static void on_restart(GtkButton *b, gpointer data) {
    (void)b;
    app_restart_time(data);
    app_refresh(data, TRUE);
}

static GtkWidget *heading(const char *text) {
    GtkWidget *l = w_label(text, "field-label");
    gtk_accessible_update_property(GTK_ACCESSIBLE(l), GTK_ACCESSIBLE_PROPERTY_LEVEL, 3, -1);
    return l;
}

static GtkWidget *entry(const char *text, const char *placeholder, const char *name, const char *label, GCallback cb, App *a) {
    GtkWidget *e = gtk_entry_new();
    gtk_editable_set_text(GTK_EDITABLE(e), text ? text : "");
    gtk_entry_set_placeholder_text(GTK_ENTRY(e), placeholder);
    gtk_widget_set_name(e, name);
    gtk_widget_add_css_class(e, "retro-entry");
    w_set_label(e, label);
    g_signal_connect(e, "changed", cb, a);
    return e;
}

static GtkWidget *settings_card(App *a) {
    MpL10n l = app_l(a);
    const MpUserSettings *d = &a->draft;
    GtkWidget *c = w_card("settings-card");
    gtk_box_append(GTK_BOX(c), w_card_title(mp_t(&l, "setTitle")));
    GtkWidget *v = w_box(GTK_ORIENTATION_VERTICAL, 16, NULL);

    GtkWidget *addr = w_box(GTK_ORIENTATION_VERTICAL, 6, NULL);
    gtk_box_append(GTK_BOX(addr), heading(mp_t(&l, "homeAddr")));
    GtkWidget *arow = w_box(GTK_ORIENTATION_HORIZONTAL, 8, NULL);
    GtkWidget *ae = entry(d->home_address, mp_t(&l, "homePlaceholder"), "settings-address", mp_t(&l, "homeAddr"),
                          G_CALLBACK(on_address), a);
    gtk_widget_set_hexpand(ae, TRUE);
    gtk_box_append(GTK_BOX(arow), ae);
    /* Address search is not connected (no geocoding in DEMO): disabled and labelled as unavailable. */
    GtkWidget *search = w_button(mp_t(&l, "searchUnavailable"), "settings-search", "search-off", NULL, NULL);
    gtk_widget_set_sensitive(search, FALSE);
    gtk_accessible_update_property(GTK_ACCESSIBLE(search), GTK_ACCESSIBLE_PROPERTY_DESCRIPTION, mp_t(&l, "searchHow"), -1);
    if (a->layout == LAYOUT_NARROW) {
        gtk_box_append(GTK_BOX(addr), arow);
        gtk_widget_set_halign(search, GTK_ALIGN_START);
        gtk_box_append(GTK_BOX(addr), search);
    } else {
        gtk_box_append(GTK_BOX(arow), search);
        gtk_box_append(GTK_BOX(addr), arow);
    }
    GtkWidget *how = w_label(mp_t(&l, "searchHow"), "search-how");
    gtk_widget_set_name(how, "settings-search-note");
    gtk_box_append(GTK_BOX(addr), how);
    gtk_box_append(GTK_BOX(addr), w_note(mp_t(&l, "addrLocal"), "addr-local-note"));
    gtk_box_append(GTK_BOX(v), addr);

    Ctx *ctx = g_new0(Ctx, 1);
    ctx->app = a;
    g_object_set_data_full(G_OBJECT(c), "ctx", ctx, g_free);
    GtkWidget *loc = w_box(GTK_ORIENTATION_VERTICAL, 4, NULL);
    GtkWidget *lrow = w_box(GTK_ORIENTATION_HORIZONTAL, 8, NULL);
    GtkWidget *ll = heading(mp_t(&l, "useLoc"));
    gtk_widget_set_hexpand(ll, TRUE);
    gtk_widget_set_valign(ll, GTK_ALIGN_CENTER);
    gtk_box_append(GTK_BOX(lrow), ll);
    GtkWidget *sw = gtk_switch_new();
    gtk_switch_set_active(GTK_SWITCH(sw), d->use_location);
    gtk_widget_set_name(sw, "settings-location");
    gtk_widget_set_valign(sw, GTK_ALIGN_CENTER);
    w_set_label(sw, mp_t(&l, "useLoc"));
    gtk_box_append(GTK_BOX(lrow), sw);
    gtk_box_append(GTK_BOX(loc), lrow);
    gtk_box_append(GTK_BOX(loc), w_note(mp_t(&l, "locNote"), "location-note"));
    gtk_box_append(GTK_BOX(v), loc);

    GtkWidget *man = w_box(GTK_ORIENTATION_VERTICAL, 6, NULL);
    gtk_box_append(GTK_BOX(man), heading(mp_t(&l, "manual")));
    gtk_box_append(GTK_BOX(man), entry(d->manual_station, mp_t(&l, "manualPlaceholder"), "settings-manual", mp_t(&l, "manual"),
                                       G_CALLBACK(on_manual), a));
    gtk_box_append(GTK_BOX(man), w_note(mp_t(&l, "manualHint"), NULL));
    gtk_widget_set_visible(man, !d->use_location);
    ctx->manual_box = man;
    g_signal_connect(sw, "state-set", G_CALLBACK(on_location), ctx);
    gtk_box_append(GTK_BOX(v), man);

    GtkWidget *lang = w_box(GTK_ORIENTATION_VERTICAL, 6, NULL);
    gtk_box_append(GTK_BOX(lang), heading(mp_t(&l, "language")));
    GtkWidget *seg = w_box(GTK_ORIENTATION_HORIZONTAL, 0, "segment");
    gtk_widget_set_halign(seg, GTK_ALIGN_START);
    const char *names[] = { "Français", "English" };
    for (int i = 0; i < MP_LANG_COUNT; i++) {
        g_autofree char *id = g_strdup_printf("lang-%s", mp_lang_code(i));
        gboolean on = a->settings.language == (MpLang)i;
        GtkWidget *b = w_button(names[i], id, on ? "segment-on" : "segment-off", G_CALLBACK(on_lang), a);
        g_object_set_data(G_OBJECT(b), "lang", GINT_TO_POINTER(i));
        gtk_accessible_update_state(GTK_ACCESSIBLE(b), GTK_ACCESSIBLE_STATE_PRESSED,
                                    on ? GTK_ACCESSIBLE_TRISTATE_TRUE : GTK_ACCESSIBLE_TRISTATE_FALSE, -1);
        gtk_box_append(GTK_BOX(seg), b);
    }
    gtk_box_append(GTK_BOX(lang), seg);
    gtk_box_append(GTK_BOX(v), lang);

    GtkWidget *src = w_box(GTK_ORIENTATION_VERTICAL, 6, NULL);
    gtk_box_append(GTK_BOX(src), heading(mp_t(&l, "dataSrc")));
    GtkWidget *srow = w_box(GTK_ORIENTATION_HORIZONTAL, 8, NULL);
    if (app_shows_demo(a)) gtk_box_append(GTK_BOX(srow), w_demo_chip(&l));
    gtk_box_append(GTK_BOX(srow), w_label(mp_t(&l, "dataDemo"), "strong"));
    gtk_box_append(GTK_BOX(src), srow);
    gtk_box_append(GTK_BOX(src), w_note(mp_t(&l, "prim"), "prim-note"));
    gtk_box_append(GTK_BOX(v), src);

    gtk_box_append(GTK_BOX(v), w_button(mp_t(&l, "save"), "settings-save", "primary", G_CALLBACK(on_save), a));
    a->settings_status = w_label(" ", "body");
    gtk_widget_set_name(a->settings_status, "settings-status");
    gtk_box_append(GTK_BOX(v), a->settings_status);
    gtk_box_append(GTK_BOX(c), v);
    settings_update_status(a);
    return c;
}

static void scenario_group(App *a, GtkWidget *parent, const char *title, int from, int to) {
    MpL10n l = app_l(a);
    GtkWidget *g = w_box(GTK_ORIENTATION_VERTICAL, 6, NULL);
    gtk_box_append(GTK_BOX(g), heading(title));
    for (int i = from; i < to; i++) {
        const MpDemoScenario *sc = &mp_demo_scenarios()[i];
        gboolean on = a->scenario == sc;
        g_autofree char *key = g_strconcat("sc_", sc->id, NULL);
        g_autofree char *text = g_strdup_printf("%s  %s", on ? "●" : "○", mp_t(&l, key));
        g_autofree char *id = g_strdup_printf("scenario-%s", sc->id);
        GtkWidget *b = w_button(text, id, on ? "scenario-on" : "scenario", G_CALLBACK(on_scenario), a);
        GtkWidget *lbl = gtk_button_get_child(GTK_BUTTON(b));
        if (GTK_IS_LABEL(lbl)) gtk_label_set_xalign(GTK_LABEL(lbl), 0);
        g_object_set_data(G_OBJECT(b), "scenario", (gpointer)sc);
        w_set_label(b, mp_t(&l, key));
        gtk_accessible_update_state(GTK_ACCESSIBLE(b), GTK_ACCESSIBLE_STATE_PRESSED,
                                    on ? GTK_ACCESSIBLE_TRISTATE_TRUE : GTK_ACCESSIBLE_TRISTATE_FALSE, -1);
        gtk_box_append(GTK_BOX(g), b);
    }
    gtk_box_append(GTK_BOX(parent), g);
}

static GtkWidget *demo_tools(App *a) {
    MpL10n l = app_l(a);
    GtkWidget *c = w_card("demo-tools");
    GtkWidget *h = w_box(GTK_ORIENTATION_HORIZONTAL, 8, NULL);
    GtkWidget *t = w_card_title(mp_t(&l, "demoTools"));
    gtk_widget_set_hexpand(t, TRUE);
    gtk_box_append(GTK_BOX(h), t);
    gtk_box_append(GTK_BOX(h), w_demo_chip(&l));
    gtk_box_append(GTK_BOX(c), h);
    GtkWidget *hint = w_note(mp_t(&l, "demoToolsHint"), NULL);
    gtk_widget_set_margin_bottom(hint, 10);
    gtk_box_append(GTK_BOX(c), hint);
    scenario_group(a, c, mp_t(&l, "demoStates"), 0, MP_DEMO_STATE_COUNT);
    GtkWidget *sp = w_box(GTK_ORIENTATION_VERTICAL, 0, NULL);
    gtk_widget_set_margin_top(sp, 10);
    gtk_box_append(GTK_BOX(c), sp);
    scenario_group(a, c, mp_t(&l, "demoSituations"), MP_DEMO_STATE_COUNT, MP_DEMO_COUNT);
    gboolean paused = mp_demo_clock_is_paused(&a->clock);
    GtkWidget *st = w_note(mp_t(&l, paused ? "demoClockPaused" : "demoClockRunning"), "demo-clock-status");
    gtk_widget_set_margin_top(st, 12);
    gtk_widget_set_margin_bottom(st, 6);
    gtk_box_append(GTK_BOX(c), st);
    GtkWidget *row = w_box(GTK_ORIENTATION_HORIZONTAL, 8, NULL);
    gtk_box_append(GTK_BOX(row), w_button(mp_t(&l, paused ? "menuResume" : "menuPause"), "demo-pause", "ghost", G_CALLBACK(on_pause), a));
    gtk_box_append(GTK_BOX(row), w_button(mp_t(&l, "menuRestart"), "demo-restart", "ghost", G_CALLBACK(on_restart), a));
    gtk_box_append(GTK_BOX(c), row);
    return c;
}

GtkWidget *build_settings(App *a) {
    GtkWidget *box = w_box(a->layout == LAYOUT_NARROW ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL, 10, NULL);
    GtkWidget *s = settings_card(a);
    GtkWidget *d = demo_tools(a);
    if (a->layout != LAYOUT_NARROW) {
        gtk_widget_set_hexpand(s, TRUE);
        gtk_widget_set_valign(s, GTK_ALIGN_START);
        gtk_widget_set_valign(d, GTK_ALIGN_START);
        gtk_widget_set_size_request(d, 320, -1);
    }
    gtk_box_append(GTK_BOX(box), s);
    gtk_box_append(GTK_BOX(box), d);
    return box;
}
