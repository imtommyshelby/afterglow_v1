; Makes one file for Windows that installs Afterglow for the current user, without an administrator password (Inno Setup)
[Setup]
AppId={{6E2B1C0A-3F0C-4C8B-9E55-AF7E6C1D0E11}
AppName=Afterglow
AppVersion=1.0
AppPublisher=Afterglow
SourceDir=..
DefaultDirName={autopf}\Afterglow
DefaultGroupName=Afterglow
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=done
OutputBaseFilename=Afterglow-Windows-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\Afterglow.exe
[Files]
Source: "app\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
[Icons]
Name: "{autoprograms}\Afterglow"; Filename: "{app}\Afterglow.exe"
Name: "{autodesktop}\Afterglow"; Filename: "{app}\Afterglow.exe"
[Run]
Filename: "{app}\Afterglow.exe"; Description: "Start Afterglow"; Flags: nowait postinstall skipifsilent
