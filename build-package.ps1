& python -B (Join-Path $PSScriptRoot "tools/test_trap_target_controls.py")
if ($LASTEXITCODE) { throw "Trap targeting regression failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_mimic_alerts.py")
if ($LASTEXITCODE) { throw "Mimic alert regression failed" }
& python -B (Join-Path $PSScriptRoot 'tools/test_maintenance22.py')
if ($LASTEXITCODE) { throw 'Maintenance regressions failed' }
& (Join-Path $PSScriptRoot 'tools/Test-PromptRefreshGate.ps1')
& python -B (Join-Path $PSScriptRoot "tools/test_patron_preparation.py")
if ($LASTEXITCODE) { throw "Patron preparation regression failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_fix_migration.py")
if ($LASTEXITCODE) { throw "Saved movement settings migration failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_fullness_status_flavors.py")
if ($LASTEXITCODE) { throw "Fullness status flavor regression failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_attachment_lock_recovery.py")
if ($LASTEXITCODE) { throw "Attachment lock recovery regression failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_attachment_commit.py")
if ($LASTEXITCODE) { throw "Attachment commit regression failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_attachment_outcomes.py")
if ($LASTEXITCODE) { throw "Armor outcome balancing regression failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_exhaustion.py")
if ($LASTEXITCODE) { throw "Exhaustion lifecycle regression failed" }
$ErrorActionPreference = "Stop"
& python -B (Join-Path $PSScriptRoot "tools/test_trap_chance.py")
if ($LASTEXITCODE) { throw "Milk fullness trap chance regressions failed" }
& python -B (Join-Path $PSScriptRoot "tools/movement_sound_catalog.py")
if ($LASTEXITCODE) { throw "Movement catalog generation failed" }
& python -B (Join-Path $PSScriptRoot "tools/prepare_movement_routes.py")
if ($LASTEXITCODE) { throw "Movement sound record generation failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_movement_catalog.py")
if ($LASTEXITCODE) { throw "Movement catalog regression failed" }
& (Join-Path $PSScriptRoot "tools/Test-MovementCatalog.ps1")
& python -B (Join-Path $PSScriptRoot "tools/test_trap_pending.py")
if ($LASTEXITCODE) { throw "Trap aftermath/audio regressions failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_sexlab_end_evidence.py")
if ($LASTEXITCODE) { throw "SexLab ending evidence regressions failed" }
$ErrorActionPreference = "Stop"
& python -B (Join-Path $PSScriptRoot "tools/test_shout_learning_reload.py")
if ($LASTEXITCODE) { throw "Shout reload-learning regressions failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_shout_startup_identity.py")
if ($LASTEXITCODE) { throw "Shout startup lifecycle regressions failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_actor_preparation.py")
if ($LASTEXITCODE) { throw "Actor preparation regressions failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_faster_movement_audio.py")
if ($LASTEXITCODE) { throw "Faster movement audio regressions failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_mora_armor.py")
if ($LASTEXITCODE) { throw "Mora armor regressions failed" }
& (Join-Path $PSScriptRoot "tools/Test-FullnessState.ps1")
& (Join-Path $PSScriptRoot "tools/Test-MovementPlayback.ps1")
& python -B (Join-Path $PSScriptRoot "tools/test_movement_routes.py")
if ($LASTEXITCODE) { throw "Movement sound regression checks failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_optional_framework_guards.py")
if ($LASTEXITCODE) { throw "Optional framework guard regressions failed" }
& (Join-Path $PSScriptRoot "tools/Test-DwemerInstanceNative.ps1")
& python -B (Join-Path $PSScriptRoot "tools/test_dwemer_instance_facade.py")
if ($LASTEXITCODE) { throw "Dwemer instance facade regression checks failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_item_attachments.py")
if ($LASTEXITCODE) { throw "Shared item attachment regressions failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_preferred_milk.py")
if ($LASTEXITCODE) { throw "Preferred milk setting regressions failed" }
& python -B (Join-Path $PSScriptRoot 'tools/test_armor_familiarity.py')
if ($LASTEXITCODE) { throw 'Armor familiarity regressions failed' }
& python -B (Join-Path $PSScriptRoot 'tools/test_breastfeeding_confirmation.py')
if ($LASTEXITCODE) { throw 'Player breastfeeding confirmation regressions failed' }
& python -B (Join-Path $PSScriptRoot "tools/test_direct_prompt_state.py")
if ($LASTEXITCODE) { throw "Direct prompt state contracts failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_prompt_callback_diagnostics.py")
if ($LASTEXITCODE) { throw "Prompt callback diagnostics contracts failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_milking_source.py")
if ($LASTEXITCODE) { throw "Milking source tracking contracts failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_post_milking.py")
if ($LASTEXITCODE) { throw "Post-milking narration/history contracts failed" }
& python -B (Join-Path $PSScriptRoot "tools/test_leak_voice_fixes.py")
if ($LASTEXITCODE) { throw "Leak cleanup or milking voice safety contracts failed" }

# Resolve every path from this script so it works when launched by double-click.
$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
& python -B (Join-Path $projectRoot "tools/build_dungeon_surprises.py")
if ($LASTEXITCODE) { throw "Dungeon surprise asset/module build failed" }
& python -B (Join-Path $projectRoot "tools/test_dev_mimic.py")
if ($LASTEXITCODE) { throw "Developer mimic gate regression failed" }
& python -B (Join-Path $projectRoot 'tools/test_mimic_heading.py')
if ($LASTEXITCODE) { throw 'Mimic heading regressions failed' }
& python -B (Join-Path $projectRoot "tools/test_dungeon_equipment.py")
if ($LASTEXITCODE) { throw "Dungeon equipment transaction contracts failed" }
& python -B (Join-Path $projectRoot "tools/test_dungeon_reactions.py")
if ($LASTEXITCODE) { throw "Dungeon observer reaction regressions failed" }
& python -B (Join-Path $projectRoot "tools/test_dungeon_sequence.py")
if ($LASTEXITCODE) { throw "Dungeon sequence regressions failed" }
& python -B (Join-Path $projectRoot "tools/test_chest_event_pool.py")
if ($LASTEXITCODE) { throw "Chest event pool regression failed" }
& python -B (Join-Path $projectRoot 'tools/test_lactacid_presentation.py')
if ($LASTEXITCODE) { throw 'Lactacid presentation regressions failed' }
& python -B (Join-Path $projectRoot 'tools/test_json_escape.py')
if ($LASTEXITCODE) { throw 'JSON escaping regressions failed' }
& python -B (Join-Path $projectRoot 'tools/test_dialogue_knowledge.py')
if ($LASTEXITCODE) { throw 'Dialogue knowledge contracts failed' }
& python -B (Join-Path $projectRoot 'tools/test_fixed_lactacid.py')
if ($LASTEXITCODE) { throw 'Fixed Lactacid regression checks failed' }
& python -B (Join-Path $projectRoot 'tools/test_mme_quick_settings.py')
if ($LASTEXITCODE) { throw 'Original MME quick-settings contracts failed' }
& python -B (Join-Path $projectRoot 'tools/test_mcm_organization.py')
if ($LASTEXITCODE) { throw 'MCM page ownership or layout checks failed' }
& python -B (Join-Path $projectRoot 'tools/test_tentacle_tiers.py')
if ($LASTEXITCODE) { throw 'Four-tier Tentacle Effects regressions failed' }
& (Join-Path $projectRoot "tools\Test-FomodXmlEncoding.ps1")
& (Join-Path $projectRoot "tools\Test-ActorPrompt.ps1")
& python -B (Join-Path $projectRoot 'tools/test_auto_relief.py')
if ($LASTEXITCODE) { throw 'Automatic relief routing regressions failed' }
$gameRoot = "E:\Steam\steamapps\common\Skyrim Special Edition"
$compiler = Join-Path $gameRoot "Papyrus Compiler\PapyrusCompiler.exe"
$flags = Join-Path $gameRoot "Data\Source\Scripts\TESV_Papyrus_Flags.flg"
$skseSource = Join-Path $gameRoot "Data\Scripts\Source"
$vanillaSource = Join-Path $gameRoot "Data\Source\Scripts"
$skyUiSdkSource = Join-Path $projectRoot "tools\skyui-sdk"
$mmeSdkSource = Join-Path $projectRoot "tools\mme-sdk"
$ostimSdkSource = Join-Path $projectRoot "tools\ostim-sdk"
$omaniaSdkSource = Join-Path $projectRoot "tools\omania-sdk"
$arousalSdkSource = Join-Path $projectRoot "tools\arousal-sdk"
$skyrimNetSdkSource = Join-Path $projectRoot "tools\skyrimnet-sdk"
$sourceDir = Join-Path $projectRoot "Source\Scripts"
$compiledDir = Join-Path $projectRoot "Scripts"
$distDir = Join-Path $projectRoot "dist"
$stageDir = Join-Path $distDir "MME Extensions"
$zipPath = Join-Path $distDir "MME Extensions.zip"
$pluginPath = Join-Path $projectRoot "MMEAlert.esp"
$vendorPlugin = Join-Path $projectRoot 'build/vendor-rescue/MMEAlert.esp'
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $vendorPlugin) | Out-Null
& dotnet run --project (Join-Path $projectRoot 'tools/vendor-rescue-builder') -- $pluginPath $vendorPlugin
if ($LASTEXITCODE) { throw 'Shared vendor armor dialogue validation failed' }
Copy-Item -LiteralPath $vendorPlugin -Destination $pluginPath -Force
$patronDialogueTemp = Join-Path $projectRoot "build/patron-dialogue/MMEAlert.esp"
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $patronDialogueTemp) | Out-Null
& dotnet run --project (Join-Path $projectRoot 'tools/patron-encounter-builder') -- --patch-dialogue $pluginPath $patronDialogueTemp
if ($LASTEXITCODE -ne 0) { throw "Hey there patron dialogue build failed." }
Copy-Item -LiteralPath $patronDialogueTemp -Destination $pluginPath -Force
$seqPath = Join-Path $projectRoot "SEQ\MMEAlert.seq"
$scriptNames = @("MMENippleSoreness", "MMENippleSorenessTests", "MMERegressionTests", "MMELog", "MMEDebug", "MMEAlertsController", "MMEAlertsMCM", "MMEDiagnostics", "MMEThoughts", "MMEMilkCravings", "MMESelfMilking", "MMEMaidWeightScaling", "MMEMilkingEquipmentRefit", "MMETentacleEffects", "MMEDwemerEffects", "MMEBreastBounceEffects", "MMEServiceArmorReminder", "MMEDrinkTracker", "MMEAlertsPlayerEffect", "MMEAlertsQuickTest", "MMEAlertsFlatRateDefaults", "MMEAlertsSkyrimNet", "MMESkyrimNetVoiceControls", "MMEActorDrinkTransaction", "MMEAvailableMilkTransaction", "MMEForcedMilkDrink", "MMEChestTrapTargets", "MMEChestArmorTrap", "MMEChestMilkTrap", "MMEInnPalaceMilkEvent", "MMEMilkBoost", "MMEArousalBridge", "MMEArousalEffects", "MMEArousalAnimations", "MMEMilkDrinkEffects", "MMEMinorAnimations", "MMEDrinkAnimation", "MMEAnimationSafety", "MMEReactionAnimation", "MMEReactionSounds", "MMEStoryPopup", "MMEArmorIntroduction", "MMEArmorFamiliarity", "MMECustomArmorRegistry", "MMEDwemerArmor", "MMEDwemerAttachment", "MMETimedArmorLock", "MMEArmorRemoval", "MMETrapArmorDialogue", "MMEFollowerArmorRescue", "TIF_MMEExtFollowerArmorRescue", "MMEDwemerBlacksmithDialogue", "MMEArmorScript", "MMEBlacksmithDialogue", "MMEAlchemistDialogue", "MMEMageDialogue", "MMEReverseLevel", "MMEReverseLevelEffect", "MMENPCDialog", "MMENPCDrinkDialogue", "MMEOStimIntegration", "MMEOStimBreastfeeding", "MMENewMilkMaid", "MMEDungeonChestConversion", "MMEOManiaCompatibility", "MMESexLabBreastfeedingBackend", "MMEElsieBreastfeeding", "MMEExtensionsAPI", "MMEExtensionsNative")
$quickStartSourceDir = Join-Path $projectRoot "fomod\choices\recommended-quickstart\Source\Scripts"
$scriptNames += "MMEChestEventPool", "MMETrapChance", "MMEAutoRelief"
$scriptNames += "MMEMimicAlerts", "MMEMimicAlertTests", "MMETrapTargetTests", "MMEMimicPlacement", "MMEDungeonSurprise", "MMEOSHITMimics"
$scriptNames += "MMETrapMilking", "MMEExhaustion"
$scriptNames += "MMEPatronEncounterAPI", "MMEPatronEncounterController", "MMEPatronDialogue", "MMEPatronEncounterCoordinator", "MMEPatronFeedingSession", "MMEPatronEncounterLine", "MMEPatronEncounterPlayerAlias", "TIF_MMEExtPatronInvite"
$scriptNames += "MMEDungeonTrapText", "MMEDungeonTrapReactions", "MMEDungeonTrapEquipment"

$scriptNames += "MMEItemAttachments", "MMEArmorTrapPool", "MMEChestAttachmentTrap"
$scriptNames += "MMEDevQuickStart"
$scriptNames += "MMEArmorNames"
$scriptNames += "MMEFullnessState"
$scriptNames += "MMEMovementSounds"
$scriptNames += "MMEMovementSoundPlayback"
& python -B (Join-Path $projectRoot 'tools/test_npc_movement.py')
if ($LASTEXITCODE) { throw 'NPC movement playback regressions failed' }
$scriptNames += "MMEShoutBreastfeedingBridge"
$scriptNames += "MMEBreastfeedingShoutEffect"
$scriptNames += @("MMEGroupShoutController", "MMEBreastfeedingSession", "MMEActorPreparation")
$scriptNames += "MMEOriginalSettings"
$scriptNames += "MMELocalization"
$scriptNames += "MMEMilkingSource"
$scriptNames += "MMEPostMilking"
$scriptNames += "MMEActorPromptState"
$scriptNames += "MMEFixedLactacid"
$scriptNames += "MMEDialogueKnowledge"
$scriptNames += "MMELockProtection"
$scriptNames += "MMEEstrusPregnancyTest"
$scriptNames += "MMEBodyEffects"
$scriptNames += "MMEMaidBodyScaling"
$scriptNames += @("MMENarrationText", "MMENarrationDefaults")
& python (Join-Path $PSScriptRoot 'tools\generate_narration_defaults.py')
if ($LASTEXITCODE) { throw 'Narration JSON/default generation failed' }
& python -B (Join-Path $PSScriptRoot 'tools\test_narration_json.py')
if ($LASTEXITCODE) { throw 'Narration JSON contracts failed' }
& python -B (Join-Path $projectRoot 'tools\test_narration_dashboard_contracts.py')
if ($LASTEXITCODE) { throw 'Narration dashboard contracts failed' }
& python -B (Join-Path $projectRoot 'tools/test_authoring_metadata.py')
if ($LASTEXITCODE) { throw 'Internal authoring metadata contracts failed' }
& python -B (Join-Path $projectRoot 'tools\test_flavor_notifications.py')
if ($LASTEXITCODE) { throw 'Flavor notification contracts failed' }
$mmeCompatibilityOverrideSource = Join-Path $projectRoot "Source\MMECompatibilityOverrides"
$mmeCompatibilityOverrideNames = @("MilkQUEST", "MilkMCM", "MilkLactacidScr", "MilkPlayerLoadGame", "MME_CheckForSpriggan", "MilkAMMEScr", "MilkAMBLAScr", "MilkAMPLAScr")
$diagnosticSdk = Join-Path $projectRoot "tools\mme-diagnostic-sdk"
$scriptNames += "MMEMilkingDiagnostics"
$scriptNames += "MMEMilkCurse"
$scriptNames += "MMEChestCurseNarration"
$scriptNames += @("MMEMilkLeaks", "MMEMilkLeakAPI")
$scriptNames += "MMETextPool"
$scriptNames += "MMEFlavorText"
$scriptNames += "MMENarrationOverrides"
$scriptNames += "MMETentacleTiers"
$quickStartOutputDir = Join-Path $projectRoot "fomod\choices\recommended-quickstart\Scripts"
$standardDefaultsSourceDir = Join-Path $projectRoot "fomod\choices\standard\Source\Scripts"
$standardDefaultsOutputDir = Join-Path $projectRoot "fomod\choices\standard\Scripts"
$elsieFixSourceDir = Join-Path $projectRoot "fomod\choices\elsie-compatibility\Source\Scripts"
$elsieFixOutputDir = Join-Path $projectRoot "fomod\choices\elsie-compatibility\Scripts"
$elsieFixPlugin = Join-Path $projectRoot "fomod\choices\elsie-compatibility\MME Extensions - Elsie LaVache Fix.esp"
$elsieFixChangelog = Join-Path $projectRoot "docs\ELSIE-LAVACHE-FIX-CHANGELOG.md"
$elsieSdkSource = Join-Path $projectRoot "tools\elsie-sdk"
$installedElsiePlugin = Join-Path $gameRoot "Data\CP_Elsie.esp"
$jugsPatchSourceDir = Join-Path $projectRoot "fomod\choices\jugs-compatibility\Source\Scripts"
$jugsPatchOutputDir = Join-Path $projectRoot "fomod\choices\jugs-compatibility\Scripts"
$jugsSdkSource = Join-Path $projectRoot "tools\jugs-sdk"
$jugsChangelog = Join-Path $projectRoot "docs\JUGS-COMPATIBILITY-CHANGELOG.md"
$sexLabPPlusChoiceSource = Join-Path $projectRoot "fomod\choices\sexlab-pplus\Source\Scripts"
$sexLabPPlusChoiceOutput = Join-Path $projectRoot "fomod\choices\sexlab-pplus\Scripts"
$sexLabPPlusSdkSource = Join-Path $projectRoot "tools\sexlab-pplus-sdk"
$sexLabPPlusCredit = Join-Path $projectRoot "docs\SEXLAB-PPLUS-COMPATIBILITY.md"
$skyrimNet25PluginId = "s709gaming.mme-extensions"
$skyrimNet25SourceDir = Join-Path $projectRoot "SkyrimNet25\$skyrimNet25PluginId"
$skyrimNet25ManifestPath = Join-Path $skyrimNet25SourceDir "manifest.json"

$nativeDll = Join-Path $projectRoot "build\native-release\package\SKSE\Plugins\MMEExtensions.dll"
$ostimBreastfeedingScene = Join-Path $projectRoot "SKSE\Plugins\OStim\scenes\MMEExtensions\2P\FF\MMEExt2PStandingNippleSuckingFF.json"

# Fail early with a useful explanation if the local toolchain is incomplete.
if (!(Test-Path -LiteralPath $compiler)) {
    throw "Papyrus compiler not found: $compiler"
}
if (!(Test-Path -LiteralPath $flags)) {
    throw "Papyrus flags file not found: $flags"
}
foreach ($scriptName in $scriptNames) {
    $sourcePath = Join-Path $sourceDir "$scriptName.psc"
    if (!(Test-Path -LiteralPath $sourcePath)) {
        throw "Required source script not found: $sourcePath"
    }
}
if (!(Test-Path -LiteralPath (Join-Path $quickStartSourceDir "MMEAlertsQuickTest.psc"))) {
    throw "QuickStart source script not found: $quickStartSourceDir\MMEAlertsQuickTest.psc"
}
if (!(Test-Path -LiteralPath (Join-Path $standardDefaultsSourceDir "MMEAlertsFlatRateDefaults.psc"))) {
    throw "Vanilla defaults source script not found: $standardDefaultsSourceDir\MMEAlertsFlatRateDefaults.psc"
}
foreach ($elsieScript in @("ELV_DiaGreets_PlayerAliasScript", "ELVPlayerAliasscript", "ELV_MMNPC_Scene_milk", "ELV_MMNPC_Scene_milkingTime")) {
    if (!(Test-Path -LiteralPath (Join-Path $elsieFixSourceDir "$elsieScript.psc"))) {
        throw "Elsie fix source script not found: $elsieFixSourceDir\$elsieScript.psc"
    }
}
if (!(Test-Path -LiteralPath $elsieFixChangelog)) {
    throw "Elsie-only changelog not found: $elsieFixChangelog"
}
if (!(Test-Path -LiteralPath $jugsChangelog)) {
    throw "JUGS compatibility changelog not found: $jugsChangelog"
}
if (!(Test-Path -LiteralPath $sexLabPPlusCredit)) {
    throw "SexLab P+ compatibility credit and installation document not found: $sexLabPPlusCredit"
}
& (Join-Path $projectRoot "tools\Patch-SexLabPPlusRegistry.ps1")
$sexLabPPlusRequiredFiles = @(
    "Scripts\MilkPlayerLoadGame.pex",
    "Scripts\MME_Dialogues.pex",
    "Source\Scripts\MilkPlayerLoadGame.psc",
    "Source\Scripts\MME_Dialogues.psc",
    "SKSE\SexLab\Registry\3jiouBreastFeeding.slr",
    "SKSE\SexLab\Registry\Source\3jiouBreastFeeding.slsb.json",
    "meshes\actors\character\behaviors\FNIS_3jiouBreastFeeding_Behavior.hkx",
    "meshes\actors\character\animations\3jiouBreastFeeding\FNIS_3jiouBreastFeeding_List.txt"
)
$sexLabPPlusRequiredFiles += @(
    "3jiou_BreastFeeding_Lesbian_A1_S1.HKX", "3jiou_BreastFeeding_Lesbian_A1_S2.HKX",
    "3jiou_BreastFeeding_Lesbian_A1_S3.HKX", "3jiou_BreastFeeding_Lesbian_A1_S4.HKX",
    "3jiou_BreastFeeding_Lesbian_A2_S1.HKX", "3jiou_BreastFeeding_Lesbian_A2_S2.HKX",
    "3jiou_BreastFeeding_Lesbian_A2_S3.HKX", "3jiou_BreastFeeding_Lesbian_A2_S4.HKX",
    "3jiou_BreastFeeding_Straight_A1_S1.HKX", "3jiou_BreastFeeding_Straight_A1_S2.HKX",
    "3jiou_BreastFeeding_Straight_A1_S3.HKX", "3jiou_BreastFeeding_Straight_A2_S1.HKX",
    "3jiou_BreastFeeding_Straight_A2_S2.HKX", "3jiou_BreastFeeding_Straight_A2_S3.HKX"
) | ForEach-Object { "meshes\actors\character\animations\3jiouBreastFeeding\$_" }
foreach ($relativePPlusFile in $sexLabPPlusRequiredFiles) {
    $absolutePPlusFile = Join-Path (Join-Path $projectRoot "fomod\choices\sexlab-pplus") $relativePPlusFile
    if (!(Test-Path -LiteralPath $absolutePPlusFile)) {
        throw "All-in-one SexLab P+ compatibility asset is missing: $absolutePPlusFile"
    }
}
if (!(Test-Path -LiteralPath $ostimBreastfeedingScene)) {
    throw "OStim female/female breastfeeding scene is missing: $ostimBreastfeedingScene"
}
$ostimSceneData = Get-Content -LiteralPath $ostimBreastfeedingScene -Raw | ConvertFrom-Json
if ($ostimSceneData.actors.Count -ne 2 -or
    $ostimSceneData.actors[0].intendedSex -ne "female" -or
    $ostimSceneData.actors[1].intendedSex -ne "female" -or
    $ostimSceneData.actions.Count -ne 1 -or
    $ostimSceneData.actions[0].type -ne "suckingnipples" -or
    $ostimSceneData.actions[0].actor -ne 0 -or
    $ostimSceneData.actions[0].target -ne 1) {
    throw "OStim breastfeeding scene metadata no longer preserves FF drinker=0/milk-source=1 nipple-sucking roles."
}

# Compile the debug scripts against the installed SKSE and Skyrim sources.
& (Join-Path $projectRoot "tools\Test-TentacleNarrationContracts.ps1")
& (Join-Path $projectRoot "tools\Test-ReactionSoundContracts.ps1")
& (Join-Path $projectRoot "tools\Test-MilkCravingContracts.ps1")
& (Join-Path $projectRoot "tools\Test-AutoSelfMilkingContracts.ps1")
& (Join-Path $projectRoot "tools\Test-MaidWeightScalingContracts.ps1")
& (Join-Path $projectRoot "tools\Test-MilkingEquipmentRefitContracts.ps1")
& (Join-Path $projectRoot "tools\Test-FollowerArmorRescueContracts.ps1")
& (Join-Path $projectRoot "tools\Test-ArmorRemovalContracts.ps1")
& (Join-Path $projectRoot "tools\Test-StoryPopupContracts.ps1")
& (Join-Path $projectRoot "tools\Test-ArmorIntroductionContracts.ps1")
& (Join-Path $projectRoot "tools\Test-ArmorStrippingCategoryContracts.ps1")
& (Join-Path $projectRoot "tools\Test-CustomArmorRegistryContracts.ps1")
& (Join-Path $projectRoot "tools\Test-DwemerBlacksmithDialogueContracts.ps1")
& (Join-Path $projectRoot "tools\Test-DwemerArmorContracts.ps1")
& (Join-Path $projectRoot "tools\Test-DwemerEffectsContracts.ps1")
& (Join-Path $projectRoot "tools\Test-TimedArmorLockContracts.ps1")
& (Join-Path $projectRoot "tools\Test-LockProtection.ps1")
& (Join-Path $projectRoot "tools\Test-MMECompatibilityOverrideContracts.ps1")
& (Join-Path $projectRoot "tools\Test-ElsieBreastfeedingContracts.ps1")
& (Join-Path $projectRoot "tools\Test-JugsCompatibilityContracts.ps1")
& (Join-Path $projectRoot "tools\Test-SexLabPPlusCompatibilityContracts.ps1")
& (Join-Path $projectRoot "tools\Test-PapyrusLoggingContracts.ps1")
& (Join-Path $projectRoot "tools\Test-ArousalEffectsContracts.ps1")
& (Join-Path $projectRoot "tools\Test-BreastBounceContracts.ps1")
& (Join-Path $projectRoot "tools\Test-BodyEffectsContracts.ps1")

New-Item -ItemType Directory -Force -Path $compiledDir | Out-Null
$imports = "$sourceDir;$skyUiSdkSource;$mmeSdkSource;$ostimSdkSource;$omaniaSdkSource;$arousalSdkSource;$skyrimNetSdkSource;$skseSource;$vanillaSource"
# Optional build-only imports for dependencies managed by MO2 rather than physical Data.
if ($env:MME_PAPYRUS_EXTRA_IMPORTS) { $imports += ";$env:MME_PAPYRUS_EXTRA_IMPORTS" }
foreach ($scriptName in $scriptNames) {
    Write-Host "Compiling $scriptName.psc..." -ForegroundColor Cyan
    & $compiler "$scriptName.psc" "-f=$flags" "-i=$imports" "-o=$compiledDir"
    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed for $scriptName.psc"
    }
}

# Build the optional external mimic scripts against compile-only declarations.
foreach ($option in @('omnoms-mimics', 'oshit-mimics')) {
    $choice = Join-Path $projectRoot "fomod/choices/$option"
    $patchSources = Join-Path $choice 'Source/Scripts'
    $patchOutput = Join-Path $choice 'Scripts'
    New-Item -ItemType Directory -Force -Path $patchOutput | Out-Null
    $patchImports = "$patchSources;$(Join-Path $projectRoot 'tools/mimic-compat-sdk');$imports"
    foreach ($file in (Get-ChildItem -LiteralPath $patchSources -Filter '*.psc')) {
        & $compiler $file.FullName "-f=$flags" "-i=$patchImports" "-o=$patchOutput"
        if ($LASTEXITCODE) { throw "Mimic patch compilation failed: $($file.Name)" }
    }
}

# Reject the compiled array-cast regression before replacing the release ZIP.
# Compile the narrow base-MME compatibility override against the full installed
# framework sources, not the deliberately minimal SDK declarations.
foreach ($overrideName in $mmeCompatibilityOverrideNames) {
    $overrideImports = "$mmeCompatibilityOverrideSource;$diagnosticSdk;$imports"
    if ($overrideName -eq 'MilkPlayerLoadGame') {
        # The compiler resolves script names by import priority even with an absolute
        # input path. Isolate the real target ahead of the same-name SDK declaration.
        $startupScratch = Join-Path $projectRoot ("build/diagnostics/startup-compile-" + [guid]::NewGuid().ToString('N'))
        $startupSource = Join-Path $startupScratch 'source'
        $startupOutput = Join-Path $startupScratch 'output'
        New-Item -ItemType Directory -Force -Path $startupSource,$startupOutput | Out-Null
        Copy-Item -LiteralPath (Join-Path $mmeCompatibilityOverrideSource 'MilkPlayerLoadGame.psc') -Destination $startupSource
        $overrideImports = "$startupSource;$(Join-Path $projectRoot 'tools/mme-load-sdk');$(Join-Path $projectRoot 'tools/pplus-hook-sdk');$imports"
        & $compiler (Join-Path $startupSource 'MilkPlayerLoadGame.psc') "-f=$flags" "-i=$overrideImports" "-o=$startupOutput"
        if ($LASTEXITCODE) { throw 'Real MME startup compilation failed' }
        & python -B (Join-Path $projectRoot 'tools/check_mme_startup.py') (Join-Path $startupOutput 'MilkPlayerLoadGame.pex')
        if ($LASTEXITCODE) { throw 'MME startup output failed semantic validation' }
        Copy-Item -LiteralPath (Join-Path $startupOutput 'MilkPlayerLoadGame.pex') -Destination $compiledDir -Force
    } else {
        & $compiler (Join-Path $mmeCompatibilityOverrideSource "$overrideName.psc") "-f=$flags" "-i=$overrideImports" "-o=$compiledDir"
    }
    if ($LASTEXITCODE -ne 0) { throw "Compilation failed for MME compatibility override $overrideName" }
}
& (Join-Path $projectRoot "tools\Test-ScanArrayContracts.ps1") -CompiledDirectory $compiledDir -Assembler (Join-Path (Split-Path -Parent $compiler) "PapyrusAssembler.exe")

# Compile the optional P+ facade against P+'s actual API sources. No P+-only
# type is permitted in the common scripts or the standard facade.
New-Item -ItemType Directory -Force -Path $sexLabPPlusChoiceOutput | Out-Null
$pplusCompileOutput = Join-Path $projectRoot ("build\diagnostics\pplus-compile-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $pplusCompileOutput | Out-Null
Push-Location $sexLabPPlusChoiceSource
try {
    Write-Host "Compiling SexLab P+ MME load/stage hooks..." -ForegroundColor Cyan
    $pplusHookImports = "$sexLabPPlusChoiceSource;$(Join-Path $projectRoot 'tools\pplus-hook-sdk');$mmeSdkSource;$(Join-Path $projectRoot 'tools\mme-diagnostic-sdk');$sourceDir;$skseSource;$vanillaSource"
    & $compiler "MilkPlayerLoadGame.psc" "-f=$flags" "-i=$pplusHookImports" "-o=$pplusCompileOutput"
    if ($LASTEXITCODE -ne 0) { throw "Compilation failed for SexLab P+ MME load/stage hooks" }
    Write-Host "Compiling SexLab P+ breastfeeding backend..." -ForegroundColor Cyan
    $pplusImports = "$sexLabPPlusChoiceSource;$sexLabPPlusSdkSource;$sourceDir;$skseSource;$vanillaSource"
    if ($env:MME_PAPYRUS_EXTRA_IMPORTS) { $pplusImports += ";$env:MME_PAPYRUS_EXTRA_IMPORTS" }
    & $compiler "MMESexLabBreastfeedingBackend.psc" "-f=$flags" "-i=$pplusImports" "-o=$pplusCompileOutput"
    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed for SexLab P+ breastfeeding backend"
    }
}
finally {
    Pop-Location
}

# Publish only a successful pair; preserve prior outputs outside the release tree.
foreach ($pplusName in @('MilkPlayerLoadGame', 'MMESexLabBreastfeedingBackend')) {
    $pplusTarget = Join-Path $sexLabPPlusChoiceOutput "$pplusName.pex"
    $pplusPrior = Join-Path $pplusCompileOutput "$pplusName.previous.pex"
    if (Test-Path -LiteralPath $pplusTarget) { Move-Item -LiteralPath $pplusTarget -Destination $pplusPrior }
    try { Copy-Item -LiteralPath (Join-Path $pplusCompileOutput "$pplusName.pex") -Destination $pplusTarget }
    catch {
        if (Test-Path -LiteralPath $pplusPrior) { Move-Item -LiteralPath $pplusPrior -Destination $pplusTarget -Force }
        throw
    }
}

# The base package is inert; compile the Recommended-only QuickStart override
# into its FOMOD choice folder with the same script name.
New-Item -ItemType Directory -Force -Path $quickStartOutputDir | Out-Null
$quickStartCompileDir = Join-Path $projectRoot ('build\diagnostics\quickstart-compile-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $quickStartCompileDir | Out-Null
Push-Location $quickStartSourceDir
try {
    Write-Host "Compiling Recommended QuickStart override..." -ForegroundColor Cyan
    & $compiler "MMEAlertsQuickTest.psc" "-f=$flags" "-i=$quickStartSourceDir;$imports" "-o=$quickStartCompileDir"
    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed for Recommended QuickStart override"
    }
}
finally {
    Pop-Location
}
$quickStartTarget = Join-Path $quickStartOutputDir 'MMEAlertsQuickTest.pex'
$quickStartPrior = Join-Path $quickStartCompileDir 'MMEAlertsQuickTest.previous.pex'
if (Test-Path -LiteralPath $quickStartTarget) { Move-Item -LiteralPath $quickStartTarget -Destination $quickStartPrior }
try { Copy-Item -LiteralPath (Join-Path $quickStartCompileDir 'MMEAlertsQuickTest.pex') -Destination $quickStartTarget }
catch {
    if (Test-Path -LiteralPath $quickStartPrior) { Move-Item -LiteralPath $quickStartPrior -Destination $quickStartTarget -Force }
    throw
}

# Compile the optional Elsie compatibility replacements against minimal API
# declarations. This avoids compiling or packaging Elsie's original sources.
New-Item -ItemType Directory -Force -Path $elsieFixOutputDir | Out-Null
$elsieImports = "$elsieFixSourceDir;$sourceDir;$elsieSdkSource;$imports"
if ($env:MME_PAPYRUS_EXTRA_IMPORTS) { $elsieImports += ";$env:MME_PAPYRUS_EXTRA_IMPORTS" }
$elsieCompileDir = Join-Path $projectRoot ("build\diagnostics\elsie-compile-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $elsieCompileDir | Out-Null
foreach ($elsieScript in @("ELV_DiaGreets_PlayerAliasScript", "ELVPlayerAliasscript", "ELV_MMNPC_Scene_milk", "ELV_MMNPC_Scene_milkingTime")) {
    Write-Host "Compiling Elsie compatibility override $elsieScript.psc..." -ForegroundColor Cyan
    & $compiler "$elsieScript.psc" "-f=$flags" "-i=$elsieImports" "-o=$elsieCompileDir"
    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed for Elsie compatibility override $elsieScript"
    }
}
Get-ChildItem -LiteralPath $elsieCompileDir -Filter "*.pex" | Copy-Item -Destination $elsieFixOutputDir -Force

# Rebuild the record patch when the original Elsie plugin is locally available.
# Otherwise retain the checked-in, round-trip-verified compatibility plugin.
if (Test-Path -LiteralPath $installedElsiePlugin) {
    & (Join-Path $projectRoot "tools\Build-ElsieFix.ps1")
    if ($LASTEXITCODE -ne 0) { throw "Elsie compatibility patch generation failed" }
}
if (!(Test-Path -LiteralPath $elsieFixPlugin)) {
    throw "Elsie compatibility patch is missing: $elsieFixPlugin"
}

# Compile the optional JUGS replacement scripts against narrow API declarations.
# The FOMOD installs these only when Jugs.esp is active.
New-Item -ItemType Directory -Force -Path $jugsPatchOutputDir | Out-Null
$jugsImports = "$jugsPatchSourceDir;$jugsSdkSource;$sourceDir;$skseSource;$vanillaSource"
if ($env:MME_PAPYRUS_EXTRA_IMPORTS) { $jugsImports += ";$env:MME_PAPYRUS_EXTRA_IMPORTS" }
$jugsPatchScripts = @(Get-ChildItem -LiteralPath $jugsPatchSourceDir -Filter "*.psc" | Sort-Object Name)
# Compile into fresh diagnostics output; avoid transient assembler locks on previously built PEX files.
$jugsCompileDir = Join-Path $projectRoot ("build\diagnostics\jugs-compile-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $jugsCompileDir | Out-Null
foreach ($jugsScript in $jugsPatchScripts) {
    Write-Host "Compiling JUGS compatibility override $($jugsScript.Name)..." -ForegroundColor Cyan
    & $compiler $jugsScript.Name "-f=$flags" "-i=$jugsImports" "-o=$jugsCompileDir"
    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed for JUGS compatibility override $($jugsScript.BaseName)"
    }
}

Get-ChildItem -LiteralPath $jugsCompileDir -Filter "*.pex" | Copy-Item -Destination $jugsPatchOutputDir -Force

# The Vanilla profile replaces the real defaults quest script with an inert
# compatible implementation, so it can never change MME settings.
New-Item -ItemType Directory -Force -Path $standardDefaultsOutputDir | Out-Null
Push-Location $standardDefaultsSourceDir
try {
    Write-Host "Compiling Vanilla no-op defaults override..." -ForegroundColor Cyan
    & $compiler "MMEAlertsFlatRateDefaults.psc" "-f=$flags" "-i=$standardDefaultsSourceDir;$imports" "-o=$standardDefaultsOutputDir"
    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed for Vanilla defaults override"
    }
}
finally {
    Pop-Location
}

# Build and validate the isolated no-SexLab FOMOD variant before staging.
& (Join-Path $projectRoot "tools\Build-OStimOnly.ps1")
& (Join-Path $projectRoot "tools\Test-OStimOnly.ps1")
& (Join-Path $projectRoot "tools\Build-EstrusUnified.ps1")
& (Join-Path $projectRoot "tools\Test-EstrusUnifiedContracts.ps1")

# Validate after every compiler has finished, before staging any startup PEX.
& (Join-Path $projectRoot 'tools/Test-MMEStartupContracts.ps1')

# Author and validate the built-in power without any optional-plugin input.
$shoutCoreOutput = Join-Path $projectRoot 'build/diagnostics/built-in-shout/MMEAlert.esp'
& dotnet run --project (Join-Path $projectRoot 'tools/shout-core-builder') -- $pluginPath $shoutCoreOutput
if ($LASTEXITCODE) { throw 'Core shout record build failed' }
Copy-Item -LiteralPath $shoutCoreOutput -Destination $pluginPath -Force
$maintenanceOutput = Join-Path $projectRoot 'build/diagnostics/maintenance22/MMEAlert.esp'
& dotnet run --project (Join-Path $projectRoot 'tools/maintenance-builder') -- $pluginPath (Join-Path $env:LOCALAPPDATA 'ModOrganizer/VortexToMO2/mods/Milk-Mod-Economy-Scripts-20220522.7z/MilkModNEW.esp') $maintenanceOutput
if ($LASTEXITCODE) { throw 'Maintenance prompt override validation failed' }
Copy-Item -LiteralPath $maintenanceOutput -Destination $pluginPath -Force

& python -B (Join-Path $projectRoot 'tools/test_group_shout.py')
if ($LASTEXITCODE) { throw 'Group shout regression checks failed' }
& python -B (Join-Path $projectRoot 'tools/test_shout_breastfeeding.py')
if ($LASTEXITCODE) { throw 'Shout addon regressions failed' }
& python -B (Join-Path $projectRoot 'tools/test_legacy_armor_flush.py')
if ($LASTEXITCODE) { throw 'Legacy armor flush regressions failed' }
& python -B (Join-Path $projectRoot 'tools/test_shout_player_voice.py')
if ($LASTEXITCODE) { throw 'Shout player voice regressions failed' }
& python -B (Join-Path $PSScriptRoot 'tools/test_breastfeeding_prompt_backend.py')
if ($LASTEXITCODE) { throw 'Breastfeeding prompt backend regressions failed' }
& python -B (Join-Path $PSScriptRoot 'tools/test_shout_feeder_voice.py')
if ($LASTEXITCODE) { throw 'Shout feeder voice regressions failed' }

# Recreate a clean staging directory with Skyrim/Vortex-compatible paths.
if (Test-Path -LiteralPath $stageDir) {
    $resolvedStage = (Resolve-Path -LiteralPath $stageDir).Path
    $expectedStage = [IO.Path]::GetFullPath((Join-Path $projectRoot 'dist\MME Extensions'))
    if ($resolvedStage -ne $expectedStage -or ((Get-Item -LiteralPath $stageDir).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Refusing to remove an unexpected staging path: $resolvedStage"
    }
    Remove-Item -LiteralPath $stageDir -Recurse -Force
}
$packageScripts = Join-Path $stageDir "Scripts"
$packageSources = Join-Path $stageDir "Source\Scripts"
$packageSounds = Join-Path $stageDir "Sound\fx\MMESkyrimNetBridge"
$packageSKSEPlugins = Join-Path $stageDir "SKSE\Plugins"
New-Item -ItemType Directory -Force -Path $packageScripts, $packageSources, $packageSounds, $packageSKSEPlugins | Out-Null

& (Join-Path $projectRoot "tools\Build-MaidRosterUI.ps1")
& (Join-Path $projectRoot "tools\Build-MilkLeaks.ps1")
& python -B (Join-Path $projectRoot 'tools/localization/generate.py')
if ($LASTEXITCODE) { throw 'Language generation failed' }
& (Join-Path $projectRoot 'tools/Test-Localization.ps1')


& python -B (Join-Path $projectRoot 'tools\test_milk_leaks.py')
if ($LASTEXITCODE) { throw 'Milk leak ownership, optional integration or narration contracts failed' }
& python -B (Join-Path $projectRoot "tools\test_chest_curse_narration.py")
if ($LASTEXITCODE) { throw "Chest curse narration contracts failed" }
& python -B (Join-Path $projectRoot "tools\test_text_pool.py")
if ($LASTEXITCODE) { throw "Text pool reader contracts failed" }
& python -B (Join-Path $projectRoot "tools\test_milk_curse.py")
if ($LASTEXITCODE) { throw "Milk Maid curse contracts failed" }
& python -B (Join-Path $projectRoot "tools\test_roster_actions.py")
if ($LASTEXITCODE) { throw "Roster action API contracts failed" }
& python -B (Join-Path $projectRoot "tools\test_maid_roster_ui.py")
if ($LASTEXITCODE) { throw "Maid Roster UI contracts failed" }
& (Join-Path $projectRoot 'tools\Test-NarrationEditor.ps1')

# Include the FOMOD startup-profile choices and their Recommended QuickStart override.
$fomodSource = Join-Path $projectRoot "fomod"
If (Test-Path -LiteralPath $fomodSource) {
    Copy-Item -LiteralPath $fomodSource -Destination $stageDir -Recurse
    # Preserve source-tree diagnostics, but never distribute assembler/build leftovers.
    Get-ChildItem -LiteralPath (Join-Path $stageDir 'fomod') -Recurse -File |
        Where-Object { $_.Extension -in @('.pas', '.log', '.tmp', '.bak', '.pyc', '.pdb', '.obj') } |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }
}
$packageDocs = Join-Path $stageDir "docs"
New-Item -ItemType Directory -Force -Path $packageDocs | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot "docs/Dungeon-Surprises.md") -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot "docs/Narration-Reaction-Routing.md") -Destination $packageDocs
Copy-Item -LiteralPath $elsieFixChangelog -Destination $packageDocs
Copy-Item -LiteralPath $jugsChangelog -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot "docs\MME-Compatibility-Override.md") -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot "docs\MCM-Organization-Review.md") -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Estrus-Unified-Compatibility.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\SkyrimNet-Actor-Status.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Milk-Leaks-Compatibility.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Milking-Source-API.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Dwemer-Instance-Attachments.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Individual-Armor-Fittings.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Movement-Sounds.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\NPC-Movement-Sounds.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Preferred-Milk-Type.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Armor-Lock-And-Dwemer-Collection.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Milk-Maid-Knowledge-Pack.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Narration-Editor-Proof.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Narration-Dashboard-Implementation.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\Tentacle-Four-Tier-Implementation.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/Shout-Breastfeeding.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/Actor-Preparation-API.md') -Destination $packageDocs
New-Item -ItemType Directory -Force (Join-Path $packageDocs 'licenses') | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot "extern/oar-api") -Destination (Join-Path $packageDocs "licenses/OAR-API") -Recurse -Force
Copy-Item -LiteralPath (Join-Path $projectRoot "docs/Milk-Fullness-API.md") -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\licenses\nlohmann-json.txt') -Destination (Join-Path $packageDocs 'licenses')
Copy-Item -LiteralPath (Join-Path $projectRoot "docs\OStim-Only-Compatibility.md") -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot "docs\MOVEMENT-SLAP-FLAT-MILK-STRIPPING.md") -Destination $packageDocs

New-Item -ItemType Directory -Force (Join-Path $stageDir 'SKSE/Plugins/StorageUtilData/MMEAlerts') | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot 'SKSE/Plugins/StorageUtilData/MMEAlerts/Localization') -Destination (Join-Path $stageDir 'SKSE/Plugins/StorageUtilData/MMEAlerts') -Recurse -Force
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/Russian-Edition.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/Chinese-Edition.md') -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/Personal-Entry-Titles.md') -Destination $packageDocs

& dotnet run --project (Join-Path $projectRoot 'tools/patron-encounter-builder') -- (Join-Path $projectRoot 'MME Extensions - Patron Encounters.esp')
if ($LASTEXITCODE) { throw 'Patron encounter record build failed' }
Copy-Item -LiteralPath (Join-Path $projectRoot 'MME Extensions - Patron Encounters.esp') -Destination $stageDir
New-Item -ItemType Directory -Force -Path (Join-Path $stageDir 'SEQ') | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot 'SEQ/MME Extensions - Patron Encounters.seq') -Destination (Join-Path $stageDir 'SEQ')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/Patron-Encounters.md') -Destination $packageDocs

# Copy the active compiled scripts and matching sources.
foreach ($scriptName in $scriptNames) {
    Copy-Item -LiteralPath (Join-Path $compiledDir "$scriptName.pex") -Destination $packageScripts
    Copy-Item -LiteralPath (Join-Path $sourceDir "$scriptName.psc") -Destination $packageSources
}

# The lifecycle feature requires the CommonLibSSE-NG SE/AE/VR bridge.
foreach ($overrideName in $mmeCompatibilityOverrideNames) {
    Copy-Item -LiteralPath (Join-Path $compiledDir "$overrideName.pex") -Destination $packageScripts
    Copy-Item -LiteralPath (Join-Path $mmeCompatibilityOverrideSource "$overrideName.psc") -Destination $packageSources
}
if (!(Test-Path -LiteralPath $nativeDll)) {
    throw "Native lifecycle DLL missing. Run build-native.ps1 first: $nativeDll"
}
Copy-Item -LiteralPath $nativeDll -Destination $packageSKSEPlugins
$movementCatalogOutput = Join-Path $packageSKSEPlugins "MMEExtensions"
New-Item -ItemType Directory -Force -Path $movementCatalogOutput | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot 'SKSE/Plugins/MMEExtensions/MovementSounds.json') -Destination $movementCatalogOutput
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/Movement-Sound-Catalog.md') -Destination $packageDocs


# OStim Standalone currently ships nipple-sucking only as an MF scene. This
# additive descriptor reuses that exact animation for FF actors while keeping
# the semantic action and drinker/source roles visible to OLibrary.
$packageOStimScene = Join-Path $stageDir "SKSE\Plugins\OStim\scenes\MMEExtensions\2P\FF"
New-Item -ItemType Directory -Force -Path $packageOStimScene | Out-Null
Copy-Item -LiteralPath $ostimBreastfeedingScene -Destination $packageOStimScene

# Install editable PapyrusUtil JSON databases. Thoughts and service-reminder
# wording stay data-driven. Narration is the authoritative AI wording folder.
$packageConfig = Join-Path $stageDir "SKSE\Plugins\StorageUtilData\MMEAlerts"
New-Item -ItemType Directory -Force -Path $packageConfig | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot "SKSE\Plugins\StorageUtilData\MMEAlerts\Narration") -Destination $packageConfig -Recurse -Force

$sorenessTextures = Join-Path $stageDir "textures/MMEExtensions"
New-Item -ItemType Directory -Force -Path $sorenessTextures | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot "textures/MMEExtensions/soreness.dds") -Destination $sorenessTextures
foreach ($configName in @("MimicAlerts.json", "SorenessNotifications.json", "SkyrimNet.json", "DungeonTraps.json", "DungeonTrapStories.json", "FlavorNotifications.json", "Thoughts.json", "MilkCravings.json", "ArousalEffects.json", "BreastBounceNotifications.json", "Injection.json", "TentacleEffectNarration.json", "DwemerEffectNotifications.json", "DwemerEffectNarration.json", "DwemerSuitNarration.json", "DwemerAttachmentNarration.json", "ArmorCheckReminders.json", "NonMilkmaidDrinkNotifications.json", "ForcedMilkMaidConversion.json", "CustomArmorRegistry.json", "DwemerArmorStories.json", "ArmorIntroductionStories.json", "TimedArmorRegistry.json", "TimedArmorNotifications.json", "ShoutBreastfeedingNotifications.json")) {
    $configPath = Join-Path $projectRoot "SKSE\Plugins\StorageUtilData\MMEAlerts\$configName"
    if (!(Test-Path -LiteralPath $configPath)) {
        throw "Required JSON configuration is missing: $configPath"
    }
    Copy-Item -LiteralPath $configPath -Destination $packageConfig
}

# Canonical Skyrim.Net 25+ content sources. They are packaged only through the
# manifest-backed external plugin; the removed Beta 24 loose paths are never staged.
$reactionPrompt = Join-Path $projectRoot "SkyrimNetPrompts\0265_mme_reaction.prompt"
$dungeonScenePrompt = Join-Path $projectRoot "SkyrimNetPrompts\0501_mme_dungeon_scene.prompt"
$selfCommentPrompt = Join-Path $projectRoot "SkyrimNetPrompts\mme_wearer_self_comment.prompt"
if (!(Test-Path -LiteralPath $selfCommentPrompt)) {
    throw "Required wearer self-comment prompt is missing: $selfCommentPrompt"
}

$milkmaidPrompt = Join-Path $projectRoot "SkyrimNetPrompts\0260_mme_extensions_milkmaid.prompt"
if (!(Test-Path -LiteralPath $milkmaidPrompt)) {
    throw "Required Milkmaid actor-bio prompt is missing: $milkmaidPrompt"
}

# Skyrim.Net actions use the persistent MMEAlertDebugQuest bridge. The paired
# breastfeeding contracts normalize their actor roles there. Three explicit
# Give Milk contracts fix player/speaker direction before one shared transaction.
$skyrimNetActions = @(
    (Join-Path $projectRoot "SkyrimNetActions\mme_breastfeeding_milk_share.yaml"),
    (Join-Path $projectRoot "SkyrimNetActions\mme_breastfeeding_drink_from_target.yaml"),
    (Join-Path $projectRoot "SkyrimNetActions\mme_give_milk_to_actor.yaml"),
    (Join-Path $projectRoot "SkyrimNetActions\mme_player_gives_milk_to_speaker_to_drink.yaml"),
    (Join-Path $projectRoot "SkyrimNetActions\mme_speaker_gives_milk_to_player_to_drink.yaml"),
    (Join-Path $projectRoot "SkyrimNetActions\mme_make_target_new_milkmaid.yaml")
)
foreach ($skyrimNetAction in $skyrimNetActions) {
    if (!(Test-Path -LiteralPath $skyrimNetAction)) {
        throw "Required Skyrim.Net action is missing: $skyrimNetAction"
    }
}

$breastfeedingPrompt = Join-Path $projectRoot "SkyrimNetPrompts\0950_mme_extensions_breastfeeding.prompt"
if (!(Test-Path -LiteralPath $breastfeedingPrompt)) {
    throw "Required MME breastfeeding prompt is missing: $breastfeedingPrompt"
}

# Generate the required Skyrim.Net 25+ external content plugin directly in the
# always-installed SKSE tree. Action filenames must match their YAML names.
if (!(Test-Path -LiteralPath $skyrimNet25ManifestPath)) {
    throw "Required Skyrim.Net 25+ manifest is missing: $skyrimNet25ManifestPath"
}
$skyrimNet25Manifest = Get-Content -LiteralPath $skyrimNet25ManifestPath -Raw | ConvertFrom-Json
if ($skyrimNet25Manifest.id -cne $skyrimNet25PluginId) {
    throw "Skyrim.Net 25+ manifest id must exactly match its folder: expected '$skyrimNet25PluginId', got '$($skyrimNet25Manifest.id)'."
}
if ($skyrimNet25Manifest.type -ne "bundle") {
    throw "Skyrim.Net 25+ manifest type must be 'bundle'."
}
if ($skyrimNet25Manifest.version -notmatch '^[0-9]+\.[0-9]+\.[0-9]+(?:[-+][0-9A-Za-z.-]+)?$') {
    throw "Skyrim.Net 25+ manifest version must be semantic versioning: $($skyrimNet25Manifest.version)"
}
if ($skyrimNet25Manifest.min_skyrimnet_version -ne "0.25.0") {
    throw "Skyrim.Net 25+ manifest min_skyrimnet_version must be 0.25.0."
}
if ([string]::IsNullOrWhiteSpace([string]$skyrimNet25Manifest.icon)) {
    throw "Skyrim.Net 25+ manifest requires an icon."
}
if ($null -eq $skyrimNet25Manifest.invocation -or [string]::IsNullOrWhiteSpace([string]$skyrimNet25Manifest.invocation.attestation)) {
    throw "Skyrim.Net 25+ action bundle requires invocation metadata and an attestation."
}

$skyrimNet25StageDir = Join-Path $stageDir "SKSE\Plugins\SkyrimNet\external\$skyrimNet25PluginId"
$skyrimNet25ActionDir = Join-Path $skyrimNet25StageDir "actions"
$skyrimNet25PromptDir = Join-Path $skyrimNet25StageDir "prompts"
New-Item -ItemType Directory -Force -Path $skyrimNet25ActionDir, $skyrimNet25PromptDir | Out-Null
Copy-Item -LiteralPath $skyrimNet25ManifestPath -Destination $skyrimNet25StageDir
# General lore is native World Knowledge, editable through Skyrim.Net's overlay.
$knowledgeSource = Join-Path $skyrimNet25SourceDir "knowledge"
& python -B (Join-Path $projectRoot 'tools/test_knowledge_pack.py')
if ($LASTEXITCODE) { throw 'World knowledge pack contracts failed' }
Copy-Item -LiteralPath $knowledgeSource -Destination $skyrimNet25StageDir -Recurse

$generatedSkyrimNet25Actions = @()
foreach ($skyrimNetAction in $skyrimNetActions) {
    $actionText = Get-Content -LiteralPath $skyrimNetAction -Raw
    $actionNameMatch = [regex]::Match($actionText, '(?m)^name:\s*["'']?([A-Za-z0-9_-]+)["'']?\s*$')
    if (!$actionNameMatch.Success) {
        throw "SkyrimNet action has no valid name field: $skyrimNetAction"
    }
    if ($actionText -notmatch '(?m)^eligibilityRules:\s*') {
        throw "Skyrim.Net 25+ action is missing the required eligibilityRules property: $skyrimNetAction"
    }
    $actionFileName = $actionNameMatch.Groups[1].Value.ToLowerInvariant() + ".yaml"
    Copy-Item -LiteralPath $skyrimNetAction -Destination (Join-Path $skyrimNet25ActionDir $actionFileName)
    $generatedSkyrimNet25Actions += "actions/$actionFileName"
}

$declaredSkyrimNet25Actions = @($skyrimNet25Manifest.invocation.actions | ForEach-Object { [string]$_.file })
$missingManifestActions = @($generatedSkyrimNet25Actions | Where-Object { $_ -notin $declaredSkyrimNet25Actions })
$staleManifestActions = @($declaredSkyrimNet25Actions | Where-Object { $_ -notin $generatedSkyrimNet25Actions })
if ($missingManifestActions.Count -gt 0 -or $staleManifestActions.Count -gt 0) {
    throw "Skyrim.Net 25+ manifest action list does not match generated actions. Missing declarations: $($missingManifestActions -join ', '); stale declarations: $($staleManifestActions -join ', ')"
}

$skyrimNet25PromptMap = [ordered]@{
    $selfCommentPrompt = "mme_wearer_self_comment.prompt"
    $reactionPrompt = "submodules\system_head\0265_mme_reaction.prompt"
    (Join-Path $projectRoot "SkyrimNetPrompts\mme_narrator_uuid.prompt") = "mme_narrator_uuid.prompt"
    $dungeonScenePrompt = "submodules\user_final_instructions\0501_mme_dungeon_scene.prompt"
    $milkmaidPrompt = "submodules\character_bio\0260_mme_extensions_milkmaid.prompt"
    $breastfeedingPrompt = "submodules\user_final_instructions\0950_mme_extensions_breastfeeding.prompt"
}
foreach ($promptEntry in $skyrimNet25PromptMap.GetEnumerator()) {
    if (!(Test-Path -LiteralPath $promptEntry.Key)) {
        throw "Required Skyrim.Net 25+ prompt is missing: $($promptEntry.Key)"
    }
    $promptOutput = Join-Path $skyrimNet25PromptDir $promptEntry.Value
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $promptOutput) | Out-Null
    Copy-Item -LiteralPath $promptEntry.Key -Destination $promptOutput
}

foreach ($forbiddenFolder in @("config", "library", "overlay", "saves")) {
    if (Test-Path -LiteralPath (Join-Path $skyrimNet25StageDir $forbiddenFolder)) {
        throw "Forbidden folder in generated Skyrim.Net 25+ external plugin: $forbiddenFolder"
    }
}
foreach ($contentFile in Get-ChildItem -LiteralPath $skyrimNet25StageDir -File -Recurse) {
    $relativePath = $contentFile.FullName.Substring($skyrimNet25StageDir.Length).TrimStart([char[]]@('\', '/'))
    if ($relativePath -match '[^\x00-\x7F]') {
        throw "Skyrim.Net 25+ external-plugin paths must be ASCII: $relativePath"
    }
    if ($contentFile.DirectoryName -eq $skyrimNet25ActionDir -and $contentFile.Extension -cne ".yaml") {
        throw "Skyrim.Net 25+ actions require the exact lowercase .yaml extension: $relativePath"
    }
    if ($relativePath.StartsWith("prompts\") -and $contentFile.Extension -cne ".prompt") {
        throw "Skyrim.Net 25+ prompts require the exact lowercase .prompt extension: $relativePath"
    }
}

# Package the SSEEdit-built randomized voice pools and the two legacy test files.
$testSoundRoot = Join-Path $projectRoot "assets\sounds"
if (Test-Path -LiteralPath $testSoundRoot) {
    $sourceSoundFiles = @(Get-ChildItem -LiteralPath $testSoundRoot -Recurse -File -Filter '*.wav')
    foreach ($soundFile in $sourceSoundFiles) {
        $relativeSoundPath = $soundFile.FullName.Substring($testSoundRoot.Length).TrimStart('\', '/')
        $destinationSound = Join-Path $packageSounds $relativeSoundPath
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destinationSound) | Out-Null
        Copy-Item -LiteralPath $soundFile.FullName -Destination $destinationSound
    }

    $packagedSoundFiles = @(Get-ChildItem -LiteralPath $packageSounds -Recurse -File -Filter '*.wav')
    if ($packagedSoundFiles.Count -ne $sourceSoundFiles.Count) {
        throw "Sound packaging mismatch: expected $($sourceSoundFiles.Count) WAV files, packaged $($packagedSoundFiles.Count)."
    }
}

# Standalone arousal clips are dispatched through generated behavior events,
# not OAR or ESP IDLE records. FNIS, Nemesis, or Pandora must consume this list.
$arousalAnimationRoot = Join-Path $projectRoot "assets\animations"
$arousalAnimationFiles = @(
    "female aroused\femaleArousedLevel1.hkx",
    "female aroused\femaleArousedLevel2.hkx",
    "female aroused\femaleArousedLevel3.hkx",
    "male aroused\maleArousedLevel1.hkx",
    "male aroused\maleArousedLevel2.hkx",
    "FNIS_MMEExtensionsArousal_List.txt"
)
foreach ($relativeAnimation in $arousalAnimationFiles) {
    $sourceAnimation = Join-Path $arousalAnimationRoot $relativeAnimation
    if (!(Test-Path -LiteralPath $sourceAnimation)) {
        throw "Required arousal animation asset is missing: $sourceAnimation"
    }
}
$packageArousalAnimations = Join-Path $stageDir "meshes\actors\character\animations\MMEExtensionsArousal"
New-Item -ItemType Directory -Force -Path $packageArousalAnimations | Out-Null
foreach ($relativeAnimation in $arousalAnimationFiles) {
    Copy-Item -LiteralPath (Join-Path $arousalAnimationRoot $relativeAnimation) -Destination $packageArousalAnimations
}

# Ship the project overview. Keep the generically named LICENSE file out of the
# game Data package because unrelated mods commonly use the same root filename.
Copy-Item -LiteralPath (Join-Path $projectRoot "README.md") -Destination $stageDir
$packageDocs = Join-Path $stageDir "Docs"
New-Item -ItemType Directory -Force -Path $packageDocs | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot "docs\MME-Compatibility-Override.md") -Destination $packageDocs
Copy-Item -LiteralPath (Join-Path $projectRoot "docs\SkyrimNet-New-Milk-Maid-Action.md") -Destination $packageDocs
Copy-Item -LiteralPath $sexLabPPlusCredit -Destination $packageDocs
$apiDoc = Join-Path $projectRoot "docs\MMEExtensions-Modding-API.md"
if (!(Test-Path -LiteralPath $apiDoc)) {
    throw "Required public API documentation is missing: $apiDoc"
}
Copy-Item -LiteralPath $apiDoc -Destination $packageDocs
$arousalAnimationDoc = Join-Path $projectRoot "docs\AROUSAL-ANIMATIONS.md"
if (!(Test-Path -LiteralPath $arousalAnimationDoc)) {
    throw "Required arousal animation installation guide is missing: $arousalAnimationDoc"
}
Copy-Item -LiteralPath $arousalAnimationDoc -Destination $packageDocs

$spidConfig = Join-Path $projectRoot "MMEAlert_DISTR.ini"
If (Test-Path -LiteralPath $spidConfig) {
    Copy-Item -LiteralPath $spidConfig -Destination $stageDir
}

# Include the xEdit-created plugin and its Start Game Enabled quest index.
if (Test-Path -LiteralPath $pluginPath) {
    # Dialogue response records are authored through xEdit. Refuse to ship an
    # older local ESP if the one-time response repair was not actually saved
    # back into the project after a successful SSEEdit run.
    $pluginText = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($pluginPath))
    $wantedMilkPrompt = "Would you like to drink some milk?"
    $wantedMilkResponse = "I'd love some. Bet I know where that came from!"
    $staleMilkResponses = @(
        "I hope you will give me some good milking soon!",
        "I hope you will give me a good milking."
    )
    foreach ($staleMilkResponse in $staleMilkResponses) {
        if ($pluginText.Contains($staleMilkResponse)) {
            throw "MMEAlert.esp still contains the stale milk-dialogue response '$staleMilkResponse'. Run tools\RepairMMEExtensionsMilkDialogueResponses.pas in SSEEdit, save MMEAlert.esp, and copy that saved file into the project root before packaging."
        }
    }
    if (!$pluginText.Contains($wantedMilkPrompt)) {
        throw "MMEAlert.esp is missing the intended milk-dialogue prompt '$wantedMilkPrompt'. Repair the target INFO in SSEEdit before packaging."
    }
    if (!$pluginText.Contains($wantedMilkResponse)) {
        throw "MMEAlert.esp is missing the intended milk-dialogue response '$wantedMilkResponse'. Repair the target INFO in SSEEdit before packaging."
    }
    if (!$pluginText.Contains("Fragment_TimingBegin")) {
        throw "MMEAlert.esp is missing the opt-in milk-dialogue OnBegin timing fragment. Run tools\add_milk_dialogue_timing_fragment.py against the project plugin before packaging."
    }
    & python (Join-Path $PSScriptRoot "tools\remove_give_milk_inventory_conditions.py") $pluginPath --check
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp still contains Give Milk inventory conditions."
    }
    & python (Join-Path $PSScriptRoot "tools\enable_universal_give_milk_dialogue.py") $pluginPath --check
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp still contains a legacy Give Milk faction condition. Runtime eligibility must remain authoritative."
    }
    & python (Join-Path $PSScriptRoot "tools\remove_give_milk_previous_dialog.py") $pluginPath --check
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp Give Milk INFO still carries its copied PreviousDialog link and is not an independent menu choice."
    }
    & python (Join-Path $PSScriptRoot "tools\separate_give_milk_dialogue_topic.py") $pluginPath --check
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp Give Milk must have its own DIAL, parented INFO, and exactly one Hey there choice link."
    }
    & python (Join-Path $PSScriptRoot "tools\restrict_new_milkmaid_dialogue_to_females.py") $pluginPath --check
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp New Milk Maid INFOs do not contain a safe GetIsSex(Female) dialogue condition."
    }
    $dialogueRepairProject = Join-Path $PSScriptRoot "build\mutagen-dialogue-repair\mutagen-dialogue-repair.csproj"
    & dotnet run --project (Join-Path $PSScriptRoot 'tools\ostim-only-builder') -- --check-dialogue $pluginPath (Join-Path $env:LOCALAPPDATA 'ModOrganizer\VortexToMO2\mods\Milk-Mod-Economy-Scripts-20220522.7z\MilkModNEW.esp')
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp failed typed New Milk Maid CTDA validation."
    }

    & dotnet run --project $dialogueRepairProject -- --check-dwemer-blacksmith-dialogue $pluginPath
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp failed Dwemer blacksmith attachment dialogue validation."
    }
    & dotnet run --project $dialogueRepairProject -- --check-milking-refit-dialogue $pluginPath
    if ($LASTEXITCODE -ne 0) {
        throw "MMEAlert.esp failed typed milking-equipment refit dialogue validation."
    }

    if (!$pluginText.Contains("MMEExt_OStimDialogueAvailable") -or
        $pluginText.Contains("::OStimDialogueAvailable_var")) {
        throw "MMEAlert.esp still uses the unreliable OStim quest-variable dialogue gate. Run the updated tools\AddMMEExtensionsOStimBreastfeedingDialogue.pas in SSEEdit and save the plugin before packaging."
    }
    if (!$pluginText.Contains("MMEExt_OStimBreastfeeding_PlayerDrinksTopic") -or
        !$pluginText.Contains("MMEExt_OStimBreastfeeding_NPCDrinksTopic")) {
        throw "MMEAlert.esp still contains the obsolete same-DIAL OStim breastfeeding routes. Run the updated tools\AddMMEExtensionsOStimBreastfeedingDialogue.pas in SSEEdit and save the plugin before packaging."
    }
    if (!$pluginText.Contains("MMEExt_NewMilkMaidTopic") -or
        !$pluginText.Contains("MMEExt_NewMilkMaid") -or
        !$pluginText.Contains("MMEExt_SexLabNewMilkMaidTopic") -or
        !$pluginText.Contains("MMEExt_SexLabNewMilkMaid") -or
        !$pluginText.Contains("MMEExt_SexLabNewMilkMaidDialogueAvailable")) {
        throw "MMEAlert.esp is missing the separate OStim/SexLab New Milk Maid dialogue entrances. Run tools\AddMMEExtensionsSexLabNewMilkMaidDialogue.pas in SSEEdit and save the plugin before packaging."
    }
    if (!$pluginText.Contains("HearthFires.esm")) {
        throw "MMEAlert.esp is missing the supported-milk dialogue eligibility update. Run the updated tools\AddMMEExtensionsMilkDialogue.pas in SSEEdit and save the plugin before packaging."
    }
    if (!$pluginText.Contains("MMEExt_BlacksmithArmorState") -or
        !$pluginText.Contains("MMEExt_BlacksmithAddMilkArmorTopic") -or
        !$pluginText.Contains("MMEExt_BlacksmithRemoveMilkArmorTopic") -or
        !$pluginText.Contains("MMEBlacksmithDialogue") -or
        !$pluginText.Contains("Fragment_RefreshBlacksmithArmorState")) {
        throw "MMEAlert.esp is missing the Blacksmith armor-service records or opening wrapper. Run tools\AddMMEExtensionsBlacksmithDialogue.pas in SSEEdit, save MMEAlert.esp, and copy the Vortex-deployed saved plugin into the project root before packaging."
    }
    if (!$pluginText.Contains("MMEExt_AlchemistLivingArmorState") -or
        !$pluginText.Contains("MMEExt_AlchemistAddLivingArmorTopic") -or
        !$pluginText.Contains("MMEExt_AlchemistRemoveLivingArmorTopic") -or
        !$pluginText.Contains("Fragment_AddLivingArmor") -or
        !$pluginText.Contains("Fragment_RemoveLivingArmor")) {
        throw "MMEAlert.esp is missing the Alchemist Living Armor service. Run tools\AddMMEExtensionsAlchemistDialogue.pas in SSEEdit, save MMEAlert.esp, and copy the saved plugin into the project root before packaging."
    }
    if (!$pluginText.Contains("MMEExt_MageParasiteArmorState") -or
        !$pluginText.Contains("MMEExt_MageAddParasiteArmorTopic") -or
        !$pluginText.Contains("MMEExt_MageRemoveParasiteArmorTopic") -or
        !$pluginText.Contains("Fragment_AddParasiteArmor") -or
        !$pluginText.Contains("Fragment_RemoveParasiteArmor")) {
        throw "MMEAlert.esp is missing the Mage Parasite Armor service. Run tools\AddMMEExtensionsMageDialogue.pas in SSEEdit, save MMEAlert.esp, and copy the saved plugin into the project root before packaging."
    }
    if (!$pluginText.Contains("MMEExt_TimedArmorIndicatorEffect") -or
        !$pluginText.Contains("MMEExt_TimedArmorIndicatorAbility") -or
        !$pluginText.Contains("Special Armor Bond")) {
        throw "MMEAlert.esp is missing the visible timed armor Active Effect records."
    }
    if (!$pluginText.Contains("MMEExt_TrapArmorRemovalState") -or
        !$pluginText.Contains("MMEExt_TrapArmorRemovalTopic") -or
        !$pluginText.Contains("Fragment_RemoveTimedTrapArmor") -or
        !$pluginText.Contains("Mine. I'd like to slip into something that lets me slip back out.") -or
        !$pluginText.Contains("Oh, look at you. Thoroughly defeated by your own wardrobe. Hold still, I'll tease it off.")) {
        throw "MMEAlert.esp is missing the timed trap armor service dialogue records or requested text."
    }
    if (!$pluginText.Contains("MMEExt_MilkingEquipmentRefitState") -or
        !$pluginText.Contains("MMEExt_MilkingEquipmentRefitTopic") -or
        !$pluginText.Contains("Fragment_RefitMilkingEquipment") -or
        !$pluginText.Contains("My tits are getting too big for my milking equipment. Can you refit it?") -or
        !$pluginText.Contains("Sure thing. Hold still, I'll give the girls a little more room to breathe.")) {
        throw "MMEAlert.esp is missing the milking-equipment refit dialogue records or requested text."
    }
    if (!$pluginText.Contains("MMEExt_FollowerArmorRescueState") -or
        !$pluginText.Contains("MMEExt_FollowerArmorRescueTopic") -or
        !$pluginText.Contains("Fragment_RescueFollowerArmor") -or
        !$pluginText.Contains("Could you help me or my followers with a rather embarrassing armor accident?") -or
        !$pluginText.Contains("Gladly. Send them over and I'll see about a few discreet little breakups.")) {
        throw "MMEAlert.esp is missing the follower armor rescue dialogue records or requested text."
    }
    Copy-Item -LiteralPath $pluginPath -Destination $stageDir
} else {
    Write-Warning "MMEAlert.esp is not present yet. Building a scripts-only MME Extensions package."
}

if (Test-Path -LiteralPath $seqPath) {
    $packageSeq = Join-Path $stageDir "SEQ"
    New-Item -ItemType Directory -Force -Path $packageSeq | Out-Null
    Copy-Item -LiteralPath $seqPath -Destination $packageSeq
} else {
    Write-Warning "MMEAlert.seq is missing. Generate it in xEdit before testing the startup quest."
}

# Replace the previous archive with the newly staged package.
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
if (Test-Path -LiteralPath $zipPath) {
    Remove-Item -LiteralPath $zipPath -Force
}
Compress-Archive -Path (Join-Path $stageDir "*") -DestinationPath $zipPath -CompressionLevel Optimal
& python -B (Join-Path $projectRoot 'tools/verify_vendor_rescue_archive.py') $zipPath
if ($LASTEXITCODE) { throw "Vendor rescue dialogue archive check failed" }
& python -B (Join-Path $projectRoot 'tools/verify_movement_catalog_archive.py') $zipPath
if ($LASTEXITCODE) { throw 'Movement catalog archive verification failed' }
& python -B (Join-Path $projectRoot 'tools/verify_trap_chance_archive.py') $zipPath
if ($LASTEXITCODE) { throw "Trap chance archive verification failed" }
& python -B (Join-Path $projectRoot 'tools/check_mme_startup.py') $zipPath
if ($LASTEXITCODE) { throw 'Archive startup-script semantic validation failed' }
& python -B (Join-Path $projectRoot 'tools\verify_fomod_sources.py') $zipPath
if ($LASTEXITCODE) { throw 'FOMOD archive contains missing installer sources' }
& python -B (Join-Path $projectRoot 'tools/verify_dungeon_package.py') $zipPath
if ($LASTEXITCODE) { throw 'Dungeon trap archive payload is stale or incomplete' }
& (Join-Path $projectRoot "tools\Test-FomodXmlEncoding.ps1") -ArchivePath $zipPath

Write-Host ""
& python -B (Join-Path $projectRoot 'tools/verify_patron_encounter_archive.py') $zipPath
if ($LASTEXITCODE) { throw 'Patron encounter archive verification failed' }
& python -B (Join-Path $projectRoot "tools/test_patron_test_exclusion.py")
if ($LASTEXITCODE) { throw "Patron local-test exclusion regression failed" }
Write-Host "Package created successfully:" -ForegroundColor Green
Write-Host $zipPath
