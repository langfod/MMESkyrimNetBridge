$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$out=Join-Path $root 'build/diagnostics/maintenance22/gate-tests'
New-Item -ItemType Directory -Force $out | Out-Null
Push-Location $out
try {
 & cmd.exe /d /s /c "`"E:/Visual Studio/Common7/Tools/VsDevCmd.bat`" -arch=x64 -host_arch=x64 >nul && cl.exe /nologo /std:c++20 /utf-8 /EHsc /W4 /WX `"$root/tools/test_prompt_refresh_gate.cpp`" /Fe:test.exe"
 if($LASTEXITCODE){throw 'Prompt gate test compile failed'}
 & ./test.exe
 if($LASTEXITCODE){throw 'Prompt gate tests failed'}
} finally {Pop-Location}
