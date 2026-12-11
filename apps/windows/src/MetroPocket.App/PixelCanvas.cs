// Pixel art on a WinUI Canvas: 7×7 icons and Mochi (v2 cells, shared golden with macOS). Squares snapped to whole
// pixels, no smoothing. Mochi keeps both animation frames built and only switches which one is visible.
using System;
using System.Collections.Generic;
using MetroPocket.Core;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Shapes;

namespace MetroPocket.App;

public sealed partial class PixelCanvas : Canvas
{
    private readonly Canvas[] _frames;
    private readonly MochiState? _state;
    private readonly bool _image;
    private int _frame = -1;

    private PixelCanvas(int frameCount, MochiState? state, bool image)
    {
        _frames = new Canvas[frameCount];
        _state = state;
        _image = image;
        IsHitTestVisible = false;
    }

    /// <summary>Decorative 7×7 icon (hidden from screen readers: the text next to it says the same).</summary>
    public static PixelCanvas Icon(string name, double size, string color = "pixelPrimary")
    {
        var p = new PixelCanvas(1, null, false) { Width = size, Height = size, VerticalAlignment = VerticalAlignment.Center };
        var cell = Math.Max(1, Math.Floor(size / 7));
        var off = Math.Floor((size - cell * 7) / 2);
        p._frames[0] = Draw(PixelIcons.Cells(name), 0, 0, cell, off, off, _ => color);
        p.Children.Add(p._frames[0]);
        AutomationProperties.SetAccessibilityView(p, AccessibilityView.Raw);
        return p;
    }

    /// <summary>Mochi at the given width (height keeps the 32×23 view box). Exposed as an image named by the caller.</summary>
    public static PixelCanvas Mochi(MochiState s, double width, string id, string label)
    {
        var cell = Math.Max(1, Math.Floor(width / MochiSprite.VbWidth));
        var p = new PixelCanvas(2, s, true)
        {
            Width = cell * MochiSprite.VbWidth,
            Height = cell * MochiSprite.VbHeight,
            VerticalAlignment = VerticalAlignment.Center,
        };
        // Prototype colours on the LCD: outline pixel primary, shade lcd-2, body lcd highlight (same as Linux / Android).
        static string InkColor(Ink i) => i switch { Core.Ink.Outline => "pixelPrimary", Core.Ink.Shade => "lcdSecondary", _ => "lcdHighlight" };
        for (var f = 0; f < 2; f++)
        {
            p._frames[f] = Draw(MochiSprite.Frames(s)[f], MochiSprite.VbMinX, MochiSprite.VbMinY, cell, 0, 0, InkColor);
            p._frames[f].Visibility = Visibility.Collapsed;
            p.Children.Add(p._frames[f]);
        }
        AutomationProperties.SetAutomationId(p, id);
        AutomationProperties.SetName(p, label);
        p.ShowFrame(0);
        return p;
    }

    public MochiState? State => _state;
    public int Frame => _frame;

    /// <summary>Shows frame 0 or 1; the automation help text carries "STATE frame N" for the UI tests.</summary>
    public void ShowFrame(int f)
    {
        if (f == _frame || _state is not { } s) return;
        _frame = f;
        for (var i = 0; i < _frames.Length; i++) _frames[i].Visibility = i == f ? Visibility.Visible : Visibility.Collapsed;
        AutomationProperties.SetHelpText(this, $"Mochi {s.Raw()} frame {f}");
    }

    private static Canvas Draw(IReadOnlyList<Cell> cells, int minX, int minY, double cell, double ox, double oy, Func<Ink, string> color)
    {
        var c = new Canvas();
        // Paint order fill → shade → outline (same as the other platforms).
        foreach (var ink in new[] { Core.Ink.Fill, Core.Ink.Shade, Core.Ink.Outline })
            foreach (var p in cells)
            {
                if (p.Ink != ink) continue;
                var r = new Rectangle { Width = cell, Height = cell, Fill = Ui.Brush(color(ink)) };
                SetLeft(r, ox + (p.X - minX) * cell);
                SetTop(r, oy + (p.Y - minY) * cell);
                c.Children.Add(r);
            }
        return c;
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

    private sealed partial class Peer : FrameworkElementAutomationPeer
    {
        private readonly PixelCanvas _owner;
        public Peer(PixelCanvas owner) : base(owner) => _owner = owner;
        protected override AutomationControlType GetAutomationControlTypeCore() =>
            _owner._image ? AutomationControlType.Image : AutomationControlType.Custom;
        protected override string GetClassNameCore() => _owner._image ? "MochiView" : nameof(PixelCanvas);
        protected override IList<AutomationPeer> GetChildrenCore() => new List<AutomationPeer>();
    }
}

/// <summary>
/// Pixel track of the next-departure card. The train position is SIMULATED from the minutes left (2 min between stops,
/// Mock assumption) and always labelled as such; 24 steps of 250 ms = 6 s cycle, like the prototype.
/// </summary>
public sealed partial class TrackView : Canvas
{
    private readonly IReadOnlyList<string> _stops;
    private readonly int _index;
    private readonly int? _inMinutes;
    private readonly Canvas _train = new();
    private int _step;

    public bool Animated { get; }

    public TrackView(IReadOnlyList<string> stops, int index, int? inMinutes, bool animated, string label)
    {
        _stops = stops;
        _index = index;
        _inMinutes = inMinutes;
        Animated = animated && inMinutes != null;
        Height = 54;
        HorizontalAlignment = HorizontalAlignment.Stretch;
        AutomationProperties.SetAutomationId(this, "track");
        AutomationProperties.SetName(this, label);
        IsHitTestVisible = false;
        var bg = new Rectangle { Width = 20, Height = 20, Fill = Ui.Brush("lcd") };
        _train.Children.Add(bg);
        foreach (var c in PixelIcons.Cells("metro"))
        {
            var r = new Rectangle { Width = 2.5, Height = 2.5, Fill = Ui.Brush("pixelPrimary") };
            SetLeft(r, 1 + c.X * 2.5);
            SetTop(r, 1 + c.Y * 2.5);
            _train.Children.Add(r);
        }
        SizeChanged += (_, _) => Redraw();
    }

    private double Pos(double i) => 0.10 + i * 0.266 * (3.0 / Math.Max(1, _stops.Count - 1));

    /// <summary>Moves the train to animation step s (no rebuild of the stops).</summary>
    public void SetStep(int s)
    {
        if (s == _step && _train.Parent != null) return;
        _step = s;
        PlaceTrain();
    }

    public double TrainX => GetLeft(_train) + 10;

    private void PlaceTrain()
    {
        if (_inMinutes is not { } m || ActualWidth <= 0) return;
        double from = Math.Max(0.0, _index - m / 2.0), to = _index;
        var phase = Animated && _step >= 0 ? (_step % 24) / 24.0 : 1.0;
        var x = Math.Round(ActualWidth * Pos(from + (to - from) * Math.Floor(phase * 24) / 24));
        SetLeft(_train, x - 10);
        SetTop(_train, 2);
    }

    private void Redraw()
    {
        Children.Clear();
        var w = ActualWidth;
        Children.Add(new Line
        {
            X1 = w * 0.06, X2 = w * 0.94, Y1 = 23.5, Y2 = 23.5,
            Stroke = Ui.Brush("pixelPrimary"), StrokeThickness = 3,
            StrokeDashArray = new Microsoft.UI.Xaml.Media.DoubleCollection { 1, 1 },
        });
        for (var i = 0; i < _stops.Count; i++)
        {
            var cx = Math.Round(w * Pos(i));
            var stop = new Border
            {
                Width = 12, Height = 12,
                Background = Ui.Brush(i == _index ? "pixelPrimary" : "lcd"),
                BorderBrush = Ui.Brush("pixelPrimary"),
                BorderThickness = new Thickness(3),
            };
            SetLeft(stop, cx - 6);
            SetTop(stop, 18);
            Children.Add(stop);
            var label = Ui.Text(_stops[i], 10, bold: i == _index, wrap: false);
            label.Measure(new Windows.Foundation.Size(double.PositiveInfinity, double.PositiveInfinity));
            SetLeft(label, cx - label.DesiredSize.Width / 2);
            SetTop(label, 33);
            AutomationProperties.SetAccessibilityView(label, AccessibilityView.Raw);
            Children.Add(label);
        }
        if (_inMinutes != null)
        {
            Children.Add(_train);
            PlaceTrain();
        }
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

    private sealed partial class Peer : FrameworkElementAutomationPeer
    {
        public Peer(TrackView owner) : base(owner) { }
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Image;
        protected override string GetClassNameCore() => nameof(TrackView);
        protected override IList<AutomationPeer> GetChildrenCore() => new List<AutomationPeer>();
    }
}

/// <summary>Wraps its children onto new lines (route strip of wide windows; GTK FlowBox counterpart).</summary>
public sealed partial class WrapPanel : Panel
{
    public double HorizontalSpacing { get; set; } = 4;
    public double VerticalSpacing { get; set; } = 6;

    protected override Windows.Foundation.Size MeasureOverride(Windows.Foundation.Size available)
    {
        double x = 0, y = 0, line = 0, width = 0;
        foreach (var c in Children)
        {
            c.Measure(new Windows.Foundation.Size(available.Width, double.PositiveInfinity));
            var d = c.DesiredSize;
            if (x > 0 && x + d.Width > available.Width)
            {
                y += line + VerticalSpacing;
                x = 0;
                line = 0;
            }
            x += d.Width + HorizontalSpacing;
            line = Math.Max(line, d.Height);
            width = Math.Max(width, x - HorizontalSpacing);
        }
        return new Windows.Foundation.Size(double.IsInfinity(available.Width) ? width : Math.Min(width, available.Width), y + line);
    }

    protected override Windows.Foundation.Size ArrangeOverride(Windows.Foundation.Size final)
    {
        double x = 0, y = 0, line = 0;
        var rows = new List<(UIElement E, double X, double Y)>();
        var lineHeights = new List<double>();
        foreach (var c in Children)
        {
            var d = c.DesiredSize;
            if (x > 0 && x + d.Width > final.Width)
            {
                lineHeights.Add(line);
                y += line + VerticalSpacing;
                x = 0;
                line = 0;
            }
            rows.Add((c, x, y));
            x += d.Width + HorizontalSpacing;
            line = Math.Max(line, d.Height);
        }
        lineHeights.Add(line);
        // Vertically centre each item on its line.
        var li = 0;
        double lastY = rows.Count > 0 ? rows[0].Y : 0;
        foreach (var (e, ex, ey) in rows)
        {
            if (ey != lastY) { li++; lastY = ey; }
            var h = lineHeights[Math.Min(li, lineHeights.Count - 1)];
            e.Arrange(new Windows.Foundation.Rect(ex, ey + (h - e.DesiredSize.Height) / 2, e.DesiredSize.Width, e.DesiredSize.Height));
        }
        return final;
    }
}
