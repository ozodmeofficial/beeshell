; BeeShell — O'quvchi o'rnatuvchisi (Inno Setup).
; Dasturlar ro'yxatiga tushadi, kompyuter yonganda avtomatik ishga tushadi,
; o'chirish paroli so'raladi. O'rnatishda nom, parol va kalit beriladi.

#define AppName "BeeShell (ученик)"
#define AppVer "1.0.0"
#define Pub "BeeShell"

[Setup]
AppId={{A1B2C3D4-0001-4BEE-9A00-000000000001}
AppName={#AppName}
AppVersion={#AppVer}
AppPublisher={#Pub}
DefaultDirName={autopf}\BeeShell
DefaultGroupName=BeeShell
DisableProgramGroupPage=yes
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\beeshell.exe
PrivilegesRequired=admin
OutputBaseFilename=BeeShell-Student-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "..\build\windows\service\guardian.exe"; DestDir: "{app}"; Flags: ignoreversion

[Dirs]
Name: "{commonappdata}\BeeShell"; Permissions: everyone-modify

[Code]
var
  NamePage: TInputQueryWizardPage;
  PassPage: TInputQueryWizardPage;
  KeyPage: TInputFileWizardPage;

procedure InitializeWizard;
begin
  NamePage := CreateInputQueryPage(wpSelectDir,
    'Имя компьютера', 'Как назвать этот компьютер у преподавателя?',
    'Например: 1-PC');
  NamePage.Add('Имя компьютера:', False);
  NamePage.Values[0] := '1-PC';

  PassPage := CreateInputQueryPage(NamePage.ID,
    'Пароль защиты', 'Пароль для удаления и настроек на этом компьютере.',
    'Запомните его. Без пароля ученик не сможет удалить или изменить программу.');
  PassPage.Add('Пароль:', True);

  KeyPage := CreateInputFilePage(PassPage.ID,
    'Ключ подключения', 'Выберите файл ключа (.beekey) от преподавателя.',
    'Можно пропустить и импортировать позже в настройках.');
  KeyPage.Add('Файл ключа:', 'BeeShell ключ (*.beekey)|*.beekey|Все файлы (*.*)|*.*', '.beekey');
end;

function NeedsPassword(): Boolean;
begin
  Result := True;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = PassPage.ID then begin
    if PassPage.Values[0] = '' then begin
      MsgBox('Введите пароль защиты.', mbError, MB_OK);
      Result := False;
    end;
  end;
end;

function JsonEscape(S: String): String;
begin
  StringChangeEx(S, '\', '\\', True);
  StringChangeEx(S, '"', '\"', True);
  Result := S;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  dataDir, json, keySrc: String;
  rc: Integer;
begin
  if CurStep = ssPostInstall then begin
    dataDir := ExpandConstant('{commonappdata}\BeeShell');
    ForceDirectories(dataDir);

    // rol
    SaveStringToFile(dataDir + '\role.txt', 'student', False);

    // sozlama (nom + parol)
    json := '{' + #13#10 +
      '  "pcName": "' + JsonEscape(NamePage.Values[0]) + '",' + #13#10 +
      '  "password": "' + JsonEscape(PassPage.Values[0]) + '"' + #13#10 +
      '}';
    SaveStringToFile(dataDir + '\student.json', json, False);

    // kalit (agar tanlangan bo'lsa)
    keySrc := KeyPage.Values[0];
    if (keySrc <> '') and FileExists(keySrc) then
      FileCopy(keySrc, dataDir + '\imported.beekey', False);

    // o'chirish uchun parol hash (oddiy — uninstall tekshiradi)
    RegWriteStringValue(HKLM, 'SOFTWARE\BeeShell', 'UninstallPass', PassPage.Values[0]);

    // Firewall: beeshell.exe ga tarmoqqa ruxsat (o'quvchi ustoz panelida ko'rinishi uchun)
    Exec(ExpandConstant('{sys}\netsh.exe'),
      'advfirewall firewall add rule name="BeeShell" dir=in action=allow program="' +
      ExpandConstant('{app}\beeshell.exe') + '" enable=yes profile=any',
      '', SW_HIDE, ewWaitUntilTerminated, rc);

    // qo'riqchi xizmatini o'rnatish va ishga tushirish
    Exec(ExpandConstant('{app}\guardian.exe'), 'install', '', SW_HIDE, ewWaitUntilTerminated, rc);
  end;
end;

// O'chirishda parol so'raydi — maxsus forma (Inno'da InputQuery yo'q)
function AskPass(var Value: String): Boolean;
var
  vbs, outf: String;
  res: AnsiString;
  rc: Integer;
begin
  Result := False;
  vbs := ExpandConstant('{tmp}\bsp.vbs');
  outf := ExpandConstant('{tmp}\bsp.txt');
  DeleteFile(outf);
  SaveStringToFile(vbs,
    'Dim p' + #13#10 +
    'p = InputBox("Vvedite parol zashity:", "BeeShell - udalenie")' + #13#10 +
    'Set fso = CreateObject("Scripting.FileSystemObject")' + #13#10 +
    'Set f = fso.CreateTextFile("' + outf + '", True)' + #13#10 +
    'f.Write p' + #13#10 +
    'f.Close', False);
  if Exec('wscript.exe', '"' + vbs + '"', '', SW_SHOW, ewWaitUntilTerminated, rc) then begin
    if LoadStringFromFile(outf, res) then begin
      Value := res;
      Result := True;
    end;
  end;
end;

function InitializeUninstall(): Boolean;
var
  stored, entered: String;
begin
  Result := True;
  if RegQueryStringValue(HKLM, 'SOFTWARE\BeeShell', 'UninstallPass', stored) then begin
    if stored <> '' then begin
      if not AskPass(entered) then begin
        Result := False;
        Exit;
      end;
      if entered <> stored then begin
        MsgBox('Neverny parol. Udalenie otmeneno.', mbError, MB_OK);
        Result := False;
      end;
    end;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  rc: Integer;
begin
  if CurUninstallStep = usUninstall then begin
    Exec(ExpandConstant('{app}\guardian.exe'), 'uninstall', '', SW_HIDE, ewWaitUntilTerminated, rc);
    Exec(ExpandConstant('{sys}\netsh.exe'), 'advfirewall firewall delete rule name="BeeShell"', '', SW_HIDE, ewWaitUntilTerminated, rc);
    RegDeleteValue(HKLM, 'SOFTWARE\BeeShell', 'UninstallPass');
  end;
end;
