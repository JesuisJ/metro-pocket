// TASK 010-B probe window. Uses the real core (DEMO scenario, rules, L10n, Mochi sprite, settings file) so the CI run
// proves the whole chain: shared data copied next to the exe → core → WinUI controls → UI Automation → screenshot.
using System;
using System.Globalization;
using MetroPocket.Core;
using Microsoft.UI;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Shapes;

namespace MetroPocket.App;

public sealed partial class MainWindow : Window
{
    private const int CellPx = 6;

    private readonly SettingsStore _store;
    private readonly L10n _l;
    private readonly TransitScenario _scenario;
    private readonly DemoClock _clock;
    private readonly DispatcherQueueTimer _timer;
    private UserSettings _settings;
    private int _frame = -1;
    private MochiState _mochi = MochiState.UNKNOWN;
    private bool _rendered;

    public MainWindow(AppOptions options)
    {
        InitializeComponent();

        var reader = DataDirectory.Reader(options.DataDir);
        _store = new SettingsStore(new JsonFileKeyValueStore(options.SettingsPath),
            AppLanguages.SystemDefault(new[] { CultureInfo.CurrentUICulture.Name }));
        _settings = _store.Load();
        var lang = options.Language ?? _settings.Language;
        _l = new L10n(lang, L10n.Tables(reader("translations/strings.json"))[lang]);
        _scenario = new MockTransitDataProvider(reader, options.Scenario).LoadSnapshot();
        _clock = DemoClock.Start(_scenario.Now, DateTimeOffset.UtcNow, paused: false);

        Title = _l.T("appName");
        TitleText.Text = _l.T("appName");
        TitleText.FontFamily = new FontFamily("ms-appx:///Assets/Fonts/PixelifySans-wght.ttf#Pixelify Sans");
        DemoBadge.Text = _l.T("demo");
        SettingsLabel.Text = $"{_l.T("sSettings")} · {_l.T("homeAddr")}";
        AddressBox.Header = _l.T("homeAddr");
        AddressBox.PlaceholderText = _l.T("homePlaceholder");
        AddressBox.Text = _settings.HomeAddress;
        SaveButton.Content = _l.T("save");
        AddressBox.TextChanged += (_, _) => SaveStatus.Text = AddressBox.Text.Trim() == _settings.HomeAddress ? "" : _l.T("unsaved");

        AppWindow.Resize(new Windows.Graphics.SizeInt32(options.Width, options.Height));
        AppWindow.Move(new Windows.Graphics.PointInt32(40, 40));

        _timer = DispatcherQueue.CreateTimer();
        _timer.Interval = TimeSpan.FromMilliseconds(100);
        _timer.Tick += (_, _) => Tick();
        Tick();
        _timer.Start();

        Root.Loaded += (_, _) =>
        {
            TestLog.Write($"ready=1 lang={lang.Code()} scenario={options.Scenario.Id} mochi={_mochi.Raw()} " +
                          $"address_set={(AddressBox.Text.Length > 0 ? 1 : 0)} window={AppWindow.Size.Width}x{AppWindow.Size.Height}");
            CompositionTarget.Rendering += OnFirstRender;
        };
        Closed += (_, _) =>
        {
            _timer.Stop();
            TestLog.Write("closed=1");
        };
    }

    private void OnFirstRender(object? sender, object e)
    {
        CompositionTarget.Rendering -= OnFirstRender;
        if (_rendered) return;
        _rendered = true;
        TestLog.Write("rendered=1");
    }

    private void Tick()
    {
        var real = DateTimeOffset.UtcNow;
        var now = _clock.Now(real);
        var st = HomeStatusEngine.Compute(_scenario, now);
        _mochi = st.Mochi;
        var cd = Countdown.Of(st, _l);
        var leaveBy = st.RecommendedDeparture is { } r ? $" · {_l.T("leaveBy")} {ServiceTime.Hm(r)}{(st.IsNextDay(r) ? "+1" : "")}" : "";
        StatusText.Text = $"{_l.Bubble(st.Mochi)} — {cd.Label} {cd.Big} {cd.Unit}{leaveBy}".TrimEnd();
        ClockText.Text = now is { } n ? $"{_l.T("demo")} {ServiceTime.ToParis(n).ToString("HH:mm:ss", CultureInfo.InvariantCulture)}" : "--:--";
        var frame = AnimationClock.MochiFrame(real.ToUnixTimeMilliseconds(), st.Mochi.FramePeriod());
        if (frame != _frame) DrawMochi(st.Mochi, frame);
    }

    private void DrawMochi(MochiState state, int frame)
    {
        _frame = frame;
        MochiCanvas.Children.Clear();
        var outline = new SolidColorBrush(ColorHelper.FromArgb(0xFF, 0x29, 0x3C, 0x27));
        var shade = new SolidColorBrush(ColorHelper.FromArgb(0xFF, 0x52, 0x6B, 0x43));
        var fill = new SolidColorBrush(ColorHelper.FromArgb(0xFF, 0xF4, 0xF2, 0xE8));
        foreach (var c in MochiSprite.Frames(state)[frame])
        {
            var rect = new Rectangle
            {
                Width = CellPx,
                Height = CellPx,
                Fill = c.Ink switch { Ink.Outline => outline, Ink.Shade => shade, _ => fill },
            };
            Microsoft.UI.Xaml.Controls.Canvas.SetLeft(rect, (c.X - MochiSprite.VbMinX) * CellPx);
            Microsoft.UI.Xaml.Controls.Canvas.SetTop(rect, (c.Y - MochiSprite.VbMinY) * CellPx);
            MochiCanvas.Children.Add(rect);
        }
        Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(MochiCanvas, $"Mochi {state.Raw()} frame {frame}");
    }

    private void OnSave(object sender, RoutedEventArgs e)
    {
        try
        {
            _settings = _settings with { HomeAddress = AddressBox.Text.Trim() };
            _store.Save(_settings);
            SaveStatus.Text = _l.T("saved");
            // Length only: the address itself is never logged.
            TestLog.Write($"save=ok len={_settings.HomeAddress.Length}");
        }
        catch (Exception ex) when (ex is System.IO.IOException || ex is UnauthorizedAccessException)
        {
            SaveStatus.Text = "ERROR";
            TestLog.Write($"save=error {ex.GetType().Name}");
        }
    }
}
