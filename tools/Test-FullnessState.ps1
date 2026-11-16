$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$output = Join-Path $root 'build/diagnostics/fullness-idles'
New-Item -ItemType Directory -Force $output | Out-Null
$batch = Join-Path $output 'test-cache.cmd'
@"
@echo off
call "E:\Visual Studio\Common7\Tools\VsDevCmd.bat" -arch=x64 -host_arch=x64 >nul
if errorlevel 1 exit /b 1
cl /nologo /std:c++20 /EHsc /utf-8 /W4 /WX "$root\tools\test_fullness_state.cpp" /Fo"$output\cache.obj" /Fe"$output\cache.exe"
if errorlevel 1 exit /b 1
"$output\cache.exe"
"@ | Set-Content -LiteralPath $batch -Encoding ascii
& cmd /c $batch
if ($LASTEXITCODE) { throw 'Fullness cache regression failed' }
& python -B (Join-Path $PSScriptRoot 'test_fullness_idles.py')
if ($LASTEXITCODE) { throw 'Fullness OAR/FOMOD regression failed' }
