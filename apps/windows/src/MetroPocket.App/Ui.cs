// Concept D building blocks for WinUI 3 (port of the Linux widgets.c / style.css and the Android components):
// colours from the shared design tokens, pixel fonts, cards, chips, badges, buttons, "HH:MM+1" times.
// No shadows, no gradients (DESIGN.md). Text sizes are in effective pixels, like the other platforms.
using System;
using System.Collections.Generic;
using MetroPocket.Core;
using Microsoft.UI;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace MetroPocket.App;

public static class Ui
{
    private static readonly Dictionary<string, SolidColorBrush> Brushes = new();

    public static Windows.UI.Color Color(string token)
    {
        var c = DesignTokens.Colors[token];
        return ColorHelper.FromArgb(0xFF, (byte)(c >> 16), (byte)(c >> 8), (byte)c);
    }

    /// <summary>Brush of a shared design token (shell, lcd, pixelPrimary, …). Unknown tokens are a programming error.</summary>
    public static SolidColorBrush Brush(string token)
    {
        if (!Brushes.TryGetValue(token, out var b)) Brushes[token] = b = new SolidColorBrush(Color(token));
        return b;
    }

    private static readonly SolidColorBrush Transparent = new(Colors.Transparent);

    public static readonly FontFamily Pixel = new("ms-appx:///Assets/Fonts/PixelifySans-wght.ttf#Pixelify Sans");
    public static readonly FontFamily Press = new("ms-appx:///Assets/Fonts/PressStart2P-Regular.ttf#Press Start 2P");

    public static void Id(FrameworkElement e, string id) => AutomationProperties.SetAutomationId(e, id);
    public static void Name(FrameworkElement e, string name) => AutomationProperties.SetName(e, name);
    public static void Decorative(UIElement e) => AutomationProperties.SetAccessibilityView(e, AccessibilityView.Raw);

    public static TextBlock Text(string text, double size = 14, string color = "pixelPrimary", bool bold = false, string? id = null,
        bool wrap = true)
    {
        var t = new TextBlock
        {
            Text = text,
            FontSize = size,
            Foreground = Brush(color),
            FontWeight = bold ? FontWeights.Bold : FontWeights.Normal,
            TextWrapping = wrap ? TextWrapping.Wrap : TextWrapping.NoWrap,
            IsTextSelectionEnabled = false,
        };
        if (id != null) Id(t, id);
        return t;
    }

    /// <summary>Pixel font text (logo, bubble, card titles): ligatures off like the prototype.</summary>
    public static TextBlock PixelText(string text, double size, bool bold = true, string? id = null)
    {
        var t = Text(text, size, bold: bold, id: id);
        t.FontFamily = Pixel;
        t.FontWeight = bold ? FontWeights.Bold : FontWeights.SemiBold;
        return t;
    }

    public static TextBlock Note(string text, string? id = null) => Text(text, 13, "pixelSecondary", id: id);

    public static TextBlock CardTitle(string text, string? id = null)
    {
        var t = PixelText(text, DesignTokens.Type["cardTitle"], id: id);
        t.Margin = new Thickness(0, 0, 0, 4);
        AutomationProperties.SetHeadingLevel(t, AutomationHeadingLevel.Level2);
        return t;
    }

    public static TextBlock Heading(string text)
    {
        var t = Text(text, 14, bold: true);
        AutomationProperties.SetHeadingLevel(t, AutomationHeadingLevel.Level3);
        return t;
    }

    public static Box VBox(double spacing = 0, string? id = null) => new(Orientation.Vertical, spacing, id);
    public static Box HBox(double spacing = 0, string? id = null) => new(Orientation.Horizontal, spacing, id);

    /// <summary>Paper card with the dark shell border (radius 16).</summary>
    public static FrameworkElement Card(UIElement content, string id)
    {
        var b = new Border
        {
            Background = Brush("paper"),
            BorderBrush = Brush("shellDark"),
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(DesignTokens.Radius["card"]),
            Padding = new Thickness(16),
            Child = content,
        };
        return Group(b, id);
    }

    /// <summary>Note with the alert border (MISSED, deadline passed, stale data).</summary>
    public static Border Alert(string text, string id)
    {
        var b = new Border
        {
            Background = Brush("paper"),
            BorderBrush = Brush("alert"),
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(12),
            Padding = new Thickness(12, 8, 12, 8),
            Child = Text(text, 14, id: id),
        };
        return b;
    }

    /// <summary>
    /// Gives a container an automation id (cards, rows) so tests and screen readers can find it. Border is sealed and,
    /// like Grid, has no automation peer, so it goes inside a <see cref="GroupGrid"/> that is exposed as a group.
    /// </summary>
    public static FrameworkElement Group(FrameworkElement e, string id)
    {
        var g = new GroupGrid(id) { HorizontalAlignment = e.HorizontalAlignment, VerticalAlignment = e.VerticalAlignment };
        g.Children.Add(e);
        return g;
    }

    /// <summary>Line chip: M6 dark on LCD green, RER on pixel secondary with paper text. Text + shape, never colour alone.</summary>
    public static Border Chip(string line)
    {
        var rer = line.StartsWith("RER", StringComparison.OrdinalIgnoreCase);
        return new Border
        {
            Background = Brush(rer ? "pixelSecondary" : "lcd"),
            BorderBrush = Brush("pixelPrimary"),
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(DesignTokens.Radius["chip"]),
            Padding = new Thickness(7, 0, 7, 1),
            VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Left,
            Child = Text(line, 13, rer ? "paper" : "pixelPrimary", bold: true, wrap: false),
        };
    }

    /// <summary>Catch badge: solid (catchable), dashed (tight), alert (too late) — shape and text, never colour alone.</summary>
    public static FrameworkElement Badge(CatchStatus c, L10n l)
    {
        var text = Text(l.CatchLabel(c), 13, c == CatchStatus.TooLate ? "alert" : "pixelPrimary", bold: true, id: "catch-badge", wrap: false);
        text.Margin = new Thickness(8, 2, 8, 2);
        if (c == CatchStatus.Tight)
        {
            // Dashed outline: a Rectangle with a dash array behind the text.
            var g = new Grid { VerticalAlignment = VerticalAlignment.Center };
            g.Children.Add(new Microsoft.UI.Xaml.Shapes.Rectangle
            {
                Stroke = Brush("pixelPrimary"),
                StrokeThickness = 2,
                StrokeDashArray = new DoubleCollection { 2, 1.5 },
                RadiusX = 6,
                RadiusY = 6,
                Fill = Brush("paper"),
            });
            g.Children.Add(text);
            return g;
        }
        return new Border
        {
            Background = Brush(c == CatchStatus.Catchable ? "lcd" : "paper"),
            BorderBrush = Brush(c == CatchStatus.TooLate ? "alert" : "pixelPrimary"),
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(6),
            VerticalAlignment = VerticalAlignment.Center,
            Child = text,
        };
    }

    /// <summary>DEMO chip. Always visible for Mock data; no setting can hide it.</summary>
    public static Border DemoChip(L10n l, string id = "demo-badge")
    {
        var t = Text(l.T("demo"), 12, "alert", bold: true, id: id, wrap: false);
        Name(t, l.T("demoData"));
        t.FontWeight = FontWeights.ExtraBold;
        return new Border
        {
            Background = Brush("paper"),
            BorderBrush = Brush("alert"),
            BorderThickness = new Thickness(2),
            CornerRadius = new CornerRadius(6),
            Padding = new Thickness(8, 1, 8, 2),
            VerticalAlignment = VerticalAlignment.Center,
            Child = t,
        };
    }

    public enum ButtonKind { Primary, Ghost, Selected, Tab, TabSelected }

    /// <summary>
    /// Button with Concept D colours in every state (normal, hover, pressed, disabled) through WinUI lightweight styling,
    /// so the system accent colour never appears. Minimum 44 px target (DESIGN.md).
    /// </summary>
    public static Button Button(object content, string id, ButtonKind kind, RoutedEventHandler? click, string? name = null)
    {
        var b = new Button
        {
            Content = content is string s ? new TextBlock { Text = s, TextWrapping = TextWrapping.Wrap, FontWeight = FontWeights.SemiBold } : content,
            MinHeight = kind is ButtonKind.Tab or ButtonKind.TabSelected ? 38 : DesignTokens.MinTarget,
            MinWidth = DesignTokens.MinTarget,
            Padding = new Thickness(kind == ButtonKind.Primary ? 18 : 12, 6, kind == ButtonKind.Primary ? 18 : 12, 6),
            CornerRadius = new CornerRadius(kind is ButtonKind.Tab or ButtonKind.TabSelected ? 10 : DesignTokens.Radius["button"]),
            BorderThickness = new Thickness(kind is ButtonKind.Primary or ButtonKind.Tab or ButtonKind.TabSelected ? 0 : 2),
            FocusVisualPrimaryBrush = Brush("alert"),
            FocusVisualPrimaryThickness = new Thickness(3),
            HorizontalContentAlignment = HorizontalAlignment.Center,
        };
        Id(b, id);
        if (name != null) Name(b, name);
        var (bg, fg, border, hover) = kind switch
        {
            ButtonKind.Primary => ("pixelPrimary", "paper", "pixelPrimary", "pixelSecondary"),
            ButtonKind.Selected => ("pixelPrimary", "paper", "pixelPrimary", "pixelSecondary"),
            ButtonKind.TabSelected => ("pixelPrimary", "paper", "pixelPrimary", "pixelSecondary"),
            ButtonKind.Tab => ("", "pixelPrimary", "", "shell"),
            _ => ("paper", "pixelPrimary", "shellDark", "shell"),
        };
        // "" = transparent (unselected tabs sit on the tab bar / bottom bar colour).
        SolidColorBrush B(string token) => token.Length == 0 ? Transparent : Brush(token);
        var r = b.Resources;
        r["ButtonBackground"] = B(bg);
        r["ButtonBackgroundPointerOver"] = Brush(hover);
        r["ButtonBackgroundPressed"] = Brush(hover);
        r["ButtonBackgroundDisabled"] = Brush("paper");
        r["ButtonForeground"] = Brush(fg);
        r["ButtonForegroundPointerOver"] = Brush(kind is ButtonKind.Tab or ButtonKind.Ghost ? fg : "paper");
        r["ButtonForegroundPressed"] = Brush(kind is ButtonKind.Tab or ButtonKind.Ghost ? fg : "paper");
        r["ButtonForegroundDisabled"] = Brush("pixelSecondary");
        r["ButtonBorderBrush"] = B(border);
        r["ButtonBorderBrushPointerOver"] = B(kind == ButtonKind.Ghost ? "pixelSecondary" : border);
        r["ButtonBorderBrushPressed"] = B(kind == ButtonKind.Ghost ? "pixelSecondary" : border);
        r["ButtonBorderBrushDisabled"] = Brush("shellDark");
        b.Background = B(bg);
        b.Foreground = Brush(fg);
        b.BorderBrush = B(border);
        if (click != null) b.Click += click;
        return b;
    }

    /// <summary>Text field with the retro look (shell background, dark border, radius 12) in every state.</summary>
    public static TextBox TextField(string text, string placeholder, string id, string name)
    {
        var t = new TextBox
        {
            Text = text,
            PlaceholderText = placeholder,
            MinHeight = 40,
            CornerRadius = new CornerRadius(12),
            BorderThickness = new Thickness(2),
            FontSize = 14,
            Padding = new Thickness(10, 8, 10, 6),
            IsSpellCheckEnabled = false,
            FocusVisualPrimaryBrush = Brush("alert"),
        };
        Id(t, id);
        Name(t, name);
        var r = t.Resources;
        foreach (var state in new[] { "", "PointerOver", "Focused", "Disabled" })
        {
            r["TextControlBackground" + state] = Brush(state == "Focused" ? "paper" : "shell");
            r["TextControlForeground" + state] = Brush("pixelPrimary");
            r["TextControlBorderBrush" + state] = Brush(state == "Focused" ? "pixelPrimary" : "shellDark");
            r["TextControlPlaceholderForeground" + state] = Brush("pixelSecondary");
        }
        r["TextControlSelectionHighlightColor"] = Brush("lcdSecondary");
        return t;
    }

    /// <summary>Label + value block ("Départ du trajet / 23:55").</summary>
    public static FrameworkElement Stat(string label, FrameworkElement value, string? id = null)
    {
        var v = VBox();
        v.Children.Add(Text(label, 12, "pixelSecondary", bold: true));
        v.Children.Add(value);
        var b = new Border
        {
            Background = Brush("shell"),
            CornerRadius = new CornerRadius(12),
            Padding = new Thickness(10, 8, 10, 8),
            Child = v,
        };
        return id != null ? Group(b, id) : b;
    }

    /// <summary>Equal-width columns (the stat rows).</summary>
    public static Grid Columns(double spacing, params FrameworkElement[] items)
    {
        var g = new Grid { ColumnSpacing = spacing };
        for (var i = 0; i < items.Length; i++)
        {
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            Grid.SetColumn(items[i], i);
            g.Children.Add(items[i]);
        }
        return g;
    }

    /// <summary>
    /// "HH:MM" with a raised small "+1" when the time is on the next Paris day (after midnight).
    /// Exposed to UI Automation as one text, e.g. "00:07+1".
    /// </summary>
    public static FrameworkElement Time(DateTimeOffset t, DateTimeOffset? now, double size, bool bold, bool strike = false, string? id = null)
    {
        var hm = ServiceTime.Hm(t);
        var next = ServiceTime.IsNextDay(t, now);
        var main = Text(hm, size, bold: bold, wrap: false);
        if (strike) main.TextDecorations = Windows.UI.Text.TextDecorations.Strikethrough;
        var p = new LabelPanel(next ? hm + "+1" : hm) { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
        if (id != null) Id(p, id);
        p.Children.Add(main);
        if (next)
        {
            var plus = Text("+1", Math.Max(9, Math.Round(size * 0.55)), bold: true, wrap: false);
            plus.VerticalAlignment = VerticalAlignment.Top;
            plus.Margin = new Thickness(1, 0, 0, 0);
            p.Children.Add(plus);
        }
        return p;
    }

    /// <summary>Origin → Home row with the pin icon.</summary>
    public static Box OriginRow(string origin, string dest)
    {
        var r = HBox(6);
        r.Children.Add(PixelCanvas.Icon("pin", 18));
        var o = Text(origin, 15, bold: true, id: "origin-label");
        r.Children.Add(o);
        var arrow = Text("→", 15, "pixelSecondary");
        Decorative(arrow);
        r.Children.Add(arrow);
        r.Children.Add(Text(dest, 15, bold: true));
        return r;
    }
}

/// <summary>StackPanel that can be found by UI Automation (a plain panel has no automation peer).</summary>
public sealed partial class Box : StackPanel
{
    public Box(Orientation o, double spacing, string? id)
    {
        Orientation = o;
        Spacing = spacing;
        if (id != null) AutomationProperties.SetAutomationId(this, id);
    }

    protected override AutomationPeer OnCreateAutomationPeer() =>
        string.IsNullOrEmpty(AutomationProperties.GetAutomationId(this)) ? base.OnCreateAutomationPeer() : new BoxPeer(this);

    private sealed partial class BoxPeer : FrameworkElementAutomationPeer
    {
        public BoxPeer(Box owner) : base(owner) { }
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Group;
        protected override string GetClassNameCore() => nameof(Box);
    }
}

/// <summary>Panel shown as one text to UI Automation and screen readers (its children are hidden from them).</summary>
public sealed partial class LabelPanel : StackPanel
{
    private readonly string _text;
    public LabelPanel(string text)
    {
        _text = text;
        AutomationProperties.SetName(this, text);
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

    private sealed partial class Peer : FrameworkElementAutomationPeer
    {
        private readonly LabelPanel _owner;
        public Peer(LabelPanel owner) : base(owner) => _owner = owner;
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Text;
        protected override string GetClassNameCore() => nameof(LabelPanel);
        protected override string GetNameCore() => _owner._text;
        protected override IList<AutomationPeer> GetChildrenCore() => new List<AutomationPeer>();
    }
}

/// <summary>Grid exposed to UI Automation as a group with an automation id (cards, screens, timeline rows).</summary>
public sealed partial class GroupGrid : Grid
{
    public GroupGrid(string id) => AutomationProperties.SetAutomationId(this, id);

    protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

    private sealed partial class Peer : FrameworkElementAutomationPeer
    {
        public Peer(GroupGrid owner) : base(owner) { }
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Group;
        protected override string GetClassNameCore() => nameof(GroupGrid);
    }
}
