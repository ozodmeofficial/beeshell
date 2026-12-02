; BeeShell — Ustoz o'rnatuvchisi (Inno Setup).
; Oddiy ish stoli ilovasi: dasturlar ro'yxatiga tushadi, Start menyuda yorliq.
; Parol kerak emas. Xizmat ham kerak emas.

#define AppName "BeeShell (преподаватель)"
#define AppVer "1.0.0"
#define Pub "BeeShell"

[Setup]
AppId={{A1B2C3D4-0002-4BEE-9A00-000000000002}
AppName={#AppName}
AppVersion={#AppVer}
AppPublisher={#Pub}
DefaultDirName={autopf}\BeeShell Teacher
DefaultGroupName=BeeShell
DisableProgramGroupPage=yes
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\beeshell.exe
PrivilegesRequired=admin
OutputBaseFilename=BeeShell-Teacher-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\BeeShell — преподаватель"; Filename: "{app}\beeshell.exe"; Parameters: "--teacher"
Name: "{autodesktop}\BeeShell — преподаватель"; Filename: "{app}\beeshell.exe"; Parameters: "--teacher"

[Run]
Filename: "{app}\beeshell.exe"; Parameters: "--teacher"; Description: "Запустить BeeShell"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurStepChanged(CurStep: TSetupStep);
var
  dataDir: String;
begin
  if CurStep = ssPostInstall then begin
    dataDir := ExpandConstant('{commonappdata}\BeeShell');
    ForceDirectories(dataDir);
    // Ustoz roli faqat yorliq orqali (--teacher). role.txt yozmaymiz, chunki
    // bitta kompyuterda ikkala rol bo'lishi mumkin emas — ustoz alohida mashina.
  end;
end;
