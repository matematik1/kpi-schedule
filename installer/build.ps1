# Builds dist\KpiSchedule-Setup.exe with the C# compiler that ships with Windows (.NET Framework 4.8).
$root = Split-Path -Parent $PSScriptRoot
$fw = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
New-Item -ItemType Directory -Force "$root\dist" | Out-Null
& "$fw\csc.exe" /nologo /target:winexe /optimize+ /out:"$root\dist\KpiSchedule-Setup.exe" `
  /win32icon:"$root\windows\runner\resources\app_icon.ico" /win32manifest:"$PSScriptRoot\app.manifest" `
  /resource:"$root\LICENSE,LICENSE" /resource:"$root\assets\icon\splash.png,logo.png" /lib:"$fw\WPF" `
  /r:PresentationCore.dll /r:PresentationFramework.dll /r:WindowsBase.dll /r:System.Xaml.dll `
  /r:System.Windows.Forms.dll /r:System.Web.Extensions.dll /r:System.IO.Compression.dll `
  /r:System.IO.Compression.FileSystem.dll /r:Microsoft.CSharp.dll /r:System.Core.dll `
  "$PSScriptRoot\Setup.cs"
