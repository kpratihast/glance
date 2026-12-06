# Run from an x64 Windows PowerShell session.
param([switch]$Build)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath "$PSScriptRoot\..\desktop"

function Install-Tool([string]$Id, [string]$Override = '') {
    if (!(Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "Install Microsoft App Installer (WinGet), then rerun this script to install $Id."
    }
    $options = @('install', '--exact', '--id', $Id, '--source', 'winget')
    if ($Override) { $options += @('--override', $Override) }
    & winget @options
    if ($LASTEXITCODE -ne 0) { throw "WinGet could not install $Id. Check the installer output above." }
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
        [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + $env:Path
}

function Has-Compiler {
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (!(Test-Path $vswhere)) { return $false }
    $tools = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    return $tools -and (Test-Path "${env:ProgramFiles(x86)}\Windows Kits\10\Lib\*\um\x64\kernel32.lib")
}

if (!(Has-Compiler)) {
    Install-Tool 'Microsoft.VisualStudio.2022.BuildTools' '--wait --passive --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended'
    if (!(Has-Compiler)) { throw 'In Visual Studio Installer, add Desktop development with C++ and the Windows SDK, then rerun.' }
}
$client = 'Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
$runtime = @("HKLM:\SOFTWARE\WOW6432Node\$client", "HKCU:\Software\$client") |
    ForEach-Object { Get-ItemPropertyValue $_ -Name pv -ErrorAction SilentlyContinue } |
    Where-Object { $_ -and $_ -ne '0.0.0.0' }
if (!$runtime) { Install-Tool 'Microsoft.EdgeWebView2Runtime' }
if (!(Get-Command node -ErrorAction SilentlyContinue) -or
    ([version](node -p 'process.versions.node') -lt [version]'22.12.0') -or
    !(Get-Command npm.cmd -ErrorAction SilentlyContinue)) {
    Install-Tool 'OpenJS.NodeJS.LTS'
}
if (!(Get-Command rustup -ErrorAction SilentlyContinue)) { Install-Tool 'Rustlang.Rustup' }
$env:RUSTUP_TOOLCHAIN = 'stable-x86_64-pc-windows-msvc'
$hasRust = rustup toolchain list | Where-Object { $_.StartsWith($env:RUSTUP_TOOLCHAIN) }
if (!$hasRust -or [version]((rustc --version).Split(' ')[1]) -lt [version]'1.93.0') {
    rustup toolchain install $env:RUSTUP_TOOLCHAIN --profile minimal
    if ($LASTEXITCODE -ne 0) { throw 'Could not install the Rust MSVC toolchain.' }
}
npm.cmd ci --include=dev
if ($LASTEXITCODE -ne 0) { throw 'Could not install the locked frontend dependencies.' }
if ($Build) {
    npm.cmd run tauri -- build --bundles nsis -- --locked
} else {
    npm.cmd run tauri -- dev
}
exit $LASTEXITCODE
