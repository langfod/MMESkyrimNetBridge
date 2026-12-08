$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$choice = Join-Path $root 'build\test\mme'
$original = Join-Path $root 'Reference mods\mme'
$gameRoot = 'D:\SteamLibrary\steamapps\common\Skyrim Special Edition'
$compiler = Join-Path $gameRoot 'Papyrus Compiler\PapyrusCompiler.exe'
$flags = Join-Path $gameRoot 'Data\Source\Scripts\TESV_Papyrus_Flags.flg'
$mmeCompatibilityOverrideSource = Join-Path $root "Source\MMECompatibilityOverrides"
$diagnosticSdk = Join-Path $root "tools\mme-diagnostic-sdk"

$skseSource = Join-Path $gameRoot "Data\Scripts\Source"
$vanillaSource = Join-Path $gameRoot "Data\Source\Scripts"
$skyUiSdkSource = Join-Path $root "tools\skyui-sdk"
$mmeSdkSource = Join-Path $root "tools\mme-sdk"
$ostimSdkSource = Join-Path $root "tools\ostim-sdk"
$omaniaSdkSource = Join-Path $root "tools\omania-sdk"
$arousalSdkSource = Join-Path $root "tools\arousal-sdk"
$skyrimNetSdkSource = Join-Path $root "tools\skyrimnet-sdk"
$racemenuSdkSource = Join-Path $root "tools\racemenu-sdk"
$sourceDir = Join-Path $root "Source\Scripts"
$imports = "$sourceDir;$racemenuSdkSource;$skyUiSdkSource;$mmeSdkSource;$ostimSdkSource;$omaniaSdkSource;$arousalSdkSource;$skyrimNetSdkSource;$skseSource;$vanillaSource"
$out = Join-Path $root ('build\diagnostics\milk-leaks-compiled-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $out, (Join-Path $choice 'Scripts') | Out-Null

$overrideImports = "$mmeCompatibilityOverrideSource;$diagnosticSdk;$imports"
foreach ($name in @('MilkMCM','MilkQUEST')) {
    & $compiler (Join-Path $mmeCompatibilityOverrideSource "$name.psc") "-f=$flags" "-i=$overrideImports" "-o=$out"
    if ($LASTEXITCODE) { throw "Milk leak compilation failed: $name" }

}
