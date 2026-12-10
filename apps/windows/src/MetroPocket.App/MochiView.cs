// Pixel canvas for Mochi. A plain Canvas is invisible to UI Automation (no automation peer), so screen readers and the
// UI test could not see it; this peer exposes it as an image with the name set by the window ("Mochi READY frame 0").
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;

namespace MetroPocket.App;

public sealed partial class MochiView : Canvas
{
    protected override AutomationPeer OnCreateAutomationPeer() => new MochiPeer(this);

    private sealed partial class MochiPeer : FrameworkElementAutomationPeer
    {
        public MochiPeer(MochiView owner) : base(owner) { }
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Image;
        protected override string GetClassNameCore() => nameof(MochiView);
    }
}
