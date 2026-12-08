. (Join-Path $PSScriptRoot 'LocalizationContract.ps1')
$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$registryPath = Join-Path $projectRoot "Source\Scripts\MMECustomArmorRegistry.psc"
$registry = Get-Content -LiteralPath $registryPath -Raw
$armor = Get-Content -LiteralPath (Join-Path $projectRoot "Source\Scripts\MMEArmorScript.psc") -Raw | Remove-MMELocalizationWrappers
$controller = Get-Content -LiteralPath (Join-Path $projectRoot "Source\Scripts\MMEAlertsController.psc") -Raw | Remove-MMELocalizationWrappers
$api = Get-Content -LiteralPath (Join-Path $projectRoot "Source\Scripts\MMEExtensionsAPI.psc") -Raw | Remove-MMELocalizationWrappers
$native = (Get-ChildItem -LiteralPath (Join-Path $projectRoot "src") -Filter *.cpp | Get-Content -Raw) -join "`n"
$build = Get-Content -LiteralPath (Join-Path $projectRoot "build-package.ps1") -Raw
$quickStart = Get-Content -LiteralPath (Join-Path $projectRoot "fomod\choices\recommended-quickstart\Source\Scripts\MMEAlertsQuickTest.psc") -Raw | Remove-MMELocalizationWrappers
$config = Get-Content -LiteralPath (Join-Path $projectRoot "SKSE\Plugins\StorageUtilData\MMEAlerts\CustomArmorRegistry.json") -Raw | ConvertFrom-Json

function Assert-Contract([bool]$condition, [string]$message) {
    if (!$condition) { throw "FAIL: $message" }
    Write-Host "PASS: $message" -ForegroundColor Green
}

Assert-Contract (($config.dwemer_forms | Where-Object { $_ -like "DwarvenDeviousCuirass.esp|2048|Dwarven Devious Cuirass*" }).Count -eq 1) "unenchantable Dwarven cuirass defaults to independent Dwemer Armor"
Assert-Contract (($config.living_forms | Where-Object { $_ -like "DwarvenDeviousCuirass.esp|2048|*" }).Count -eq 0) "Dwarven cuirass is isolated from Living Armor"
Assert-Contract (($config.dwemer_forms | Where-Object { $_ -like "DwarvenDeviousCuirass.esp|2058|*" }).Count -eq 0) "enchanted Dwarven cuirass remains unsupported"
$instance = Get-Content (Join-Path $projectRoot 'Source/Scripts/MMEDwemerAttachment.psc') -Raw
Assert-Contract ($registry -match 'Function ClassifyForActor' -and $instance -match 'QueueDwemerAttachment' -and $registry -notmatch 'FormListAdd\(None, GetDwemerArtisanKey') "artisan attachments use captured physical-item identity; broad registration is retired"
Assert-Contract ($registry -match 'StringListClear\(GetConfigFile\(\), "dwemer_artisan_names"\)') "unsafe legacy display-name attachments are migrated away"
Assert-Contract ($registry -notmatch 'MME_FreeMaidSlots <= 0' -and $registry -match 'dedicated player slot') "player armor conversion preserves MilkQUEST MilkMaid[0] semantics"
Assert-Contract ($registry -match 'If wearer != Game\.GetPlayer\(\)') "custom armor equip conversion is player-only"
Assert-Contract ($registry -match 'NPC equip cannot create Milk Maid') "blocked NPC equip conversion leaves a master-trace footprint"
Assert-Contract ($registry -match 'MMELog\.MasterDiagnostic\("\[MME Extensions Custom Armor\]') "normal footprints use master Papyrus logging"
Assert-Contract ($registry -match 'MMELog\.Alarm\("\[MME Extensions Custom Armor\]') "configuration and persistence failures use smoke alarms"
Assert-Contract ($registry -match 'MilkForSprigganPassive' -and $registry -match 'setLactacidCurrent\(wearer, 1\.0\)') "Living and Parasite armor reproduce MME passive and Lactacid effects"
Assert-Contract ($registry -match 'Function HandleCustomArmorUnequipped' -and $registry -match 'RemoveSpell\(milkController\.MilkForSprigganPassive\)') "unequip cleanup removes the living passive"
Assert-Contract ($registry -match 'Function UnregisterArmor\(' -and $registry -match 'Function UnregisterArmorName\(') "registry supports exact and name removal"
Assert-Contract ($armor -match 'Function ClassifyOriginalArmor' -and $armor -match 'MMECustomArmorRegistry\.ClassifyCustomArmor') "custom classification layers after original MME classification"
Assert-Contract ($native -match 'MMEExtensions_ArmorUnequipped' -and $native -match 'SendArmorEvent\(actor, item, event->equipped\)') "native bridge publishes equip and unequip"
Assert-Contract ($controller -match 'RegisterForModEvent\("MMEExtensions_ArmorUnequipped", "OnArmorUnequipped"\)') "controller subscribes to native unequip"
Assert-Contract ($controller -match 'MMECustomArmorRegistry\.HandleCustomArmorEquipped' -and $controller -match 'MMECustomArmorRegistry\.HandleCustomArmorUnequipped') "controller delegates both armor transitions"
Assert-Contract ($api -match 'Return (1[5-9]|[2-9][0-9])' -and $api -match 'Function IsCustomDwemerArmor\(' -and $api -match 'Function RegisterCustomArmor\(' -and $api -match 'Function UnregisterCustomArmor\(') "public API version 15 or later retains generic Dwemer registry calls"
Assert-Contract ($api -match 'Function InstallDwemerAttachment\(' -and $api -match 'Function RemoveDwemerAttachment\(' -and $api -match 'Function HasDwemerAttachment\(') "public API retains legacy artisan signatures for migration"
Assert-Contract ($build -match '"MMECustomArmorRegistry"' -and $build -match '"CustomArmorRegistry\.json"') "build packages the registry script and JSON"
Assert-Contract ($quickStart -match 'MMEDevQuickStart\.Grant\(playerActor\)' -and $quickStart -notmatch '    GrantDwarvenDeviousCuirassOnce\(playerActor\)') "Extra test armor is separated from normal Quick Start"
