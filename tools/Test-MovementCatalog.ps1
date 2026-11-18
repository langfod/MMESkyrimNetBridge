$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$output = Join-Path $root 'build/diagnostics/movement-catalog'
New-Item -ItemType Directory -Force -Path $output | Out-Null
$include = Join-Path $root 'build/native-release/vcpkg_installed/x64-windows-static-md/include'
$batch = Join-Path $output 'test-catalog.cmd'
@"
@echo off
call "E:\Visual Studio\Common7\Tools\VsDevCmd.bat" -arch=x64 -host_arch=x64 >nul
if errorlevel 1 exit /b 1
cl /nologo /std:c++20 /EHsc /W4 /WX /I"$include" "$root\tools\test_movement_catalog.cpp" /Fo"$output\catalog.obj" /Fe"$output\catalog.exe"
if errorlevel 1 exit /b 1
"$output\catalog.exe" "$root\SKSE\Plugins\MMEExtensions\MovementSounds.json"
"@ | Set-Content -LiteralPath $batch -Encoding ascii
& cmd /c $batch
if ($LASTEXITCODE) { throw 'Native movement catalog validation failed' }
