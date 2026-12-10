using Microsoft.UI.Xaml;

namespace MetroPocket.App;

public partial class App : Application
{
    private readonly AppOptions _options;
    private MainWindow? _window;

    public App(AppOptions options)
    {
        _options = options;
        InitializeComponent();
        UnhandledException += (_, e) => TestLog.Write($"ERROR: unhandled {e.Exception.GetType().Name}");
    }

    protected override void OnLaunched(LaunchActivatedEventArgs args)
    {
        _window = new MainWindow(_options);
        _window.Activate();
    }
}
