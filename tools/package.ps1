# Packs the release builds into dist\. Run after "flutter build windows --release" and "flutter build apk --release".
# Skips *.WebView2: it is the browser profile the app creates next to the exe when it runs, and must not be published.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist 'kpi-schedule-windows-x64.zip'
$files = Get-ChildItem (Join-Path $root 'build\windows\x64\runner\Release') | Where-Object Name -notlike '*.WebView2'
Compress-Archive -Path $files.FullName -DestinationPath $zip -Force
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($zip)
$bad = @($z.Entries | Where-Object FullName -match 'WebView2[\\/]').Count
$z.Dispose()
if ($bad) { throw "Browser profile files in the zip: $bad" }
Copy-Item (Join-Path $root 'build\app\outputs\flutter-apk\app-release.apk') (Join-Path $dist 'kpi-schedule-android.apk') -Force
Get-ChildItem $dist | Select-Object Name, Length