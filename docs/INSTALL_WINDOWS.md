# Installing Go-Ye on Windows

Phase 4.6. Two ways to run the app on a Windows 10/11 machine: an **installer** that
adds Start-menu and desktop shortcuts, or a **portable** folder you can copy to a USB
stick and run without installing anything.

## Which file do I want?

| File | Use it when | Needs administrator? |
|---|---|---|
| `GoYe-Setup-<version>.exe` | A normal parish or office computer | Asked, but can be declined (per-user install) |
| `goye-windows-portable.zip` | A machine you do not administer, or a demo | No |

Both contain the same program. The portable folder must stay together: `goye.exe`
cannot be moved out of it, because it loads `flutter_windows.dll` and the `data\`
folder next to it.

The installer also carries Microsoft's **Visual C++ runtime** (`vc_redist.x64.exe`)
and installs it only when the machine does not already have a recent one. Flutter's
Windows engine links it, and while a patched Windows 10/11 already has it, a fresh
image may not — without it the app exits at launch with no useful message. The
portable zip does not include the runtime (it would make "portable" a lie); on a
machine missing it, run the redistributable first.

## If Windows shows "Windows protected your PC"

A build that has not been code-signed produces this dialog. It is Windows
SmartScreen, not a virus report; it appears because the publisher is not yet known
to Microsoft. The app is safe to run, and here is exactly what to click:

1. In the blue box, click **More info** (it is a small link, easy to miss).
2. Click **Run anyway**.
3. The installer proceeds normally.

The same dialog appears the first time the portable `goye.exe` runs. If the button
says **Don't run**, the file is incomplete — download it again rather than turning
SmartScreen off.

A signed build has no such prompt: SmartScreen asks Microsoft about the
certificate's reputation instead. Signing is Phase 6; `docs/DECISIONS.md` D-35
records why the pilot ships unsigned.

## Installing

Run `GoYe-Setup-<version>.exe`, then:

- **Where it installs.** By default `C:\Program Files\Go-Ye` for everyone on the
  machine. If you decline the administrator prompt, the wizard offers a per-user
  install under `%LOCALAPPDATA%\Programs\Go-Ye`, which needs no administrator.
- **Shortcuts.** Start menu always; tick *Create a desktop icon* for a desktop
  shortcut too.
- The installer closes a running copy of Go-Ye before replacing it, so you do not
  have to.

To upgrade, run the newer installer over the old one. Your sign-in and your
unsynced work are kept (see *Where the app keeps its data*).

## Where the app keeps its data

Two folders, and the difference matters when something goes wrong:

| Folder | Holds | Safe to delete? |
|---|---|---|
| `%LOCALAPPDATA%\GoYe` | Sign-in refresh token, the offline cache, and the **queue of changes not yet sent to the server** | Only when you are signed out and everything has synced |
| `%USERPROFILE%\Downloads` | CSV / Excel exports | Yes — they can be downloaded again |

Uninstalling does **not** delete `%LOCALAPPDATA%\GoYe`. That is deliberate: an
uninstall during a week of bad connectivity must not throw away a convert's record
that only exists on this laptop. Delete the folder by hand once the app reports it
has synced, or after signing out (sign-out clears the token and the cached rows).

## Exports

Dashboard and register exports are written to your **Downloads** folder, the same
one Explorer shows. The sheet tells you the exact path and offers **Show in
folder**, which opens Explorer with the file selected.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| "Windows protected your PC" | unsigned build | **More info → Run anyway** (above) |
| The app opens to the login screen and says *Cannot reach the server* | the API is unreachable from this machine | check the machine can open `https://<api-host>/health` in a browser; a firewall on the office network is the usual culprit |
| The window opens blank for a second, then paints | normal first-frame start-up while the saved session is restored | none needed |
| The splash screen (logo + spinner) stays and does not move on | on an installer built before D-75, a test sign-in baked into that build was timing out against an address where no server runs | wait up to 90 seconds for the Sign in screen; a current installer goes straight there. `%LOCALAPPDATA%\GoYe\gate-status.txt`, if present, records what that old attempt did |
| "Another version of this product is already installed" | an older installer left registry entries | uninstall **Go-Ye** from *Settings → Apps*, then reinstall |
| Exports fail with *could not save the file* | Downloads is redirected to a read-only network share by group policy | sign in with an account that can write to its Downloads folder; the app falls back to `%LOCALAPPDATA%\GoYe\exports` when the folder is simply missing |
| Nothing in Start menu after install | per-user install, but you are looking at the all-users list | search "Go-Ye" in the Start menu search box |

## Updates

Go-Ye checks for a newer version when it starts, once you are signed in. You will
see a thin banner at the top of the window:

- **"A newer version of Go-Ye is available."** — an *Update now* button and an `×`.
  The `×` is a normal postponement; the app will offer it again next time.
- **"This version is too old to use."** — no `×`. This is not a nag. The server has
  stopped accepting this version, because a change to the data it sends would give
  you wrong totals without telling you. You must update to keep working.

Pressing **Update now** downloads the installer, checks it against a fingerprint
(SHA-256) published with the release, and only then runs it. If the download is
incomplete, altered, or came from anything other than an `https` address, the app
says so and runs nothing. That is the intended behaviour, not a failure:

| Message | Meaning |
|---|---|
| *"The downloaded installer does not match the published checksum."* | the file was corrupted or replaced in transit — try again |
| *"The update has no valid SHA-256 checksum."* | the release was published without one; tell whoever publishes releases |
| *"The update link is not an https address, so it was not opened."* | wrong download URL in the release |

Windows will still show the SmartScreen warning for each new installer unless the
release is signed (see below); after an update, sign in again if the app asks.

**If the banner never appears**, this build was pointed at a server that publishes
no releases, or the check could not reach it. The app stays usable either way — an
update check never blocks the app from starting.

## If you are offline when a new version exists

Nothing happens, and nothing is lost. The check fails quietly — it is background
information, not a blocker — and the app carries on with the version you have.
Field records still work as they always do: they queue on the device and send
themselves when the connection returns.

## You can also update by hand

Download `GoYe-Setup-x.y.z.exe` from `https://downloads.goye.ng` and run it over the
old version. Your data is not touched: it lives in `%LOCALAPPDATA%\GoYe`, not in the
install directory.

## What the build does not do yet

- **No test account is built in.** Distributed installers are clean builds
  (D-75): the CI sign-in-gate account exists only in the throwaway binary CI
  runs to prove sign-in, never in a packaged installer.
- **No code signature**, so SmartScreen warns once per installer. (Phase 6.6: a
  certificate is something only the owner can buy; `docs/CREDENTIALS_NEEDED.md` §8.)
- **No printing** from the app; export to CSV and print from Excel. (Phase 7.)
- Windows on ARM runs the x64 build under emulation; the installer refuses ARM64
  rather than pretending, because Flutter's Windows engine is x64-only.
