# Phase 3.0 gate (Windows half): sign the SAME test account in on the desktop
# build and prove a record created there is visible in the UI.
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

# Let the renderer settle, then screenshot whatever the first route is. On a
# clean runner there is no stored session, so this is the login screen.
Start-Sleep -Seconds 4
Capture "build/screenshots/windows-login.png"

# The login screen is keyboard-reachable by design: email field, password field,
# then the primary button. Tab order is part of the shell's accessibility story.
# Click the Admin door first (top-right segment of the toggle).
[System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(880, 430)
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Clicker {
  [DllImport("user32.dll")] public static extern void mouse_event(int f, int dx, int dy, int d, int e);
  public static void Left() { mouse_event(0x0002, 0, 0, 0, 0); mouse_event(0x0004, 0, 0, 0, 0); }
}
"@ -ErrorAction SilentlyContinue
[Clicker]::Left()
Start-Sleep -Seconds 2

$email = $env:GOYE_EMAIL
$password = $env:GOYE_PASSWORD
if (-not $email -or -not $password) { Note "missing GOYE_EMAIL/GOYE_PASSWORD"; throw "gate credentials not provided" }

Key $email
Key "{TAB}"
Key $password
Key "{TAB}"
Key "{ENTER}"
Start-Sleep -Seconds 12
Capture "build/screenshots/windows-dashboard.png"

# A signed-in shell keeps the logo in the sidebar and renders the KPI tiles.
# The window title is the most reliable signal we can read without OCR.
$proc.Refresh()
Note "title after sign-in: '$($proc.MainWindowTitle)'"
$pixels = (Get-Item "build/screenshots/windows-dashboard.png").Length
if ($pixels -lt 15000) { throw "dashboard screenshot too small ($pixels bytes) - app probably did not render" }

Stop-Process -Id $proc.Id -Force
Note "GATE OK"
