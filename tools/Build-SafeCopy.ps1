[CmdletBinding()]
param([string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$version = Get-Content -LiteralPath (Join-Path $root 'version.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$tag = 'v{0}.{1:00}-{2}.v{3}' -f $version.major,$version.minor,$version.codename,$version.revision
if (-not $OutputDirectory) { $OutputDirectory = $root }
$output = Join-Path ([IO.Path]::GetFullPath($OutputDirectory)) ('Kedit_SafeCopy_' + $tag + '.exe')
[IO.Directory]::CreateDirectory((Split-Path $output -Parent)) | Out-Null
$compiler = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$source = Join-Path $root 'Kedit.SafeCopy\Program.cs'
$icon = Join-Path $root 'sikadi.ico'
$generated = Join-Path $root '.pet-test\safe-copy-assembly.cs'
[IO.Directory]::CreateDirectory((Split-Path $generated -Parent)) | Out-Null
$fileVersion = '{0}.{1}.0.{2}' -f $version.major,$version.minor,$version.revision
$assembly = '[assembly:System.Reflection.AssemblyVersion("{0}")]' + "`n" + '[assembly:System.Reflection.AssemblyFileVersion("{0}")]' + "`n" + '[assembly:System.Reflection.AssemblyInformationalVersion("{1}")]'
[IO.File]::WriteAllText($generated,($assembly -f $fileVersion,$tag),(New-Object Text.UTF8Encoding($true)))
& $compiler /nologo /target:winexe /platform:anycpu /optimize+ "/out:$output" "/win32icon:$icon" /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:Microsoft.CSharp.dll $source $generated
if ($LASTEXITCODE -ne 0) { throw 'SafeCopy build failed' }
$item = Get-Item -LiteralPath $output
[pscustomobject]@{ Version=$tag; Output=$item.FullName; Bytes=$item.Length; SHA256=(Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash }
