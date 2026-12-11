// Window, top bar / tabs, responsive layout and the refresh loop (port of the Linux main.c).
// The screen is rebuilt only when what it shows changes (screen, layout, language, scenario, minute, …); the Settings
// screen ignores the clock so typing is never interrupted. A rebuild is also held back while a mouse button or key is
// down, so a click that starts just before the countdown changes is never lost.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using MetroPocket.Core;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using VirtualKey = Windows.System.VirtualKey;
using VirtualKeyModifiers = Windows.System.VirtualKeyModifiers;

namespace MetroPocket.App;

public sealed partial class MainWindow : Window, IShell
{
    private static readonly string[] ScreenKeys = { "home", "route", "settings" };
    private static readonly string[] ScreenLabels = { "sHome", "sRoute", "sSettings" };

    private readonly AppOptions _options;
    private readonly DispatcherQueueTimer _timer;
    private readonly List<PixelCanvas> _mochis = new();
    private readonly List<TrackView> _tracks = new();
    private string? _signature;
    private string? _chromeSignature;
    private bool _built;
    private bool _refreshQueued;
    private bool _refreshForce;
    private bool _inputDown;
    private bool _rendered;
    private TextBlock? _clock;
    private int _rebuilds;

    public AppState A { get; }
    public Layout Layout { get; private set; }
    public TextBlock? SettingsStatus { get; set; }

    public MainWindow(AppOptions options, AppState state)
    {
        _options = options;
        A = state;
        InitializeComponent();

        Title = A.L.T("appName");
        var icon = Path.Combine(AppContext.BaseDirectory, "Assets", "MetroPocket.ico");
        if (File.Exists(icon)) AppWindow.SetIcon(icon);
        if (AppWindow.Presenter is OverlappedPresenter p)
        {
            // Smallest window the layouts are designed for (single column + bottom tabs).
            p.PreferredMinimumWidth = 320;
            p.PreferredMinimumHeight = 400;
        }
        // Never open larger than the screen: the window is clamped to the display work area (taskbar excluded) so the
        // title bar, the bottom tabs and the resize edges stay reachable. Centred when it does not fit at (40, 40).
        var area = DisplayArea.GetFromWindowId(AppWindow.Id, DisplayAreaFallback.Primary).WorkArea;
        var w = Math.Min(options.Width, area.Width);
        var h = Math.Min(options.Height, area.Height);
        var x = area.X + (area.Width - w >= 80 ? 40 : (area.Width - w) / 2);
        var y = area.Y + (area.Height - h >= 80 ? 40 : (area.Height - h) / 2);
        AppWindow.Resize(new Windows.Graphics.SizeInt32(w, h));
        AppWindow.Move(new Windows.Graphics.PointInt32(x, y));
        if (w != options.Width || h != options.Height)
            Log($"window_clamped requested={options.Width}x{options.Height} work_area={area.Width}x{area.Height} window={w}x{h}");
        Layout = LayoutFor(w);

        // Input in progress: hold back rebuilds until it ends (handledEventsToo: buttons mark pointer events handled).
        Root.AddHandler(UIElement.PointerPressedEvent, new PointerEventHandler((_, _) => _inputDown = true), true);
        Root.AddHandler(UIElement.PointerReleasedEvent, new PointerEventHandler((_, _) => InputEnded()), true);
        Root.AddHandler(UIElement.PointerCaptureLostEvent, new PointerEventHandler((_, _) => InputEnded()), true);
        Root.AddHandler(UIElement.PointerCanceledEvent, new PointerEventHandler((_, _) => InputEnded()), true);
        Root.AddHandler(UIElement.KeyDownEvent, new KeyEventHandler((_, e) => { if (!IsModifier(e.Key)) _inputDown = true; }), true);
        Root.AddHandler(UIElement.KeyUpEvent, new KeyEventHandler((_, e) => { if (!IsModifier(e.Key)) InputEnded(); }), true);
        AddShortcuts();

        Root.SizeChanged += (_, _) => RefreshNow(false);
        Scroller.ViewChanged += (_, e) => { if (!e.IsIntermediate) Log($"scroll={Scroller.VerticalOffset.ToString("0", CultureInfo.InvariantCulture)}"); };

        _timer = DispatcherQueue.CreateTimer();
        _timer.Interval = TimeSpan.FromMilliseconds(100);
        _timer.Tick += (_, _) => Tick();
        RefreshNow(true);
        _timer.Start();

        Root.Loaded += (_, _) =>
        {
            Log($"ready=1 lang={A.Settings.Language.Code()} scenario={A.Scenario.Id} address_set={(A.Settings.HomeAddress.Length > 0 ? 1 : 0)} " +
                $"window={AppWindow.Size.Width}x{AppWindow.Size.Height} scale={Root.XamlRoot.RasterizationScale.ToString(CultureInfo.InvariantCulture)} " +
                $"animations={(A.Animations ? 1 : 0)}");
            CompositionTarget.Rendering += OnFirstRender;
            // Keyboard starts in the window content (first tab), so shortcuts and Tab work without a first click.
            if (FocusManager.FindFirstFocusableElement(Root) is Control first) first.Focus(FocusState.Programmatic);
        };
        Closed += (_, _) =>
        {
            _timer.Stop();
            Log("closed=1");
        };
    }

    private static bool IsModifier(VirtualKey k) => k is VirtualKey.Control or VirtualKey.Shift or VirtualKey.Menu
        or VirtualKey.LeftControl or VirtualKey.RightControl or VirtualKey.LeftShift or VirtualKey.RightShift
        or VirtualKey.LeftWindows or VirtualKey.RightWindows;

    private void InputEnded()
    {
        if (!_inputDown) return;
        _inputDown = false;
        // Catch up with any change that was held back.
        Refresh(false);
    }

    private void OnFirstRender(object? sender, object e)
    {
        CompositionTarget.Rendering -= OnFirstRender;
        if (_rendered) return;
        _rendered = true;
        Log("rendered=1");
    }

    public void Log(string line) => TestLog.Write(line);

    // ---------------------------------------------------------------- keyboard shortcuts (the macOS menu shortcuts, Ctrl for ⌘)

    private void AddShortcuts()
    {
        void Add(VirtualKey key, VirtualKeyModifiers mods, string name, Action act)
        {
            var k = new KeyboardAccelerator { Key = key, Modifiers = mods };
            k.Invoked += (_, e) =>
            {
                e.Handled = true;
                Log($"shortcut={name}");
                act();
            };
            Root.KeyboardAccelerators.Add(k);
        }
        Add(VirtualKey.Number1, VirtualKeyModifiers.Control, "home", () => Go(Screen.Home));
        Add(VirtualKey.Number2, VirtualKeyModifiers.Control, "route", () => Go(Screen.Route));
        Add(VirtualKey.Number3, VirtualKeyModifiers.Control, "settings", () => Go(Screen.Settings));
        Add((VirtualKey)0xBC /* VK_OEM_COMMA */, VirtualKeyModifiers.Control, "settings", () => Go(Screen.Settings));
        Add(VirtualKey.L, VirtualKeyModifiers.Control, "language", () =>
        {
            var next = A.Settings.Language == AppLanguage.FR ? AppLanguage.EN : AppLanguage.FR;
            A.SetLanguage(next, persist: true);
            Log($"language={next.Code()} saved=1");
            Refresh(true);
        });
        Add(VirtualKey.P, VirtualKeyModifiers.Control | VirtualKeyModifiers.Shift, "pause", () =>
        {
            A.TogglePause();
            Log($"paused={(A.Clock.IsPaused ? 1 : 0)}");
            Refresh(true);
        });
        Add(VirtualKey.R, VirtualKeyModifiers.Control | VirtualKeyModifiers.Shift, "restart", () =>
        {
            A.RestartTime();
            Log("restart=1");
            Refresh(true);
        });
        Add(VirtualKey.S, VirtualKeyModifiers.Control, "save", () =>
        {
            if (A.Screen == Screen.Settings && Find(Root, "settings-save") is Button save) new ButtonAutomationPeer(save).Invoke();
        });
    }

    // ---------------------------------------------------------------- IShell

    public void Go(Screen s)
    {
        if (A.Screen == s) return;
        A.Screen = s;
        Log($"go={ScreenKeys[(int)s]}");
        Scroller.ChangeView(null, 0, null, true);
        Refresh(true);
    }

    /// <summary>Rebuilds after the current event (a button is never replaced inside its own Click handler).</summary>
    public void Refresh(bool force)
    {
        _refreshForce |= force;
        if (_refreshQueued) return;
        _refreshQueued = true;
        DispatcherQueue.TryEnqueue(DispatcherQueuePriority.Low, () =>
        {
            _refreshQueued = false;
            var f = _refreshForce;
            _refreshForce = false;
            RefreshNow(f);
        });
    }

    public void Animate(PixelCanvas mochi) => _mochis.Add(mochi);
    public void Animate(TrackView track) => _tracks.Add(track);

    public void UpdateSettingsStatus()
    {
        if (SettingsStatus == null) return;
        var l = A.L;
        SettingsStatus.Text = A.Unsaved ? l.T("unsaved") : A.Toast ?? " ";
        Log($"settings_status={(A.Unsaved ? "unsaved" : A.Toast != null ? "saved" : "none")}");
    }

    // ---------------------------------------------------------------- refresh

    private static Layout LayoutFor(double width) =>
        width >= AppState.BreakWide ? Layout.Wide : width >= AppState.BreakTwoColumn ? Layout.Regular : Layout.Narrow;

    /// <summary>What the screen shows. Settings ignores the clock so typing is never interrupted by a rebuild.</summary>
    private string Signature(HomeStatus st)
    {
        var s = $"{A.Screen}|{Layout}|{A.Settings.Language}|{A.Scenario.Id}|{A.Clock.IsPaused}|{A.LoadError != null}";
        if (A.Screen == Screen.Settings) return s;
        s += $"|{st.Mochi}|{st.Reason}|{st.RemainingMinutes}|{st.RecommendedDeparture?.ToUnixTimeSeconds()}|{st.IsStale}|{st.DataAgeMinutes}";
        s += string.Concat(st.Upcoming.Select(u => $"|{u.InMinutes}:{u.CatchStatus}"));
        s += st.Now is { } n ? "|" + ServiceTime.LocalDate(n).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) : "|-";
        return s;
    }

    private void Animate()
    {
        var ms = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        var anim = A.Animations;
        foreach (var m in _mochis)
            if (m.State is { } st) m.ShowFrame(anim ? AnimationClock.MochiFrame(ms, st.FramePeriod()) : 0);
        foreach (var t in _tracks) t.SetStep(anim ? AnimationClock.Step(ms, 250) : -1); // -1: reduced motion, train at rest
    }

    private void Tick()
    {
        Animate();
        RefreshNow(false);
    }

    private string ClockText()
    {
        if (A.DemoNow is not { } now) return "--:--:--";
        return ServiceTime.ToParis(now).ToString("HH:mm:ss", CultureInfo.InvariantCulture) + (A.Clock.IsPaused ? " II" : "");
    }

    private void RefreshNow(bool force)
    {
        var width = Root.ActualWidth > 0 ? Root.ActualWidth : _options.Width;
        var layout = LayoutFor(width);
        var layoutChanged = layout != Layout || !_built;
        Layout = layout;
        var st = A.Status();
        var sig = Signature(st);
        if (_clock != null) _clock.Text = ClockText();
        if (!force && !layoutChanged && sig == _signature) return;
        // Held back while a mouse button or key is down (the click would hit a replaced control); forced rebuilds come
        // from the click itself and run at once.
        if (!force && _inputDown && _built) return;
        _signature = sig;

        var keepOffset = _built && !layoutChanged ? Scroller.VerticalOffset : 0;
        var focused = Root.XamlRoot != null ? FocusManager.GetFocusedElement(Root.XamlRoot) as Control : null;
        var focusId = focused != null ? AutomationProperties.GetAutomationId(focused) : null;
        var focusState = focused?.FocusState ?? FocusState.Unfocused;

        var chrome = $"{A.Screen}|{layout}|{A.Settings.Language}|{A.ShowsDemo}";
        if (chrome != _chromeSignature)
        {
            _chromeSignature = chrome;
            Title = A.L.T("appName");
            TopHost.Content = TopBar();
            BottomHost.Content = layout == Layout.Narrow ? BottomTabs() : null;
            Log("chrome=rebuilt");
        }

        _mochis.Clear();
        _tracks.Clear();
        SettingsStatus = null;
        var content = A.Screen switch
        {
            Screen.Route => Views.Route(this, st),
            Screen.Settings => Views.Settings(this),
            _ => Views.Home(this, st),
        };
        var page = new GroupGrid($"screen-{ScreenKeys[(int)A.Screen]}")
        {
            Padding = layout == Layout.Narrow ? new Thickness(16, 12, 16, 24) : new Thickness(24, 16, 24, 24),
        };
        page.Children.Add(content);
        Scroller.Content = page;
        Animate();

        // Keyboard focus survives the rebuild: given back to the new control with the same automation id.
        if (focusId is { Length: > 0 } && focusState != FocusState.Unfocused && Find(Root, focusId) is Control same)
            same.Focus(focusState == FocusState.Keyboard ? FocusState.Keyboard : FocusState.Programmatic);
        if (keepOffset > 0)
            DispatcherQueue.TryEnqueue(DispatcherQueuePriority.Low, () => Scroller.ChangeView(null, keepOffset, null, true));
        _built = true;
        _rebuilds++;
        Log($"state screen={ScreenKeys[(int)A.Screen]} layout={layout.ToString().ToLowerInvariant()} width={width.ToString("0", CultureInfo.InvariantCulture)} " +
            $"lang={A.Settings.Language.Code()} scenario={A.Scenario.Id} mochi={st.Mochi.Raw()} " +
            $"remaining={st.RemainingMinutes?.ToString(CultureInfo.InvariantCulture) ?? "-"} paused={(A.Clock.IsPaused ? 1 : 0)} rebuild={_rebuilds}");
    }

    internal static FrameworkElement? Find(DependencyObject root, string id)
    {
        var n = VisualTreeHelper.GetChildrenCount(root);
        for (var i = 0; i < n; i++)
        {
            var c = VisualTreeHelper.GetChild(root, i);
            if (c is FrameworkElement fe && AutomationProperties.GetAutomationId(fe) == id) return fe;
            if (Find(c, id) is { } found) return found;
        }
        return null;
    }

    // ---------------------------------------------------------------- chrome

    private Button TabButton(Screen s, bool bottom)
    {
        var l = A.L;
        var on = A.Screen == s;
        var inner = bottom ? (Panel)Ui.VBox(2) : Ui.HBox(6);
        inner.HorizontalAlignment = HorizontalAlignment.Center;
        var icon = PixelCanvas.Icon(ScreenKeys[(int)s], 18, on ? "paper" : "pixelPrimary");
        icon.HorizontalAlignment = HorizontalAlignment.Center;
        inner.Children.Add(icon);
        inner.Children.Add(new TextBlock
        {
            Text = l.T(ScreenLabels[(int)s]),
            FontWeight = Microsoft.UI.Text.FontWeights.SemiBold,
            FontSize = bottom ? 12 : 14,
            HorizontalAlignment = HorizontalAlignment.Center,
        });
        var b = Ui.Button(inner, $"tab-{ScreenKeys[(int)s]}", on ? Ui.ButtonKind.TabSelected : Ui.ButtonKind.Tab, (_, _) => Go(s), l.T(ScreenLabels[(int)s]));
        AutomationProperties.SetItemStatus(b, on ? "selected" : "");
        if (bottom)
        {
            b.HorizontalAlignment = HorizontalAlignment.Stretch;
            b.MinHeight = 48;
            b.CornerRadius = new CornerRadius(12);
        }
        return b;
    }

    private FrameworkElement TopBar()
    {
        var l = A.L;
        var g = new Grid { ColumnSpacing = 10, Padding = new Thickness(16, 8, 16, 8), MinHeight = 44, Background = Ui.Brush("shell") };
        foreach (var w in new[] { GridLength.Auto, new GridLength(1, GridUnitType.Star), GridLength.Auto, GridLength.Auto, GridLength.Auto })
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = w });
        var logo = Ui.HBox(8);
        logo.VerticalAlignment = VerticalAlignment.Center;
        logo.Children.Add(PixelCanvas.Icon("metro", 22));
        var name = Ui.PixelText(l.T("appName"), DesignTokens.Type["logo"], id: "app-title");
        name.TextWrapping = TextWrapping.NoWrap;
        AutomationProperties.SetHeadingLevel(name, AutomationHeadingLevel.Level1);
        logo.Children.Add(name);
        g.Children.Add(logo);
        if (Layout != Layout.Narrow)
        {
            var tabs = Ui.HBox(4, "top-tabs");
            foreach (var s in new[] { Screen.Home, Screen.Route, Screen.Settings }) tabs.Children.Add(TabButton(s, false));
            var tabBox = new Border { Background = Ui.Brush("shellDark"), CornerRadius = new CornerRadius(12), Padding = new Thickness(3), Child = tabs, VerticalAlignment = VerticalAlignment.Center };
            Grid.SetColumn(tabBox, 2);
            g.Children.Add(tabBox);
        }
        _clock = Ui.Text(ClockText(), DesignTokens.Type["clock"], "shellInk", id: "demo-clock", wrap: false);
        _clock.FontFamily = Ui.Press;
        _clock.VerticalAlignment = VerticalAlignment.Center;
        ToolTipService.SetToolTip(_clock, l.T("now"));
        AutomationProperties.SetHelpText(_clock, l.T("now"));
        Grid.SetColumn(_clock, 3);
        g.Children.Add(_clock);
        if (A.ShowsDemo)
        {
            var demo = Ui.DemoChip(l);
            Grid.SetColumn(demo, 4);
            g.Children.Add(demo);
        }
        return new Border { BorderBrush = Ui.Brush("shellDark"), BorderThickness = new Thickness(0, 0, 0, 2), Child = g };
    }

    private FrameworkElement BottomTabs()
    {
        var g = new Grid { Background = Ui.Brush("paper"), Padding = new Thickness(4), ColumnSpacing = 4, MinHeight = DesignTokens.BottomTabHeight };
        var i = 0;
        foreach (var s in new[] { Screen.Home, Screen.Route, Screen.Settings })
        {
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            var b = TabButton(s, true);
            Grid.SetColumn(b, i++);
            g.Children.Add(b);
        }
        return Ui.Group(new Border { BorderBrush = Ui.Brush("shellDark"), BorderThickness = new Thickness(0, 2, 0, 0), Child = g }, "bottom-tabs");
    }
}
