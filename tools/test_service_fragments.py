"""Verify every production service fragment publishes to the vendor-animation bus."""
import json
import unittest
from pathlib import Path

from add_service_completion_fragments import TARGETS, patch_plugin
from add_milk_dialogue_timing_fragment import patch_plugin as patch_milk_timing_fragment
from remove_give_milk_inventory_conditions import patch_plugin as patch_give_milk_inventory_conditions
from enable_universal_give_milk_dialogue import patch_plugin as patch_universal_give_milk_dialogue
from remove_give_milk_previous_dialog import patch_plugin as patch_give_milk_previous_dialog
from separate_give_milk_dialogue_topic import patch_plugin as patch_separate_give_milk_topic
from restrict_new_milkmaid_dialogue_to_females import patch_plugin as patch_female_new_milkmaid

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / 'Source/Scripts/MMEBlacksmithDialogue.psc').read_text()


class ServiceTests(unittest.TestCase):
    def test_ostim_breastfeeding_startup_is_async_after_dialogue(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        startup = service.split('Bool Function StartBreastfeeding(', 1)[1].split('EndFunction', 1)[0]
        confirmation = service.split('Bool Function TryConfirmOStimStartup(', 1)[1].split('EndFunction', 1)[0]
        watchdog = service.split('Function HandleWatchdogUpdate(', 1)[1].split('EndFunction', 1)[0]
        thread_changed = service.split('Event OnOStimThreadSceneChanged(', 1)[1].split('EndEvent', 1)[0]
        thread_end = service.split('Event OnOStimThreadEnd(', 1)[1].split('EndEvent', 1)[0]

        self.assertNotIn('WaitForExpectedScene(', service)
        self.assertNotIn('Utility.Wait(', startup)
        self.assertIn('ActiveStartupDeadline = Utility.GetCurrentRealTime() + 30.0', startup)
        self.assertIn('ActiveLaunching = False', startup)
        self.assertIn('RequestWatchdog()', startup)
        self.assertIn('Return True', startup)
        self.assertIn('OwnsManualThreadForActors(', confirmation)
        self.assertIn('ActiveStartupConfirmed = True', confirmation)
        self.assertIn('StartConfirmedOStimSidecar()', confirmation)
        self.assertIn('TryConfirmOStimStartup("thread_scenechanged")', thread_changed)
        self.assertNotIn('sceneID != ActiveSceneID', thread_changed.split('TryConfirmOStimStartup', 1)[0])
        self.assertIn('TryConfirmOStimStartup("watchdog")', watchdog)
        self.assertIn('Utility.GetCurrentRealTime() >= ActiveStartupDeadline', watchdog)
        self.assertIn('RequestWatchdog()', watchdog)
        self.assertIn('ActiveStartupConfirmed', thread_end)

    def test_breastfeeding_phase_one_converges_on_one_reaction_pipeline(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        dialogue = (ROOT / 'Source/Scripts/MMENPCDrinkDialogue.psc').read_text()
        narrator = (ROOT / 'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text()

        completion = service.split('Function CompleteBreastfeedingDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('ClaimBreastfeedingCompletion(drinker, backend, threadID)', completion)
        self.assertIn('MMEMilkBoost.ApplyMilkDrinkBonusForActor(drinker, 1, False, False)', completion)
        self.assertIn('MMEArousalBridge.ApplyMilkDrinkArousalForActor(drinker, basicMilk, False)', completion)
        self.assertIn('MMENPCDrinkDialogue.BuildBreastfeedingReaction(milkSource, drinker, isMilkMaid, milkAdded, arousalSent)', completion)
        self.assertNotIn('MMENPCDrinkDialogue.BuildDrinkReaction(', completion)
        self.assertIn('MMEMilkDrinkEffects.PlayDrinkReaction(drinker, diagnostic)', completion)
        self.assertIn('MMENPCDrinkDialogue.ShowBreastfeedingNotification(drinker, isMilkMaid, renderedReaction)', completion)
        self.assertIn('MMEAlertsSkyrimNet.NarratePlayerMilkDrink(drinker, basicMilk, renderedReaction)', completion)
        self.assertIn('MMEAlertsSkyrimNet.NarrateNPCMilkDrink(drinker, False, renderedReaction, False, isMilkMaid)', completion)
        self.assertIn('semanticIntent == "CreateMilkMaid" || semanticIntent == "CreateMilkMaidSexLab"', completion)
        self.assertNotIn('MMEDrinkAnimation.', completion)
        self.assertIn('String renderedReaction = ""', narrator.split('Function NarratePlayerMilkDrink(', 1)[1].split('\n', 1)[0])

        notification = dialogue.split('Function ShowBreastfeedingNotification(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('enablePlayerDrinkNotifications', notification)
        self.assertIn('enableNPCDrinkNotifications', notification)
        self.assertIn('enableNonMilkmaidDrinkNotifications', notification)

        renderer = dialogue.split('String Function BuildBreastfeedingReaction(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('GetActorName(drinker) + " sucks on " + MMEDrinkTracker.GetActorName(milkSource) + "\'s tits."', renderer)
        self.assertIn('Return anchor + " " + flavor', renderer)
        self.assertIn('using factual anchor', renderer)
        self.assertIn('Utility.RandomInt(0, entries.Length - 1)', renderer)
        self.assertLess(renderer.index('If sex == 0'), renderer.index('establishedMilkmaid && milkAdded > 0.0'))

        pools = json.loads((ROOT / 'SKSE/Plugins/StorageUtilData/MMEAlerts/NonMilkmaidDrinkNotifications.json').read_text())
        breastfeeding_pools = [
            'breastfeeding_male_generic',
            'breastfeeding_male_aroused',
            'breastfeeding_female_generic',
            'breastfeeding_female_aroused',
            'breastfeeding_female_milk',
            'breastfeeding_female_milk_arousal',
        ]
        for pool_name in breastfeeding_pools:
            self.assertGreaterEqual(len(pools[pool_name]), 5)
            self.assertTrue(all(entry.strip() for entry in pools[pool_name]))
            self.assertTrue(all('Milk, Dilute' not in entry for entry in pools[pool_name]))

    def test_skyrimnet_breastfeeding_action_has_configurable_loop_breaker(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        actions = (ROOT / 'Source/Scripts/MMESkyrimNetVoiceControls.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()

        completion = service.split('Function CompleteBreastfeedingDrink(', 1)[1].split('EndFunction', 1)[0]
        action = actions.split('Function StartBreastfeedingMilkShare(', 1)[1].split('EndFunction', 1)[0]
        remaining = actions.split('Float Function GetBreastfeedingActionCooldownRemaining(', 1)[1].split('EndFunction', 1)[0]
        marker = actions.split('Function MarkBreastfeedingActionCooldown(', 1)[1].split('EndFunction', 1)[0]

        self.assertIn('MMESkyrimNetVoiceControls.MarkBreastfeedingActionCooldown()', completion)
        self.assertIn('GetBreastfeedingActionCooldownRemaining()', action)
        self.assertIn('post-scene action cooldown active', action)
        self.assertEqual(action.count('MarkBreastfeedingActionCooldown()'), 2)
        self.assertIn('breastfeedingActionCooldown", 45.0', remaining)
        self.assertIn('lastBreastfeedingActionRealTime', remaining)
        self.assertIn('lastBreastfeedingActionRealTime', marker)
        self.assertIn('Breastfeeding Action Cooldown', mcm)
        self.assertIn('SetSliderDialogDefaultValue(45.0)', mcm)
        self.assertIn('SetSliderDialogRange(5.0, 300.0)', mcm)
        self.assertIn('breastfeedingActionCooldownMigration89', mcm)

    def test_skyrimnet_give_and_drink_actions_have_explicit_actor_directions(self):
        npc_to_npc_yaml = (ROOT / 'SkyrimNetActions/mme_give_milk_to_actor.yaml').read_text()
        player_to_speaker_yaml = (ROOT / 'SkyrimNetActions/mme_player_gives_milk_to_speaker_to_drink.yaml').read_text()
        speaker_to_player_yaml = (ROOT / 'SkyrimNetActions/mme_speaker_gives_milk_to_player_to_drink.yaml').read_text()
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        actions = (ROOT / 'Source/Scripts/MMESkyrimNetVoiceControls.psc').read_text()
        transaction = (ROOT / 'Source/Scripts/MMEActorDrinkTransaction.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        build = (ROOT / 'build-package.ps1').read_text()

        self.assertIn('name: PlayerGivesMilkToSpeakerToDrink', player_to_speaker_yaml)
        self.assertIn('executionFunctionName: PlayerGivesMilkToSpeakerToDrink', player_to_speaker_yaml)
        self.assertIn('type: speaker', player_to_speaker_yaml)
        self.assertIn('name: drinker', player_to_speaker_yaml)
        self.assertNotIn('type: dynamic', player_to_speaker_yaml)
        self.assertIn('speaker consumes the milk during the action', player_to_speaker_yaml)

        self.assertIn('name: SpeakerGivesMilkToPlayerToDrink', speaker_to_player_yaml)
        self.assertIn('executionFunctionName: SpeakerGivesMilkToPlayerToDrink', speaker_to_player_yaml)
        self.assertIn('type: speaker', speaker_to_player_yaml)
        self.assertIn('name: giver', speaker_to_player_yaml)
        self.assertNotIn('type: dynamic', speaker_to_player_yaml)
        self.assertIn('player consumes the milk during the action', speaker_to_player_yaml)

        self.assertIn('name: SpeakerGivesMilkToActorToDrink', npc_to_npc_yaml)
        self.assertIn('executionFunctionName: SpeakerGivesMilkToActorToDrink', npc_to_npc_yaml)
        self.assertIn('type: speaker', npc_to_npc_yaml)
        self.assertIn('name: giver', npc_to_npc_yaml)
        self.assertIn('type: dynamic', npc_to_npc_yaml)
        self.assertIn('name: drinker', npc_to_npc_yaml)
        self.assertIn('player is never the receiver', npc_to_npc_yaml)
        self.assertNotIn('name: GiveMilkToActor', npc_to_npc_yaml)

        player_callback = controller.split('Function PlayerGivesMilkToSpeakerToDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('MMESkyrimNetVoiceControls.PlayerGivesMilkToSpeakerToDrink(drinker)', player_callback)
        player_policy = actions.split('Function PlayerGivesMilkToSpeakerToDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('Actor giver = Game.GetPlayer()', player_policy)
        self.assertIn('ExecuteGiveMilkDrink(giver, drinker, "PlayerGivesMilkToSpeakerToDrink")', player_policy)

        npc_player_callback = controller.split('Function SpeakerGivesMilkToPlayerToDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('MMESkyrimNetVoiceControls.SpeakerGivesMilkToPlayerToDrink(giver)', npc_player_callback)
        npc_player_policy = actions.split('Function SpeakerGivesMilkToPlayerToDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('Actor drinker = Game.GetPlayer()', npc_player_policy)
        self.assertIn('ExecuteGiveMilkDrink(giver, drinker, "SpeakerGivesMilkToPlayerToDrink")', npc_player_policy)

        npc_npc_callback = controller.split('Function SpeakerGivesMilkToActorToDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('MMESkyrimNetVoiceControls.SpeakerGivesMilkToActorToDrink(giver, drinker)', npc_npc_callback)
        npc_npc_policy = actions.split('Function SpeakerGivesMilkToActorToDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('drinker == player', npc_npc_policy)
        self.assertIn('ROUTE FAILURE', npc_npc_policy)

        policy = actions.split('Function ExecuteGiveMilkDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('enableGiveMilkAction", 1', policy)
        self.assertIn('GetGiveMilkActionCooldownRemaining()', policy)
        self.assertLess(policy.index('MarkGiveMilkActionCooldown()'), policy.index('MMEActorDrinkTransaction.GiveDrink'))
        self.assertIn('MMEActorDrinkTransaction.GiveDrink(giver, drinker, diagnostic)', policy)
        cooldown = actions.split('Float Function GetGiveMilkActionCooldownRemaining(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('giveMilkActionCooldown", 0.0', cooldown)
        self.assertIn('If cooldown < 0.0', cooldown)
        self.assertIn('drinkBalanceDefaultsMigration118', mcm)
        self.assertIn('milkDrinkArousal", 10.0', mcm)
        self.assertIn('nonMilkmaidFemaleArousal", 20.0', mcm)
        self.assertIn('nonMilkmaidMaleArousal", 20.0', mcm)
        self.assertIn('lastGiveMilkActionRealTime', cooldown)

        self.assertIn('Game.GetFormFromFile(0x003534, "HearthFires.esm")', transaction)
        self.assertIn('MME_Storage.changeMilkCurrent(giver, -1.0, True)', transaction)
        self.assertIn('RestoreMilk(giver, deducted, diagnostic)', transaction)
        self.assertIn('MMEMinorAnimations.StartGive(giver, "ActorDrink.Giver"', transaction)
        self.assertIn('MMEMinorAnimations.StartDrink(drinker, "ActorDrink.Drinker"', transaction)
        self.assertIn('If drinker != Game.GetPlayer()', transaction)
        self.assertIn('MMENPCDialog.ApplyExtensionEffects', transaction)
        self.assertIn('MMENPCDrinkDialogue.ApplyPostDrink', transaction)
        self.assertIn('MMEAlertsSkyrimNet.NarrateNPCMilkDrink', transaction)
        self.assertNotIn('RegisterForUpdate', transaction)

        self.assertIn('Allow Give-and-Drink Actions', mcm)
        self.assertIn('Milkmaid Giver Spends Milk', mcm)
        self.assertIn('Give Milk Action Cooldown', mcm)
        self.assertIn('Give Milk Action Diagnostic', mcm)
        self.assertIn('actorDrinkMigration117', mcm)
        self.assertRegex(mcm, r'Return 14[2-9]|Return 1[5-9][0-9]')
        self.assertIn('MMEActorDrinkTransaction', build)
        self.assertIn('mme_give_milk_to_actor.yaml', build)
        self.assertIn('mme_player_gives_milk_to_speaker_to_drink.yaml', build)
        self.assertIn('mme_speaker_gives_milk_to_player_to_drink.yaml', build)

    def test_skyrimnet25_plus_bundle_is_always_installed_from_canonical_content(self):
        manifest_path = ROOT / 'SkyrimNet25/s709gaming.mme-extensions/manifest.json'
        manifest = json.loads(manifest_path.read_text())
        fomod = (ROOT / 'fomod/ModuleConfig.xml').read_text()
        build = (ROOT / 'build-package.ps1').read_text()

        self.assertEqual(manifest['id'], 's709gaming.mme-extensions')
        self.assertEqual(manifest['type'], 'bundle')
        self.assertEqual(manifest['min_skyrimnet_version'], '0.25.0')
        self.assertTrue(manifest['icon'])
        declared_actions = {entry['file'] for entry in manifest['invocation']['actions']}
        self.assertEqual(declared_actions, {
            'actions/startbreastfeedingdrinkfromtarget.yaml',
            'actions/startbreastfeedingmilkshare.yaml',
            'actions/speakergivesmilktoactortodrink.yaml',
            'actions/playergivesmilktospeakertodrink.yaml',
            'actions/speakergivesmilktoplayertodrink.yaml',
            'actions/maketargetnewmilkmaid.yaml',
        })

        for action_path in (ROOT / 'SkyrimNetActions').glob('*.yaml'):
            self.assertIn('eligibilityRules:', action_path.read_text(), action_path.name)

        self.assertNotIn('Leave unchecked for SkyrimNet 24', fomod)
        self.assertNotIn('Install SkyrimNet 25 compatibility', fomod)
        self.assertIn('<folder source="SKSE" destination="SKSE"', fomod)
        self.assertNotIn('SKSE\\Plugins\\SkyrimNet\\prompts"', build)
        self.assertNotIn('SKSE\\Plugins\\SkyrimNet\\config\\actions', build)
        self.assertIn('SKSE\\Plugins\\SkyrimNet\\external\\$skyrimNet25PluginId', build)
        self.assertIn('SkyrimNet25\\$skyrimNet25PluginId', build)
        self.assertIn('ToLowerInvariant() + ".yaml"', build)

    def test_targeted_new_milkmaid_action_reuses_native_mme_conversion(self):
        action = (ROOT / 'SkyrimNetActions/mme_make_target_new_milkmaid.yaml').read_text()
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        conversion = (ROOT / 'Source/Scripts/MMENewMilkMaid.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        build = (ROOT / 'build-package.ps1').read_text()
        notes = (ROOT / 'docs/SkyrimNet-New-Milk-Maid-Action.md').read_text()

        self.assertIn('name: MakeTargetNewMilkMaid', action)
        self.assertIn('executionFunctionName: MakeTargetNewMilkMaid', action)
        self.assertIn('type: dynamic', action)
        self.assertIn('voluntary, accidental, magical', action)
        self.assertIn('potion, spell, curse, blessing, experiment', action)
        self.assertIn('the player or a specifically selected nearby adult female NPC', action)
        self.assertNotIn('Do not use on the player', action)
        self.assertNotIn('who has agreed', action)
        self.assertIn('MMENewMilkMaid.MakeTargetNewMilkMaid(target)', controller)
        validator = conversion.split('String Function GetActionEligibilityFailure(', 1)[1].split('EndFunction', 1)[0]
        for required in ('candidateBase.GetSex() != 1', 'IsMMEMilkMaid',
                         'MilkQC == None', 'MilkMaidFaction == None',
                         'MME_Util_Potions == None', 'GetNthEffectMagicEffect(0) == None',
                         'SexLab == None', 'ZaZAnimationPack.esm', 'IsActorBusy(candidate)', 'IsFreeArmAnimationBlocked(candidate)'):
            self.assertIn(required, validator)
        self.assertNotIn('candidate == Game.GetPlayer()', validator)
        self.assertNotIn('GetSitState()', validator)
        execution = conversion.split('Function MakeTargetNewMilkMaid(', 1)[1].split('EndFunction', 1)[0]
        self.assertLess(execution.index('GetActionEligibilityFailure(candidate, milkController)'), execution.index('StorageUtil.SetIntValue(None, lockKey, 1)'))
        self.assertIn('HandleBreastfeedingCompleted(Game.GetPlayer(), candidate, "CreateMilkMaidAction", False)', execution)
        native = conversion.split('Function HandleBreastfeedingCompleted(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('candidate.EquipItem(lactacid, False, True)', native)
        self.assertIn('GetEligibilityFailure(candidate, milkController, actionRoute || milkDrinkRoute)', native)
        shared_validator = conversion.split('String Function GetEligibilityFailure(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('Bool allowPlayer = False', conversion)
        self.assertIn('(!allowPlayer && candidate == Game.GetPlayer())', shared_validator)
        self.assertNotIn('milkController.AssignSlotMaid(', native)
        self.assertIn('milkController.SingleMaidReset(candidate)', execution)
        self.assertNotIn('Debug.SendAnimationEvent', native)
        self.assertIn('The target is male', conversion)
        self.assertIn('already a Milk Maid', conversion)
        self.assertNotIn('milkController.MilkMaid[', validator)
        self.assertNotIn('milkController.MilkMaid.Length', validator)
        self.assertIn('capacity may be too low or its registry may be full', conversion)
        self.assertIn('MMELog.Alarm("[MME Extensions Create Milk Maid] FAILURE', conversion)
        self.assertIn('Allow Create Milk Maid Action', mcm)
        self.assertIn('createMilkMaidActionMigration120', mcm)
        self.assertIn('mme_make_target_new_milkmaid.yaml', build)
        self.assertIn('Original MME dialogue', notes)

    def test_ordinary_player_milk_can_use_native_mme_conversion(self):
        tracker = (ROOT / 'Source/Scripts/MMEDrinkTracker.psc').read_text()
        conversion = (ROOT / 'Source/Scripts/MMENewMilkMaid.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        sdk = (ROOT / 'tools/mme-sdk/MilkQUEST.psc').read_text()

        player_handler = tracker.split('Function HandlePlayerDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('!wasKnownMilkmaid && drinkKind != 2', player_handler)
        self.assertIn('createdMilkMaid = MMENewMilkMaid.TryPlayerMilkDrinkConversion(drinker, drinkItem, drinkKind, diagnostic)', player_handler)
        self.assertLess(player_handler.index('HandleDrinkDetected('), player_handler.index('TryPlayerMilkDrinkConversion('))
        self.assertIn('createdMilkMaid || (!wasKnownMilkmaid && drinkKind == 2)', player_handler)
        self.assertIn('MMEAlertsSkyrimNet.NarratePlayerMilkDrink(drinker, drinkItem)', player_handler)
        self.assertLess(player_handler.index('TryPlayerMilkDrinkConversion('), player_handler.index('NarratePlayerMilkDrink('))
        drink_effects = tracker.split('Float Function HandleDrinkDetected(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('MMEAlertsSkyrimNet.SendMilkDrink(drinker, drinkItem)', drink_effects)
        self.assertNotIn('NarratePlayerMilkDrink', drink_effects)

        suppression = tracker.split('Bool Function ShouldSuppressPlayerDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('MMEExtensions.PlayerDrink.SuppressForm', suppression)
        self.assertIn('MMEExtensions.PlayerDrink.SuppressTime', suppression)
        self.assertIn('elapsed >= 2.0', suppression)
        self.assertIn('ShouldSuppressPlayerDrink(drinker, akBaseObject, diagnostic)', tracker)

        helper = conversion.split('Bool Function TryPlayerMilkDrinkConversion(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('enablePlayerMilkMaidConversion", 1', helper)
        self.assertIn('playerMilkMaidConversionChance", 100', helper)
        self.assertIn('chance < 100 && Utility.RandomInt(1, 100) > chance', helper)
        self.assertIn('milkController.PlayerCantBeMilkmaid', helper)
        self.assertIn('CreateMilkMaidMilkDrink', helper)
        self.assertIn('drinkKind == 2', helper)

        native = conversion.split('Function HandleBreastfeedingCompleted(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('milkDrinkRoute = semanticIntent == "CreateMilkMaidMilkDrink"', native)
        self.assertIn('actionRoute || milkDrinkRoute', native)
        self.assertIn('MMEExtensions.PlayerDrink.SuppressForm', native)
        self.assertIn('candidate.EquipItem(lactacid, False, True)', native)

        self.assertIn('Bool Property PlayerCantBeMilkmaid Auto', sdk)
        self.assertIn('Milk Can Create Player Milk Maid', mcm)
        self.assertIn('Milk Maid Conversion Chance', mcm)
        self.assertIn('playerMilkMaidConversionMigration121', mcm)
        self.assertIn('SetSliderDialogDefaultValue(100.0)', mcm)
        self.assertIn('SetSliderDialogRange(0.0, 100.0)', mcm)
        self.assertIn('SetSliderDialogInterval(5.0)', mcm)

    def test_original_mme_sexlab_dialogue_is_observed_without_info_override(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        ending = service.split('Event OnNewMilkMaidSexLabEnding(', 1)[1].split('EndEvent', 1)[0]
        self.assertIn('positions[0]', ending)
        self.assertIn('positions[1]', ending)
        self.assertIn('thread.Animation == straightAnimation', ending)
        self.assertIn('thread.Animation == lesbianAnimation', ending)
        self.assertNotIn('thread.HasTag("Breastfeeding")', ending)
        self.assertIn('CompleteBreastfeedingDrink(completedSource, completedDrinker, "SexLab", threadID, completionIntent)', ending)
        self.assertEqual(service.count('CompleteBreastfeedingDrink(milkSource, drinker, "OStim"'), 2)

    def test_new_milk_maid_sexlab_intent_is_bound_to_the_dedicated_threads_controller(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        dialogue = (ROOT / 'Source/Scripts/MMENewMilkMaid.psc').read_text()
        ending = service.split('Event OnNewMilkMaidSexLabEnding(', 1)[1].split('EndEvent', 1)[0]
        claim = service.split('Bool Function ClaimMMENewMilkMaidSexLabStartup(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('service.ClaimMMENewMilkMaidSexLabStartup(milkSource, candidate)', dialogue)
        self.assertIn('GetActorController(milkSource)', claim)
        self.assertIn('ActiveSexLabIntentThreadID = threadID', claim)
        self.assertIn('ActiveSexLabIntentThreadID == threadID', ending)
        self.assertNotIn('ActiveSexLabIntentThreadID < 0', ending)

    def test_breastfeeding_scene_start_equip_remains_suppressed(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        tracker = (ROOT / 'Source/Scripts/MMEDrinkTracker.psc').read_text()
        suppression = service.split('Bool Function ShouldSuppressBreastfeedingDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('thread.HasTag("Breastfeeding")', suppression)
        self.assertIn('GetbyRegistrar("zjBreastFeeding")', suppression)
        self.assertIn('GetbyRegistrar("zjBreastFeedingVar")', suppression)
        self.assertIn('breastfeedingService.ShouldSuppressBreastfeedingDrink(drinker)', tracker)

    def test_breastfeeding_does_not_dispatch_a_cup_idle(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        ending = service.split('Event OnNewMilkMaidSexLabEnding(', 1)[1].split('EndEvent', 1)[0]
        ended = service.split('Event OnSexLabBreastfeedingEnd(', 1)[1].split('EndEvent', 1)[0]
        self.assertIn('StorageUtil.HasFloatValue(completedSource, "MME.MilkMaid.Level")', ending)
        self.assertNotIn('RememberSexLabBreastfeedingAnimation(', ending)
        self.assertNotIn('QueueBreastfeedingDrinkAnimation(', ending)
        self.assertIn('ClearPendingSexLabBreastfeedingAnimation()', ended)
        self.assertNotIn('QueueBreastfeedingDrinkAnimation(', ended)
        self.assertEqual(service.count('QueueBreastfeedingDrinkAnimation(drinker, "OStim"'), 0)

    def test_breastfeeding_animation_compatibility_hooks_are_inert(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        ordinary = (ROOT / 'Source/Scripts/MMEDrinkAnimation.psc').read_text()
        queue = service.split('Function QueueBreastfeedingDrinkAnimation(', 1)[1].split('EndFunction', 1)[0]
        callback = service.split('Event OnBreastfeedingDrinkAnimation(', 1)[1].split('EndEvent', 1)[0]
        self.assertNotIn('ModEvent.', queue)
        self.assertNotIn('MMEMinorAnimations.', queue)
        self.assertNotIn('Utility.Wait', callback)
        self.assertNotIn('MMEMinorAnimations.StartDrink(', callback)
        self.assertNotIn('MMEMinorAnimations.Finish(', callback)
        self.assertNotIn('RegisterForSingleUpdate', callback)
        self.assertIn('MMEMinorAnimations.StartDrink(', ordinary)

    def test_breastfeeding_animation_alarms_are_failure_only(self):
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        alarm_lines = [line.strip() for line in service.splitlines() if 'MMELog.Alarm("[MME Extensions BF Animation]' in line]
        self.assertGreater(len(alarm_lines), 0)
        self.assertTrue(all('FAILURE:' in line for line in alarm_lines))

    def test_new_milkmaid_conversion_is_female_only_in_script_and_dialogue(self):
        source = (ROOT / 'Source/Scripts/MMENewMilkMaid.psc').read_text()
        self.assertIn('If candidateSex != 1', source)
        self.assertNotIn('milkController.MaleMaids', source)
        data = (ROOT / 'MMEAlert.esp').read_bytes()
        self.assertEqual(patch_female_new_milkmaid(data), data)

    def test_non_skyrim_net_startup_is_isolated_and_dialogue_alarm_is_error_only(self):
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        self.assertRegex(controller, r'If Game\.GetModByName\("SkyrimNet\.esp"\) != 255\s+MMEAlertsSkyrimNet\.RegisterPromptDecorator\(\)\s+MMESkyrimNetVoiceControls\.RegisterSelfMilkingAction\(\)\s+EndIf')
        self.assertIn('CheckOpeningDialogueHealth(Game.GetDialogueTarget() as Actor)', controller)
        self.assertIn('ElseIf !milkController.MilkQC.MME_DialogueMilking', controller)
        self.assertIn('MMEExtensionsNative.EvaluateTopicInfo(openingInfo, speaker, Game.GetPlayer())', controller)
        self.assertIn('MMEExtensionsNative.EvaluateTopicInfoConditions(openingInfo, speaker, Game.GetPlayer())', controller)
        self.assertIn('MMEExtensionsNative.DescribeTopicInfoConditions(openingInfo)', controller)
        self.assertIn('If !OpeningDialogueAlarmActive', controller)
        self.assertIn('MMELog.Alarm("[MME Extensions Dialogue] ROUTE CLOG', controller)

    def test_build_carries_optional_skyrim_net_compile_contract(self):
        build = (ROOT / 'build-package.ps1').read_text()
        sdk = (ROOT / 'tools/skyrimnet-sdk/SkyrimNetApi.psc').read_text()
        self.assertIn('$skyrimNetSdkSource', build)
        self.assertIn('tools\\skyrimnet-sdk', build)
        self.assertIn('Scriptname SkyrimNetApi Hidden', sdk)
        self.assertIn('Function RegisterAction(', sdk)
        self.assertIn('Function DirectNarration(', sdk)

    def test_milkmaid_lore_uses_actor_bio_decorator(self):
        bridge = (ROOT / 'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text()
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        build = (ROOT / 'build-package.ps1').read_text()
        prompt = (ROOT / 'SkyrimNetPrompts/0260_mme_extensions_milkmaid.prompt').read_text()
        self.assertIn('RegisterDecorator("mme_milkmaid_prompt_debug"', bridge)
        self.assertIn('RegisterDecorator("mme_recent_milk_drinker"', bridge)
        self.assertIn('Function RecentMilkDrinkerPrompt', bridge)
        self.assertIn('Return "true"', bridge)
        self.assertIn('IsRealMMEMilkmaid(milkMaid)', bridge)
        self.assertNotIn('AddWorldKnowledge', bridge)
        self.assertNotIn('MilkmaidWorldKnowledge', controller)
        self.assertIn('cow milk is considered barbaric', prompt)
        self.assertIn('common staple drink', prompt)
        self.assertIn('exotic aphrodisiac properties', prompt)
        self.assertIn('mme_recent_milk_drinker(actorUUID)', prompt)
        self.assertIn('trap unsuspecting adult women', prompt)
        self.assertIn('sublime ecstasy', prompt)
        self.assertIn('socially valued backbone', prompt)
        self.assertIn('Lactacid sold by alchemists', prompt)
        self.assertRegex(mcm, r'Return 14[2-9]|Return 1[5-9][0-9]')
        self.assertIn('0260_mme_extensions_milkmaid.prompt', build)

    def test_every_service_routes_through_completion_bus(self):
        for action in TARGETS.values():
            with self.subTest(action=action):
                start = SOURCE.index('Function Fragment_' + action + '(')
                body = SOURCE[start:SOURCE.index('EndFunction', start)]
                self.assertIn('CompleteVendorService(akSpeakerRef,', body)
                self.assertIn('Try' + action + '(', body)

    def test_info_end_only_observes_and_clears_transient_result(self):
        start = SOURCE.index('Function Fragment_ServiceCompleted(')
        body = SOURCE[start:SOURCE.index('EndFunction', start)]
        self.assertIn('service.ObserveVendorServiceInfoEnd', body)
        self.assertIn('serviceSucceeded = False', body)
        self.assertNotIn('PlayIdle', body)
        self.assertNotIn('Utility.Wait', body)

    def test_persistent_bus_starts_vendor_give_early_with_menu_close_fallback(self):
        bus = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        self.assertIn('RegisterForMenu("Dialogue Menu")', bus)
        self.assertIn('Event OnMenuClose(String menuName)', bus)
        self.assertIn('MMEMinorAnimations.StartGive(vendor, "VendorService.Give", True,', bus)
        self.assertIn('MMEMinorAnimations.Complete(vendor, "VendorService.Give"', bus)
        self.assertIn('MMEMinorAnimations.PlayGive(vendor, 3.0,', bus)
        self.assertIn('MMEMinorAnimations.Cancel(vendor, "MinorAnimation.Give"', bus)
        self.assertNotIn('vendor.PlayIdle', bus)
        self.assertNotIn('vendor.SetDontMove', bus)
        self.assertIn('"enablePapyrusTrace"', bus)
        self.assertIn('"enableVendorAnimationTrace"', bus)

    def test_minor_animation_service_owns_vanilla_idles_and_safety(self):
        minor = (ROOT / 'Source/Scripts/MMEMinorAnimations.psc').read_text()
        self.assertIn('0x0B5E20, "Skyrim.esm"', minor)
        self.assertIn('0x0FD68B, "Skyrim.esm"', minor)
        self.assertIn('0x10D9EE, "Skyrim.esm"', minor)
        self.assertIn('MMEAnimationSafety.GetStartBlockReason', minor)
        self.assertIn('MMEAnimationSafety.GetResetBlockReason', minor)
        self.assertIn('MMEAnimationSafety.TryAcquire', minor)
        self.assertIn('target.SetDontMove(True)', minor)
        self.assertIn('target.SetDontMove(False)', minor)
        self.assertIn('target.EvaluatePackage()', minor)
        self.assertIn('Float duration = 3.0', minor)
        start_idle = minor.split('Bool Function StartIdle(', 1)[1].split('EndFunction', 1)[0]
        self.assertLess(start_idle.index('target.SetDontMove(True)'), start_idle.index('target.EvaluatePackage()'))
        self.assertLess(start_idle.index('target.EvaluatePackage()'), start_idle.index('target.PlayIdle(animationIdle)'))
        release = minor.split('Function ReleaseMovement(', 1)[1].split('EndFunction', 1)[0]
        self.assertLess(release.index('target.SetDontMove(False)'), release.index('target.EvaluatePackage()'))
        self.assertIn('MMELog.MasterDiagnostic', start_idle)
        self.assertIn('MMELog.MasterDiagnostic', release)

    def test_native_load_rearms_arousal_polling(self):
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        lifecycle = controller.split('Event OnNativeLifecycle(', 1)[1].split('EndEvent', 1)[0]
        load_branch = lifecycle.split('If reason == "load"', 2)[2].split('EndIf', 1)[0]
        self.assertIn('UpdatePolling()', load_branch)
        self.assertIn('real-time polling rebuilt after load', load_branch)
        self.assertIn('MMEArousalEffects.IsEnabled() && NextArousalEffectUpdate <= 0.0', load_branch)
        self.assertIn('MMELog.Alarm', load_branch)

    def test_drink_adapter_uses_minor_animation_service(self):
        drink = (ROOT / 'Source/Scripts/MMEDrinkAnimation.psc').read_text()
        self.assertIn('MMEMinorAnimations.StartDrink', drink)
        self.assertIn('MMEMinorAnimations.Finish', drink)
        self.assertIn('MMEMinorAnimations.Complete', drink)
        self.assertNotIn('MMEReactionAnimation.', drink)

    def test_milk_dialogue_queues_give_before_extension_effects(self):
        dialogue = (ROOT / 'Source/Scripts/MMENPCDialog.psc').read_text()
        self.assertIn('TestDialogueTarget(target, True)', dialogue)
        self.assertIn('Bool dialogueRequest = False', dialogue)
        self.assertIn('MMEDebug.QueueDialogueMilkAnimations(giver, target)', dialogue)
        branch = dialogue.rsplit('If dialogueRequest', 1)[1].split('Else', 1)[0]
        self.assertLess(branch.index('MMEDebug.QueueDialogueMilkAnimations'), branch.index('ApplyExtensionEffects'))
        alarm_lines = [line.strip() for line in dialogue.splitlines() if 'MMELog.Alarm' in line]
        self.assertGreaterEqual(len(alarm_lines), 1)
        for line in alarm_lines:
            self.assertIn('FAILURE:', line)

    def test_dialogue_receiver_drinks_before_native_consumption(self):
        dialogue = (ROOT / 'Source/Scripts/MMENPCDialog.psc').read_text()
        transaction = dialogue.split('Bool Function ProcessNativeConsumption(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('TraceDialogueTiming("04A receiver Drink dispatch"', transaction)
        self.assertIn('receiverDrinkStarted = StartDrinkAnimation(target, selectedItem, diagnostic)', transaction)
        self.assertIn('FinishDrinkAnimation(target, receiverDrinkStarted, diagnostic)', transaction)
        self.assertLess(transaction.index('StartDrinkAnimation(target, selectedItem'), transaction.index('target.EquipItem(selectedItem'))
        self.assertLess(transaction.index('FinishDrinkAnimation(target, receiverDrinkStarted'), transaction.index('target.EquipItem(selectedItem'))

    def test_milk_dialogue_timing_trace_is_opt_in_and_staged(self):
        dialogue = (ROOT / 'Source/Scripts/MMENPCDialog.psc').read_text()
        bus = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        self.assertIn('Function Fragment_TimingBegin(ObjectReference akSpeakerRef)', dialogue)
        self.assertIn('INFO OnBegin (earliest Papyrus signal)', dialogue)
        self.assertIn('"enableMilkDialogueTimingTrace"', dialogue)
        self.assertIn('TraceDialogueTiming("02 INFO OnEnd"', dialogue)
        self.assertIn('TraceDialogueTiming("06 consumption verified"', dialogue)
        self.assertIn('MMEDebug.StartDialogueMilkGiveEarly(player, target)', dialogue)
        self.assertIn('MMEDebug.FinishDialogueMilkGiveEarly(Game.GetPlayer(), target)', dialogue)
        self.assertIn('TraceDialogueTiming("08 early Give dispatch"', bus)
        self.assertIn('TraceDialogueTiming("09 early Give PlayIdle accepted"', bus)
        self.assertIn('TraceDialogueTiming("07 Give queued"', bus)
        self.assertIn('TraceDialogueTiming("09 Give PlayIdle accepted"', bus)
        self.assertIn('milkDialogueTimingTraceOption = AddToggleOption("Milk Dialogue Timing"', mcm)
        self.assertGreater(mcm.index('milkDialogueTimingTraceOption = AddToggleOption'), mcm.index('vendorAnimationTraceOption = AddToggleOption'))

    def test_persistent_service_starts_give_early_and_retains_close_fallback(self):
        bus = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        self.assertIn('Bool Function StartDialogueMilkGiveEarly(Actor giver, Actor drinker) Global', bus)
        self.assertIn('Return service.StartDialogueMilkGiveEarlyInternal(giver, drinker)', bus)
        self.assertIn('Bool Function FinishDialogueMilkGiveEarly(Actor giver, Actor drinker) Global', bus)
        self.assertIn('ActiveDialogueMilkGiver == giver && ActiveDialogueMilkDrinker == drinker && ActiveDialogueMilkGiveStarted', bus)
        self.assertIn('early Give claimed by successful transaction', bus)
        self.assertIn('early Give completed at INFO OnEnd', bus)
        self.assertIn('If DialogueMilkAnimationPending && !VendorAnimationPending', bus)
        self.assertIn('UI.IsMenuOpen("Dialogue Menu")', bus)
        self.assertIn('MMEMinorAnimations.StartGive(giver, "DialogueMilk.Giver", False, False)', bus)
        self.assertNotIn('MMEMinorAnimations.StartDrink(drinker, "DialogueMilk.Drinker", True, False)', bus)
        self.assertEqual(bus.count('Utility.Wait(3.0)'), 1)
        self.assertIn('MMEMinorAnimations.Complete(giver, "DialogueMilk.Giver"', bus)
        self.assertNotIn('MMEMinorAnimations.Complete(drinker, "DialogueMilk.Drinker"', bus)
        self.assertIn('RecoverDialogueMilkAnimationsAfterLoad()', bus)

    def test_dialogue_give_watchdog_is_failure_only_and_reuses_shared_update(self):
        bus = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        self.assertIn('Event OnUpdate()', bus)
        self.assertIn('CheckDialogueMilkAnimationWatchdog()', bus)
        self.assertIn('FAILURE: dialogue closed but queued Give was never dispatched', bus)
        self.assertNotIn('RegisterForSingleUpdate(', bus)

    def test_minor_animation_smoke_alarms_are_failure_only(self):
        minor = (ROOT / 'Source/Scripts/MMEMinorAnimations.psc').read_text()
        alarm_lines = [line.strip() for line in minor.splitlines() if 'MMELog.Alarm' in line]
        self.assertGreaterEqual(len(alarm_lines), 2)
        for line in alarm_lines:
            self.assertIn('FAILURE:', line)

    def test_packaged_plugin_has_all_end_bindings(self):
        data = (ROOT / 'MMEAlert.esp').read_bytes()
        self.assertEqual(patch_plugin(data), data)
        self.assertEqual(patch_milk_timing_fragment(data), data)
        self.assertEqual(patch_give_milk_inventory_conditions(data), data)
        self.assertEqual(patch_universal_give_milk_dialogue(data), data)
        self.assertEqual(patch_give_milk_previous_dialog(data), data)
        self.assertEqual(patch_separate_give_milk_topic(data), data)

    def test_give_milk_info_has_no_pre_papyrus_conditions(self):
        data = (ROOT / 'MMEAlert.esp').read_bytes()
        self.assertEqual(patch_give_milk_inventory_conditions(data), data)
        self.assertEqual(patch_universal_give_milk_dialogue(data), data)
        self.assertEqual(patch_give_milk_previous_dialog(data), data)
        self.assertEqual(patch_separate_give_milk_topic(data), data)

    def test_give_milk_retains_ordinary_selector_and_has_default_on_easy_mode(self):
        dialogue = (ROOT / 'Source/Scripts/MMENPCDialog.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        selector = dialogue.split('Form Function FindFirstSupportedMilk(', 1)[1].split('EndFunction', 1)[0]
        self.assertNotIn('MME_Util_Potions', selector)
        self.assertIn('enableGiveMilkEasyMode", 1', dialogue)
        self.assertIn('Game.GetFormFromFile(0x003534, "HearthFires.esm")', dialogue)
        self.assertIn('Easy Mode temporary Jug', dialogue)
        import re
        self.assertGreaterEqual(int(re.search(r'Int Function GetVersion\(\)\s+Return (\d+)', mcm, re.I).group(1)), 125)
        self.assertIn('AddHeaderOption("Easy Mode")', mcm)
        self.assertIn('AddToggleOption("Free Jug for Give Milk"', mcm)
        self.assertIn('JsonUtil.SetIntValue(SettingsFile, "enableGiveMilkEasyMode", 1)', mcm)

    def test_universal_adult_non_milkmaid_route_is_isolated_and_configurable(self):
        dialogue = (ROOT / 'Source/Scripts/MMENPCDialog.psc').read_text()
        universal = (ROOT / 'Source/Scripts/MMENPCDrinkDialogue.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        config = (ROOT / 'SKSE/Plugins/StorageUtilData/MMEAlerts/NonMilkmaidDrinkNotifications.json').read_text()
        self.assertIn('MMENPCDrinkDialogue.IsEligible', dialogue)
        self.assertIn('target.IsChild()', universal)
        self.assertIn('ActorTypeNPC', universal)
        self.assertIn('enableNonMilkmaidMaleDrinking', universal)
        self.assertIn('enableNonMilkmaidFemaleDrinking', universal)
        self.assertNotIn('MME_Storage', universal)
        self.assertNotIn('MMEMilkBoost', universal)
        self.assertNotIn('SkyrimNetApi', universal)
        self.assertIn('ApplyArousalAmountForActor', universal)
        self.assertIn('arousalSent', universal)
        self.assertIn('JsonUtil.PathStringElements(configFile, pool)', universal)
        self.assertIn('11D non-Milkmaid reaction sound returned', universal)
        self.assertIn('11F non-Milkmaid notification complete', universal)
        self.assertIn('11E6 HUD notification returned', universal)
        renderer = universal.split('String Function RenderToken(', 1)[1].split('EndFunction', 1)[0]
        self.assertNotIn('While', renderer)
        self.assertIn('If tokenIndex < 0', renderer)
        for pool in ('male_generic', 'female_generic', 'male_aroused', 'female_aroused', 'female_milk', 'female_milk_arousal'):
            self.assertIn('"' + pool + '"', config)
        self.assertNotIn('{Actor}', config)
        self.assertNotIn('{Milk}', config)
        pools = json.loads(config)
        ordinary_pools = {'male_generic', 'female_generic', 'male_aroused', 'female_aroused', 'female_milk', 'female_milk_arousal'}
        self.assertTrue(ordinary_pools.issubset(set(pools)))
        for pool, messages in pools.items():
            with self.subTest(pool=pool):
                self.assertEqual(len(messages), 6)
        self.assertIn('Utility.RandomInt(0, entries.Length - 1)', universal)
        self.assertIn('11E0A notification JSON validation', universal)
        self.assertIn('11E0C notification JSON entry selected', universal)
        self.assertIn('AddHeaderOption("Non-Milkmaid Drinking")', mcm)
        self.assertIn('universalNPCDrinkMigration115', mcm)

    def test_global_npc_drink_phase_two_is_universal_and_keeps_milkmaid_effects_isolated(self):
        tracker = (ROOT / 'Source/Scripts/MMEDrinkTracker.psc').read_text()
        diagnostics = (ROOT / 'Source/Scripts/MMEDiagnostics.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        native_handler = tracker.split('Function HandleNativeNPCDrink(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('drinker.IsChild()', native_handler)
        self.assertIn('ActorTypeNPC', native_handler)
        self.assertIn('enableNonMilkmaidMaleDrinking', native_handler)
        self.assertIn('enableNonMilkmaidFemaleDrinking', native_handler)
        self.assertIn('MMENPCDrinkDialogue.ApplyPostDrink', native_handler)
        self.assertIn('If !establishedMilkmaid', native_handler)
        self.assertEqual(native_handler.count('MMEMilkBoost.ApplyMilkDrinkBonusForActor'), 1)
        self.assertLess(native_handler.index('Return\n    EndIf\n\n    ; Established Milkmaids'), native_handler.index('MMEMilkBoost.ApplyMilkDrinkBonusForActor'))
        self.assertIn('dialogue duplicate suppressed', native_handler)
        self.assertIn('native duplicate suppressed', native_handler)
        self.assertIn('MMEExtensions.NPCDrink.LastStage', native_handler)
        self.assertIn('RunGlobalNPCDrinkTest', diagnostics)
        self.assertIn('Test Global NPC Milk Drink', mcm)
        self.assertIn('simulated post-consumption event', tracker)

    def test_global_npc_drink_phase_three_reuses_json_and_targets_skyrim_net_once(self):
        tracker = (ROOT / 'Source/Scripts/MMEDrinkTracker.psc').read_text()
        dialogue = (ROOT / 'Source/Scripts/MMENPCDialog.psc').read_text()
        bridge = (ROOT / 'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        native_handler = tracker.split('Function HandleNativeNPCDrink(', 1)[1].split('EndFunction', 1)[0]
        narrator = bridge.split('Function NarrateNPCMilkDrink(', 1)[1].split('EndFunction', 1)[0]
        lactacid_guard = native_handler.split('If drinkKind == 2 && !establishedMilkmaid', 1)[1].split('EndIf', 1)[0]
        self.assertIn('MME Lactacid conversion owned', lactacid_guard)
        self.assertNotIn('NarrateNPCMilkDrink', lactacid_guard)
        self.assertEqual(native_handler.count('MMEAlertsSkyrimNet.NarrateNPCMilkDrink'), 3)
        self.assertIn('NarrateNPCMilkDrink(drinker, False, genericReaction, diagnosticTest, establishedMilkmaid)', native_handler)
        self.assertIn('NarrateNPCMilkDrink(drinker, False, ordinaryReaction, diagnosticTest, False)', native_handler)
        self.assertIn('NarrateNPCMilkDrink(drinker, False, renderedReaction, diagnosticTest, True)', native_handler)
        self.assertLess(native_handler.index('03 COMPLETE | ordinary adult'), native_handler.index('NarrateNPCMilkDrink(drinker, False, ordinaryReaction'))
        self.assertIn('NarrateNPCMilkDrink(target, dialogueRequest, renderedReaction, False, establishedMilkmaid)', dialogue)
        self.assertIn('Bool diagnosticTest = False', bridge)
        self.assertIn('Bool establishedMilkmaid = False', bridge)
        self.assertIn('ResolveActorName(drinker, "The drinker")', narrator)
        self.assertIn('diagnosticTest ||', narrator)
        self.assertIn('If !diagnosticTest && last >= 0.0', narrator)
        self.assertIn('If !diagnosticTest\n            JsonUtil.SetFloatValue', narrator)
        self.assertEqual(narrator.count('SkyrimNetApi.DirectNarration('), 1)
        self.assertIn('one short, exaggerated, silly, and suggestive reaction', narrator)
        self.assertIn('playful milk innuendo', narrator)
        self.assertIn('likely to make the player chuckle', narrator)
        self.assertIn('like an animated comedy slipping a joke past the younger audience', narrator)
        self.assertIn('do not merely repeat the situation, become graphically explicit', narrator)
        self.assertIn('Prioritize " + actorName + " as the speaker', narrator)
        self.assertIn('is an established Milk Maid', narrator)
        self.assertIn('If !establishedMilkmaid', narrator)
        self.assertIn('is not a Milk Maid', narrator)
        self.assertIn('did not add breast milk, breast fullness, breast weight, swelling, growth, leaking, or lactation', narrator)
        self.assertIn('Do not imply or invent any of those effects.', narrator)
        self.assertIn('04 SKYRIM.NET DISPATCH', narrator)
        self.assertIn('05 SKYRIM.NET ACCEPTED', narrator)
        self.assertIn('Give Milk dialogue or globally detected adult NPC milk drinking', mcm)

    def test_opening_does_not_apply_or_gesture(self):
        body = SOURCE.split('Function Fragment_RefreshBlacksmithArmorState(', 1)[1].split('EndFunction', 1)[0]
        self.assertNotIn('PlayIdle', body)
        self.assertNotIn('TryApplyReverseLeveling', body)
        self.assertEqual(body.count('Parent.Fragment_00(akSpeakerRef)'), 1)

    def test_bound_milkmaid_thoughts_are_optional_uniform_and_targeted(self):
        armor = (ROOT / 'Source/Scripts/MMEArmorScript.psc').read_text()
        thoughts = (ROOT / 'Source/Scripts/MMEThoughts.psc').read_text()
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        bridge = (ROOT / 'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        pools = json.loads((ROOT / 'SKSE/Plugins/StorageUtilData/MMEAlerts/Thoughts.json').read_text())
        self.assertIn('Keyword.GetKeyword("zad_DeviousHeavyBondage")', armor)
        self.assertIn('heavyBondage != None && target.WornHasKeyword(heavyBondage)', armor)
        self.assertIn('CountValidBoundCandidates', thoughts)
        self.assertIn('SelectRandomBoundCandidate', thoughts)
        self.assertIn('Utility.RandomInt(0, validCount - 1)', thoughts)
        self.assertIn('candidate.WornHasKeyword(heavyBondage)', thoughts)
        bound_validator = thoughts.split('Bool Function IsValidBoundCandidate(', 1)[1].split('EndFunction', 1)[0]
        self.assertNotIn('getMilkCurrent', bound_validator)
        self.assertIn('candidate.WornHasKeyword(heavyBondage)', bound_validator)
        self.assertIn('PathStringElements("/MMEAlerts/Thoughts", "." + poolName)', thoughts)
        self.assertEqual(len(pools['armsBound']), 5)
        self.assertTrue(all('{actor}' in line for line in pools['armsBound']))
        self.assertIn('boundMilkMaidThoughtsInterval", 24.0', controller)
        self.assertIn('boundMilkMaidThoughtsRandomness", 12.0', controller)
        self.assertIn('CalculateNextBoundInterval(baseInterval, randomness)', controller)
        self.assertIn('boundMilkMaidThoughtsChance", 100', thoughts)
        self.assertIn('NextBoundThoughtGameTime', controller)
        narrator = bridge.split('Function NarrateBoundMilkMaidThought(', 1)[1].split('EndFunction', 1)[0]
        self.assertEqual(narrator.count('SkyrimNetApi.DirectNarration('), 1)
        self.assertIn('enableBoundMilkMaidThoughtNarration", 1', narrator)
        self.assertIn('boundMilkMaidThoughtNarrationChance", 100', narrator)
        self.assertIn('Utility.RandomInt(1, 100)', narrator)
        self.assertIn('DirectNarration(content, None, milkMaid)', narrator)
        self.assertIn('boundMilkMaidThoughtsMigration122', mcm)
        self.assertIn('boundMilkMaidThoughtsChanceMigration123', mcm)
        self.assertIn('boundMilkMaidThoughtNarrationMigration124', mcm)
        self.assertIn('boundMilkMaidThoughtSoundsMigration125', mcm)
        self.assertIn('Bound Milk Maid Thoughts', mcm)
        self.assertIn('Skyrim.Net Bound Narration', mcm)
        self.assertIn('Bound Narration Chance', mcm)
        self.assertIn('Devious Restraint Moans', mcm)
        self.assertIn('enableBoundMilkMaidThoughtSounds", 1', thoughts)
        bound_reaction = thoughts.split('Function PlayBoundThoughtReaction(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('enableReactionSounds", 1', bound_reaction)
        self.assertIn('enableBoundMilkMaidThoughtSounds", 1', bound_reaction)
        self.assertIn('MMEReactionSounds.Resolve(selectedActor, 0x000856)', bound_reaction)
        self.assertIn('reactionSoundVolume", 100.0', bound_reaction)
        self.assertIn('SetSliderDialogDefaultValue(24.0)', mcm)
        self.assertIn('SetSliderDialogDefaultValue(12.0)', mcm)
        self.assertIn('SetSliderDialogRange(1.0, 48.0)', mcm)
        self.assertIn('SetSliderDialogDefaultValue(100.0)', mcm)
        self.assertIn('SetSliderDialogInterval(5.0)', mcm)
        self.assertIn('[MME Bound Thoughts] narration dispatch', bridge)
        self.assertIn('MMEThoughts.TraceBound("timer due")', controller)

    def test_public_api_is_thin_readable_and_tracks_ostim_lifecycle(self):
        api = (ROOT / 'Source/Scripts/MMEExtensionsAPI.psc').read_text()
        service = (ROOT / 'Source/Scripts/MMEDebug.psc').read_text()
        build = (ROOT / 'build-package.ps1').read_text()
        docs = (ROOT / 'docs/MMEExtensions-Modding-API.md').read_text()

        self.assertIn('Scriptname MMEExtensionsAPI Hidden', api)
        self.assertIn('Int Function GetAPIVersion() Global', api)
        self.assertIn('Return 6', api)
        self.assertIn('Bool Function IsMilkMaid(Actor target) Global', api)
        self.assertIn('Return MMEArmorScript.IsMMEMilkMaid(target)', api)
        self.assertIn('Bool Function StartOStimBreastfeeding(Actor milkSource, Actor drinker) Global', api)
        self.assertIn('MMEOStimBreastfeeding.StartSharedBreastfeeding(milkSource, drinker, "Public API")', api)
        self.assertIn('Function RequestMilkMaidCreation(Actor target) Global', api)
        self.assertIn('MMENewMilkMaid.MakeTargetNewMilkMaid(target)', api)
        self.assertIn('Bool Function TryCreateMilkMaidForcedAnimated(Actor target) Global', api)
        self.assertIn('Return MMENewMilkMaid.TryCreateMilkMaidForcedAnimated(target)', api)
        self.assertNotIn('Utility.Wait', api)
        self.assertNotIn('RegisterForUpdate', api)

        stage_publisher = api.split('Bool Function PublishBreastfeedingStage(', 1)[1].split('EndFunction', 1)[0]
        self.assertLess(stage_publisher.index('PushForm(handle, milkSource)'), stage_publisher.index('PushForm(handle, drinker)'))
        self.assertLess(stage_publisher.index('PushForm(handle, drinker)'), stage_publisher.index('PushString(handle, backend)'))
        self.assertLess(stage_publisher.index('PushString(handle, backend)'), stage_publisher.index('PushInt(handle, requestID)'))
        abort_publisher = api.split('Bool Function PublishBreastfeedingAborted(', 1)[1].split('EndFunction', 1)[0]
        self.assertLess(abort_publisher.index('PushInt(handle, requestID)'), abort_publisher.index('PushString(handle, reason)'))

        for event_name in (
            'MMEExtensions_BreastfeedingRequestAccepted',
            'MMEExtensions_BreastfeedingStarted',
            'MMEExtensions_BreastfeedingCompleted',
            'MMEExtensions_BreastfeedingAborted',
        ):
            self.assertIn(event_name, service + api)
            self.assertIn(event_name, docs)
        self.assertIn('ActiveAPIAcceptedPublished', service)
        self.assertIn('ActiveAPIStartedPublished', service)
        self.assertIn('ActiveAPITerminalPublished', service)
        self.assertIn('EndSession("OStim thread ended normally", completed)', service)
        self.assertIn('EndSession("OStim player thread ended normally", completed)', service)

        self.assertIn('"MMEExtensionsAPI"', build)
        self.assertIn('docs\\MMEExtensions-Modding-API.md', build)
        self.assertIn('A function with **OStim** in its name is OStim-only.', docs)
        self.assertIn('There is no animation-free creation API.', docs)
        self.assertIn('MMEExtensions_MilkmaidCreated', docs)

    def test_dungeon_boss_chests_use_forced_animated_api_once(self):
        native = '\n'.join(path.read_text() for path in sorted((ROOT / 'src').glob('*.cpp')))
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        chest = (ROOT / 'Source/Scripts/MMEDungeonChestConversion.psc').read_text()
        conversion = (ROOT / 'Source/Scripts/MMENewMilkMaid.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()

        self.assertIn('BSTEventSink<RE::TESActivateEvent>', native)
        self.assertIn('IsCuratedDungeonBossChest', native)
        self.assertIn('TreasBanditChestBoss', native)
        self.assertIn('MMEExtensions_DungeonBossChestActivated', native + controller)
        self.assertIn('MMEExtensions.DungeonChest.Resolved.', chest)
        self.assertIn('Utility.RandomInt(1, 100)', chest)
        self.assertIn('TryCreateMilkMaidWithChestContext(conversionTarget, True, resolvedKey, chestKind, chestIdentity)', chest)
        self.assertIn('milkController.AssignSlotMaid(candidate)', conversion)
        self.assertIn('Debug.SendAnimationEvent(target, "ZaZAPCHorFd")', (ROOT / 'Source/Scripts/MMEMilkCurse.psc').read_text())
        self.assertIn('Utility.Wait(10.0)', (ROOT / 'Source/Scripts/MMEMilkCurse.psc').read_text())
        self.assertIn('enableDungeonChestMilkMaid", 1', mcm)
        self.assertIn('dungeonChestMilkMaidChance", 100', mcm)

    def test_regular_chests_and_forced_feedback_are_separate_and_configurable(self):
        native = '\n'.join(path.read_text() for path in sorted((ROOT / 'src').glob('*.cpp')))
        chest = (ROOT / 'Source/Scripts/MMEDungeonChestConversion.psc').read_text()
        new_maid = (ROOT / 'Source/Scripts/MMENewMilkMaid.psc').read_text()
        controller = (ROOT / 'Source/Scripts/MMEAlertsController.psc').read_text()
        skyrimnet = (ROOT / 'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text()
        mcm = (ROOT / 'Source/Scripts/MMEAlertsMCM.psc').read_text()
        messages = json.loads((ROOT / 'SKSE/Plugins/StorageUtilData/MMEAlerts/ForcedMilkMaidConversion.json').read_text())

        self.assertIn('IsCuratedDungeonRegularChest', native)
        self.assertIn('TreasBanditChest', native)
        self.assertIn('MMEExtensions_DungeonRegularChestActivated', native + controller)
        self.assertIn('HandleActivation(targetActor, chestIdentity, False)', controller)
        self.assertIn('regularChestMilkMaidChance", 10', chest + mcm)
        self.assertIn('MMEMilkCurse.ShowStory(candidate)', new_maid)
        self.assertNotIn('Debug.MessageBox(closingStory)', new_maid)
        self.assertNotIn('PickVoice(candidate).Moan', new_maid)
        self.assertIn('MMEReactionSounds.PlayNewMilkMaidMoan(target)', (ROOT / 'Source/Scripts/MMEMilkCurse.psc').read_text())
        self.assertIn('MMEReactionSounds.PlayNewMilkMaidMoan(candidate)', controller)
        self.assertIn('enableNewMilkMaidMoans", 1', mcm)
        self.assertIn('New Milk Maid Moans', mcm)
        reaction_sounds = (ROOT / 'Source/Scripts/MMEReactionSounds.psc').read_text()
        self.assertIn('MMEExtensions.NewMilkMaid.MoanPlayed', reaction_sounds)
        self.assertIn('Resolve(sourceActor, 0x000856)', reaction_sounds)
        self.assertIn('enableReactionSounds", 1', reaction_sounds)
        self.assertIn('enableNewMilkMaidMoans", 1', reaction_sounds)
        self.assertIn('CheckMilkmaidCreation(candidate, "forced animated API", False, False)', new_maid)
        self.assertIn('NarrateForcedMilkMaidConversion(candidate, content)', new_maid)
        normal_narration = skyrimnet.split('Function NarrateMilkmaidCreated(', 1)[1].split('EndFunction', 1)[0]
        forced_narration = skyrimnet.split('Function NarrateForcedMilkMaidConversion(', 1)[1].split('EndFunction', 1)[0]
        narration_routes = json.loads((ROOT / "SKSE/Plugins/StorageUtilData/MMEAlerts/Narration/MilkMaidCreation.json").read_text())["routes"]
        for narration, route_key in ((normal_narration, "narrate_milkmaid_created_1"), (forced_narration, "narrate_forced_milk_maid_conversion_1")):
            wording = narration_routes[route_key]["template"]
            self.assertIn('listener = Game.GetPlayer()', narration)
            self.assertIn('milkMaid == Game.GetPlayer()', narration)
            self.assertIn('own first-person perspective', wording)
            self.assertIn('overwhelmingly pleasurable and wonderful surprise', wording)
            self.assertIn('wonderful sensation coursing through her body', wording)
            self.assertIn('SkyrimNetApi.DirectNarration(', narration)
            self.assertIn('milkMaid, listener)', narration)
            self.assertIn('SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment"', narration)
            self.assertIn('no NPC fallback', narration)
        self.assertIn('OnNewMilkMaidPlayerLine', normal_narration)
        self.assertIn('OnForcedMilkMaidPlayerLine', forced_narration)
        self.assertIn('Function OnNewMilkMaidPlayerLine(String response, Int success)', controller)
        self.assertIn('Function OnForcedMilkMaidPlayerLine(String response, Int success)', controller)
        self.assertIn('Function PlayNewMilkMaidPlayerLine(String response, Int success) Global', skyrimnet)
        self.assertIn('Function PlayForcedMilkMaidPlayerLine(String response, Int success) Global', skyrimnet)
        player_playback = skyrimnet.split('Function PlayMilkMaidPlayerLine(', 1)[1].split('EndFunction', 1)[0]
        self.assertIn('SkyrimNetApi.TriggerPlayerTTS(response)', player_playback)
        self.assertNotIn('DirectNarration', player_playback)
        self.assertIn('do not claim she drank anything', narration_routes['narrate_forced_milk_maid_conversion_1']['template'])
        self.assertEqual(len(messages['conversionMessages']), 5)
        self.assertTrue(messages['openingStory'].startswith('A change courses through your body.'))
        self.assertNotIn('drank', messages['openingStory'].lower())
        self.assertIn('breast-induced orgasm', messages['closingStory'])
        self.assertIn('SetSliderDialogInterval(5.0)', mcm)

    def test_quickstart_separates_dev_inventory(self):
        quick = (ROOT / 'Source/Scripts/MMEAlertsQuickTest.psc').read_text()
        dev = (ROOT / 'Source/Scripts/MMEDevQuickStart.psc').read_text()
        self.assertIn('MMEDevQuickStart.Grant(playerActor)', quick)
        self.assertIn('"/MMEAlerts/QuickStart"', quick)
        self.assertNotIn('    GrantOptionalArmorBonuses(playerActor)', quick)
        self.assertNotIn('    GrantDwarvenDeviousCuirassOnce(playerActor)', quick)
        self.assertNotIn('AddSpell(', dev)
        self.assertEqual(dev.count('GrantItem(target, mora,'), 12)
        self.assertEqual(dev.count('GrantItem(target, tentacle,'), 6)


if __name__ == '__main__':
    unittest.main(verbosity=2)
