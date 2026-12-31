; PlayLink Smart - Windows installer (Inno Setup 6)
;
; Built by CI (see .github/workflows/ci.yml, job "windows-installer").
; Expects two prepared payload folders next to this script:
;   payload\obs32  -> obs-plugins\64bit\PlayLink-Smart.dll
;                     data\obs-plugins\PlayLink-Smart\...
;   payload\obs33  -> PlayLink-Smart\PlayLink-Smart.dll
;                     PlayLink-Smart\data\...
; The installer detects the installed OBS Studio and its version, then copies
; the matching build to the correct folder:
;   OBS 32 : <OBS install dir>\obs-plugins\64bit  and  <OBS>\data\obs-plugins
;   OBS 33+: C:\ProgramData\obs-studio\plugins\PlayLink-Smart
; Uninstalling (Control Panel > Apps, the Start Menu shortcut, or
; unins000.exe) removes exactly the files this installer copied.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define AppName "PlayLink Smart"
#define PluginName "PlayLink-Smart"

[Setup]
AppId={{B7E0C6A4-5D4B-4B52-9E0B-2F4C7A1D9E31}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=PlayLink
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=no
PrivilegesRequired=admin
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
OutputDir=Output
OutputBaseFilename=PlayLink-Smart-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}
UninstallDisplayIcon={uninstallexe}
UninstallFilesDir={app}
CloseApplications=no
VersionInfoVersion={#AppVersion}
VersionInfoDescription={#AppName} installer

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
; OBS 32 and older layout: inside the OBS installation folder.
Source: "payload\obs32\*"; DestDir: "{code:GetObsDir}"; Flags: recursesubdirs createallsubdirs ignoreversion; Check: UseLegacyLayout
; OBS 33+ layout: per-machine plugin folder.
Source: "payload\obs33\*"; DestDir: "{commonappdata}\obs-studio\plugins"; Flags: recursesubdirs createallsubdirs ignoreversion; Check: UseModernLayout

[InstallDelete]
; Remove the previous (pre-rebrand) plugin so OBS never loads two copies.
Type: files; Name: "{code:GetObsDir}\obs-plugins\64bit\srtla-output.dll"
Type: filesandordirs; Name: "{code:GetObsDir}\data\obs-plugins\srtla-output"
Type: filesandordirs; Name: "{commonappdata}\obs-studio\plugins\srtla-output"
; Remove our own copy from the other layout (e.g. after upgrading OBS 32 -> 33).
Type: files; Name: "{code:GetObsDir}\obs-plugins\64bit\{#PluginName}.dll"; Check: UseModernLayout
Type: filesandordirs; Name: "{code:GetObsDir}\data\obs-plugins\{#PluginName}"; Check: UseModernLayout
Type: filesandordirs; Name: "{commonappdata}\obs-studio\plugins\{#PluginName}"; Check: UseLegacyLayout

[Icons]
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"

[Code]
var
  ObsDir: String;
  ObsMajor: Integer;

function DetectObs(): Boolean;
var
  Version: String;
  Dot: Integer;
begin
  Result := False;
  ObsDir := '';
  ObsMajor := 0;

  if not RegQueryStringValue(HKLM, 'SOFTWARE\OBS Studio', '', ObsDir) then
    ObsDir := ExpandConstant('{commonpf64}\obs-studio');
  ObsDir := RemoveBackslashUnlessRoot(ObsDir);

  if not FileExists(ObsDir + '\bin\64bit\obs64.exe') then
    Exit;
  if not GetVersionNumbersString(ObsDir + '\bin\64bit\obs64.exe', Version) then
    Exit;
  Dot := Pos('.', Version);
  if Dot < 2 then
    Exit;
  ObsMajor := StrToIntDef(Copy(Version, 1, Dot - 1), 0);
  Result := ObsMajor > 0;
end;

function ObsIsRunning(): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(ExpandConstant('{cmd}'),
    '/C tasklist /FI "IMAGENAME eq obs64.exe" | find /I "obs64.exe"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

function GetObsDir(Param: String): String;
begin
  Result := ObsDir;
end;

function UseLegacyLayout(): Boolean;
begin
  Result := ObsMajor < 33;
end;

function UseModernLayout(): Boolean;
begin
  Result := ObsMajor >= 33;
end;

function InitializeSetup(): Boolean;
begin
  Result := False;

  if not DetectObs() then
  begin
    SuppressibleMsgBox('OBS Studio (64-bit) was not found on this computer.'#13#10#13#10 +
      'Please install OBS Studio 32 or newer, then run this installer again.',
      mbError, MB_OK, IDOK);
    Exit;
  end;

  if ObsMajor < 32 then
  begin
    SuppressibleMsgBox('This plugin requires OBS Studio 32 or newer. Detected version: ' +
      IntToStr(ObsMajor) + '.', mbError, MB_OK, IDOK);
    Exit;
  end;

  while ObsIsRunning() do
  begin
    if SuppressibleMsgBox('OBS Studio is running. Please close it, then click Retry.',
      mbError, MB_RETRYCANCEL, IDCANCEL) <> IDRETRY then
      Exit;
  end;

  Result := True;
end;

function InitializeUninstall(): Boolean;
begin
  Result := False;
  while ObsIsRunning() do
  begin
    if SuppressibleMsgBox('OBS Studio is running. Please close it, then click Retry.',
      mbError, MB_RETRYCANCEL, IDCANCEL) <> IDRETRY then
      Exit;
  end;
  Result := True;
end;
