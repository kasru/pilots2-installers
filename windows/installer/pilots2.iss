#define ProjectVersion GetEnv("PILOTS_BUILD_VERSION")
#define EngineDir GetEnv("PILOTS_BUILD_ENGINE_DIR")
#define GameDir GetEnv("PILOTS_BUILD_GAME_DIR")
#define BuildOutputDir GetEnv("PILOTS_BUILD_OUTPUT_DIR")

#if ProjectVersion == ""
  #error PILOTS_BUILD_VERSION is required
#endif
#if EngineDir == ""
  #error PILOTS_BUILD_ENGINE_DIR is required
#endif
#if BuildOutputDir == ""
  #error PILOTS_BUILD_OUTPUT_DIR is required
#endif

#ifdef FullInstaller
  #define PackageMode "Full"
  #define SetupOutputName "Pilots2-Setup-Full-" + ProjectVersion
  #if GameDir == ""
    #error PILOTS_BUILD_GAME_DIR is required for Full Installer
  #endif
#else
  #define PackageMode "Source"
  #define SetupOutputName "Pilots2-Setup-Source-" + ProjectVersion
#endif

#ifdef FullInstaller
  #define IsFullBuildValue "True"
#else
  #define IsFullBuildValue "False"
#endif

[Setup]
AppId={{8F2C5A41-6D0E-4B7A-9C33-2E5B7D1A9F64}
AppName=Pilots 2
AppVersion={#ProjectVersion}
AppVerName=Pilots 2 {#ProjectVersion}
AppPublisher=Pilots 2 Installer contributors
AppPublisherURL=https://github.com/kasru/pilots2_re
AppSupportURL=https://github.com/kasru/pilots2_re/issues
DefaultDirName={localappdata}\Programs\Pilots2
DefaultGroupName=Pilots 2
DisableProgramGroupPage=yes
DisableDirPage=no
DisableReadyPage=no
UninstallDisplayName=Pilots 2
UninstallDisplayIcon={app}\PILOTS2_RE_x64.EXE
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
SetupArchitecture=x64
MinVersion=10.0
OutputDir={#BuildOutputDir}
OutputBaseFilename={#SetupOutputName}
SetupIconFile=assets\icon.ico
WizardStyle=modern
ShowLanguageDialog=yes
UsePreviousLanguage=no
Compression=lzma2/ultra64
SolidCompression=yes
CloseApplications=yes
RestartApplications=no
RestartIfNeededByRun=no
Uninstallable=yes
; Оригинальный PILOTS2.EXE один весит 582 МБ, рядом с ним папка MOVIES2 (~16 МБ),
; бинарники движка и документы — округлённый запас на весь набор.
ExtraDiskSpaceRequired=700000000
VersionInfoProductName=Pilots 2
VersionInfoProductVersion={#ProjectVersion}
VersionInfoDescription=Pilots 2 Windows Installer ({#PackageMode})
VersionInfoCompany=Pilots 2 Installer contributors
VersionInfoCopyright=Pilots 2 Installer contributors
OutputManifestFile={#BuildOutputDir}\Pilots2-Setup-{#PackageMode}-{#ProjectVersion}.manifest

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[CustomMessages]
english.SourceTypeTitle=Original game source
english.SourceTypeDescription=Choose an ISO image or an already installed copy of the original game.
english.SourceTypeSubCaption=Pilots 2 needs the original game data. The source is only read; it is never modified.
english.SourceIso=ISO image
english.SourceDirectory=Installed game folder
english.SourcePathTitle=Select the original game
english.SourcePathDescription=Browse to the ISO image or the folder containing PILOTS2.EXE and MOVIES2.
english.SourcePathSubCaption=The selected source is checked before installation. No Internet connection is used.
english.SourceBrowse=Browse...
english.SourceBrowseIso=Select ISO image
english.SourceBrowseDirectory=Select game folder
english.SourceMissing=Select an existing ISO image or installed game folder.
english.SourceIsoOnly=The selected file is not an ISO image. Choose an .iso file or select an installed game folder.
english.SourceValidationFailed=The selected source is incomplete or invalid. The installer will not install a partial game.
english.SourceValidationRunning=Checking and preparing game data. Please wait...
english.SourceWriteError=The source could not be prepared. Check that the ISO or game folder is complete, readable, and not in use, then try again.
english.InstallDirWriteError=The selected installation folder is not writable. Choose a user-writable folder.
english.LaunchModeTitle=Launch mode
english.LaunchModeDescription=Choose the mode used by the optional launch action after installation.
english.LaunchModeSubCaption=This choice affects only the launch action. Both Start menu shortcuts are always created.
english.LaunchNormal=Pilots 2 (normal windowed mode)
english.LaunchFullscreen=Pilots 2 (fullscreen)
english.RunGame=Launch Pilots 2
english.ShortcutNormal=Pilots 2
english.ShortcutFullscreen=Pilots 2 — Fullscreen
english.DesktopNormal=Create a normal-mode desktop shortcut
english.DesktopFullscreen=Create a fullscreen desktop shortcut
english.KeepSavesQuestion=Keep game saves? Click Yes to keep them. Click No to delete only recognized Pilots 2 save files.

russian.SourceTypeTitle=Источник оригинальной игры
russian.SourceTypeDescription=Выберите ISO-образ или уже установленную копию оригинальной игры.
russian.SourceTypeSubCaption=Pilots 2 нужны оригинальные игровые данные. Источник будет только прочитан и не изменится.
russian.SourceIso=ISO-образ
russian.SourceDirectory=Каталог установленной игры
russian.SourcePathTitle=Выбор оригинальной игры
russian.SourcePathDescription=Укажите ISO-образ или каталог, содержащий PILOTS2.EXE и MOVIES2.
russian.SourcePathSubCaption=Источник проверяется до установки. Интернет не используется.
russian.SourceBrowse=Обзор...
russian.SourceBrowseIso=Выбрать ISO-образ
russian.SourceBrowseDirectory=Выбрать каталог игры
russian.SourceMissing=Укажите существующий ISO-образ или каталог установленной игры.
russian.SourceIsoOnly=Выбранный файл не является ISO-образом. Выберите файл .iso или каталог установленной игры.
russian.SourceValidationFailed=Источник неполный или повреждён. Установка неполного комплекта отменена.
russian.SourceValidationRunning=Проверка и подготовка игровых данных. Подождите...
russian.SourceWriteError=Не удалось подготовить источник. Убедитесь, что ISO или каталог игры полный, доступен для чтения и не занят другим процессом.
russian.InstallDirWriteError=В выбранный каталог нельзя записать файлы. Укажите доступный пользователю каталог.
russian.LaunchModeTitle=Режим запуска
russian.LaunchModeDescription=Выберите режим для запуска игры после установки.
russian.LaunchModeSubCaption=Этот выбор относится только к запуску после установки. Оба ярлыка в меню «Пуск» будут созданы.
russian.LaunchNormal=Братья Пилоты 2 (обычный оконный режим)
russian.LaunchFullscreen=Братья Пилоты 2 (полноэкранный режим)
russian.RunGame=Запустить «Братья Пилоты 2»
russian.ShortcutNormal=Братья Пилоты 2
russian.ShortcutFullscreen=Братья Пилоты 2 — Полноэкранный режим
russian.DesktopNormal=Создать ярлык обычного запуска на рабочем столе
russian.DesktopFullscreen=Создать ярлык полноэкранного запуска на рабочем столе
russian.KeepSavesQuestion=Сохранить игровые сохранения? Нажмите «Да», чтобы сохранить их. Нажмите «Нет», чтобы удалить только распознанные файлы сохранений Pilots 2.

[Tasks]
Name: "desktopnormal"; Description: "{cm:DesktopNormal}"; Flags: unchecked
Name: "desktopfullscreen"; Description: "{cm:DesktopFullscreen}"; Flags: unchecked

[Files]
Source: "{#EngineDir}\PILOTS2_RE_x64.EXE"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#EngineDir}\SDL2.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#EngineDir}\README.md"; DestDir: "{app}"; DestName: "Pilots2-Engine-README.md"; Flags: ignoreversion
Source: "{#EngineDir}\LICENSE"; DestDir: "{app}"; DestName: "Pilots2-Engine-LICENSE.txt"; Flags: ignoreversion
Source: "{#EngineDir}\NOTICE.md"; DestDir: "{app}"; DestName: "Pilots2-Engine-NOTICE.md"; Flags: ignoreversion
Source: "..\..\README.md"; DestDir: "{app}"; DestName: "README.txt"; Flags: ignoreversion
Source: "..\..\LICENSE"; DestDir: "{app}"; DestName: "Pilots2-Installer-LICENSE.txt"; Flags: ignoreversion

; Комплект оригинальных данных: сам PILOTS2.EXE (в хвосте файла лежат данные игры)
; и папка MOVIES2 целиком — семь AVI и три BMP, ровно то, что на оригинальном диске.
; Перечень закреплён явно, без масок: staging содержит ровно эти файлы, и лишнего
; в установку не попадает.
#ifndef FullInstaller
Source: "..\scripts\prepare-game-data.ps1"; Flags: dontcopy
Source: "{code:GetPreparedGameDataPath}\PILOTS2.EXE"; DestDir: "{app}"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\INTRO.AVI"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\INTRO.BMP"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\START.AVI"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\START.BMP"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\FINAL.AVI"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\FINAL.BMP"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\NAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\OAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\PAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{code:GetPreparedGameDataPath}\MOVIES2\RAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: external onlyifdoesntexist uninsneveruninstall ignoreversion
#else
Source: "{#GameDir}\PILOTS2.EXE"; DestDir: "{app}"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\INTRO.AVI"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\INTRO.BMP"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\START.AVI"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\START.BMP"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\FINAL.AVI"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\FINAL.BMP"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\NAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\OAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\PAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
Source: "{#GameDir}\MOVIES2\RAVI.AVI"; DestDir: "{app}\MOVIES2"; Flags: onlyifdoesntexist uninsneveruninstall ignoreversion
#endif

[Icons]
Name: "{group}\{cm:ShortcutNormal}"; Filename: "{app}\PILOTS2_RE_x64.EXE"; Parameters: "{code:GetLaunchParameters}"; WorkingDir: "{code:GetAppShortPath}"
Name: "{group}\{cm:ShortcutFullscreen}"; Filename: "{app}\PILOTS2_RE_x64.EXE"; Parameters: "{code:GetFullscreenParameters}"; WorkingDir: "{code:GetAppShortPath}"
Name: "{autodesktop}\{cm:ShortcutNormal}"; Filename: "{app}\PILOTS2_RE_x64.EXE"; Parameters: "{code:GetLaunchParameters}"; WorkingDir: "{code:GetAppShortPath}"; Tasks: desktopnormal
Name: "{autodesktop}\{cm:ShortcutFullscreen}"; Filename: "{app}\PILOTS2_RE_x64.EXE"; Parameters: "{code:GetFullscreenParameters}"; WorkingDir: "{code:GetAppShortPath}"; Tasks: desktopfullscreen

[Run]
Filename: "{app}\PILOTS2_RE_x64.EXE"; Parameters: "{code:GetSelectedLaunchParameters}"; WorkingDir: "{code:GetAppShortPath}"; Description: "{cm:RunGame}"; Flags: postinstall nowait skipifsilent

[Code]
const
  IsFullBuild = {#IsFullBuildValue};

var
  SourceTypePage: TInputOptionWizardPage;
  SourcePathPage: TWizardPage;
  SourcePathEdit: TNewEdit;
  SourceBrowseButton: TNewButton;
  LaunchModePage: TInputOptionWizardPage;
  PreparedGameDataPath: String;
  DeleteSavesOnUninstall: Boolean;
  SourceStageIndex: Integer;
  InstallWriteTestIndex: Integer;
  SourceParameterError: Boolean;
  InstallDirWritableTested: Boolean;

function QuoteArgument(const Value: String): String;
begin
  Result := '"' + Value + '"';
end;

procedure BrowseSourceClick(Sender: TObject);
var
  SelectedPath: String;
begin
  SelectedPath := SourcePathEdit.Text;
  if SourceTypePage.SelectedValueIndex = 0 then
  begin
    if GetOpenFileName(CustomMessage('SourceBrowseIso'), SelectedPath, '',
       'ISO images (*.iso)|*.iso|All files (*.*)|*.*', 'iso') then
      SourcePathEdit.Text := SelectedPath;
  end
  else
  begin
    if BrowseForFolder(CustomMessage('SourceBrowseDirectory'), SelectedPath, False) then
      SourcePathEdit.Text := SelectedPath;
  end;
end;

procedure InitializeWizard;
var
  BrowseLabel: TNewStaticText;
begin
  if not IsFullBuild then
  begin
    SourceTypePage := CreateInputOptionPage(wpWelcome,
      CustomMessage('SourceTypeTitle'), CustomMessage('SourceTypeDescription'),
      CustomMessage('SourceTypeSubCaption'), True, False);
    SourceTypePage.Add(CustomMessage('SourceIso'));
    SourceTypePage.Add(CustomMessage('SourceDirectory'));
    SourceTypePage.SelectedValueIndex := 0;

    SourcePathPage := CreateCustomPage(SourceTypePage.ID,
      CustomMessage('SourcePathTitle'), CustomMessage('SourcePathDescription'));
    BrowseLabel := TNewStaticText.Create(WizardForm);
    BrowseLabel.Parent := SourcePathPage.Surface;
    BrowseLabel.Left := ScaleX(0);
    BrowseLabel.Top := ScaleY(8);
    BrowseLabel.Width := SourcePathPage.SurfaceWidth;
    BrowseLabel.Caption := CustomMessage('SourcePathSubCaption');
    BrowseLabel.WordWrap := True;

    SourcePathEdit := TNewEdit.Create(WizardForm);
    SourcePathEdit.Parent := SourcePathPage.Surface;
    SourcePathEdit.Left := ScaleX(0);
    SourcePathEdit.Top := ScaleY(48);
    SourcePathEdit.Width := SourcePathPage.SurfaceWidth - ScaleX(8);
    SourcePathEdit.Height := ScaleY(24);
    SourcePathEdit.Text := '';

    SourceBrowseButton := TNewButton.Create(WizardForm);
    SourceBrowseButton.Parent := SourcePathPage.Surface;
    SourceBrowseButton.Left := ScaleX(0);
    SourceBrowseButton.Top := ScaleY(84);
    SourceBrowseButton.Width := ScaleX(110);
    SourceBrowseButton.Height := ScaleY(28);
    SourceBrowseButton.Caption := CustomMessage('SourceBrowse');
    SourceBrowseButton.OnClick := @BrowseSourceClick;
  end;

  LaunchModePage := CreateInputOptionPage(wpSelectDir,
    CustomMessage('LaunchModeTitle'), CustomMessage('LaunchModeDescription'),
    CustomMessage('LaunchModeSubCaption'), True, False);
  LaunchModePage.Add(CustomMessage('LaunchNormal'));
  LaunchModePage.Add(CustomMessage('LaunchFullscreen'));
  LaunchModePage.SelectedValueIndex := 0;

  PreparedGameDataPath := '';
  DeleteSavesOnUninstall := False;
  SourceStageIndex := 0;
  InstallWriteTestIndex := 0;
  SourceParameterError := False;
  InstallDirWritableTested := False;

  if not IsFullBuild then
  begin
    Log('Source setup: loading optional command-line source parameters');
    if (ExpandConstant('{param:SOURCEISO|}') <> '') and
       (ExpandConstant('{param:SOURCEDIRECTORY|}') <> '') then
      SourceParameterError := True
    else if ExpandConstant('{param:SOURCEISO|}') <> '' then
    begin
      SourceTypePage.SelectedValueIndex := 0;
      SourcePathEdit.Text := ExpandConstant('{param:SOURCEISO|}');
    end
    else if ExpandConstant('{param:SOURCEDIRECTORY|}') <> '' then
    begin
      SourceTypePage.SelectedValueIndex := 1;
      SourcePathEdit.Text := ExpandConstant('{param:SOURCEDIRECTORY|}');
    end;
  end;
end;

function GetPreparedGameDataPath(Param: String): String;
begin
  Result := PreparedGameDataPath;
end;

{ The Windows MCI AVI player in the engine rejects long path components with
  MCIERR_INVALID_FILE. Use the filesystem's short alias for the installation directory; the
  confirmed -datapath switch keeps resources and saves in that directory. }
function GetAppShortPath(Param: String): String;
begin
  Result := GetShortName(ExpandConstant('{app}'));
  Log('Using short game-data path for legacy MCI AVI lookup: ' + Result);
end;

function GetLaunchParameters(Param: String): String;
begin
  Result := '-datapath ' + QuoteArgument(GetAppShortPath(''));
end;

function GetFullscreenParameters(Param: String): String;
begin
  Result := '-fullscreen -datapath ' + QuoteArgument(GetAppShortPath(''));
end;

function GetSelectedLaunchParameters(Param: String): String;
begin
  if Assigned(LaunchModePage) and (LaunchModePage.SelectedValueIndex = 1) then
    Result := GetFullscreenParameters('')
  else
    Result := GetLaunchParameters('');
end;

function PrepareSourceData: Boolean;
var
  PowerShellPath, ScriptPath, ErrorPath, Parameters, SourcePath, SourceArgument: String;
  ResultCode: Integer;
  ErrorText: String;
  ErrorLines: TArrayOfString;
begin
  Result := False;
  SourcePath := Trim(SourcePathEdit.Text);
  if SourcePath = '' then
  begin
    Log('Source preparation failed: source path is empty');
    MsgBox(CustomMessage('SourceMissing'), mbError, MB_OK);
    exit;
  end;

  if SourceTypePage.SelectedValueIndex = 0 then
  begin
    if not FileExists(SourcePath) or (CompareText(ExtractFileExt(SourcePath), '.iso') <> 0) then
    begin
      Log('Source preparation failed: selected ISO path does not exist or has an unexpected extension');
      MsgBox(CustomMessage('SourceIsoOnly'), mbError, MB_OK);
      exit;
    end;
    SourceArgument := '-SourceIso';
  end
  else
  begin
    if not DirExists(SourcePath) then
    begin
      Log('Source preparation failed: selected game directory does not exist');
      MsgBox(CustomMessage('SourceMissing'), mbError, MB_OK);
      exit;
    end;
    SourceArgument := '-SourceDirectory';
  end;

  SourceStageIndex := SourceStageIndex + 1;
  PreparedGameDataPath := ExpandConstant('{tmp}\Pilots2-PreparedGameData-' + IntToStr(SourceStageIndex));
  ErrorPath := PreparedGameDataPath + '-error.txt';
  ScriptPath := ExpandConstant('{tmp}\prepare-game-data.ps1');
  ExtractTemporaryFile('prepare-game-data.ps1');
  PowerShellPath := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Parameters := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File ' +
    QuoteArgument(ScriptPath) + ' ' + SourceArgument + ' ' + QuoteArgument(SourcePath) +
    ' -Destination ' + QuoteArgument(PreparedGameDataPath) +
    ' -ErrorFile ' + QuoteArgument(ErrorPath);

  Log('Source preparation: launching Windows PowerShell; source type=' + IntToStr(SourceTypePage.SelectedValueIndex));
  WizardForm.StatusLabel.Caption := CustomMessage('SourceValidationRunning');
  if not Exec(PowerShellPath, Parameters, '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
  begin
    Log('Source preparation failed: Exec could not launch powershell.exe');
    MsgBox(CustomMessage('SourceValidationFailed'), mbError, MB_OK);
    exit;
  end;
  Log('Source preparation: PowerShell exit code=' + IntToStr(ResultCode));
  if ResultCode <> 0 then
  begin
    ErrorText := '';
    if FileExists(ErrorPath) and LoadStringsFromFile(ErrorPath, ErrorLines) and (GetArrayLength(ErrorLines) > 0) then
      ErrorText := ErrorLines[0];
    if ErrorText <> '' then Log('Source preparation helper error: ' + ErrorText);
    MsgBox(CustomMessage('SourceWriteError'), mbError, MB_OK);
    exit;
  end;
  if not FileExists(PreparedGameDataPath + '\PILOTS2.EXE') or
     not FileExists(PreparedGameDataPath + '\MOVIES2\INTRO.AVI') or
     not FileExists(PreparedGameDataPath + '\MOVIES2\RAVI.AVI') then
  begin
    Log('Source preparation failed: expected files were not present in staging after a successful PowerShell exit');
    MsgBox(CustomMessage('SourceValidationFailed'), mbError, MB_OK);
    exit;
  end;
  Log('Source preparation succeeded: expected game data is staged');
  Result := True;
end;

function CheckInstallDirectoryWritable: Boolean;
var
  Directory, TestPath: String;
begin
  Result := False;
  Directory := WizardDirValue;
  if not ForceDirectories(Directory) then
    exit;
  InstallWriteTestIndex := InstallWriteTestIndex + 1;
  TestPath := AddBackslash(Directory) + '.pilots2-write-test-' + IntToStr(InstallWriteTestIndex) + '.tmp';
  if not SaveStringToFile(TestPath, 'Pilots 2 installer write check', False) then
    exit;
  DeleteFile(TestPath);
  Result := True;
end;

function TestInstallDirectoryWritable: Boolean;
begin
  Result := CheckInstallDirectoryWritable;
  if not Result then
    MsgBox(CustomMessage('InstallDirWriteError'), mbError, MB_OK)
  else
    InstallDirWritableTested := True;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if not IsFullBuild then
  begin
    if CurPageID = SourcePathPage.ID then
      Result := PrepareSourceData;
  end;
  if Result and (CurPageID = wpSelectDir) then
    Result := TestInstallDirectoryWritable;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  Log('PrepareToInstall: silent=' + IntToStr(Ord(WizardSilent)) + ', prepared data=' + IntToStr(Ord(PreparedGameDataPath <> '')));
  if IsFullBuild then exit;
  if SourceParameterError then
  begin
    Result := CustomMessage('SourceMissing');
    exit;
  end;
  if PreparedGameDataPath = '' then
  begin
    if not PrepareSourceData then
    begin
      Result := CustomMessage('SourceValidationFailed');
      exit;
    end;
  end;
  if WizardSilent and (not InstallDirWritableTested) and (not CheckInstallDirectoryWritable) then
    Result := CustomMessage('InstallDirWriteError');
end;

{ Имена сохранений движка: путь EXE в верхнем регистре без «.EXE» + номер слота +
  «.» + расширение, то есть PILOTS21.SAV и PILOTS20.230 (Host_BuildSavePath).
  Слот здесь — единственная цифра после префикса PILOTS2, поэтому «PILOTS2-not-a-slot.SAV»
  к распознанным не относится. }
function IsNumericSlotSave(const FileName: String): Boolean;
var
  UpperName, SlotText: String;
  I: Integer;
begin
  UpperName := Uppercase(FileName);
  if UpperName = 'PILOTS20.230' then
  begin
    Result := True;
    exit;
  end;
  Result := False;
  if (Length(UpperName) <= 11) or (Copy(UpperName, 1, 7) <> 'PILOTS2') or
     (Copy(UpperName, Length(UpperName) - 3, 4) <> '.SAV') then
    exit;
  SlotText := Copy(UpperName, 8, Length(UpperName) - 11);
  if SlotText = '' then exit;
  for I := 1 to Length(SlotText) do
    if (SlotText[I] < '0') or (SlotText[I] > '9') then exit;
  Result := True;
end;

procedure DeleteRecognizedSaveFiles;
var
  FindRec: TFindRec;
  Pattern, FilePath: String;
begin
  Pattern := AddBackslash(ExpandConstant('{app}')) + '*';
  if FindFirst(Pattern, FindRec) then
  begin
    try
      repeat
        if ((FindRec.Attributes and $10) = 0) and IsNumericSlotSave(FindRec.Name) then
        begin
          FilePath := AddBackslash(ExpandConstant('{app}')) + FindRec.Name;
          if DeleteFile(FilePath) then
            Log('Removed recognized game save: ' + FindRec.Name)
          else
            Log('Could not remove recognized game save: ' + FindRec.Name);
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
end;

function InitializeUninstall: Boolean;
begin
  Result := True;
  if UninstallSilent then
    DeleteSavesOnUninstall := (CompareText(ExpandConstant('{param:DELETEPILOTSSAVES|0}'), '1') = 0)
  else
    DeleteSavesOnUninstall := (MsgBox(CustomMessage('KeepSavesQuestion'), mbConfirmation,
      MB_YESNO or MB_DEFBUTTON1) = IDNO);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if (CurUninstallStep = usUninstall) and DeleteSavesOnUninstall then
    DeleteRecognizedSaveFiles;
end;
