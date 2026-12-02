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

    // qo'riqchi xizmatini o'rnatish va ishga tushirish
    Exec(ExpandConstant('{app}\guardian.exe'), 'install', '', SW_HIDE, ewWaitUntilTerminated, rc);
  end;
end;

// O'chirishda parol so'raydi — maxsus forma (Inno'da InputQuery yo'q)
function AskPass(var Value: String): Boolean;
var
  Frm: TSetupForm;
  Lbl: TNewStaticText;
  Edt: TNewEdit;
  BtnOk, BtnCancel: TNewButton;
begin
  Result := False;
  Frm := CreateCustomForm();
  try
    Frm.Caption := 'BeeShell - udalenie';
    Frm.ClientWidth := ScaleX(340);
    Frm.ClientHeight := ScaleY(126);
    Frm.Position := poScreenCenter;

    Lbl := TNewStaticText.Create(Frm);
    Lbl.Parent := Frm;
    Lbl.Left := ScaleX(16);
    Lbl.Top := ScaleY(16);
    Lbl.Caption := 'Vvedite parol zashity:';

    Edt := TNewEdit.Create(Frm);
    Edt.Parent := Frm;
    Edt.Left := ScaleX(16);
    Edt.Top := ScaleY(40);
    Edt.Width := ScaleX(308);
    Edt.Password := True;

    BtnOk := TNewButton.Create(Frm);
    BtnOk.Parent := Frm;
    BtnOk.Caption := 'OK';
    BtnOk.ModalResult := mrOk;
    BtnOk.Left := ScaleX(148);
    BtnOk.Top := ScaleY(86);
    BtnOk.Width := ScaleX(80);

    BtnCancel := TNewButton.Create(Frm);
    BtnCancel.Parent := Frm;
    BtnCancel.Caption := 'Otmena';
    BtnCancel.ModalResult := mrCancel;
    BtnCancel.Left := ScaleX(240);
    BtnCancel.Top := ScaleY(86);
    BtnCancel.Width := ScaleX(80);

    Frm.ActiveControl := Edt;
    if Frm.ShowModal = mrOk then begin
      Value := Edt.Text;
      Result := True;
    end;
  finally
    Frm.Free;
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
    RegDeleteValue(HKLM, 'SOFTWARE\BeeShell', 'UninstallPass');
  end;
end;
