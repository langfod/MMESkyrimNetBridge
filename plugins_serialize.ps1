
$defaultExternalToolsPath = "external-tools"

# Load in template default variables
if (Test-Path .\Build_Config_Template.ps1) {
    
. .\Build_Config_Template.ps1
}

# Load in local variable overides
if (Test-Path .\Build_Config_Local.ps1) {
    . .\Build_Config_Local.ps1
}

if (-not $externalToolsPath) {
    $externalToolsPath = $defaultExternalToolsPath
    Write-Host "Using default external tools path: $externalToolsPath" -ForegroundColor Yellow
} else {
    Write-Host "Using external tools path: $externalToolsPath" -ForegroundColor Green
}

if (-not (Test-Path (Join-Path $externalToolsPath "SpriggitCLI"))) {
    Write-Host "SpriggitCLI not found in $externalToolsPath run update-Spriggit.ps1 to download it" -ForegroundColor Red
    exit 1
}

$spriggitCLI = Join-Path $externalToolsPath "SpriggitCLI\Spriggit.CLI.exe"
$projectDistName = "MME Extensions"
$projectDistPath = "dist\$projectDistName"

$pluginList = @()
#$pluginList += @{ Name="MMEAlert.esp"; InputPath = "MMEAlert.esp"; OutputPath = "plugins\MMEAlert" }
#$pluginList += @{ Name="MME Extensions - Elsie LaVache Fix.esp"; InputPath = "fomod\choices\elsie-compatibility\MME Extensions - Elsie LaVache Fix.esp"; OutputPath = "plugins\elsie-compatibility\MME Extensions - Elsie LaVache Fix" }
#$pluginList += @{ Name="MME Extensions - Milk Leaks.esp"; InputPath = "fomod\choices\milk-leaks\MME Extensions - Milk Leaks.esp"; OutputPath = "plugins\milk-leaks\MME Extensions - Milk Leaks" }
#$pluginList += @{ Name="MilkModNEW.esp"; InputPath = "fomod\choices\ostim-only\MilkModNEW.esp"; OutputPath = "plugins\ostim-only\MilkModNEW" }
#$pluginList += @{ Name="MME Extensions - Maid Roster.esp"; InputPath = "fomod\choices\maid-roster-ui\MME Extensions - Maid Roster.esp"; OutputPath = "plugins\maid-roster-ui\MME Extensions - Maid Roster" }

#$pluginList += @{ Name="MMEAlert.esp"; InputPath = "fomod\choices\chinese\core\MMEAlert.esp"; OutputPath = "plugins\core\chinese\MMEAlert" }
#$pluginList += @{ Name="MME Extensions - Elsie LaVache Fix.esp"; InputPath = "fomod\choices\chinese\elsie\MME Extensions - Elsie LaVache Fix.esp"; OutputPath = "plugins\elsie-compatibility\chinese\MME Extensions - Elsie LaVache Fix" }
#$pluginList += @{ Name="MME Extensions - Milk Leaks.esp"; InputPath = "fomod\choices\chinese\leaks\MME Extensions - Milk Leaks.esp"; OutputPath = "plugins\milk-leaks\chinese\MME Extensions - Milk Leaks" }
#$pluginList += @{ Name="MME Extensions - Maid Roster.esp"; InputPath = "fomod\choices\chinese\roster\MME Extensions - Maid Roster.esp"; OutputPath = "plugins\maid-roster-ui\chinese\MME Extensions - Maid Roster" }

#$pluginList += @{ Name="MMEAlert.esp"; InputPath = "fomod\choices\russian\core\MMEAlert.esp"; OutputPath = "plugins\core\russian\MMEAlert" }
#$pluginList += @{ Name="MME Extensions - Elsie LaVache Fix.esp"; InputPath = "fomod\choices\russian\elsie\MME Extensions - Elsie LaVache Fix.esp"; OutputPath = "plugins\elsie-compatibility\russian\MME Extensions - Elsie LaVache Fix" }
#$pluginList += @{ Name="MME Extensions - Milk Leaks.esp"; InputPath = "fomod\choices\russian\leaks\MME Extensions - Milk Leaks.esp"; OutputPath = "plugins\milk-leaks\russian\MME Extensions - Milk Leaks" }
#$pluginList += @{ Name="MME Extensions - Maid Roster.esp"; InputPath = "fomod\choices\russian\roster\MME Extensions - Maid Roster.esp"; OutputPath = "plugins\maid-roster-ui\russian\MME Extensions - Maid Roster" }

foreach ($plugin in $pluginList) {
    Write-Host "Processing plugin: $($plugin.Name) from $($plugin.InputPath)" -ForegroundColor Cyan
    if (-not (Test-Path $plugin.InputPath)) {
        Write-Host "Plugin not found: $($plugin.InputPath)" -ForegroundColor Red
        exit 1
    }
    if (-not (Test-Path $plugin.OutputPath)) {
        New-Item -ItemType Directory -Path $plugin.OutputPath -Force | Out-Null
    }
    $argList = @( "convert-from-plugin", "--InputPath", $plugin.InputPath, "--OutputPath", $plugin.OutputPath, "--GameRelease", "SkyrimSE", "-p", "Spriggit.Json", "-v", "0.41.0" )
    & $spriggitCLI @argList
}
#"SpriggitCLI\Spriggit.CLI.exe" convert-from-plugin --InputPath "SkyrimNet_SexLab.esp" --OutputPath "Spriggit\SkyrimNet_SexLab" --GameRelease SkyrimSE -p Spriggit.Json -v 0.41.0
