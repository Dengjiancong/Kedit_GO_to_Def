$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$dir=Join-Path $root '.pet-test\safe-copy-tests'
[IO.Directory]::CreateDirectory($dir) | Out-Null
$compiler='C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$test=Join-Path $dir 'TestSafeCopy.exe'
& $compiler /nologo /target:exe /main:TestSafeCopy "/out:$test" /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:Microsoft.CSharp.dll (Join-Path $root 'Kedit.SafeCopy\Program.cs') (Join-Path $PSScriptRoot 'TestSafeCopy.cs')
if($LASTEXITCODE -ne 0){throw 'SafeCopy test compile failed'}
& $test $dir
if($LASTEXITCODE -ne 0){throw 'SafeCopy test failed'}
