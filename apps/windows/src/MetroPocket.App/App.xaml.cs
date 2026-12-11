using Microsoft.UI.Xaml;

namespace MetroPocket.App;

public partial class App : Application
{
    private readonly AppOptions _options;
    private readonly AppState _state;
    private MainWindow? _window;

    public App(AppOptions options, AppState state)
    {
        _options = options;
        _state = state;
        // Concept D is a light design: the app never follows the system dark theme (same as the other platforms).
        RequestedTheme = ApplicationTheme.Light;
        InitializeComponent();
        UnhandledException += (_, e) => TestLog.Write($"ERROR: unhandled {e.Exception.GetType().Name}: {e.Exception.Message}");
    }

    protected override void OnLaunched(LaunchActivatedEventArgs args)
    {
        _window = new MainWindow(_options, _state);
        _window.Activate();
    }
}
