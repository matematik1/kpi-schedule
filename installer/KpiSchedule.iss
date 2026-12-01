; KPI Schedule - small online installer.
; Downloads the latest GitHub release, asks before updating, installs per user (no admin rights).
; Build:  ISCC.exe installer\KpiSchedule.iss   ->  dist\KpiSchedule-Setup.exe

#define AppName "KPI Schedule"
#define AppExe "kpi_schedule.exe"
#define Repo "matematik1/kpi-schedule"
#define AssetSuffix "windows-x64.zip"

[Setup]
AppId={{8E1D7F3A-52B4-4C6B-9A0E-6F3C2B7D1A94}
AppName={#AppName}
AppVersion=1.0
AppPublisher=KPI Schedule contributors
AppPublisherURL=https://github.com/{#Repo}
AppSupportURL=https://github.com/{#Repo}/issues
DefaultDirName={localappdata}\Programs\{#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
LicenseFile=..\LICENSE
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
WizardStyle=modern
Compression=lzma2
SolidCompression=yes
OutputDir=..\dist
OutputBaseFilename=KpiSchedule-Setup
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=no
ShowLanguageDialog=auto
LanguageDetectionMethod=uilanguage

[Languages]
Name: "ukrainian"; MessagesFile: "compiler:Languages\Ukrainian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
ukrainian.ShortcutName=Розклад КПІ
english.ShortcutName=KPI Schedule
ukrainian.TaskAutostart=Запускати разом із Windows
english.TaskAutostart=Launch with Windows
ukrainian.TaskAutostartHint=Потрібно, щоб сповіщення приходили після перезавантаження
english.TaskAutostartHint=Needed for notifications after a restart
ukrainian.LaunchApp=Запустити Розклад КПІ
english.LaunchApp=Launch KPI Schedule
ukrainian.WelcomeFresh=Інсталятор завантажить останню версію %1 з GitHub і встановить її у вашу папку користувача. Права адміністратора не потрібні.
english.WelcomeFresh=Setup will download the latest version %1 from GitHub and install it in your user folder. No administrator rights needed.
ukrainian.WelcomeUpdate=Доступне оновлення: %1 → %2. Натисніть «Далі», щоб оновити, або «Скасувати», щоб залишити поточну версію. Налаштування і посилання на пари збережуться.
english.WelcomeUpdate=An update is available: %1 → %2. Click Next to update, or Cancel to keep the current version. Your settings and class links will be kept.
ukrainian.WelcomeSame=Остання версія (%1) уже встановлена. Натисніть «Далі», щоб перевстановити, або «Скасувати».
english.WelcomeSame=The latest version (%1) is already installed. Click Next to reinstall, or Cancel.
ukrainian.WelcomeOffline=Не вдалося перевірити версію на GitHub. Перевірте інтернет і натисніть «Далі», щоб спробувати ще раз.
english.WelcomeOffline=Couldn't check for the latest version on GitHub. Check your internet connection and click Next to try again.
ukrainian.DownloadTitle=Завантаження
english.DownloadTitle=Downloading
ukrainian.DownloadDesc=Завантажуємо версію %1 з GitHub…
english.DownloadDesc=Downloading version %1 from GitHub...
ukrainian.DownloadFailed=Не вдалося завантажити застосунок:%n%1%n%nПеревірте інтернет і спробуйте ще раз.
english.DownloadFailed=Couldn't download the app:%n%1%n%nCheck your internet connection and try again.
ukrainian.ExtractFailed=Не вдалося розпакувати завантажений архів.
english.ExtractFailed=Couldn't unpack the downloaded archive.
ukrainian.NoVersion=Немає зв'язку з GitHub, тому версію не визначено.
english.NoVersion=GitHub can't be reached, so the version is unknown.
ukrainian.Unpacking=Розпаковуємо файли…
english.Unpacking=Unpacking files...
ukrainian.KeepData=Залишити налаштування і посилання на пари на цьому комп'ютері?%n%n«Так» — залишити (знадобиться, якщо встановите знову), «Ні» — видалити.
english.KeepData=Keep your settings and class links on this computer?%n%nYes keeps them (handy if you reinstall), No removes them.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "autostart"; Description: "{cm:TaskAutostart}"; GroupDescription: "{cm:TaskAutostartHint}"; Flags: unchecked

[Icons]
Name: "{autoprograms}\{cm:ShortcutName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{cm:ShortcutName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\KpiSchedule"; ValueType: string; ValueName: "Version"; ValueData: "{code:GetLatestVersion}"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "KpiSchedule"; ValueData: """{app}\{#AppExe}"" --autostart"; Tasks: autostart; Flags: uninsdeletevalue

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchApp}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM {#AppExe}"; Flags: runhidden; RunOnceId: "KillApp"

[UninstallDelete]
Type: filesandordirs; Name: "{app}"

[Code]
var
  LatestVersion, LatestTag, LatestUrl, InstalledVersion: String;
  CheckOk: Boolean;
  DownloadPage: TDownloadWizardPage;

function GetLatestVersion(Param: String): String;
begin
  Result := LatestVersion;
end;

{ Value of a JSON string field after position Start (simple scan, enough for the GitHub API). }
function JsonString(const Json, Key: String; Start: Integer; var EndPos: Integer): String;
var
  P, Q: Integer;
  Tail: String;
begin
  Result := '';
  EndPos := 0;
  Tail := Copy(Json, Start, MaxInt);
  P := Pos('"' + Key + '"', Tail);
  if P = 0 then Exit;
  Tail := Copy(Tail, P + Length(Key) + 2, MaxInt);
  P := Pos(':', Tail);
  if P = 0 then Exit;
  Tail := Copy(Tail, P + 1, MaxInt);
  P := Pos('"', Tail);
  if P = 0 then Exit;
  Tail := Copy(Tail, P + 1, MaxInt);
  Q := Pos('"', Tail);
  if Q = 0 then Exit;
  Result := Copy(Tail, 1, Q - 1);
  EndPos := Start + (Length(Copy(Json, Start, MaxInt)) - Length(Tail)) + Q;
end;

function HttpGet(const Url: String): String;
var
  Req: Variant;
begin
  Result := '';
  try
    Req := CreateOleObject('WinHttp.WinHttpRequest.5.1');
    Req.Open('GET', Url, False);
    Req.SetRequestHeader('User-Agent', 'KpiScheduleSetup');
    Req.SetRequestHeader('Accept', 'application/vnd.github+json');
    Req.SetTimeouts(5000, 5000, 10000, 15000);
    Req.Send('');
    if Req.Status = 200 then Result := Req.ResponseText;
  except
    Result := '';
  end;
end;

function CheckLatest: Boolean;
var
  Json, Url: String;
  Pos1, Next: Integer;
begin
  Result := False;
  Json := HttpGet('https://api.github.com/repos/{#Repo}/releases/latest');
  if Json = '' then Exit;
  LatestTag := JsonString(Json, 'tag_name', 1, Next);
  if LatestTag = '' then Exit;
  LatestVersion := LatestTag;
  if (Length(LatestVersion) > 0) and ((LatestVersion[1] = 'v') or (LatestVersion[1] = 'V')) then
    Delete(LatestVersion, 1, 1);
  Pos1 := 1;
  LatestUrl := '';
  while True do
  begin
    Url := JsonString(Json, 'browser_download_url', Pos1, Next);
    if Next = 0 then Break;
    if Pos('{#AssetSuffix}', Url) > 0 then
    begin
      LatestUrl := Url;
      Break;
    end;
    Pos1 := Next;
  end;
  Result := LatestUrl <> '';
end;

{ Compares dotted versions: >0 if A is newer than B. }
function CompareVersions(A, B: String): Integer;
var
  PA, PB, VA, VB: Integer;
  SA, SB: String;
begin
  Result := 0;
  while (A <> '') or (B <> '') do
  begin
    PA := Pos('.', A);
    if PA = 0 then begin SA := A; A := ''; end else begin SA := Copy(A, 1, PA - 1); A := Copy(A, PA + 1, MaxInt); end;
    PB := Pos('.', B);
    if PB = 0 then begin SB := B; B := ''; end else begin SB := Copy(B, 1, PB - 1); B := Copy(B, PB + 1, MaxInt); end;
    VA := StrToIntDef(SA, 0);
    VB := StrToIntDef(SB, 0);
    if VA > VB then begin Result := 1; Exit; end;
    if VA < VB then begin Result := -1; Exit; end;
  end;
end;

procedure ShowCheckResult;
begin
  CheckOk := CheckLatest;
  if not CheckOk then
    WizardForm.WelcomeLabel2.Caption := CustomMessage('WelcomeOffline')
  else if InstalledVersion = '' then
    WizardForm.WelcomeLabel2.Caption := FmtMessage(CustomMessage('WelcomeFresh'), [LatestVersion])
  else if CompareVersions(LatestVersion, InstalledVersion) > 0 then
    WizardForm.WelcomeLabel2.Caption := FmtMessage(CustomMessage('WelcomeUpdate'), [InstalledVersion, LatestVersion])
  else
    WizardForm.WelcomeLabel2.Caption := FmtMessage(CustomMessage('WelcomeSame'), [LatestVersion]);
end;

procedure InitializeWizard;
begin
  if not RegQueryStringValue(HKCU, 'Software\KpiSchedule', 'Version', InstalledVersion) then
    InstalledVersion := '';
  DownloadPage := CreateDownloadPage(CustomMessage('DownloadTitle'), '', nil);
  ShowCheckResult;
  DownloadPage.SetText(FmtMessage(CustomMessage('DownloadDesc'), [LatestVersion]), '');
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = wpWelcome then
  begin
    if not CheckOk then
    begin
      ShowCheckResult;          { retry }
      Result := CheckOk;
    end;
  end
  else if CurPageID = wpReady then
  begin
    DownloadPage.Clear;
    DownloadPage.SetText(FmtMessage(CustomMessage('DownloadDesc'), [LatestVersion]), '');
    DownloadPage.Add(LatestUrl, 'kpi-schedule.zip', '');
    DownloadPage.Show;
    try
      try
        DownloadPage.Download;
      except
        if DownloadPage.AbortedByUser then
          Log('Download aborted by user.')
        else
          SuppressibleMsgBox(FmtMessage(CustomMessage('DownloadFailed'), [AddPeriod(GetExceptionMessage)]), mbCriticalError, MB_OK, IDOK);
        Result := False;
      end;
    finally
      DownloadPage.Hide;
    end;
  end;
end;

procedure WipeAppDir(const Dir: String);
var
  FR: TFindRec;
  Name: String;
begin
  if FindFirst(Dir + '\*', FR) then
  try
    repeat
      Name := FR.Name;
      if (Name <> '.') and (Name <> '..') and (Copy(Lowercase(Name), 1, 5) <> 'unins') then
      begin
        if FR.Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0 then
          DelTree(Dir + '\' + Name, True, True, True)
        else
          DeleteFile(Dir + '\' + Name);
      end;
    until not FindNext(FR);
  finally
    FindClose(FR);
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Zip, App: String;
  Code: Integer;
begin
  if CurStep = ssInstall then
  begin
    App := ExpandConstant('{app}');
    Zip := ExpandConstant('{tmp}\kpi-schedule.zip');
    if not FileExists(Zip) then
    begin
      { silent install: nothing was downloaded on the Ready page }
      if not CheckOk then RaiseException(CustomMessage('NoVersion'));
      DownloadTemporaryFile(LatestUrl, 'kpi-schedule.zip', '', nil);
    end;
    WizardForm.StatusLabel.Caption := CustomMessage('Unpacking');
    Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM {#AppExe}', '', SW_HIDE, ewWaitUntilTerminated, Code);
    ForceDirectories(App);
    WipeAppDir(App);
    Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -Command "Expand-Archive -LiteralPath ''' + Zip + ''' -DestinationPath ''' + App + ''' -Force"',
      '', SW_HIDE, ewWaitUntilTerminated, Code);
    if (Code <> 0) or not FileExists(App + '\{#AppExe}') then
      RaiseException(CustomMessage('ExtractFailed'));
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    { autostart may have been switched on inside the app }
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'KpiSchedule');
    if not UninstallSilent then
      if MsgBox(CustomMessage('KeepData'), mbConfirmation, MB_YESNO) = IDNO then
        DelTree(ExpandConstant('{userappdata}\ua.kpi.schedule'), True, True, True);
  end;
end;
