; Go-Ye — Windows installer (Inno Setup 6).
;
; Builds GoYe-Setup-<version>.exe from the `flutter build windows --release`
; output. Run from the repository root:
;
;   iscc /DAppVersion=0.3.0 installer\GoYe.iss
;
; Why Inno Setup rather than MSIX: MSIX requires a certificate trusted by the
; machine before it will install anything, which turns a pilot in a church office
; into a certificate-distribution problem. A plain installer runs with the same
; SmartScreen prompt an MSIX with a self-signed cert produces, and it can install
; per-user without an Administrator (see PrivilegesRequiredOverridesAllowed).
;
; What it deliberately does NOT do: delete the user's local data on uninstall.
; %LOCALAPPDATA%\GoYe holds the replay queue for writes that have not reached the
; server yet (D-34). An uninstall during a bad week of connectivity must not throw
; away a convert's record, so the folder is left in place and INSTALL_WINDOWS.md
; says where it is.

#define AppName "Go-Ye"
#define AppPublisher "Infoflex"
#define AppExeName "goye.exe"
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{9F3A1C58-6E2B-4C0E-9C3A-0B7A1E4D5F21}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL=https://infoflex.com.ng
DefaultDirName={autopf}\Go-Ye
DefaultGroupName={#AppName}
; A church laptop may hand the app to an account that cannot elevate. Let the
; person choose: per-machine into Program Files, or per-user with no prompt.
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; The bundled Flutter engine is x64 only; refusing ARM64 up front is friendlier
; than an "app cannot start" dialog after a successful install.
MinVersion=10.0
; Relative to this folder. The Windows workflow uploads
; apps/mobile_desktop/build/installer, so the output has to land exactly there.
OutputDir=..\apps\mobile_desktop\build\installer
OutputBaseFilename=GoYe-Setup-{#AppVersion}
SetupIconFile=..\apps\mobile_desktop\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Unsigned builds: documented in docs/INSTALL_WINDOWS.md, not hidden.
DisableProgramGroupPage=yes
LicenseFile=
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; The whole release bundle: goye.exe, flutter_windows.dll, the ICU data, and the
; Dart snapshot under data\.
Source: "..\apps\mobile_desktop\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; The Visual C++ runtime Flutter's Windows build links against. Present only when
; the release process dropped it here; see INSTALL_WINDOWS.md. When absent the
; installer relies on the runtime already being on the machine, which is true on
; a patched Windows 10/11 but not guaranteed on a fresh image.
#if FileExists(AddBackslash(SourcePath) + "redist\vc_redist.x64.exe")
Source: "redist\vc_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall
#endif

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Run]
#if FileExists(AddBackslash(SourcePath) + "redist\vc_redist.x64.exe")
Filename: "{tmp}\vc_redist.x64.exe"; Parameters: "/install /quiet /norestart"; StatusMsg: "Installing the Visual C++ runtime…"; Flags: waituntilterminated skipifdoesntexist
#endif
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Only what the installer itself created. %LOCALAPPDATA%\GoYe is the user's
; unsynced work and survives on purpose; see the header.
Type: filesandordirs; Name: "{app}\data"
