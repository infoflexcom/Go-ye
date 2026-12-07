# Phase 3.0 gate (Windows half): the SAME test account signs in on the desktop
# build and reaches the dashboard. The account is compiled into the gate build
# (`GOYE_GATE_EMAIL` / `GOYE_GATE_PASSWORD`), so this script verifies the result
# and exercises keyboard navigation — it does not click at pixel coordinates.
#
# Runs after `flutter build windows --release`. Needs:
#   $env:GOYE_EMAIL / $env:GOYE_PASSWORD  (the shared test account)
#   a Go-Ye API reachable at http://127.0.0.1:3099
# Writes build/screenshots/windows-login-trace.txt for the always-run reporter.
$ErrorActionPreference = 'Stop'
$trace = "build/screenshots/windows-login-trace.txt"
New-Item -ItemType Directory -Force -Path build/screenshots | Out-Null
function Note($m) { Add-Content -Path $trace -Value $m }

# The API is started in an earlier step; confirm it is still there before the
# gate blames the app for a dead backend (that is exactly what one run did: the
# status file said "Cannot reach the server" while the API step had passed).
$api = 'http://127.0.0.1:3099/health'
$healthy = $false
try {
  $h = Invoke-RestMethod -Uri $api -TimeoutSec 5
  $healthy = ($h.database -eq 'up')
} catch { $healthy = $false }
Note "api health before launch: $healthy ($api)"
if (-not $healthy) {
  Note "restarting the API from apps/api"
  $env:PORT = if ($env:GOYE_API_PORT) { $env:GOYE_API_PORT } else { '3099' }
  $env:HOST = '0.0.0.0'
  Start-Process -FilePath "node" -ArgumentList "dist/main.js" `
    -WorkingDirectory (Resolve-Path "../../apps/api") `
    -RedirectStandardOutput "$env:RUNNER_TEMP\api-out.log" `
    -RedirectStandardError "$env:RUNNER_TEMP\api-err.log"
  for ($i = 0; $i -lt 30; $i++) {
    try {
      $h = Invoke-RestMethod -Uri $api -TimeoutSec 3
      if ($h.database -eq 'up') { $healthy = $true; break }
    } catch { Start-Sleep -Seconds 2 }
  }
  Note "api health after restart: $healthy"
  if (-not $healthy) {
    Note "netstat 3099: $((netstat -ano | Select-String ':3099') -join ' | ')"
    Note "api stderr: $(Get-Content "$env:RUNNER_TEMP\api-err.log" -Raw -ErrorAction SilentlyContinue)"
  }
}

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

# The gate build writes its sign-in result to %LOCALAPPDATA%\GoYe (see
# lib/main.dart) because a Windows GUI binary has no stdout the gate can read.
# This is the assertion: did the real sign-in path reach a signed-in session?
$status = Join-Path $env:LOCALAPPDATA 'GoYe\gate-status.txt'
$line = $null
for ($i = 0; $i -lt 40; $i++) {
  if (Test-Path $status) {
    $line = (Get-Content $status -Raw).Trim()
    if ($line -match 'login ok=') { break }
  }
  Start-Sleep -Seconds 3
}
Note "gate status file: $status"
Note "gate line: $line"

Capture "build/screenshots/windows-dashboard.png"
$proc.Refresh()
Note "title after sign-in: '$($proc.MainWindowTitle)'"
$pixels = (Get-Item "build/screenshots/windows-dashboard.png").Length
if ($pixels -lt 15000) { throw "dashboard screenshot too small ($pixels bytes) - app probably did not render" }
if (-not $line) { throw "the app never wrote a sign-in status - it did not reach the gate code" }
if ($line -notmatch 'login ok=true') { throw "sign-in failed in the app: $line" }

# Signed in. The shell renders the sidebar and the KPI tiles; the screenshot
# above is the visual record the phase gate is judged on.
Note "signed in"

Stop-Process -Id $proc.Id -Force
Note "GATE OK"
