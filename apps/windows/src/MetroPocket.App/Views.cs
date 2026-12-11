// The three screens, built in code from the current AppState (port of the Linux home.c / route.c / settings_view.c,
// same order and texts as macOS / iOS / Android). Automation ids follow the Linux widget names so the UI tests read alike.
using System;
using System.Collections.Generic;
using System.Globalization;
using MetroPocket.Core;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Shapes;
using Windows.Foundation;

namespace MetroPocket.App;

/// <summary>What the screens need from the window.</summary>
public interface IShell
{
    AppState A { get; }
    Layout Layout { get; }
    void Go(Screen s);
    void Refresh(bool force);
    void Animate(PixelCanvas mochi);
    void Animate(TrackView track);
    TextBlock? SettingsStatus { get; set; }
    void UpdateSettingsStatus();
    void Log(string line);
}

public static class Views
{
    private static string N(int n) => n.ToString(CultureInfo.InvariantCulture);
    private static Dictionary<string, string> V(string k, string v) => new() { [k] = v };

    // ================================================================ Home: ① LCD → ② last ride home → ③ next departure

    private static FrameworkElement LeaveBy(HomeStatus st, L10n l)
    {
        // Two lines so it fits the LCD at every window size: "leave by HH:MM+1", then the margin note (wraps).
        var box = Ui.VBox(0, "leave-by");
        box.Margin = new Thickness(0, 4, 0, 0);
        box.HorizontalAlignment = HorizontalAlignment.Center;
        if (st.RecommendedDeparture is not { } r || st.Mochi == MochiState.MISSED)
        {
            box.Children.Add(Ui.Text(" ", 16));
            return box;
        }
        var row = Ui.HBox(4);
        row.HorizontalAlignment = HorizontalAlignment.Center;
        row.Children.Add(Ui.Text(l.T("leaveBy"), 16, bold: true, wrap: false));
        row.Children.Add(Ui.Time(r, st.Now, 16, bold: true, id: "leave-by-time"));
        box.Children.Add(row);
        var m = Ui.Text(l.T("margin"), 12);
        m.TextAlignment = TextAlignment.Center;
        m.HorizontalAlignment = HorizontalAlignment.Center;
        box.Children.Add(m);
        AutomationProperties.SetName(box, $"{l.T("leaveBy")} {ServiceTime.Hm(r)}{(st.IsNextDay(r) ? "+1" : "")} · {l.T("margin")}");
        return box;
    }

    /// <summary>Speech-bubble tail: pointing left (row layout) or up (column layout).</summary>
    private static Polygon Tail(bool left)
    {
        var p = new Polygon
        {
            Fill = Ui.Brush("lcdHighlight"),
            Stroke = Ui.Brush("pixelPrimary"),
            StrokeThickness = 0,
            VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Center,
            Points = left
                ? new PointCollection { new Point(8, 0), new Point(0, 6), new Point(8, 12) }
                : new PointCollection { new Point(0, 8), new Point(6, 0), new Point(12, 8) },
        };
        Ui.Decorative(p);
        return p;
    }

    /// <summary>Cream device → dark bezel → green LCD with Mochi, bubble, countdown and "Leave by". column = desktop style.</summary>
    private static FrameworkElement LcdDevice(IShell s, HomeStatus st, L10n l, bool column)
    {
        var a = s.A;
        var cd = Countdown.Of(st, l);
        var mochi = PixelCanvas.Mochi(st.Mochi, column ? 208 : 112, "mochi", $"Mochi : {l.Bubble(st.Mochi)}");
        s.Animate(mochi);

        var col = Ui.VBox(4);
        col.VerticalAlignment = VerticalAlignment.Center;
        var bubble = new Border
        {
            Background = Ui.Brush("lcdHighlight"),
            BorderBrush = Ui.Brush("pixelPrimary"),
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(6),
            Padding = new Thickness(10, 4, 10, 4),
            Child = Ui.PixelText(l.Bubble(st.Mochi), DesignTokens.Type["bubble"], bold: false, id: "mochi-bubble"),
        };
        var bubbleRow = column ? (Panel)Ui.VBox() : Ui.HBox();
        bubbleRow.Children.Add(Tail(!column));
        bubbleRow.Children.Add(bubble);
        col.Children.Add(bubbleRow);

        var label = Ui.Text(cd.Label, 12, bold: true, id: "countdown-label");
        label.Margin = new Thickness(0, 6, 0, 0);
        col.Children.Add(label);
        var cdRow = Ui.HBox(6, "countdown");
        var big = Ui.Text(cd.Big, column ? DesignTokens.Type["countdownDesktop"] : DesignTokens.Type["countdownMobile"], wrap: false, id: "countdown-big");
        big.FontFamily = Ui.Press;
        big.CharacterSpacing = 80;
        cdRow.Children.Add(big);
        if (cd.Unit.Length > 0)
        {
            var unit = Ui.Text(cd.Unit, 14, wrap: false);
            unit.FontFamily = Ui.Press;
            unit.VerticalAlignment = VerticalAlignment.Bottom;
            unit.Margin = new Thickness(0, 0, 0, column ? 8 : 5);
            cdRow.Children.Add(unit);
        }
        AutomationProperties.SetName(cdRow, $"{cd.Label} {cd.Big} {cd.Unit}".Trim());
        col.Children.Add(cdRow);
        var lb = LeaveBy(st, l);
        col.Children.Add(lb);

        var lcdContent = column ? (Panel)Ui.VBox(10) : Ui.HBox(10);
        lcdContent.Children.Add(mochi);
        lcdContent.Children.Add(col);
        if (column)
        {
            mochi.HorizontalAlignment = HorizontalAlignment.Center;
            foreach (FrameworkElement e in new FrameworkElement[] { col, bubbleRow, label, cdRow, lb }) e.HorizontalAlignment = HorizontalAlignment.Center;
        }
        var lcd = new Border
        {
            Background = Ui.Brush("lcd"),
            CornerRadius = new CornerRadius(DesignTokens.Radius["lcd"]),
            Padding = new Thickness(14, 16, 14, 16),
            Child = lcdContent,
        };
        var overlay = new Grid();
        overlay.Children.Add(lcd);
        if (a.ShowsDemo)
        {
            var demoText = Ui.Text(l.T("demo"), 10, bold: true, id: "lcd-demo", wrap: false);
            demoText.FontWeight = FontWeights.ExtraBold;
            Ui.Name(demoText, l.T("demoData"));
            overlay.Children.Add(new Border
            {
                Background = Ui.Brush("lcdHighlight"),
                BorderBrush = Ui.Brush("pixelPrimary"),
                BorderThickness = new Thickness(2),
                CornerRadius = new CornerRadius(4),
                Padding = new Thickness(5, 0, 5, 1),
                Margin = new Thickness(6),
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Top,
                Child = demoText,
            });
        }
        var bezel = new Border
        {
            Background = Ui.Brush("shellInk"),
            CornerRadius = new CornerRadius(DesignTokens.Radius["bezel"]),
            Padding = new Thickness(10),
            Child = overlay,
        };
        var device = Ui.VBox(8);
        device.Children.Add(bezel);
        if (Countdown.Detail(st, l) is { } detail) device.Children.Add(Ui.Alert(detail, "alert-note"));
        if (st.IsStale && st.DataAgeMinutes is { } age) device.Children.Add(Ui.Alert(l.T("stale", V("n", N(age))), "stale-note"));
        return Ui.Group(new Border
        {
            Background = Ui.Brush("shell"),
            BorderBrush = Ui.Brush("shellDark"),
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(DesignTokens.Radius["device"]),
            Padding = new Thickness(12),
            Child = device,
        }, "lcd-device");
    }

    private static FrameworkElement LineChips(Journey j)
    {
        var r = new WrapPanel { HorizontalSpacing = 6 };
        var first = true;
        foreach (var leg in j.Legs)
        {
            if (!leg.Mode.IsTransit()) continue;
            if (!first)
            {
                var sep = Ui.Text("›", 14, wrap: false);
                Ui.Decorative(sep);
                r.Children.Add(sep);
            }
            r.Children.Add(Ui.Chip(leg.Line ?? leg.Mode.ToString().ToUpperInvariant()));
            first = false;
        }
        return r;
    }

    private static FrameworkElement SeeRoute(IShell s, L10n l)
    {
        var b = Ui.Button(l.T("seeRoute"), "see-route", Ui.ButtonKind.Primary, (_, _) => s.Go(Screen.Route));
        b.Margin = new Thickness(0, 8, 0, 0);
        return b;
    }

    /// <summary>"Dernier trajet / Last ride home": route start, last boarding, arrival (+1 legend).</summary>
    private static FrameworkElement LastRideCard(IShell s, HomeStatus st, L10n l)
    {
        var gone = st.Mochi == MochiState.MISSED;
        var c = Ui.VBox(6);
        c.Children.Add(Ui.CardTitle(l.T("lastRide")));
        c.Children.Add(Ui.OriginRow(s.A.Origin, l.T("home")));
        if (st.Journey is { } j)
        {
            c.Children.Add(LineChips(j));
            var stats = new List<FrameworkElement> { Ui.Stat(l.T("routeStart"), Ui.Time(j.Departure, st.Now, 20, true, gone, "route-start")) };
            if (j.LastBoarding is { } board)
                stats.Add(Ui.Stat(l.T("lastBoard", V("l", board.Line ?? "")), Ui.Time(board.Departure, st.Now, 20, true, gone, "last-boarding")));
            stats.Add(Ui.Stat(l.T("arrival"), Ui.Time(j.Arrival, st.Now, 20, true, gone, "arrival")));
            var row = Ui.Columns(8, stats.ToArray());
            row.Margin = new Thickness(0, 6, 0, 6);
            c.Children.Add(row);
            if (st.ShowsPlusOneLegend) c.Children.Add(Ui.Note(l.T("plusOne"), "plus-one-note"));
        }
        else
        {
            c.Children.Add(Ui.Note(l.T("noData"), "no-data-note"));
        }
        c.Children.Add(SeeRoute(s, l));
        return Ui.Card(c, "card-last-ride");
    }

    /// <summary>"Prochain passage / Next departure" with the separate 2-min catch margin and the SIMULATED track.</summary>
    private static FrameworkElement NextCard(IShell s, HomeStatus st, L10n l)
    {
        var c = Ui.VBox(6);
        c.Children.Add(Ui.CardTitle(l.T("nextTitle")));
        var d = st.NextDepartures;
        if (d != null)
        {
            var r = new WrapPanel { HorizontalSpacing = 6 };
            r.Children.Add(Ui.Chip(d.Line));
            r.Children.Add(Ui.Text(d.Stop, 15, bold: true, wrap: false));
            var arrow = Ui.Text("→", 15, "pixelSecondary", wrap: false);
            Ui.Decorative(arrow);
            r.Children.Add(arrow);
            r.Children.Add(Ui.Text(d.Direction, 15, bold: true, wrap: false));
            c.Children.Add(r);
        }
        var sim = l.T("simPos");
        if (!st.IsKnown)
        {
            c.Children.Add(Ui.Note(l.T("noData"), "next-unknown"));
        }
        else if (st.Upcoming.Count > 0 && d != null)
        {
            var n = st.Upcoming[0];
            var r = Ui.HBox(8);
            r.Children.Add(Ui.Text(l.T("inMin", V("n", N(n.InMinutes))), 22, bold: true, id: "next-in", wrap: false));
            r.Children.Add(Ui.Badge(n.CatchStatus, l));
            c.Children.Add(r);
            var walk = Ui.HBox(6);
            walk.Children.Add(PixelCanvas.Icon("walk", 20));
            walk.Children.Add(Ui.Text(l.T("walkTo", V("n", N(d.WalkMinutes))), 14, id: "walk-to"));
            c.Children.Add(walk);
            if (d.Track is { } stops && d.TrackStopIndex is { } idx)
            {
                var t = new TrackView(stops, idx, n.InMinutes, true, sim);
                s.Animate(t);
                c.Children.Add(TrackBox(t));
                c.Children.Add(Ui.Note(sim, "sim-note"));
            }
            if (st.Upcoming.Count > 1)
            {
                var n2 = st.Upcoming[1];
                var then = Ui.HBox(4, "next-then");
                then.Children.Add(Ui.Text(l.T("then"), 14, "pixelSecondary", wrap: false));
                then.Children.Add(Ui.Time(n2.Time, st.Now, 14, false));
                then.Children.Add(Ui.Text($"({l.T("inMin", V("n", N(n2.InMinutes)))})", 14, "pixelSecondary", wrap: false));
                c.Children.Add(then);
            }
            c.Children.Add(Ui.Note(l.T("catchRule", V("m", N(Rules.CatchMarginMinutes))), "catch-rule"));
        }
        else
        {
            c.Children.Add(Ui.Note(l.T("serviceEnded"), "service-ended"));
            if (d?.Track is { } stops && d.TrackStopIndex is { } idx)
                c.Children.Add(TrackBox(new TrackView(stops, idx, null, false, sim)));
        }
        return Ui.Card(c, "card-next");
    }

    private static Border TrackBox(TrackView t) => new()
    {
        Background = Ui.Brush("lcd"),
        CornerRadius = new CornerRadius(6),
        Margin = new Thickness(0, 6, 0, 0),
        Child = t,
    };

    public static FrameworkElement Home(IShell s, HomeStatus st)
    {
        var l = s.A.L;
        if (s.Layout == Layout.Narrow)
        {
            var v = Ui.VBox(10, "home");
            v.Children.Add(LcdDevice(s, st, l, false));
            v.Children.Add(LastRideCard(s, st, l));
            v.Children.Add(NextCard(s, st, l));
            return v;
        }
        var wide = s.Layout == Layout.Wide;
        var g = new GroupGrid("home") { ColumnSpacing = 10 };
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(wide ? 400 : 340) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        var device = LcdDevice(s, st, l, true);
        device.VerticalAlignment = VerticalAlignment.Top;
        g.Children.Add(device);
        var cards = Ui.VBox(10);
        if (wide)
        {
            var last = LastRideCard(s, st, l);
            var next = NextCard(s, st, l);
            var two = Ui.Columns(10, last, next);
            last.VerticalAlignment = VerticalAlignment.Stretch;
            next.VerticalAlignment = VerticalAlignment.Stretch;
            cards.Children.Add(two);
            cards.Children.Add(RouteStrip(s, st));
        }
        else
        {
            cards.Children.Add(LastRideCard(s, st, l));
            cards.Children.Add(NextCard(s, st, l));
        }
        Grid.SetColumn(cards, 1);
        g.Children.Add(cards);
        return g;
    }

    // ================================================================ Route: summary + timeline

    private static FrameworkElement Summary(IShell s, HomeStatus st, Journey j, L10n l)
    {
        var gone = st.Mochi == MochiState.MISSED;
        var c = Ui.VBox(6);
        c.Children.Add(Ui.CardTitle(l.T("lastRide")));
        c.Children.Add(Ui.OriginRow(s.A.Origin, l.T("home")));
        var dur = Ui.Text($"{N(j.DurationMinutes)} {l.T("min")}", 20, bold: true, wrap: false);
        if (gone) dur.TextDecorations = Windows.UI.Text.TextDecorations.Strikethrough;
        var row = Ui.Columns(8,
            Ui.Stat(l.T("routeStart"), Ui.Time(j.Departure, st.Now, 20, true, gone, "route-start")),
            Ui.Stat(l.T("arrival"), Ui.Time(j.Arrival, st.Now, 20, true, gone, "arrival")),
            Ui.Stat(l.T("duration"), dur, "route-duration"));
        row.Margin = new Thickness(0, 6, 0, 6);
        c.Children.Add(row);
        var rec = Rules.RecommendedDeparture(j);
        var totals = new WrapPanel { HorizontalSpacing = 4 };
        totals.Children.Add(Ui.Text($"{l.Transfers(j.TransferCount)} · {l.T("walking")} {N(j.WalkingMinutes)} {l.T("min")} · {l.T("leaveBy")}", 14, "pixelSecondary", wrap: false));
        totals.Children.Add(Ui.Time(rec, st.Now, 14, false, id: "route-leave-by"));
        totals.Children.Add(Ui.Text($"({l.T("margin")})", 14, "pixelSecondary", wrap: false));
        c.Children.Add(totals);
        if (st.ShowsPlusOneLegend) c.Children.Add(Ui.Note(l.T("nextDay"), "next-day-note"));
        if (gone) c.Children.Add(Ui.Alert(l.T("routeMissed"), "route-missed"));
        return Ui.Card(c, "route-summary");
    }

    private static FrameworkElement TimelineRowView(TimelineRow row, bool first, DateTimeOffset? now, bool struck, int index)
    {
        var g = new GroupGrid("timeline-row") { ColumnSpacing = 8, MinHeight = 44 };
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(64) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(30) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        if (row.Time is { } t)
        {
            var tv = Ui.Time(t, now, 16, true, struck, $"timeline-time-{index}");
            tv.VerticalAlignment = VerticalAlignment.Top;
            tv.Margin = new Thickness(0, 6, 0, 0);
            g.Children.Add(tv);
        }
        // Rail: dotted for walking / transfers, solid for rides.
        var ride = row.Kind == TimelineKind.Ride;
        var rail = new Rectangle
        {
            Width = ride ? 4 : 3,
            Fill = ride ? Ui.Brush("pixelPrimary") : null,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = row.Kind == TimelineKind.End ? VerticalAlignment.Top : first ? VerticalAlignment.Bottom : VerticalAlignment.Stretch,
        };
        var railBox = new Grid();
        if (ride)
        {
            railBox.Children.Add(rail);
        }
        else
        {
            var dotted = new Line
            {
                X1 = 15, X2 = 15, Y1 = first ? 22 : 0, Y2 = row.Kind == TimelineKind.End ? 22 : 2000,
                Stroke = Ui.Brush("pixelSecondary"), StrokeThickness = 3,
                StrokeDashArray = new DoubleCollection { 1, 1 },
            };
            // Inside a Canvas: a Canvas asks for no space, so the long line never makes the row taller.
            railBox.Children.Add(new Canvas { Children = { dotted } });
        }
        if (ride && first) rail.Margin = new Thickness(0, 22, 0, 0);
        var icon = new Border
        {
            Background = Ui.Brush("paper"),
            BorderBrush = row.IsLeg ? null : Ui.Brush("pixelPrimary"),
            BorderThickness = new Thickness(row.IsLeg ? 0 : 2),
            CornerRadius = new CornerRadius(6),
            Padding = new Thickness(2),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 7, 0, 0),
            Child = PixelCanvas.Icon(row.Icon, 18),
        };
        railBox.Children.Add(icon);
        Grid.SetColumn(railBox, 1);
        g.Children.Add(railBox);

        var transfer = row.Kind == TimelineKind.Transfer;
        var text = Ui.VBox(2);
        var tr = Ui.HBox(6);
        if (ride && row.Line != null) tr.Children.Add(Ui.Chip(row.Line));
        tr.Children.Add(Ui.Text(row.Title, row.IsLeg ? 14 : 15, bold: !row.IsLeg, id: $"timeline-title-{index}"));
        text.Children.Add(tr);
        if (row.Subtitle != null)
        {
            var sr = Ui.HBox(6);
            sr.Children.Add(Ui.Text(row.Subtitle, 13, "pixelSecondary"));
            if (row.ChipInSubtitle && row.Line != null) sr.Children.Add(Ui.Chip(row.Line));
            text.Children.Add(sr);
        }
        FrameworkElement textBox = transfer
            ? new Border { Background = Ui.Brush("lcdHighlight"), CornerRadius = new CornerRadius(12), Padding = new Thickness(10, 6, 10, 6), Margin = new Thickness(0, 4, 0, 4), Child = text }
            : new Border { Padding = new Thickness(0, 6, 0, 10), Child = text };
        Grid.SetColumn(textBox, 2);
        g.Children.Add(textBox);
        // The rail is clipped to the row (the dotted line is drawn long on purpose).
        g.SizeChanged += (_, e) => railBox.Clip = new RectangleGeometry { Rect = new Rect(0, 0, 30, e.NewSize.Height) };
        return g;
    }

    public static FrameworkElement Route(IShell s, HomeStatus st)
    {
        var l = s.A.L;
        var v = Ui.VBox(10, "route");
        if (st.Journey is not { } j)
        {
            var c = Ui.VBox(6);
            c.Children.Add(Ui.CardTitle(l.T("lastRide")));
            c.Children.Add(Ui.Text(l.T("routeUnknown"), 16, id: "route-unknown-text"));
            if (st.Reason is { } r) c.Children.Add(Ui.Note(l.Reason(r), "route-reason"));
            v.Children.Add(Ui.Card(c, "route-unknown"));
            return v;
        }
        v.Children.Add(Summary(s, st, j, l));
        var gone = st.Mochi == MochiState.MISSED;
        var list = Ui.VBox();
        if (gone) list.Opacity = 0.85;
        var rows = TimelineRow.Build(j, l, s.A.Origin);
        for (var i = 0; i < rows.Count; i++) list.Children.Add(TimelineRowView(rows[i], i == 0, st.Now, gone, i));
        var tl = Ui.VBox(6);
        tl.Children.Add(list);
        tl.Children.Add(Ui.Note(l.T("demoData"), "route-demo-note"));
        v.Children.Add(Ui.Card(tl, "route-timeline"));
        return v;
    }

    /// <summary>Wide windows (≥ 1100): the whole route as one strip under the two home cards.</summary>
    private static FrameworkElement RouteStrip(IShell s, HomeStatus st)
    {
        var l = s.A.L;
        var c = Ui.VBox(6);
        c.Children.Add(Ui.CardTitle(l.T("summary")));
        if (st.Journey is not { } j)
        {
            c.Children.Add(Ui.Note(l.T("routeUnknown")));
            return Ui.Card(c, "route-strip");
        }
        var gone = st.Mochi == MochiState.MISSED;
        var flow = new WrapPanel { HorizontalSpacing = 4, VerticalSpacing = 6 };
        foreach (var r in TimelineRow.Build(j, l, s.A.Origin))
        {
            if (r.IsLeg)
            {
                var h = Ui.HBox(4);
                h.Padding = new Thickness(2, 6, 2, 6);
                h.Children.Add(PixelCanvas.Icon(r.Icon, 16, "pixelSecondary"));
                if (r.Kind == TimelineKind.Ride && r.Line != null) h.Children.Add(Ui.Chip(r.Line));
                flow.Children.Add(h);
            }
            else
            {
                var item = Ui.VBox(2);
                if (r.Time is { } t) item.Children.Add(Ui.Time(t, st.Now, 14, true, gone));
                var name = Ui.Text(r.Kind == TimelineKind.End ? l.T("home") : r.Title, 12);
                name.MaxWidth = 120;
                item.Children.Add(name);
                flow.Children.Add(new Border { Background = Ui.Brush("shell"), CornerRadius = new CornerRadius(12), Padding = new Thickness(10, 6, 10, 6), Child = item });
            }
        }
        c.Children.Add(flow);
        if (st.ShowsPlusOneLegend) c.Children.Add(Ui.Note(l.T("plusOne")));
        return Ui.Card(c, "route-strip");
    }

    // ================================================================ Settings + DEMO tools

    private static FrameworkElement SettingsCard(IShell s)
    {
        var a = s.A;
        var l = a.L;
        var d = a.Draft;
        var v = Ui.VBox(16);
        v.Children.Add(Ui.CardTitle(l.T("setTitle")));

        var addr = Ui.VBox(6);
        addr.Children.Add(Ui.Heading(l.T("homeAddr")));
        var ae = Ui.TextField(d.HomeAddress, l.T("homePlaceholder"), "settings-address", l.T("homeAddr"));
        ae.TextChanged += (_, _) =>
        {
            a.Draft = a.Draft with { HomeAddress = ae.Text };
            a.Toast = null;
            s.UpdateSettingsStatus();
        };
        // Address search is not connected (no geocoding in DEMO): disabled and labelled as unavailable.
        var search = Ui.Button(l.T("searchUnavailable"), "settings-search", Ui.ButtonKind.Ghost, null);
        search.IsEnabled = false;
        AutomationProperties.SetHelpText(search, l.T("searchHow"));
        if (s.Layout == Layout.Narrow)
        {
            addr.Children.Add(ae);
            search.HorizontalAlignment = HorizontalAlignment.Left;
            addr.Children.Add(search);
        }
        else
        {
            var row = new Grid { ColumnSpacing = 8 };
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            row.Children.Add(ae);
            Grid.SetColumn(search, 1);
            row.Children.Add(search);
            addr.Children.Add(row);
        }
        addr.Children.Add(Ui.Text(l.T("searchHow"), 13, "pixelSecondary", id: "settings-search-note"));
        addr.Children.Add(Ui.Note(l.T("addrLocal"), "addr-local-note"));
        v.Children.Add(addr);

        var manual = Ui.VBox(6, "settings-manual-box");
        var loc = Ui.VBox(4);
        var lrow = new Grid();
        lrow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        lrow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var lh = Ui.Heading(l.T("useLoc"));
        lh.VerticalAlignment = VerticalAlignment.Center;
        lrow.Children.Add(lh);
        var sw = new ToggleSwitch { IsOn = d.UseLocation, OnContent = "", OffContent = "", MinWidth = 0, FocusVisualPrimaryBrush = Ui.Brush("alert") };
        Ui.Id(sw, "settings-location");
        Ui.Name(sw, l.T("useLoc"));
        var sr = sw.Resources;
        foreach (var st in new[] { "", "PointerOver", "Pressed" })
        {
            sr["ToggleSwitchFillOn" + st] = Ui.Brush("pixelPrimary");
            sr["ToggleSwitchFillOff" + st] = Ui.Brush("shellDark");
            sr["ToggleSwitchStrokeOn" + st] = Ui.Brush("pixelPrimary");
            sr["ToggleSwitchStrokeOff" + st] = Ui.Brush("pixelPrimary");
            sr["ToggleSwitchKnobFillOn" + st] = Ui.Brush("paper");
            sr["ToggleSwitchKnobFillOff" + st] = Ui.Brush("pixelPrimary");
        }
        sw.Toggled += (_, _) =>
        {
            a.Draft = a.Draft with { UseLocation = sw.IsOn };
            a.Toast = null;
            manual.Visibility = sw.IsOn ? Visibility.Collapsed : Visibility.Visible;
            s.UpdateSettingsStatus();
            s.Log($"use_location={(sw.IsOn ? 1 : 0)}");
        };
        Grid.SetColumn(sw, 1);
        lrow.Children.Add(sw);
        loc.Children.Add(lrow);
        loc.Children.Add(Ui.Note(l.T("locNote"), "location-note"));
        v.Children.Add(loc);

        manual.Children.Add(Ui.Heading(l.T("manual")));
        var me = Ui.TextField(d.ManualStation, l.T("manualPlaceholder"), "settings-manual", l.T("manual"));
        me.TextChanged += (_, _) =>
        {
            a.Draft = a.Draft with { ManualStation = me.Text };
            a.Toast = null;
            s.UpdateSettingsStatus();
        };
        manual.Children.Add(me);
        manual.Children.Add(Ui.Note(l.T("manualHint")));
        manual.Visibility = d.UseLocation ? Visibility.Collapsed : Visibility.Visible;
        v.Children.Add(manual);

        var lang = Ui.VBox(6);
        lang.Children.Add(Ui.Heading(l.T("language")));
        var seg = Ui.HBox(0, "language");
        var names = new[] { "Français", "English" };
        foreach (var lg in AppLanguages.All)
        {
            var on = a.Settings.Language == lg;
            var b = Ui.Button(names[(int)lg], $"lang-{lg.Code()}", on ? Ui.ButtonKind.Selected : Ui.ButtonKind.Ghost, (_, _) =>
            {
                if (a.Settings.Language == lg) return;
                a.SetLanguage(lg, persist: true);
                s.Log($"language={lg.Code()} saved=1");
                s.Refresh(true);
            });
            b.MinWidth = 110;
            b.CornerRadius = lg == AppLanguage.FR ? new CornerRadius(12, 0, 0, 12) : new CornerRadius(0, 12, 12, 0);
            AutomationProperties.SetItemStatus(b, on ? "selected" : "");
            seg.Children.Add(b);
        }
        lang.Children.Add(seg);
        v.Children.Add(lang);

        var src = Ui.VBox(6);
        src.Children.Add(Ui.Heading(l.T("dataSrc")));
        var srow = Ui.HBox(8);
        if (a.ShowsDemo) srow.Children.Add(Ui.DemoChip(l, "settings-demo-badge"));
        srow.Children.Add(Ui.Text(l.T("dataDemo"), 14, bold: true));
        src.Children.Add(srow);
        src.Children.Add(Ui.Note(l.T("prim"), "prim-note"));
        v.Children.Add(src);

        var save = Ui.Button(l.T("save"), "settings-save", Ui.ButtonKind.Primary, (_, _) =>
        {
            try
            {
                a.Save();
                // Lengths only: the address itself is never logged.
                s.Log($"save=ok len={a.Settings.HomeAddress.Length} manual_len={a.Settings.ManualStation.Length} use_location={(a.Settings.UseLocation ? 1 : 0)}");
            }
            catch (Exception e) when (e is System.IO.IOException or UnauthorizedAccessException)
            {
                Console.Error.WriteLine($"ERROR: cannot save the settings ({e.GetType().Name})");
                a.Toast = e.GetType().Name;
                s.Log($"save=error {e.GetType().Name}");
            }
            s.Refresh(true);
        });
        save.HorizontalAlignment = HorizontalAlignment.Left;
        v.Children.Add(save);
        var status = Ui.Text(" ", 14, id: "settings-status");
        s.SettingsStatus = status;
        v.Children.Add(status);
        s.UpdateSettingsStatus();
        return Ui.Card(v, "settings-card");
    }

    private static void ScenarioGroup(IShell s, Panel parent, string title, IReadOnlyList<DemoScenario> list)
    {
        var a = s.A;
        var l = a.L;
        var g = Ui.VBox(6);
        g.Children.Add(Ui.Heading(title));
        foreach (var sc in list)
        {
            var on = a.Scenario == sc;
            var text = new TextBlock { Text = $"{(on ? "●" : "○")}  {l.T("sc_" + sc.Id)}", TextWrapping = TextWrapping.Wrap, FontWeight = FontWeights.SemiBold };
            var b = Ui.Button(text, $"scenario-{sc.Id}", on ? Ui.ButtonKind.Selected : Ui.ButtonKind.Ghost, (_, _) =>
            {
                a.LoadScenario(sc);
                s.Log($"scenario={sc.Id}");
                s.Refresh(true);
            }, l.T("sc_" + sc.Id));
            b.HorizontalAlignment = HorizontalAlignment.Stretch;
            b.HorizontalContentAlignment = HorizontalAlignment.Left;
            AutomationProperties.SetItemStatus(b, on ? "selected" : "");
            g.Children.Add(b);
        }
        parent.Children.Add(g);
    }

    private static FrameworkElement DemoTools(IShell s)
    {
        var a = s.A;
        var l = a.L;
        var c = Ui.VBox(6);
        var h = new Grid();
        h.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        h.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        h.Children.Add(Ui.CardTitle(l.T("demoTools")));
        var chip = Ui.DemoChip(l, "demo-tools-badge");
        Grid.SetColumn(chip, 1);
        h.Children.Add(chip);
        c.Children.Add(h);
        var hint = Ui.Note(l.T("demoToolsHint"));
        hint.Margin = new Thickness(0, 0, 0, 10);
        c.Children.Add(hint);
        ScenarioGroup(s, c, l.T("demoStates"), DemoScenario.MochiStatesList);
        ScenarioGroup(s, c, l.T("demoSituations"), DemoScenario.Situations);
        var paused = a.Clock.IsPaused;
        var st = Ui.Note(l.T(paused ? "demoClockPaused" : "demoClockRunning"), "demo-clock-status");
        st.Margin = new Thickness(0, 12, 0, 6);
        c.Children.Add(st);
        var row = new WrapPanel { HorizontalSpacing = 8, VerticalSpacing = 8 };
        row.Children.Add(Ui.Button(l.T(paused ? "menuResume" : "menuPause"), "demo-pause", Ui.ButtonKind.Ghost, (_, _) =>
        {
            a.TogglePause();
            s.Log($"paused={(a.Clock.IsPaused ? 1 : 0)}");
            s.Refresh(true);
        }));
        row.Children.Add(Ui.Button(l.T("menuRestart"), "demo-restart", Ui.ButtonKind.Ghost, (_, _) =>
        {
            a.RestartTime();
            s.Log("restart=1");
            s.Refresh(true);
        }));
        c.Children.Add(row);
        return Ui.Card(c, "demo-tools");
    }

    public static FrameworkElement Settings(IShell s)
    {
        var settings = SettingsCard(s);
        var demo = DemoTools(s);
        if (s.Layout == Layout.Narrow)
        {
            var v = Ui.VBox(10, "settings");
            v.Children.Add(settings);
            v.Children.Add(demo);
            return v;
        }
        var g = new GroupGrid("settings") { ColumnSpacing = 10 };
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(320) });
        settings.VerticalAlignment = VerticalAlignment.Top;
        demo.VerticalAlignment = VerticalAlignment.Top;
        g.Children.Add(settings);
        Grid.SetColumn(demo, 1);
        g.Children.Add(demo);
        return g;
    }
}
