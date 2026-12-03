[CmdletBinding()]
param(
    [string]$SourceScript = 'Kedit_GO_to_Def.ahk',
    [string]$OutputDirectory,
    [string]$CompilerPath = 'C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe',
    [string]$MsBuildPath = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\MSBuild.exe'
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$source = Get-Item -LiteralPath (Join-Path $projectRoot $SourceScript) -ErrorAction Stop
$baseExe = Join-Path $projectRoot 'AutoHotkey.exe'
$iconPath = Join-Path $projectRoot 'sikadi.ico'
$monitorPath = Join-Path $projectRoot 'MSTSC_Monitor.exe'
$consoleProject = Join-Path $projectRoot 'Kedit.Console\Kedit.Console.csproj'
$consoleExe = Join-Path $projectRoot 'Kedit.Console\bin\Release\Kedit.Console.exe'

foreach ($required in @($baseExe, $iconPath, $monitorPath, $CompilerPath, $MsBuildPath, $consoleProject)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required build file is missing: $required"
    }
}

& python (Join-Path $PSScriptRoot 'PrepareRelease.py') --check-version
if ($LASTEXITCODE -ne 0) { throw 'Version metadata mismatch.' }
$sourceText = Get-Content -LiteralPath $source.FullName -Encoding UTF8 -Raw
$versionMatch = [regex]::Match($sourceText, '(?im)^\s*Global\s+CurrentVersion\s*:=\s*"(?<version>[^"]+)"')
if (-not $versionMatch.Success) {
    throw 'CurrentVersion was not found in the AutoHotkey source.'
}
$version = $versionMatch.Groups['version'].Value
if ($version -notmatch '^[A-Za-z0-9._-]+$') {
    throw "CurrentVersion contains invalid filename characters: $version"
}

if (-not $OutputDirectory) {
    $OutputDirectory = $projectRoot
}
$outputDirectoryFull = [System.IO.Path]::GetFullPath($OutputDirectory)
if (-not (Test-Path -LiteralPath $outputDirectoryFull)) {
    New-Item -ItemType Directory -Path $outputDirectoryFull -Force | Out-Null
}
$outputPath = Join-Path $outputDirectoryFull ("Kedit_GO_to_Def_$version.exe")
$outputProcessName = [System.IO.Path]::GetFileNameWithoutExtension($outputPath)
if (Get-Process -Name $outputProcessName -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $outputPath }) {
    throw "The output EXE is running. Close it before rebuilding: $outputPath"
}

Write-Host "Building $version from $($source.Name)"
Push-Location -LiteralPath $projectRoot
try {
    Write-Host 'Building Kedit.SafeCopy...'
    $safeCopyBin = Join-Path $projectRoot 'Kedit.SafeCopy\bin'
    $safeCopyBuild = & (Join-Path $PSScriptRoot 'Build-SafeCopy.ps1') -OutputDirectory $safeCopyBin
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $safeCopyBuild.Output -PathType Leaf)) {
        throw 'Kedit.SafeCopy build failed; AHK package was not created.'
    }
    Copy-Item -LiteralPath $safeCopyBuild.Output -Destination (Join-Path $safeCopyBin 'Kedit_SafeCopy.exe') -Force
    Write-Host 'Building Kedit.Console (Release)...'
    & (Join-Path $PSScriptRoot 'Restore-PetDependencies.ps1')
    & $MsBuildPath $consoleProject '/t:Rebuild' '/p:Configuration=Release' '/v:minimal'
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $consoleExe -PathType Leaf)) {
        throw 'Kedit.Console Release build failed; AHK package was not created.'
    }

    $syntaxArgs = '/ErrorStdOut /iLib NUL "{0}"' -f $source.FullName
    $syntaxProcess = Start-Process -FilePath $baseExe -ArgumentList $syntaxArgs `
        -WorkingDirectory $projectRoot -WindowStyle Hidden -Wait -PassThru
    if ($syntaxProcess.ExitCode -ne 0) {
        throw "AutoHotkey syntax check failed with exit code $($syntaxProcess.ExitCode)."
    }

    $compilerArgs = '/in "{0}" /out "{1}" /icon "{2}" /base "{3}"' -f `
        $source.FullName, $outputPath, $iconPath, $baseExe
    $compilerProcess = Start-Process -FilePath $CompilerPath -ArgumentList $compilerArgs `
        -WorkingDirectory $projectRoot -WindowStyle Hidden -Wait -PassThru
    if ($compilerProcess.ExitCode -ne 0) {
        throw "Ahk2Exe failed with exit code $($compilerProcess.ExitCode)."
    }
} finally {
    Pop-Location
}

if (-not (Test-Path -LiteralPath $outputPath -PathType Leaf)) {
    throw "Compiler reported success but output EXE was not found: $outputPath"
}

$output = Get-Item -LiteralPath $outputPath
$canonical=Get-Content -LiteralPath (Join-Path $projectRoot 'version.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$expectedFileVersion='{0}.{1}.0.{2}' -f $canonical.major,$canonical.minor,$canonical.revision
if($output.VersionInfo.FileVersion -ne $expectedFileVersion -or $output.VersionInfo.ProductVersion -ne $version){throw 'Compiled EXE version metadata mismatch.'}
[pscustomobject]@{
    Version = $version
    Output = $output.FullName
    OutputBytes = $output.Length
    OutputSHA256 = (Get-FileHash -LiteralPath $outputPath -Algorithm SHA256).Hash
    ConsoleSHA256 = (Get-FileHash -LiteralPath $consoleExe -Algorithm SHA256).Hash
    MonitorSHA256 = (Get-FileHash -LiteralPath $monitorPath -Algorithm SHA256).Hash
}
