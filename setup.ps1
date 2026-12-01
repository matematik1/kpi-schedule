# Генерує платформні папки (android/, windows/) і додає те, що потрібно
# для сповіщень та відкриття посилань. Запускати з кореня проєкту один раз,
# після встановлення Flutter:  powershell -ExecutionPolicy Bypass -File .\setup.ps1

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter не знайдено в PATH. Встановіть Flutter SDK і перезапустіть термінал.'
}

# 1. Створити відсутні платформні файли (наявні файли flutter create не чіпає)
flutter create --org ua.kpi.schedule --project-name kpi_schedule --platforms=windows,android .

# Шаблонний тест посилається на MyApp, якого в проєкті немає
$tpl = 'test\widget_test.dart'
if ((Test-Path $tpl) -and (Select-String -Path $tpl -Pattern 'MyApp' -Quiet)) { Remove-Item $tpl }

# 2. AndroidManifest: дозволи, приймачі сповіщень, запит на відкриття https-посилань
$manifest = 'android\app\src\main\AndroidManifest.xml'
$m = Get-Content $manifest -Raw -Encoding UTF8
if ($m -notmatch 'POST_NOTIFICATIONS') {
  $perms = @'
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <application
'@
  $m = $m -replace '(?m)^\s*<application', $perms

  $receivers = @'
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
    </application>
'@
  $m = $m -replace '</application>', $receivers

  $view = @'
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
'@
  if ($m -match '<queries>') { $m = $m -replace '<queries>', $view }
  else { $m = $m -replace '</manifest>', ($view + "`n    </queries>`n</manifest>") }

  # Назва застосунку в лаунчері
  $m = $m -replace 'android:label="kpi_schedule"', 'android:label="Розклад КПІ"'
  [IO.File]::WriteAllText((Resolve-Path $manifest), $m, (New-Object Text.UTF8Encoding $false))
  Write-Host 'AndroidManifest оновлено.'
}

# 3. Desugaring потрібен flutter_local_notifications для запланованих сповіщень
$kts = 'android\app\build.gradle.kts'
$groovy = 'android\app\build.gradle'
if (Test-Path $kts) {
  $g = Get-Content $kts -Raw
  if ($g -notmatch 'isCoreLibraryDesugaringEnabled') {
    $g = $g -replace 'compileOptions \{', "compileOptions {`n        isCoreLibraryDesugaringEnabled = true"
    $g += "`ndependencies {`n    coreLibraryDesugaring(`"com.android.tools:desugar_jdk_libs:2.1.4`")`n}`n"
    Set-Content $kts $g -Encoding UTF8
    Write-Host 'build.gradle.kts оновлено.'
  }
} elseif (Test-Path $groovy) {
  $g = Get-Content $groovy -Raw
  if ($g -notmatch 'coreLibraryDesugaringEnabled') {
    $g = $g -replace 'compileOptions \{', "compileOptions {`n        coreLibraryDesugaringEnabled true"
    $g += "`ndependencies {`n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'`n}`n"
    Set-Content $groovy $g -Encoding UTF8
    Write-Host 'build.gradle оновлено.'
  }
}

# 4. Назва вікна Windows
$rc = 'windows\runner\main.cpp'
if (Test-Path $rc) {
  $c = Get-Content $rc -Raw -Encoding UTF8
  $c = $c -replace 'L"kpi_schedule"', 'L"Розклад КПІ"'
  [IO.File]::WriteAllText((Resolve-Path $rc), $c, (New-Object Text.UTF8Encoding $true))
}

flutter pub get
Write-Host ''
Write-Host 'Готово. Запуск: flutter run -d windows   або   flutter run -d <android-пристрій>'
