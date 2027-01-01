; Windows installer for Neco's Miniplayer (Inno Setup 6). The CI builds it like this:
;   iscc /DAppVersion=1.5.0 /DSourceDir=<deployed app> /DOutputDir=<folder> necos-miniplayer.iss
; It installs for the current user (no admin rights needed) and opens .neco files with the app.

#ifndef AppVersion
  #define AppVersion "1.5.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\dist"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\out"
#endif
#define AppName "Neco's Miniplayer"
#define AppExe "necos-miniplayer.exe"

[Setup]
AppId={{CFDA1572-9BE5-4BEF-BF7E-4E4B8EA5611D}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Neco's Miniplayer contributors
AppPublisherURL=https://github.com/CanetaDosBug/necos-miniplayer
AppSupportURL=https://github.com/CanetaDosBug/necos-miniplayer/issues
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutputDir}
OutputBaseFilename=NecosMiniplayer-{#AppVersion}-Setup
SetupIconFile=..\..\data\necos-miniplayer.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
LicenseFile=..\..\LICENSE
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ChangesAssociations=yes
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[InstallDelete]
; What 1.4.0 and earlier installed and this version doesn't carry (see finish.ps1).
Type: files; Name: "{app}\vc_redist.x64.exe"
Type: files; Name: "{app}\opengl32sw.dll"
Type: files; Name: "{app}\dxcompiler.dll"
Type: files; Name: "{app}\dxil.dll"
Type: files; Name: "{app}\qmltooling\qmldbg_*.dll"
Type: dirifempty; Name: "{app}\qmltooling"
Type: files; Name: "{app}\generic\qtuiotouchplugin.dll"
Type: dirifempty; Name: "{app}\generic"
Type: files; Name: "{app}\position\qtposition_*.dll"
Type: dirifempty; Name: "{app}\position"
Type: files; Name: "{app}\resources\qtwebengine_devtools_resources.pak"
Type: files; Name: "{app}\translations\qt_*.qm"
Type: files; Name: "{app}\translations\qtwebengine_locales\*.pak"
Type: filesandordirs; Name: "{app}\qml\QtQuick\NativeStyle"
Type: filesandordirs; Name: "{app}\qml\QtQuick\Controls\FluentWinUI3"
Type: files; Name: "{app}\Qt6QuickControls2FluentWinUI3*.dll"
Type: filesandordirs; Name: "{app}\qml\QtQuick\Controls\Imagine"
Type: files; Name: "{app}\Qt6QuickControls2Imagine*.dll"
Type: filesandordirs; Name: "{app}\qml\QtQuick\Controls\Material"
Type: files; Name: "{app}\Qt6QuickControls2Material*.dll"
Type: filesandordirs; Name: "{app}\qml\QtQuick\Controls\Universal"
Type: files; Name: "{app}\Qt6QuickControls2Universal*.dll"
Type: filesandordirs; Name: "{app}\qml\QtQuick\Controls\Windows"
Type: files; Name: "{app}\Qt6QuickControls2Windows*.dll"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Registry]
; Double-clicking a .neco file imports the player.
Root: HKA; Subkey: "Software\Classes\.neco"; ValueType: string; ValueName: ""; ValueData: "NecosMiniplayer.Player"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\NecosMiniplayer.Player"; ValueType: string; ValueName: ""; ValueData: "Neco's Miniplayer player"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\NecosMiniplayer.Player\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"
Root: HKA; Subkey: "Software\Classes\NecosMiniplayer.Player\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
; ...and a .necopack (a template pack) imports every player in it.
Root: HKA; Subkey: "Software\Classes\.necopack"; ValueType: string; ValueName: ""; ValueData: "NecosMiniplayer.Pack"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\NecosMiniplayer.Pack"; ValueType: string; ValueName: ""; ValueData: "Neco's Miniplayer template pack"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\NecosMiniplayer.Pack\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"
Root: HKA; Subkey: "Software\Classes\NecosMiniplayer.Pack\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Key, Command, ProgramPath: String;
begin
  if CurUninstallStep = usUninstall then
  begin
    Key := 'Software\Microsoft\Windows\CurrentVersion\Run';
    ProgramPath := ExpandConstant('{app}\{#AppExe}');
    if RegQueryStringValue(HKCU, Key, 'NecosMiniplayer', Command) then
    begin
      Command := Trim(Command);
      StringChangeEx(Command, '/', '\', True);
      if (CompareText(Command, '"' + ProgramPath + '"') = 0) or (CompareText(Command, ProgramPath) = 0) then
        RegDeleteValue(HKCU, Key, 'NecosMiniplayer');
    end;
  end;
end;
