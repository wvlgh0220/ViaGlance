[CmdletBinding()]
param([switch]$Test)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$framework = "${env:ProgramFiles(x86)}\Reference Assemblies\Microsoft\Framework\.NETFramework\v4.8"
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$csc = & $vswhere -latest -products * -find 'MSBuild\Current\Bin\Roslyn\csc.exe' | Select-Object -First 1
if (-not $csc -or !(Test-Path $framework)) {throw 'Install VS Build Tools with .NET desktop build tools and .NET Framework 4.8 targeting pack.'}
New-Item -ItemType Directory -Path out -Force | Out-Null
$refs = @('mscorlib','System','System.Core','System.Web.Extensions','System.Xml','WindowsBase','System.Xaml','PresentationCore','PresentationFramework') | ForEach-Object {"/reference:$framework\$_.dll"}
$files = Get-ChildItem *.cs | Select-Object -ExpandProperty Name
& $csc /noconfig /nologo /langversion:latest /nostdlib+ /codepage:65001 /target:winexe /platform:anycpu /win32icon:ViaGlance.ico /resource:services.tsv,services.tsv /resource:Theme.xaml,Theme.xaml /win32manifest:app.manifest /deterministic+ /optimize+ /out:out\ViaGlance.exe @refs @files
if ($LASTEXITCODE) { throw 'Compile failed' }
if ($Test) {
    New-Item -ItemType Directory -Path reports -Force | Out-Null
    $p = Start-Process -FilePath "$PWD\out\ViaGlance.exe" -ArgumentList '--self-test' -WorkingDirectory "$PWD" -PassThru
    if (-not $p.WaitForExit(90000)) { $p.Kill(); throw 'UI test timeout' }
    Get-Content reports\results.txt
    if ($p.ExitCode -ne 0) {throw 'Windows self-test failed'}
}
Copy-Item QuickStart.txt out\QuickStart.txt
Compress-Archive -Path out\ViaGlance.exe,out\QuickStart.txt -DestinationPath ViaGlance-1.5-Windows.zip -Force
Get-FileHash ViaGlance-1.5-Windows.zip
