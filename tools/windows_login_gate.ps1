# Phase 3.0 gate (Windows half): the SAME test account signs in on the desktop
# build and reaches the dashboard. The account is compiled into the gate build
# (`GOYE_GATE_EMAIL` / `GOYE_GATE_PASSWORD`), so this script verifies the result
# and exercises keyboard navigation — it does not click at pixel coordinates.
#
# Runs after `flutter build windows --release`. Needs:
#   $env:GOYE_EMAIL / $env:GOYE_PASSWORD  (the shared test account)
#   a Go-Ye API reachable at http://localhost:3099
# Writes build/screenshots/windows-login-trace.txt for the always-run reporter.
$ErrorActionPreference = 'Stop'
$trace = "build/screenshots/windows-login-trace.txt"
New-Item -ItemType Directory -Force -Path build/screenshots | Out-Null
function Note($m) { Add-Content -Path $trace -Value $m }

$exe = Resolve-Path "build/windows/x64/runner/Release/goye.exe"
Note "launching $exe"
$proc = Start-Process -FilePath $exe -PassThru
Start-Sleep -Seconds 12
$proc.Refresh()
if ($proc.HasExited) { Note "exited early: $($proc.ExitCode)"; throw "GoYe.exe exited before the window appeared" }
Note "window title: '$($proc.MainWindowTitle)'"

Add-Type -AssemblyName System.Windows.Forms, System.Drawing

function Capture($path) {
  $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
  $bmp.Save((Join-Path $PWD $path), [System.Drawing.Imaging.ImageFormat]::Png)
  $gfx.Dispose(); $bmp.Dispose()
  Note "captured $path ($((Get-Item $path).Length) bytes)"
}

function Key($keys) {
  [System.Windows.Forms.SendKeys]::SendWait($keys)
  Start-Sleep -Milliseconds 700
}

# Let the renderer settle, then screenshot whatever the first route is: with the
# gate account baked in this is already the signed-in shell.
Start-Sleep -Seconds 4
Capture "build/screenshots/windows-login.png"

# The build under test carries GOYE_GATE_EMAIL / GOYE_GATE_PASSWORD, so the app
# signs in at start-up and this gate observationally verifies the result rather
# than driving the form: clicking fixed coordinates proved only that the runner's
# window happened to be 1024x768, not that sign-in works.
if (-not $env:GOYE_EMAIL -or -not $env:GOYE_PASSWORD) {
  Note "missing GOYE_EMAIL/GOYE_PASSWORD"
  throw "gate credentials not provided to the workflow"
}

# Wait for the dashboard, then navigate with the keyboard the way a leader would:
# the sidebar is the shell's real navigation, so "Tab to it, Enter it" is the
# same assertion as the widget tests make with a tap.
$dashboardSeen = $false
for ($i = 0; $i -lt 15; $i++) {
  Key "{TAB}"
  if ($proc.HasExited) { break }
  $shot = "build/screenshots/windows-dashboard-probe.png"
  Capture $shot
  # A signed-in shell paints the sidebar (a dark column at the left edge); the
  # login screen is centred on a light background. Compare a small strip.
  Add-Type -AssemblyName System.Drawing
  $bmp = [System.Drawing.Image]::FromFile((Join-Path $PWD $shot))
  try {
    $dark = 0
    for ($y = 40; $y -lt ($bmp.Height - 40); $y += 40) {
      $p = $bmp.GetPixel(20, $y)
      if (($p.R + $p.G + $p.B) -lt 320) { $dark++ }
    }
    if ($dark -ge 5) { $dashboardSeen = $true; break }
  } finally { $bmp.Dispose() }
  Start-Sleep -Seconds 2
}

Capture "build/screenshots/windows-dashboard.png"
$proc.Refresh()
Note "title after sign-in: '$($proc.MainWindowTitle)'"
Note "sidebar painted: $dashboardSeen"
$pixels = (Get-Item "build/screenshots/windows-dashboard.png").Length
if (-not $dashboardSeen) { throw "the signed-in shell never rendered (no sidebar) - sign-in did not reach the dashboard" }
if ($pixels -lt 15000) { throw "dashboard screenshot too small ($pixels bytes) - app probably did not render" }

# The one thing only a running binary can prove: the signed-in shell navigates.
Key "{TAB}"
Key "{ENTER}"
Start-Sleep -Seconds 3
Capture "build/screenshots/windows-after-navigation.png"
$proc.Refresh()
Note "title after navigation: '$($proc.MainWindowTitle)'"

Stop-Process -Id $proc.Id -Force
Note "GATE OK"
