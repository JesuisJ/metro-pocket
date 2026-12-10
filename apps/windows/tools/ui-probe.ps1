# TASK 010-B — drives the real WinUI 3 window on a GitHub Actions Windows runner.
# Uses only what ships with Windows (UI Automation client, user32 input, System.Drawing): no third-party package.
# Each check prints "CHECK <name> PASS|FAIL <detail>"; the script exits 1 if any check failed.
# Build success, process start and real GUI are reported as separate checks. Screenshots are taken from the screen
# (CopyFromScreen) and also through PrintWindow, and both are validated against the Concept D background colour,
# so a black or empty capture is reported as a failure, never as a success.
# Only a fictional address is typed. The app log never contains it (checked).
# Saved as UTF-8 with BOM: Windows PowerShell 5.1 would otherwise read the accents as ANSI.
param(
    [Parameter(Mandatory = $true)][string]$AppDir,
    [Parameter(Mandatory = $true)][string]$OutDir
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 3.0
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$results = New-Object System.Collections.Generic.List[string]
$failed = 0

# A script error is a failure too: record it, stop any app process left behind, keep the results file.
trap {
    $line = "CHECK script_error FAIL $($_.Exception.Message) at line $($_.InvocationInfo.ScriptLineNumber)"
    Write-Host $line
    $results.Add($line)
    Get-Process -Name MetroPocket -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    $results | Out-File (Join-Path $OutDir 'ui-probe-results.txt') -Encoding utf8
    exit 1
}

function Check([string]$name, [bool]$ok, [string]$detail = '') {
    $line = "CHECK $name $(if ($ok) { 'PASS' } else { 'FAIL' }) $detail"
    Write-Host $line
    $script:results.Add($line)
    if (-not $ok) { $script:failed++ }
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
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, UIntPtr e);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int attr, out RECT r, int size);
    /// Visible window frame (DWMWA_EXTENDED_FRAME_BOUNDS): GetWindowRect also covers the invisible resize border,
    /// which would put a strip of desktop into the screen capture.
    public static RECT VisibleRect(IntPtr h) {
        RECT r;
        if (DwmGetWindowAttribute(h, 9, out r, Marshal.SizeOf(typeof(RECT))) != 0) GetWindowRect(h, out r);
        return r;
    }
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", SetLastError = true)] public static extern uint SendInput(uint n, INPUT[] inputs, int size);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)] public struct InputUnion { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public InputUnion u; }

    public static void Click(int x, int y) {
        SetCursorPos(x, y);
        System.Threading.Thread.Sleep(80);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero); // left down
        System.Threading.Thread.Sleep(40);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero); // left up
    }

    /// Real keyboard events (KEYEVENTF_UNICODE), one character at a time, like typing on a keyboard.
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

    public static Bitmap CaptureScreen(RECT r) {
        var b = new Bitmap(r.Right - r.Left, r.Bottom - r.Top);
        using (var g = Graphics.FromImage(b)) g.CopyFromScreen(r.Left, r.Top, 0, 0, b.Size);
        return b;
    }

    public static Bitmap CapturePrintWindow(IntPtr h, RECT r) {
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
}
'@
[Native]::SetProcessDPIAware() | Out-Null

$AE = [System.Windows.Automation.AutomationElement]
$TS = [System.Windows.Automation.TreeScope]
function Cond($prop, $value) { New-Object System.Windows.Automation.PropertyCondition($prop, $value) }

$exe = Join-Path $AppDir 'MetroPocket.exe'
$work = Join-Path $env:RUNNER_TEMP 'mp-ui'
New-Item -ItemType Directory -Force -Path $work | Out-Null
$settings = Join-Path $work 'settings.json'
$log = Join-Path $OutDir 'app-test.log'
$env:MP_TEST_LOG = $log
# Fictional address only (accents typed through real keyboard events).
$address = "8 rue de l'Exemple-Côté, 94300 Vincennes"

# ---------------------------------------------------------------- environment
$screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$session = (Get-Process -Id $PID).SessionId
$os = (Get-CimInstance Win32_OperatingSystem)
Write-Host "env: $($os.Caption) $($os.Version) build $($os.BuildNumber); screen $($screen.Width)x$($screen.Height); session $session; interactive=$([Environment]::UserInteractive); user=$env:USERNAME"
Check 'exe_exists' (Test-Path $exe) $exe
Check 'desktop_session' ($session -gt 0) "session id $session (0 = services, no desktop)"

function Launch([string[]]$appArgs) {
    $p = Start-Process -FilePath $exe -ArgumentList $appArgs -PassThru -RedirectStandardError (Join-Path $work "stderr-$([guid]::NewGuid().ToString('N')).txt")
    $null = $p.Handle # keep the handle so ExitCode is available after exit
    return $p
}

function WaitWindow($proc, [int]$seconds) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $seconds) {
        if ($proc.HasExited) { return $null }
        $conds = [System.Windows.Automation.Condition[]]@((Cond $AE::ProcessIdProperty $proc.Id), (Cond $AE::ControlTypeProperty ([System.Windows.Automation.ControlType]::Window)))
        $c = [System.Windows.Automation.AndCondition]::new($conds)
        $w = $AE::RootElement.FindFirst($TS::Children, $c)
        if ($w) { return $w }
        Start-Sleep -Milliseconds 250
    }
    return $null
}

function WaitLog([string]$pattern, [int]$seconds) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $seconds) {
        if ((Test-Path $log) -and (Select-String -Path $log -Pattern $pattern -Quiet)) { return $true }
        Start-Sleep -Milliseconds 200
    }
    return $false
}

function Find($win, [string]$id) { $win.FindFirst($TS::Descendants, (Cond $AE::AutomationIdProperty $id)) }

function Center($el) {
    $r = $el.Current.BoundingRectangle
    return @([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2))
}

function Shot($win, [string]$name) {
    $h = [IntPtr]$win.Current.NativeWindowHandle
    [Native]::ShowWindow($h, 9) | Out-Null
    [Native]::SetForegroundWindow($h) | Out-Null
    Start-Sleep -Milliseconds 600
    $r = [Native]::VisibleRect($h)
    $full = New-Object Native+RECT
    [Native]::GetWindowRect($h, [ref]$full) | Out-Null
    foreach ($kind in @('screen', 'printwindow')) {
        # PrintWindow draws the whole window rectangle into the bitmap; the screen capture uses the visible frame only.
        $bmp = if ($kind -eq 'screen') { [Native]::CaptureScreen($r) } else { [Native]::CapturePrintWindow($h, $full) }
        $file = Join-Path $OutDir "$name-$kind.png"
        $size = "$($bmp.Width)x$($bmp.Height)"
        $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
        $distinct = 0
        $share = [Native]::ColourShare($bmp, 0xB8C79B, 6, [ref]$distinct)
        $bmp.Dispose()
        # Real render: the Concept D LCD green covers a large part of the window and the image is not a flat colour.
        Check "screenshot_$name`_$kind" (($share -gt 0.30) -and ($distinct -gt 20)) ("lcd green {0:P0}, {1} colours, {2}, {3}" -f $share, $distinct, $size, (Split-Path $file -Leaf))
    }
}

function CloseAndWait($win, $proc, [string]$tag) {
    $wp = $win.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern)
    $wp.Close()
    $exited = $proc.WaitForExit(20000)
    Check "exit_$tag" ($exited -and $proc.ExitCode -eq 0) "exited=$exited code=$(if ($exited) { $proc.ExitCode } else { 'n/a' })"
    if (-not $exited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------- error exits (before any window)
foreach ($case in @(@{ Args = @('--bogus'); Code = 2 }, @{ Args = @('--scenario=nope'); Code = 2 }, @{ Args = @('--data-dir=' + (Join-Path $work 'missing')); Code = 1 })) {
    $err = Join-Path $work "err-$([guid]::NewGuid().ToString('N')).txt"
    $p = Start-Process -FilePath $exe -ArgumentList $case.Args -PassThru -Wait -RedirectStandardError $err
    $text = if (Test-Path $err) { Get-Content $err -Raw } else { '' }
    Check "error_exit_$($case.Args[0].Split('=')[0].TrimStart('-'))" (($p.ExitCode -eq $case.Code) -and ($text -match '^ERROR: ')) "code=$($p.ExitCode) expected=$($case.Code) stderr=$($text.Trim())"
}

# ---------------------------------------------------------------- 1st launch: FR, reset settings
if (Test-Path $log) { Remove-Item $log }
$t0 = Get-Date
$proc = Launch @('--reset', "--settings=$settings", '--size=900x640', '--lang=fr')
Start-Sleep -Seconds 2
Check 'process_started' (-not $proc.HasExited) "pid $($proc.Id)"
$win = WaitWindow $proc 60
$tWin = ((Get-Date) - $t0).TotalSeconds
Check 'window_created' ($null -ne $win) ("WinUI window found by UI Automation after {0:N1} s" -f $tWin)
if (-not $win) {
    Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $t0 } -ErrorAction SilentlyContinue |
        Where-Object { $_.Message -match 'MetroPocket' } | Select-Object -First 10 | Format-List TimeCreated, ProviderName, Message |
        Out-File (Join-Path $OutDir 'application-events.txt')
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
    Check 'process_exit_code' $false "exit code $(if ($proc.HasExited) { $proc.ExitCode } else { 'killed' })"
    $results | Out-File (Join-Path $OutDir 'ui-probe-results.txt') -Encoding utf8
    exit 1
}
Check 'window_title' ($win.Current.Name -eq 'Métro Pocket') "title '$($win.Current.Name)'"
Check 'window_on_screen' (-not $win.Current.IsOffscreen) ("bounds {0}" -f $win.Current.BoundingRectangle)
Check 'app_ready_logged' (WaitLog 'ready=1' 30) 'ready=1 in the app log'
Check 'first_frame_rendered' (WaitLog 'rendered=1' 30) 'CompositionTarget.Rendering fired'

$title = Find $win 'title'
$badge = Find $win 'demo-badge'
$status = Find $win 'core-status'
$label = Find $win 'settings-label'
$mochi = Find $win 'mochi'
Check 'element_title' ($title -and $title.Current.Name -eq 'Métro Pocket') ''
Check 'element_demo_badge' ($badge -and $badge.Current.Name -eq 'DEMO') ''
Check 'core_result_shown' ($status -and $status.Current.Name -match 'Pars avant 00:07\+1' -and $status.Current.Name -match 'Prépare-toi') "core-status '$(if ($status) { $status.Current.Name })'"
Check 'accents_rendered_text' ($label -and $label.Current.Name -match '^Réglages') "settings-label '$(if ($label) { $label.Current.Name })'"
Check 'mochi_exposed' ($null -ne $mochi) 'Mochi canvas visible to UI Automation'
if ($mochi) {
    # State seen through UI Automation, and real pixels: 12 captures of the Mochi area over ~1.5 s (READY period 0.9 s).
    [Native]::SetForegroundWindow([IntPtr]$win.Current.NativeWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 300
    $names = @{}
    $hashes = @{}
    $mr = $mochi.Current.BoundingRectangle
    $rect = New-Object Native+RECT
    $rect.Left = [int]$mr.X; $rect.Top = [int]$mr.Y; $rect.Right = [int]($mr.X + $mr.Width); $rect.Bottom = [int]($mr.Y + $mr.Height)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    for ($i = 0; $i -lt 12; $i++) {
        $names[$mochi.Current.Name] = 1
        $bmp = [Native]::CaptureScreen($rect)
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $hashes[[Convert]::ToBase64String([System.Security.Cryptography.SHA256]::Create().ComputeHash($ms.ToArray()))] = 1
        $bmp.Dispose(); $ms.Dispose()
        Start-Sleep -Milliseconds 100
    }
    $span = $sw.Elapsed.TotalSeconds
    Check 'mochi_state_names' ($names.Count -eq 2 -and ($names.Keys -join ',') -match 'Mochi READY frame') "seen: $($names.Keys -join ' | ')"
    Check 'mochi_pixels_animate' (($hashes.Count -eq 2) -and ($span -gt 0.9)) ("{0} distinct images in {1:N2} s ({2}x{3} px)" -f $hashes.Count, $span, ($rect.Right - $rect.Left), ($rect.Bottom - $rect.Top))
}
Shot $win 'fr-1-start'

# Real mouse click into the text field, then real keyboard events.
$box = Find $win 'address'
$c = Center $box
[Native]::Click($c[0], $c[1])
Start-Sleep -Milliseconds 400
Check 'textbox_focus_by_click' ($box.Current.HasKeyboardFocus) "clicked at $($c -join ',')"
$sent = [Native]::TypeUnicode($address)
Start-Sleep -Milliseconds 500
$value = $box.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value
Check 'typing_real_keyboard' ($value -eq $address) "sent $sent events, field length $($value.Length) / $($address.Length)"
if ($value -ne $address) {
    # Diagnostic only: shows whether UI Automation can still set the value (the typing check above stays failed).
    $box.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($address)
    Write-Host "note: value set through UI Automation after the typing failure (diagnostic, not counted as typing)"
}
$unsaved = (Find $win 'save-status').Current.Name
Check 'unsaved_hint' ($unsaved -eq 'Modifications non enregistrées.') "save-status '$unsaved'"

$save = Find $win 'save'
$c = Center $save
[Native]::Click($c[0], $c[1])
Check 'save_button_click' (WaitLog "save=ok len=$($address.Length)" 10) 'real mouse click → save=ok in the app log'
$saved = (Find $win 'save-status').Current.Name
Check 'saved_message' ($saved -eq 'Enregistré sur cet appareil.') "save-status '$saved'"
Check 'settings_file_written' ((Test-Path $settings) -and ((Get-Content $settings -Raw -Encoding UTF8) -match [regex]::Escape($address))) $settings
Shot $win 'fr-2-saved'
CloseAndWait $win $proc 'first'
Check 'closed_logged' ((WaitLog 'closed=1' 5) -and (WaitLog 'exit=0' 5)) 'closed=1 and exit=0 in the app log'

# ---------------------------------------------------------------- 2nd launch: EN, settings kept
$t1 = Get-Date
$proc = Launch @("--settings=$settings", '--size=900x640', '--lang=en')
$win = WaitWindow $proc 60
Check 'relaunch_window' ($null -ne $win) ("after {0:N1} s" -f ((Get-Date) - $t1).TotalSeconds)
if ($win) {
    Check 'relaunch_ready' (WaitLog 'ready=1 lang=en .* address_set=1' 30) 'ready=1 lang=en address_set=1'
    $box = Find $win 'address'
    $value = $box.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value
    Check 'address_restored_after_relaunch' ($value -eq $address) "length $($value.Length)"
    $label = Find $win 'settings-label'
    Check 'english_text' ($label.Current.Name -match '^Settings') "settings-label '$($label.Current.Name)'"
    Shot $win 'en-3-relaunch'
    CloseAndWait $win $proc 'second'
}

# ---------------------------------------------------------------- 3rd launch: another DEMO scenario
$proc = Launch @("--settings=$settings", '--size=900x640', '--lang=fr', '--scenario=MISSED')
$win = WaitWindow $proc 60
Check 'scenario_window' ($null -ne $win) 'MISSED'
if ($win) {
    Start-Sleep -Seconds 1
    $mochi = Find $win 'mochi'
    Check 'scenario_missed_state' ($mochi -and $mochi.Current.Name -match 'Mochi MISSED') "mochi '$(if ($mochi) { $mochi.Current.Name })'"
    Shot $win 'fr-4-missed'
    CloseAndWait $win $proc 'third'
}

# ---------------------------------------------------------------- privacy of the log
$logText = Get-Content $log -Raw -Encoding UTF8
Check 'log_has_no_address' (-not ($logText -match 'Exemple|Vincennes')) 'app log contains lengths only'

$results | Out-File (Join-Path $OutDir 'ui-probe-results.txt') -Encoding utf8
Write-Host "UI PROBE: $($results.Count) checks, $failed failed"
if ($failed -gt 0) { exit 1 }
exit 0
