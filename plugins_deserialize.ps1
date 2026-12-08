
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
$pluginList += @{ Name="MMEAlert.esp"; InputPath = "plugins\MMEAlert"; OutputPath = "$projectDistPath\MMEAlert.esp" }
$pluginList += @{ Name="MME Extensions - Elsie LaVache Fix.esp"; InputPath = "plugins\elsie-compatibility\MME Extensions - Elsie LaVache Fix"; OutputPath = "$projectDistPath\fomod\choices\elsie-compatibility\MME Extensions - Elsie LaVache Fix.esp" }
$pluginList += @{ Name="MME Extensions - Milk Leaks.esp"; InputPath = "plugins\milk-leaks\MME Extensions - Milk Leaks"; OutputPath = "$projectDistPath\fomod\choices\milk-leaks\MME Extensions - Milk Leaks.esp" }
$pluginList += @{ Name="MilkModNEW.esp"; InputPath = "plugins\ostim-only\MilkModNEW"; OutputPath = "$projectDistPath\fomod\choices\ostim-only\MilkModNEW.esp" }
    
foreach ($plugin in $pluginList) {
    Write-Host "Processing plugin: $($plugin.Name)" -ForegroundColor Cyan
    if (-not (Test-Path $plugin.InputPath)) {
        Write-Host "Plugin not found: $($plugin.InputPath)" -ForegroundColor Red
        exit 1
    }
    if (-not (Test-Path (Split-Path $plugin.OutputPath))) {
        New-Item -ItemType Directory -Path (Split-Path $plugin.OutputPath) -Force | Out-Null
    }
    # SpriggitCLI\Spriggit.CLI.exe convert-to-plugin -i "Spriggit\SkyrimNet_SexLab" -o "dist\SkyrimNet_SexLab.esp" 
    $argList = @( "convert-to-plugin", "--InputPath", $plugin.InputPath, "--OutputPath", $plugin.OutputPath )
    & $spriggitCLI @argList
}
# SpriggitCLI\Spriggit.CLI.exe convert-to-plugin -i "Spriggit\SkyrimNet_SexLab" -o "dist\SkyrimNet_SexLab.esp" 