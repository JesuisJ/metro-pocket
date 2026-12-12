# TASK 010-C — drives the real Windows MVP (WinUI 3) on a GitHub Actions Windows runner.
# Uses only what ships with Windows (UI Automation client, user32 input, System.Drawing): no third-party package.
# Input is real: mouse clicks / wheel / window-edge drag (SetCursorPos + mouse_event) and keyboard (SendInput).
# Each check prints "CHECK <name> PASS|FAIL|SKIP <detail>"; the script exits 1 if any check failed. SKIP is only used
# when the runner cannot provide a condition (e.g. a window wider than its 1024 px screen) and is reported as unverified.
# Screenshots: the visible window from the screen (CopyFromScreen) and PrintWindow, both checked against Concept D
# colours, so a black or empty capture is a failure, never a success.
# Only fictional places are typed. The app log never contains them (checked).
# Saved as UTF-8 with BOM: Windows PowerShell 5.1 would otherwise read the accents as ANSI.
param(
    [Parameter(Mandatory = $true)][string]$AppDir,
    [Parameter(Mandatory = $true)][string]$OutDir
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 3.0
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$shots = Join-Path $OutDir 'screenshots'
$logs = Join-Path $OutDir 'logs'
New-Item -ItemType Directory -Force -Path $shots, $logs | Out-Null
$results = New-Object System.Collections.Generic.List[string]
$failed = 0
$skipped = 0
$started = Get-Date

trap {
    $line = "CHECK script_error FAIL $($_.Exception.Message) at line $($_.InvocationInfo.ScriptLineNumber)"
    Write-Host $line
    $results.Add($line)
    Get-Process -Name MetroPocket -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    if ((Get-Variable animOriginal -ErrorAction SilentlyContinue) -and ('Native' -as [type])) { [Native]::SetClientAnimations($animOriginal) | Out-Null }
    if ((Get-Variable modeChanged -ErrorAction SilentlyContinue) -and $modeChanged) { [Native]::RestoreMode() | Out-Null }
    $results | Out-File (Join-Path $OutDir 'ui-probe-results.txt') -Encoding utf8
    exit 1
}

function Check([string]$name, [bool]$ok, [string]$detail = '') {
    $line = "CHECK $name $(if ($ok) { 'PASS' } else { 'FAIL' }) $detail"
    Write-Host $line
    $script:results.Add($line)
    if (-not $ok) { $script:failed++ }
}

function Skip([string]$name, [string]$detail) {
    $line = "CHECK $name SKIP $detail"
    Write-Host $line
    $script:results.Add($line)
    $script:skipped++
}

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing, System.Windows.Forms
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Runtime.InteropServices;
public static class Native {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, int d, UIntPtr e);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int attr, out RECT r, int size);
    [DllImport("user32.dll", SetLastError = true)] public static extern uint SendInput(uint n, INPUT[] inputs, int size);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint action, uint param, ref bool value, uint ini);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint action, uint param, IntPtr value, uint ini);
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
        public int dmFields, dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
        public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels;
        public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
        public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettings(ref DEVMODE dm, int flags);
    [DllImport("user32.dll")] static extern int ChangeDisplaySettings(IntPtr dm, int flags);

    /// Display modes the adapter offers ("WxH").
    public static string[] Modes() {
        var set = new System.Collections.Generic.SortedSet<string>();
        var dm = new DEVMODE(); dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
        for (int i = 0; EnumDisplaySettings(null, i, ref dm); i++) set.Add(dm.dmPelsWidth + "x" + dm.dmPelsHeight);
        var a = new string[set.Count]; set.CopyTo(a); return a;
    }

    /// Temporary mode change (CDS_FULLSCREEN: never written to the registry, undone by RestoreMode or at process end).
    public static int SetMode(int w, int h) {
        var dm = new DEVMODE(); dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
        if (!EnumDisplaySettings(null, -1, ref dm)) return -100;
        dm.dmPelsWidth = w; dm.dmPelsHeight = h; dm.dmFields = 0x80000 | 0x100000;
        return ChangeDisplaySettings(ref dm, 4);
    }
    public static int RestoreMode() { return ChangeDisplaySettings(IntPtr.Zero, 0); }

    /// "Show animations in Windows" (SPI_GET/SETCLIENTAREAANIMATION) for this session only: fWinIni = 0, never saved.
    public static bool ClientAnimations() { bool v = false; SystemParametersInfo(0x1042, 0, ref v, 0); return v; }
    public static bool SetClientAnimations(bool on) { return SystemParametersInfo(0x1043, 0, on ? new IntPtr(1) : IntPtr.Zero, 0); }
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)] public struct InputUnion { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public InputUnion u; }

    /// Visible frame (DWMWA_EXTENDED_FRAME_BOUNDS); GetWindowRect also covers the invisible resize border.
    public static RECT VisibleRect(IntPtr h) {
        RECT r;
        if (DwmGetWindowAttribute(h, 9, out r, Marshal.SizeOf(typeof(RECT))) != 0) GetWindowRect(h, out r);
        return r;
    }

    public static void Click(int x, int y) {
        SetCursorPos(x, y);
        System.Threading.Thread.Sleep(80);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(50);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
    }

    public static void Wheel(int x, int y, int notches) {
        SetCursorPos(x, y);
        System.Threading.Thread.Sleep(40);
        for (int i = 0; i < Math.Abs(notches); i++) {
            mouse_event(0x0800, 0, 0, notches < 0 ? -120 : 120, UIntPtr.Zero);
            System.Threading.Thread.Sleep(60);
        }
    }

    /// Real drag with the left button (window edge resize).
    public static void Drag(int x1, int y1, int x2, int y2) {
        SetCursorPos(x1, y1);
        System.Threading.Thread.Sleep(150);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(150);
        for (int i = 1; i <= 20; i++) {
            SetCursorPos(x1 + (x2 - x1) * i / 20, y1 + (y2 - y1) * i / 20);
            System.Threading.Thread.Sleep(30);
        }
        System.Threading.Thread.Sleep(150);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
    }

    static INPUT Key(ushort vk, bool up) {
        var i = new INPUT { type = 1 };
        i.u.ki = new KEYBDINPUT { wVk = vk, dwFlags = up ? 0x0002u : 0u };
        return i;
    }

    /// Key chord with real virtual-key events, e.g. Ctrl+2 = (0x11, 0x32).
    public static uint Chord(params ushort[] vks) {
        var list = new System.Collections.Generic.List<INPUT>();
        foreach (var v in vks) list.Add(Key(v, false));
        for (int i = vks.Length - 1; i >= 0; i--) list.Add(Key(vks[i], true));
        uint n = 0;
        foreach (var k in list) { n += SendInput(1, new[] { k }, Marshal.SizeOf(typeof(INPUT))); System.Threading.Thread.Sleep(30); }
        return n;
    }

    /// Real keyboard events (KEYEVENTF_UNICODE), one character at a time.
    public static uint TypeUnicode(string s) {
        uint sent = 0;
        foreach (char c in s) {
            var down = new INPUT { type = 1 }; down.u.ki = new KEYBDINPUT { wScan = c, dwFlags = 0x0004 };
            var up = new INPUT { type = 1 }; up.u.ki = new KEYBDINPUT { wScan = c, dwFlags = 0x0004 | 0x0002 };
            sent += SendInput(2, new[] { down, up }, Marshal.SizeOf(typeof(INPUT)));
            System.Threading.Thread.Sleep(15);
        }
        return sent;
    }

    public static Bitmap CaptureScreen(int l, int t, int r, int b) {
        var bmp = new Bitmap(Math.Max(1, r - l), Math.Max(1, b - t));
        using (var g = Graphics.FromImage(bmp)) g.CopyFromScreen(l, t, 0, 0, bmp.Size);
        return bmp;
    }

    public static Bitmap CapturePrintWindow(IntPtr h) {
        RECT r; GetWindowRect(h, out r);
        var b = new Bitmap(r.Right - r.Left, r.Bottom - r.Top);
        using (var g = Graphics.FromImage(b)) {
            IntPtr hdc = g.GetHdc();
            PrintWindow(h, hdc, 2); // PW_RENDERFULLCONTENT
            g.ReleaseHdc(hdc);
        }
        return b;
    }

    /// Share of sampled pixels within `tol` of the colour, and number of distinct sampled colours.
    public static double ColourShare(Bitmap b, int rgb, int tol, out int distinct) {
        int r0 = (rgb >> 16) & 255, g0 = (rgb >> 8) & 255, b0 = rgb & 255, hit = 0, n = 0;
        var seen = new System.Collections.Generic.HashSet<int>();
        for (int y = 0; y < b.Height; y += 3) for (int x = 0; x < b.Width; x += 3) {
            var p = b.GetPixel(x, y); n++;
            if (seen.Count < 5000) seen.Add(p.ToArgb());
            if (Math.Abs(p.R - r0) <= tol && Math.Abs(p.G - g0) <= tol && Math.Abs(p.B - b0) <= tol) hit++;
        }
        distinct = seen.Count;
        return n == 0 ? 0 : (double)hit / n;
    }

    public static string Hash(Bitmap b) {
        using (var ms = new System.IO.MemoryStream()) {
            b.Save(ms, System.Drawing.Imaging.ImageFormat.Png);
            using (var sha = System.Security.Cryptography.SHA256.Create()) return Convert.ToBase64String(sha.ComputeHash(ms.ToArray()));
        }
    }
}
'@
[Native]::SetProcessDPIAware() | Out-Null

$AE = [System.Windows.Automation.AutomationElement]
$TS = [System.Windows.Automation.TreeScope]
$CT = [System.Windows.Automation.ControlType]
function Cond($prop, $value) { New-Object System.Windows.Automation.PropertyCondition($prop, $value) }
function And2($a, $b) { [System.Windows.Automation.AndCondition]::new([System.Windows.Automation.Condition[]]@($a, $b)) }

$exe = Join-Path $AppDir 'MetroPocket.exe'
$work = Join-Path $env:RUNNER_TEMP ("mp-ui-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $work | Out-Null
$settings = Join-Path $work 'settings.json'
# Fictional places only (accents typed through real keyboard events).
$address = "8 rue de l'Exemple-Côté, 94300 Vincennes"
$station = "Gare de l'Exemple"
$VK_CTRL = 0x11; $VK_SHIFT = 0x10; $VK_TAB = 0x09; $VK_RETURN = 0x0D

$screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$os = Get-CimInstance Win32_OperatingSystem
Write-Host "env: $($os.Caption) $($os.Version); screen $($screen.Width)x$($screen.Height); session $((Get-Process -Id $PID).SessionId)"
Check 'exe_exists' (Test-Path $exe) $exe
Check 'icon_bundled' (Test-Path (Join-Path $AppDir 'Assets\MetroPocket.ico')) 'Assets\MetroPocket.ico'
$exeIcon = [System.Drawing.Icon]::ExtractAssociatedIcon($exe)
Check 'exe_has_app_icon' ($null -ne $exeIcon -and $exeIcon.Width -gt 0) 'icon embedded in MetroPocket.exe (ApplicationIcon)'

# ---------------------------------------------------------------- helpers

function Launch([string]$tag, [string[]]$appArgs) {
    $log = Join-Path $logs "$tag.log"
    if (Test-Path $log) { Remove-Item $log }
    $env:MP_TEST_LOG = $log
    $t0 = Get-Date
    $p = Start-Process -FilePath $exe -ArgumentList $appArgs -PassThru -RedirectStandardError (Join-Path $logs "$tag.stderr.txt")
    $null = $p.Handle
    $w = $null
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt 60 -and -not $p.HasExited) {
        $w = $AE::RootElement.FindFirst($TS::Children, (And2 (Cond $AE::ProcessIdProperty $p.Id) (Cond $AE::ControlTypeProperty $CT::Window)))
        if ($w) { break }
        Start-Sleep -Milliseconds 250
    }
    $s = [pscustomobject]@{ Tag = $tag; P = $p; W = $w; Log = $log; Seconds = ((Get-Date) - $t0).TotalSeconds }
    Check "${tag}_window" ($null -ne $w) ("WinUI window found by UI Automation after {0:N1} s" -f $s.Seconds)
    if ($w) {
        Check "${tag}_ready" ((WaitLog $s 'ready=1' 30) -and (WaitLog $s 'rendered=1' 30)) 'ready=1 and rendered=1 in the app log'
        Focus $s
    } else {
        Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $t0 } -ErrorAction SilentlyContinue |
            Select-Object -First 10 | Format-List TimeCreated, ProviderName, Message | Out-File (Join-Path $logs "$tag.events.txt")
    }
    return $s
}

function Focus($s) {
    $h = [IntPtr]$s.W.Current.NativeWindowHandle
    [Native]::ShowWindow($h, 9) | Out-Null
    [Native]::SetForegroundWindow($h) | Out-Null
    Start-Sleep -Milliseconds 300
}

function LogText($s) { if (Test-Path $s.Log) { [IO.File]::ReadAllText($s.Log, [Text.Encoding]::UTF8) } else { '' } }

function WaitLog($s, [string]$pattern, [int]$seconds) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    do {
        if ((LogText $s) -match $pattern) { return $true }
        Start-Sleep -Milliseconds 150
    } while ($sw.Elapsed.TotalSeconds -lt $seconds)
    return $false
}

function CountLog($s, [string]$pattern) { ([regex]::Matches((LogText $s), $pattern)).Count }

function LastState($s) {
    $m = [regex]::Matches((LogText $s), 'state [^\r\n]*')
    if ($m.Count -eq 0) { return '' }
    return $m[$m.Count - 1].Value
}

function WaitState($s, [string]$pattern, [int]$seconds = 10) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    do {
        if ((LastState $s) -match $pattern) { return $true }
        Start-Sleep -Milliseconds 150
    } while ($sw.Elapsed.TotalSeconds -lt $seconds)
    return $false
}

function Find($s, [string]$id, [int]$seconds = 5) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    do {
        $e = $s.W.FindFirst($TS::Descendants, (Cond $AE::AutomationIdProperty $id))
        if ($e) { return $e }
        Start-Sleep -Milliseconds 150
    } while ($sw.Elapsed.TotalSeconds -lt $seconds)
    return $null
}

function Has($s, [string]$id) { $null -ne $s.W.FindFirst($TS::Descendants, (Cond $AE::AutomationIdProperty $id)) }

function FindAllId($s, [string]$id) { $s.W.FindAll($TS::Descendants, (Cond $AE::AutomationIdProperty $id)) }

function NameOf($s, [string]$id) { $e = Find $s $id 3; if ($e) { $e.Current.Name } else { '<missing>' } }

function Rect($e) { $e.Current.BoundingRectangle }

# A real on-screen rectangle (elements scrolled out of view report an empty one; comparisons with it prove nothing).
function RectOk($r) { -not $r.IsEmpty -and -not [double]::IsInfinity($r.Top) -and -not [double]::IsInfinity($r.Left) -and $r.Width -gt 0 -and $r.Height -gt 0 }

function Content($s) { Find $s 'content' }

# Real mouse wheel over the content until the element is fully visible (max 30 notches).
# Accessibility (TASK 011-B): every control the user can operate has a spoken name (UI Automation Name).
# Scrollbar parts and the system caption buttons are excluded (they belong to the platform, not the app).
function UnnamedControls($s) {
    $types = @($CT::Button, $CT::Edit, $CT::RadioButton, $CT::CheckBox, $CT::ComboBox, $CT::Hyperlink, $CT::Slider)
    $missing = @()
    foreach ($t in $types) {
        foreach ($e in $s.W.FindAll($TS::Descendants, (Cond $AE::ControlTypeProperty $t))) {
            $id = $e.Current.AutomationId
            if ($id -match '^(Vertical|Horizontal)' -or $id -in @('Minimize', 'Maximize', 'Close', 'Restore')) { continue }
            if ([string]::IsNullOrWhiteSpace($e.Current.Name)) { $missing += "$($e.Current.ControlType.ProgrammaticName -replace 'ControlType\.', '') id='$id'" }
        }
    }
    return ,$missing
}

function CheckNamed($s, [string]$where) {
    $m = UnnamedControls $s
    Check "a11y_controls_named_$where" ($m.Count -eq 0) $(if ($m.Count) { ($m | Select-Object -First 5) -join '; ' } else { 'every button, field, radio and switch has a name' })
}

function InContent($e) {
    $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
    $p = $walker.GetParent($e)
    while ($p -and $p.Current.ControlType -ne $CT::Window) {
        if ($p.Current.AutomationId -eq 'content') { return $true }
        $p = $walker.GetParent($p)
    }
    return $false
}

# Real mouse wheel over the content until the element is fully visible. WinUI gives elements scrolled out of view an
# empty rectangle, so the direction comes from the read-only scroll position (ScrollPattern): first up to the top,
# then down to the end. Scrolling itself is always the real wheel.
function Visible($e, $cr) {
    $r = Rect $e
    return (-not $r.IsEmpty) -and (-not $e.Current.IsOffscreen) -and $r.Height -gt 0 -and $r.Top -ge $cr.Top - 1 -and $r.Bottom -le $cr.Bottom + 1
}

function ScrollTo($s, [string]$id) {
    $first = Find $s $id 3
    if (-not $first) { return $null }
    if (-not (InContent $first)) { return $first }  # top bar / bottom tabs: always visible
    $c = Content $s
    $cr = Rect $c
    $sp = $c.GetCurrentPattern([System.Windows.Automation.ScrollPattern]::Pattern)
    $x = [int]($cr.X + $cr.Width / 2); $y = [int]($cr.Y + $cr.Height / 2)
    foreach ($dir in @(0, 1, -1)) {
        for ($i = 0; $i -lt 40; $i++) {
            $e = Find $s $id 2
            if (-not $e) { return $null }
            if (Visible $e $cr) { return $e }
            if ($dir -eq 0) {
                # Known position: go straight towards it.
                $r = Rect $e
                if ($r.IsEmpty -or [double]::IsInfinity($r.Top)) { break }
                $step = if ($r.Top -lt $cr.Top) { 1 } else { -1 }
            } else {
                $step = $dir
                $pct = $sp.Current.VerticalScrollPercent
                if (($dir -eq 1 -and $pct -le 0) -or ($dir -eq -1 -and $pct -ge 100) -or $pct -lt 0) { break }
            }
            [Native]::Wheel($x, $y, $step)
            Start-Sleep -Milliseconds 250
        }
    }
    $e = Find $s $id 1
    if ($e) { Write-Host ("diag: '{0}' not fully visible: rect {1}, content {2}, offscreen {3}, scroll {4:N0}%" -f $id, (Rect $e), $cr, $e.Current.IsOffscreen, $sp.Current.VerticalScrollPercent) }
    return $null
}

# Real click at the element centre. The element is found again right before the click (a rebuild may have replaced
# it); an element without a usable rectangle is retried, never clicked at a guessed position.
function ClickId($s, [string]$id) {
    for ($try = 0; $try -lt 5; $try++) {
        $null = ScrollTo $s $id
        $e = Find $s $id 2
        if ($e) {
            $r = Rect $e
            if (-not $r.IsEmpty -and -not [double]::IsNaN($r.X) -and -not [double]::IsInfinity($r.X) -and $r.Width -gt 0) {
                [Native]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2))
                Start-Sleep -Milliseconds 350
                return $true
            }
        }
        Start-Sleep -Milliseconds 300
    }
    return $false
}

function Keys([int[]]$vks) { [Native]::Chord([uint16[]]$vks) | Out-Null; Start-Sleep -Milliseconds 400 }

function ValueOf($e) { $e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value }

# Every button and text field inside the window horizontally (no clipped control); returns the offending ids.
function Clipped($s) {
    $wr = [Native]::VisibleRect([IntPtr]$s.W.Current.NativeWindowHandle)
    $or = [System.Windows.Automation.OrCondition]::new([System.Windows.Automation.Condition[]]@((Cond $AE::ControlTypeProperty $CT::Button), (Cond $AE::ControlTypeProperty $CT::Edit)))
    $bad = @()
    $n = 0
    foreach ($e in $s.W.FindAll($TS::Descendants, $or)) {
        if ($e.Current.IsOffscreen) { continue }
        $id = $e.Current.AutomationId
        # Caption buttons and the ScrollViewer's own scroll bar parts are not app controls.
        if (-not $id -or $id -match '^(Minimize|Maximize|Close|Vertical|Horizontal)' -or $e.Current.ClassName -in @('RepeatButton', 'Thumb')) { continue }
        $r = Rect $e
        if (-not (RectOk $r)) { continue }  # scrolled out of view (same as IsOffscreen)
        $n++
        if ($r.Left -lt $wr.Left - 1 -or $r.Right -gt $wr.Right + 1 -or $r.Width -lt 20) { $bad += $id }
    }
    return @{ Count = $n; Bad = $bad }
}

# Text inside the LCD stays inside it (no cut-off line).
function CheckLcdText($s, [string]$name) {
    $dev = Rect (Find $s 'lcd-device')
    $bad = @()
    if (-not (RectOk $dev)) { $bad += 'lcd-device not on screen' }
    foreach ($id in @('leave-by', 'countdown', 'mochi-bubble', 'countdown-label')) {
        $e = Find $s $id 1
        if (-not $e) { continue }
        $r = Rect $e
        if (-not (RectOk $r)) { $bad += "$id not on screen"; continue }
        if ($r.Left -lt $dev.Left - 1 -or $r.Right -gt $dev.Right + 1) { $bad += ("{0} x {1:N0}-{2:N0}" -f $id, $r.Left, $r.Right) }
    }
    Check "lcd_text_inside_$name" ($bad.Count -eq 0) ("LCD x {0:N0}-{1:N0}; outside: {2}" -f $dev.Left, $dev.Right, ($bad -join ', '))
}

# Every timeline row has a sensible height (a row must never push the rest of the route off screen).
function CheckTimelineRows($s, [string]$name) {
    # Rows scrolled out of view have an empty rectangle: measure the rows on screen, then scroll to the last one.
    $all = @(FindAllId $s 'timeline-row')
    $hs = @($all | ForEach-Object { Rect $_ } | Where-Object { -not $_.IsEmpty -and -not [double]::IsInfinity($_.Height) -and $_.Height -gt 0 } | ForEach-Object { [int]$_.Height })
    $max = ($hs | Measure-Object -Maximum).Maximum
    Check "timeline_row_heights_$name" ($hs.Count -ge 2 -and $max -le 160) "$($all.Count) rows, $($hs.Count) on screen, heights $($hs -join ',') px (max 160)"
    $last = ScrollTo $s "timeline-time-$($all.Count - 1)"
    Check "timeline_last_row_reachable_$name" ($null -ne $last) "arrival row '$(if ($last) { $last.Current.Name })' scrolled into view with the wheel"
}

function CheckFits($s, [string]$name) {
    $c = Clipped $s
    Check "fits_$name" ($c.Bad.Count -eq 0 -and $c.Count -gt 0) "$($c.Count) visible controls inside the window width; clipped: $($c.Bad -join ', ')"
}

# Screenshot of the visible window (screen) + PrintWindow, checked against the Concept D shell / paper colours.
function Shot($s, [string]$name) {
    Focus $s
    Start-Sleep -Milliseconds 400
    $h = [IntPtr]$s.W.Current.NativeWindowHandle
    $r = [Native]::VisibleRect($h)
    $onScreen = $r.Left -ge 0 -and $r.Top -ge 0 -and $r.Right -le $screen.Width -and $r.Bottom -le $screen.Height
    $kinds = if ($onScreen) { @('screen', 'printwindow') } else { @('printwindow') }
    foreach ($kind in $kinds) {
        $bmp = if ($kind -eq 'screen') { [Native]::CaptureScreen($r.Left, $r.Top, $r.Right, $r.Bottom) } else { [Native]::CapturePrintWindow($h) }
        $file = Join-Path $shots "$name-$kind.png"
        $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
        $d1 = 0; $d2 = 0
        $shell = [Native]::ColourShare($bmp, 0xE5E3D7, 6, [ref]$d1)
        $paper = [Native]::ColourShare($bmp, 0xF4F2E8, 6, [ref]$d2)
        $size = "$($bmp.Width)x$($bmp.Height)"
        $bmp.Dispose()
        Check "shot_$name`_$kind" ((($shell + $paper) -gt 0.35) -and ($d1 -gt 20)) ("shell {0:P0} + paper {1:P0}, {2} colours, {3}" -f $shell, $paper, $d1, $size)
    }
    if (-not $onScreen) { Write-Host "note: $name is larger than the $($screen.Width)x$($screen.Height) screen, PrintWindow only" }
}

function ShotElement($s, [string]$id, [string]$name) {
    $e = ScrollTo $s $id
    if (-not $e) { return $false }
    $r = Rect $e
    $bmp = [Native]::CaptureScreen([int]$r.Left, [int]$r.Top, [int]$r.Right, [int]$r.Bottom)
    $bmp.Save((Join-Path $shots "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    return $true
}

# Distinct images of an element area over ~1.6 s (animation on screen).
function AnimationImages($s, [string]$id) {
    $e = ScrollTo $s $id
    if (-not $e) { return 0 }
    $r = Rect $e
    if ($r.IsEmpty -or $r.Width -lt 4) { return 0 }
    $set = @{}
    for ($i = 0; $i -lt 16; $i++) {
        $bmp = [Native]::CaptureScreen([int]$r.Left, [int]$r.Top, [int]$r.Right, [int]$r.Bottom)
        $set[[Native]::Hash($bmp)] = 1
        $bmp.Dispose()
        Start-Sleep -Milliseconds 100
    }
    return $set.Count
}

function Close($s) {
    if (-not $s.W) { return }
    $wp = $s.W.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern)
    $wp.Close()
    $exited = $s.P.WaitForExit(20000)
    Check "$($s.Tag)_exit0" ($exited -and $s.P.ExitCode -eq 0 -and (WaitLog $s 'closed=1' 3) -and (WaitLog $s 'exit=0' 3)) "exited=$exited code=$(if ($exited) { $s.P.ExitCode } else { 'n/a' }), closed=1 and exit=0 logged"
    if (-not $exited) { Stop-Process -Id $s.P.Id -Force -ErrorAction SilentlyContinue }
}

# The app follows Windows "Show animations" (UISettings.AnimationsEnabled). Server runners often have it off, so the
# probe checks both: static Mochi with it off, animated with it on (set for this session only, restored at the end).
$animOriginal = [Native]::ClientAnimations()
Write-Host "env: Windows 'Show animations' = $animOriginal"

# ---------------------------------------------------------------- 0. animations off → static Mochi (reduced motion)
[Native]::SetClientAnimations($false) | Out-Null
$s = Launch 'reduced' @('--reset', "--settings=$settings", '--size=1000x720', '--lang=fr')
if ($s.W) {
    Check 'reduced_motion_logged' (WaitLog $s 'ready=1 .*animations=0' 5) 'app reads Show animations = off'
    $names = @{}
    for ($i = 0; $i -lt 10; $i++) { $names[(Find $s 'mochi').Current.HelpText] = 1; Start-Sleep -Milliseconds 120 }
    Check 'reduced_motion_static' ($names.Count -eq 1) "frames seen: $($names.Keys -join ' | ')"
    Close $s
}
$animSet = [Native]::SetClientAnimations($true)
Check 'animations_on_for_test' ($animSet -and [Native]::ClientAnimations()) 'Show animations turned on for this session (not saved)'

# ---------------------------------------------------------------- 1. error exits (before any window)
$errCases = @(
    @{ A = @('--bogus'); C = 2; N = 'unknown_option' },
    @{ A = @('--scenario=nope'); C = 2; N = 'unknown_scenario' },
    @{ A = @('--screen=nope'); C = 2; N = 'bad_screen' },
    @{ A = @('--size=10x10'); C = 2; N = 'bad_size' },
    @{ A = @('--data-dir=' + (Join-Path $work 'missing')); C = 1; N = 'missing_data' }
)
foreach ($case in $errCases) {
    $err = Join-Path $logs "error-$($case.N).txt"
    $p = Start-Process -FilePath $exe -ArgumentList $case.A -PassThru -Wait -RedirectStandardError $err
    $text = if (Test-Path $err) { [IO.File]::ReadAllText($err) } else { '' }
    Check "error_exit_$($case.N)" (($p.ExitCode -eq $case.C) -and ($text -match '^ERROR: ')) "code=$($p.ExitCode) expected=$($case.C) stderr=$($text.Trim())"
}

# ---------------------------------------------------------------- 2. first launch: FR, regular window, reset settings
$s = Launch 'run1' @('--reset', "--settings=$settings", '--size=1000x720', '--lang=fr')
if (-not $s.W) { $results | Out-File (Join-Path $OutDir 'ui-probe-results.txt') -Encoding utf8; exit 1 }
Check 'title' ($s.W.Current.Name -eq 'Métro Pocket') "window title '$($s.W.Current.Name)'"
Check 'layout_regular' (WaitState $s 'screen=home layout=regular') (LastState $s)
Check 'animations_logged' (WaitLog $s 'ready=1 .*animations=1' 5) 'app reads Show animations = on'

Check 'regular_top_tabs' ((Has $s 'top-tabs') -and -not (Has $s 'bottom-tabs')) 'top tabs, no bottom tabs'
Check 'demo_marks' ((NameOf $s 'demo-badge') -match 'DEMO' -and (Has $s 'lcd-demo')) "top bar '$(NameOf $s 'demo-badge')' + LCD badge"
$cd = NameOf $s 'countdown'
Check 'countdown_shown' ($cd -match '^Départ dans 1[78] min$') "countdown '$cd'"
Check 'leave_by_plus_one' ((NameOf $s 'leave-by-time') -eq '00:07+1') "leave by '$(NameOf $s 'leave-by-time')'"
Check 'mochi_bubble' ((NameOf $s 'mochi-bubble') -eq 'Prépare-toi !') "bubble '$(NameOf $s 'mochi-bubble')'"
foreach ($id in @('card-last-ride', 'card-next', 'route-start', 'last-boarding', 'arrival', 'plus-one-note', 'catch-badge', 'next-in', 'track', 'sim-note', 'catch-rule', 'see-route')) {
    Check "home_has_$id" (Has $s $id) ''
}
Check 'next_departure_text' ((NameOf $s 'next-in') -match '^dans \d+ min$') "next '$(NameOf $s 'next-in')', badge '$(NameOf $s 'catch-badge')'"
$dev = Rect (Find $s 'lcd-device'); $card = Rect (Find $s 'card-last-ride')
Check 'regular_lcd_left_of_cards' ((RectOk $dev) -and (RectOk $card) -and $dev.Right -le $card.Left + 1) ("LCD x {0:N0}-{1:N0}, cards from x {2:N0}" -f $dev.Left, $dev.Right, $card.Left)
CheckFits $s 'home_regular_fr'
CheckLcdText $s 'regular_fr'
$mochi = Find $s 'mochi'
$names = @{}
for ($i = 0; $i -lt 14; $i++) { $names[$mochi.Current.HelpText] = 1; Start-Sleep -Milliseconds 120 }
Check 'mochi_frames_state' ($names.Count -eq 2 -and ($names.Keys -join ',') -match 'Mochi READY frame') "seen: $($names.Keys -join ' | ')"
$mi = AnimationImages $s 'mochi'
Check 'mochi_pixels_animate' ($mi -ge 2) "$mi distinct images of the Mochi area in 1.6 s"
$ti = AnimationImages $s 'track'
Check 'train_pixels_animate' ($ti -ge 2) "$ti distinct images of the simulated track in 1.6 s"
Shot $s 'home-fr-regular'
CheckNamed $s 'home_fr'

# Countdown + clicks while the countdown changes: tab clicks every ~2.5 s for 65 s (one DEMO minute boundary).
$first = LastState $s
$clicks = 0; $missed = @()
$sw = [Diagnostics.Stopwatch]::StartNew()
while ($sw.Elapsed.TotalSeconds -lt 65) {
    $target = if ($clicks % 2 -eq 0) { 'route' } else { 'home' }
    $before = CountLog $s "go=$target"
    $null = ClickId $s "tab-$target"
    $clicks++
    if (-not (WaitLog $s ("(?s)" + ("go=$target.*" * ($before + 1))) 3)) { $missed += "$clicks($target)" }
    elseif (-not (WaitState $s "screen=$target" 3)) { $missed += "$clicks($target screen)" }
    Start-Sleep -Milliseconds 2200
}
Check 'clicks_during_countdown' ($missed.Count -eq 0) "$clicks real tab clicks over 65 s, lost: $($missed -join ', ')"
Check 'countdown_decreases' ((LogText $s) -match 'remaining=16 ') "start '$($first -replace '.*(remaining=\S+).*', '$1')' → later remaining=16 seen: $((LogText $s) -match 'remaining=16 ')"
if ((LastState $s) -notmatch 'screen=home') { $null = ClickId $s 'tab-home'; $null = WaitState $s 'screen=home' }

# See route (real click) → Route screen
Check 'see_route_click' ((ClickId $s 'see-route') -and (WaitState $s 'screen=route')) (LastState $s)
foreach ($id in @('route-summary', 'route-timeline', 'route-duration', 'route-leave-by', 'next-day-note', 'route-demo-note')) { Check "route_has_$id" (Has $s $id) '' }
$rows = (FindAllId $s 'timeline-row').Count
Check 'route_timeline_rows' ($rows -ge 5) "$rows rows (origin, walk, boarding, ride, alight, …, home)"
Check 'route_duration' ((Find $s 'route-duration').Current.Name -ne $null) ''
Check 'route_leave_by' ((NameOf $s 'route-leave-by') -eq '00:07+1') "'$(NameOf $s 'route-leave-by')'"
$lastTime = NameOf $s "timeline-time-$($rows - 1)"
Check 'route_arrival_plus_one' ($lastTime -match '\+1$') "arrival row '$lastTime'"
CheckFits $s 'route_regular_fr'
CheckTimelineRows $s 'regular_fr'
Shot $s 'route-fr-regular'
CheckNamed $s 'route_fr'

# Keyboard: Ctrl+1 home, Tab to "Voir le trajet", Enter
Keys @($VK_CTRL, 0x31)
Check 'shortcut_ctrl1_home' (WaitState $s 'screen=home') (LastState $s)
$reached = $false
for ($i = 0; $i -lt 25 -and -not $reached; $i++) {
    Keys @($VK_TAB)
    $f = [System.Windows.Automation.AutomationElement]::FocusedElement
    if ($f -and $f.Current.AutomationId -eq 'see-route') { $reached = $true }
}
Check 'keyboard_tab_focus' $reached "Tab key reached 'see-route' after $i presses"
if ($reached) {
    Keys @($VK_RETURN)
    Check 'keyboard_enter_activates' (WaitState $s 'screen=route') (LastState $s)
}
Keys @($VK_CTRL, 0x33)
Check 'shortcut_ctrl3_settings' (WaitState $s 'screen=settings') (LastState $s)
foreach ($id in @('settings-card', 'demo-tools', 'settings-address', 'settings-search', 'settings-search-note', 'location-note', 'prim-note', 'lang-fr', 'lang-en', 'settings-save')) { Check "settings_has_$id" (Has $s $id) '' }
Check 'search_unavailable' (-not (Find $s 'settings-search').Current.IsEnabled) "search button disabled: '$(NameOf $s 'settings-search')'"
CheckFits $s 'settings_regular_fr'
Shot $s 'settings-fr-regular'
CheckNamed $s 'settings_fr'

# Clipboard (TASK 010-E): paste a virtual value with Ctrl+V, copy it back out with Ctrl+A / Ctrl+C, then clear the box.
$clip = "12 avenue de l'Exemple-Pâquerette, 75000 Paris"
Set-Clipboard -Value $clip
Check 'paste_focus_by_click' ((ClickId $s 'settings-address') -and (Find $s 'settings-address').Current.HasKeyboardFocus) ''
Keys @($VK_CTRL, 0x56)
Start-Sleep -Milliseconds 300
$pasted = ValueOf (Find $s 'settings-address')
Check 'paste_ctrl_v' ($pasted -eq $clip) "value length $($pasted.Length)/$($clip.Length)"
Set-Clipboard -Value 'placeholder'
Keys @($VK_CTRL, 0x41)
Keys @($VK_CTRL, 0x43)
$copied = (Get-Clipboard -Raw)
Check 'copy_ctrl_c' ($copied -eq $clip) "clipboard length $(if ($copied) { $copied.Length } else { 0 })/$($clip.Length)"
Keys @($VK_CTRL, 0x41)
Keys @(0x08)
Check 'clear_after_clipboard' ((ValueOf (Find $s 'settings-address')) -eq '') ''

# Typing into the address (real click + real keys) while the clock runs: no rebuild interrupts it.
$rebuildsBefore = CountLog $s 'state '
$box = Find $s 'settings-address'
Check 'address_focus_by_click' ((ClickId $s 'settings-address') -and (Find $s 'settings-address').Current.HasKeyboardFocus) ''
$sent = [Native]::TypeUnicode($address)
Start-Sleep -Milliseconds 500
$box = Find $s 'settings-address'
Check 'address_typed' ((ValueOf $box) -eq $address) "sent $sent key events, value length $((ValueOf $box).Length)/$($address.Length)"
Check 'typing_not_interrupted' ((CountLog $s 'state ') -eq $rebuildsBefore -and $box.Current.HasKeyboardFocus) "no rebuild while typing, focus kept"
Check 'unsaved_hint' ((NameOf $s 'settings-status') -eq 'Modifications non enregistrées.') "'$(NameOf $s 'settings-status')'"
# Location switch off → manual station field (real click)
Check 'location_switch_click' ((ClickId $s 'settings-location') -and (WaitLog $s 'use_location=0' 3)) ''
Check 'manual_field_shown' ((ClickId $s 'settings-manual') -and (Find $s 'settings-manual').Current.HasKeyboardFocus) ''
$null = [Native]::TypeUnicode($station)
Start-Sleep -Milliseconds 300
Check 'manual_typed' ((ValueOf (Find $s 'settings-manual')) -eq $station) ''
Check 'save_click' ((ClickId $s 'settings-save') -and (WaitLog $s "save=ok len=$($address.Length) manual_len=$($station.Length) use_location=0" 5)) ''
Check 'saved_message' ((NameOf $s 'settings-status') -eq 'Enregistré sur cet appareil.') "'$(NameOf $s 'settings-status')'"
$json = if (Test-Path $settings) { [IO.File]::ReadAllText($settings, [Text.Encoding]::UTF8) } else { '' }
Check 'settings_file' ($json.Contains($address) -and $json.Contains($station)) $settings
Shot $s 'settings-fr-saved'
Keys @($VK_CTRL, 0x31)
Check 'origin_is_manual_station' ((WaitState $s 'screen=home') -and (NameOf $s 'origin-label') -eq $station) "origin '$(NameOf $s 'origin-label')'"
Keys @($VK_CTRL, 0x33)
$null = WaitState $s 'screen=settings'

# DEMO clock: pause / resume / restart (real clicks, scrolled into view with the mouse wheel)
Check 'pause_click' ((ClickId $s 'demo-pause') -and (WaitLog $s 'paused=1' 3)) ''
$c1 = NameOf $s 'demo-clock'; Start-Sleep -Seconds 2; $c2 = NameOf $s 'demo-clock'
Check 'clock_paused' ($c1 -eq $c2 -and $c1 -match ' II$') "'$c1' → '$c2'"
Check 'pause_status_text' ((NameOf $s 'demo-clock-status') -ne '<missing>') "'$(NameOf $s 'demo-clock-status')'"
Shot $s 'settings-fr-demo-tools'
Check 'resume_click' ((ClickId $s 'demo-pause') -and (WaitLog $s 'paused=0' 3)) ''
Start-Sleep -Milliseconds 1500
$c3 = NameOf $s 'demo-clock'
Check 'clock_resumed' ($c3 -ne $c2 -and $c3 -notmatch ' II$') "'$c2' → '$c3'"
Check 'restart_click' ((ClickId $s 'demo-restart') -and (WaitLog $s 'restart=1' 3)) ''
$c4 = NameOf $s 'demo-clock'
Check 'clock_restarted' ($c4 -match '^23:49:0[0-3]') "'$c4' (READY starts at 23:49:00)"

# All 14 DEMO scenarios (real clicks in the DEMO tools); expected Mochi from the shared core at each scenario's start.
$expected = [ordered]@{ 'IDLE' = 'IDLE'; 'READY' = 'READY'; 'RUN' = 'RUN'; 'DEADLINE_PASSED' = 'DEADLINE_PASSED'; 'MISSED' = 'MISSED'; 'UNKNOWN' = 'UNKNOWN';
    'after-midnight' = 'READY'; 'dst-spring' = 'READY'; 'dst-autumn' = 'RUN'; 'transfer-fail' = 'UNKNOWN'; 'no-route' = 'UNKNOWN';
    'permission-denied' = 'UNKNOWN'; 'api-error' = 'UNKNOWN'; 'stale-data' = 'READY' }
foreach ($sc in $expected.Keys) {
    Keys @($VK_CTRL, 0x33)
    $null = WaitState $s 'screen=settings'
    $ok = (ClickId $s "scenario-$sc") -and (WaitState $s "scenario=$([regex]::Escape($sc)) mochi=$($expected[$sc]) " 5)
    Keys @($VK_CTRL, 0x31)
    $atHome = WaitState $s "screen=home .*scenario=$([regex]::Escape($sc)) mochi=$($expected[$sc]) "
    $help = (Find $s 'mochi').Current.HelpText
    $extra = switch ($sc) {
        'stale-data' { Has $s 'stale-note' }
        'UNKNOWN' { (Has $s 'next-unknown') -and (NameOf $s 'countdown') -match '--' -and -not (Has $s 'plus-one-note') }
        'MISSED' { (Has $s 'alert-note') -and -not (Has $s 'leave-by-time') }
        'DEADLINE_PASSED' { Has $s 'alert-note' }
        default { $true }
    }
    Check "scenario_$sc" ($ok -and $atHome -and $help -match "Mochi $($expected[$sc]) frame" -and $extra -and (Has $s 'lcd-demo')) "mochi '$help', DEMO shown, extra check $extra"
    if ($sc -in @('IDLE', 'READY', 'RUN', 'DEADLINE_PASSED', 'MISSED', 'UNKNOWN')) { $null = ShotElement $s 'lcd-device' "mochi-$sc" }
    if ($sc -in @('MISSED', 'UNKNOWN', 'stale-data', 'after-midnight')) { Shot $s "home-fr-$sc" }
}
# MISSED / UNKNOWN on the Route screen
$null = ClickId $s 'tab-settings'; $null = WaitState $s 'screen=settings'
$null = ClickId $s 'scenario-MISSED'; $null = WaitState $s 'scenario=MISSED'
Keys @($VK_CTRL, 0x32)
Check 'route_missed_alert' ((WaitState $s 'screen=route .*mochi=MISSED') -and (Has $s 'route-missed')) ''
Shot $s 'route-fr-MISSED'
Keys @($VK_CTRL, 0x33); $null = WaitState $s 'screen=settings'
$null = ClickId $s 'scenario-UNKNOWN'; $null = WaitState $s 'scenario=UNKNOWN'
Keys @($VK_CTRL, 0x32)
Check 'route_unknown' ((WaitState $s 'screen=route .*mochi=UNKNOWN') -and (Has $s 'route-unknown') -and (Has $s 'route-reason')) "'$(NameOf $s 'route-reason')'"
Keys @($VK_CTRL, 0x33); $null = WaitState $s 'screen=settings'
$null = ClickId $s 'scenario-READY'; $null = WaitState $s 'scenario=READY'

# FR → EN (real click), saved at once
Check 'lang_en_click' ((ClickId $s 'lang-en') -and (WaitLog $s 'language=en saved=1' 3) -and (WaitState $s 'lang=en')) ''
Check 'english_tabs' ((NameOf $s 'tab-home') -eq 'Home' -and (NameOf $s 'tab-route') -eq 'Route' -and (NameOf $s 'tab-settings') -eq 'Settings') "'$(NameOf $s 'tab-home')' '$(NameOf $s 'tab-route')' '$(NameOf $s 'tab-settings')'"
Shot $s 'settings-en-regular'
CheckNamed $s 'settings_en'
Keys @($VK_CTRL, 0x31); $null = WaitState $s 'screen=home'
Check 'english_home' ((NameOf $s 'countdown') -match '^Leave in \d+ min$' -and (NameOf $s 'see-route') -ne '<missing>') "countdown '$(NameOf $s 'countdown')'"
Shot $s 'home-en-regular'
CheckNamed $s 'home_en'
Keys @($VK_CTRL, 0x32); $null = WaitState $s 'screen=route'
Shot $s 'route-en-regular'
CheckNamed $s 'route_en'
Close $s

# ---------------------------------------------------------------- 3. relaunch: saved language, address, station restored
$s = Launch 'run2' @("--settings=$settings", '--size=1000x720', '--screen=settings')
if ($s.W) {
    Check 'relaunch_language_en' (WaitLog $s 'ready=1 lang=en .*address_set=1' 5) 'language and address restored from the settings file'
    Check 'relaunch_address' ((ValueOf (Find $s 'settings-address')) -eq $address) ''
    Check 'relaunch_station' ((ValueOf (Find $s 'settings-manual')) -eq $station) ''
    # Not $ts: PowerShell names are case-insensitive and $TS holds TreeScope.
    $toggle = (Find $s 'settings-location').GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Current.ToggleState
    Check 'relaunch_location_off' ("$toggle" -eq 'Off') "toggle $toggle"
    Keys @($VK_CTRL, 0x4C)
    Check 'shortcut_ctrl_l_language' ((WaitLog $s 'language=fr saved=1' 3) -and (NameOf $s 'tab-settings') -eq 'Réglages') "'$(NameOf $s 'tab-settings')'"
    Close $s
}

# ---------------------------------------------------------------- 4. narrow window (400 px): single column + bottom tabs
# 400 x 800 is taller than a 768 px screen: the app must clamp the window to the work area.
$s = Launch 'narrow' @("--settings=$settings", '--size=400x800')
if ($s.W) {
    $vr = [Native]::VisibleRect([IntPtr]$s.W.Current.NativeWindowHandle)
    $inside = $vr.Left -ge 0 -and $vr.Top -ge 0 -and $vr.Right -le $screen.Width -and $vr.Bottom -le $screen.Height
    if ($screen.Height -lt 800) {
        Check 'window_clamped_to_screen' ((WaitLog $s 'window_clamped requested=400x800' 3) -and $inside) ("window {0},{1}-{2},{3} on a {4}x{5} screen" -f $vr.Left, $vr.Top, $vr.Right, $vr.Bottom, $screen.Width, $screen.Height)
    } else {
        Check 'window_on_screen' $inside ''
    }
    Check 'layout_narrow' (WaitState $s 'layout=narrow') (LastState $s)
    Check 'narrow_bottom_tabs' ((Has $s 'bottom-tabs') -and -not (Has $s 'top-tabs')) ''
    $dev = Rect (Find $s 'lcd-device'); $card = Rect (Find $s 'card-last-ride')
    Check 'narrow_lcd_above_cards' ((RectOk $dev) -and (RectOk $card) -and $card.Top -ge $dev.Bottom - 1 -and [math]::Abs($card.Left - $dev.Left) -le 2) ("LCD bottom {0:N0}, card top {1:N0}" -f $dev.Bottom, $card.Top)
    CheckFits $s 'home_narrow'
    CheckLcdText $s 'narrow'
    Shot $s 'home-fr-narrow'
    $null = ScrollTo $s 'card-next'
    Shot $s 'home-fr-narrow-scrolled'
    Check 'narrow_bottom_tab_route' ((ClickId $s 'tab-route') -and (WaitState $s 'screen=route layout=narrow')) ''
    CheckFits $s 'route_narrow'
    CheckTimelineRows $s 'narrow'
    Shot $s 'route-fr-narrow'
    Check 'narrow_bottom_tab_settings' ((ClickId $s 'tab-settings') -and (WaitState $s 'screen=settings layout=narrow')) ''
    CheckFits $s 'settings_narrow'
    Shot $s 'settings-fr-narrow'
    $e = ScrollTo $s 'scenario-stale-data'
    Check 'narrow_scroll_to_demo_tools' ($null -ne $e -and -not $e.Current.IsOffscreen) 'mouse wheel reaches the last DEMO scenario'
    Shot $s 'settings-fr-narrow-demo-tools'
    Check 'narrow_click_after_scroll' ((ClickId $s 'scenario-RUN') -and (WaitState $s 'scenario=RUN')) ''
    Close $s
}

# ---------------------------------------------------------------- 5. wide window (≥ 1100) and live resize with the mouse
# A 1024 px screen cannot hold a 1100 px window. If the display adapter offers a wider mode, it is used for this part
# only (temporary, not saved) and restored right after; otherwise the wide layout is recorded as unverified.
$modeChanged = $false
$modes = [Native]::Modes()
Write-Host "env: display modes $($modes -join ', ')"
if ($screen.Width -lt 1300) {
    $wide = $modes | ForEach-Object { $p = $_ -split 'x'; [pscustomobject]@{ W = [int]$p[0]; H = [int]$p[1] } } |
        Where-Object { $_.W -ge 1300 -and $_.H -ge 800 } | Sort-Object W, H | Select-Object -First 1
    if ($wide) {
        $rc = [Native]::SetMode($wide.W, $wide.H)
        Start-Sleep -Seconds 2
        $modeChanged = ($rc -eq 0)
        $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        Write-Host "env: temporary display mode $($wide.W)x$($wide.H) → rc=$rc, screen now $($screen.Width)x$($screen.Height)"
    }
}
$s = Launch 'wide' @("--settings=$settings", '--size=1280x800')
if ($s.W) {
    $vr = [Native]::VisibleRect([IntPtr]$s.W.Current.NativeWindowHandle)
    $w = $vr.Right - $vr.Left
    if ((LastState $s) -match 'layout=wide') {
        Check 'layout_wide' $true "window $w px wide"
        Check 'wide_route_strip' (Has $s 'route-strip') ''
        $a = Rect (Find $s 'card-last-ride'); $b = Rect (Find $s 'card-next')
        Check 'wide_cards_side_by_side' ((RectOk $a) -and (RectOk $b) -and [math]::Abs($a.Top - $b.Top) -le 2 -and $b.Left -ge $a.Right - 1) ''
        CheckFits $s 'home_wide'
        Shot $s 'home-fr-wide'
    } else {
        Skip 'layout_wide' "the runner screen is $($screen.Width)x$($screen.Height): the window got $w px (needs 1100), state '$(LastState $s)' (unverified in CI)"
    }
    # Real mouse drag of the left window edge (the right edge may be beyond the screen): the layout follows live.
    $full = New-Object Native+RECT
    $h = [IntPtr]$s.W.Current.NativeWindowHandle
    [Native]::GetWindowRect($h, [ref]$full) | Out-Null
    $y = [int](($full.Top + [math]::Min($full.Bottom, $screen.Height)) / 2)
    [Native]::Drag($full.Left + 3, $y, $full.Right - 560, $y)
    Start-Sleep -Milliseconds 800
    $vr2 = [Native]::VisibleRect($h)
    Check 'resize_by_mouse_narrow' (WaitState $s 'layout=narrow' 5) ("window {0} → {1} px wide, state '{2}'" -f $w, ($vr2.Right - $vr2.Left), (LastState $s))
    Check 'resize_bottom_tabs' ((Has $s 'bottom-tabs') -and -not (Has $s 'top-tabs')) ''
    CheckFits $s 'home_after_resize'
    Shot $s 'home-fr-resized-narrow'
    [Native]::GetWindowRect($h, [ref]$full) | Out-Null
    [Native]::Drag($full.Left + 3, $y, [math]::Max(8, $full.Right - 900), $y)
    Check 'resize_by_mouse_regular' (WaitState $s 'layout=regular' 5) (LastState $s)
    Close $s
}
if ($modeChanged) {
    $rc = [Native]::RestoreMode()
    Start-Sleep -Seconds 2
    $modeChanged = $false
    $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    Write-Host "env: display mode restored (rc=$rc), screen $($screen.Width)x$($screen.Height)"
}

# ---------------------------------------------------------------- 6. repeated launch / close
for ($k = 1; $k -le 3; $k++) {
    $s = Launch "repeat$k" @("--settings=$settings", '--size=800x600', '--scenario=RUN')
    if ($s.W) {
        Check "repeat$k`_state" (WaitState $s 'scenario=RUN mochi=RUN') ''
        Close $s
    }
}

# ---------------------------------------------------------------- 6b. default settings file (TASK 011-B)
# The real app (no --settings) saves to %LOCALAPPDATA%\MetroPocket\settings.json. That file holds the home
# address, so it must grant no access to other accounts: allowed are the user, SYSTEM and Administrators;
# refused are Everyone, Users, Authenticated Users, Guests and Interactive. Fictional address only.
$defaultFile = Join-Path $env:LOCALAPPDATA 'MetroPocket\settings.json'
$s = Launch 'default-path' @('--size=800x700', '--screen=settings', '--scenario=READY')
if ($s.W) {
    $ok = (ClickId $s 'settings-address') -and ((Find $s 'settings-address').Current.HasKeyboardFocus)
    if ($ok) { $null = [Native]::TypeUnicode($address) }
    $saved = $ok -and (ClickId $s 'settings-save') -and (WaitLog $s 'save=ok' 5)
    Check 'default_settings_saved' ($saved -and (Test-Path $defaultFile)) $defaultFile
    if (Test-Path $defaultFile) {
        $rules = (Get-Acl $defaultFile).GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])
        $broad = @($rules | Where-Object { $_.AccessControlType -eq 'Allow' -and $_.IdentityReference.Value -in @('S-1-1-0', 'S-1-5-32-545', 'S-1-5-11', 'S-1-5-32-546', 'S-1-5-4') })
        $sids = ($rules | Where-Object { $_.AccessControlType -eq 'Allow' } | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique) -join ', '
        Check 'settings_acl_user_only' ($rules.Count -gt 0 -and $broad.Count -eq 0) "allow rules for: $sids"
    } else { Check 'settings_acl_user_only' $false 'default settings file missing' }
    Close $s
}

# ---------------------------------------------------------------- 7. privacy of the logs
$all = (Get-ChildItem $logs -File | ForEach-Object { [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8) }) -join "`n"
Check 'logs_have_no_places' (-not ($all -match 'Exemple|Vincennes')) "$((Get-ChildItem $logs -File).Count) log files contain lengths and states only"

[Native]::SetClientAnimations($animOriginal) | Out-Null
$results | Out-File (Join-Path $OutDir 'ui-probe-results.txt') -Encoding utf8
$total = ((Get-Date) - $started).TotalSeconds
Write-Host ("UI PROBE: {0} checks, {1} failed, {2} skipped, {3:N0} s" -f $results.Count, $failed, $skipped, $total)
if ($failed -gt 0) { exit 1 }
exit 0
