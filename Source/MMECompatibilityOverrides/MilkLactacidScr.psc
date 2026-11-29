Scriptname MilkLactacidScr extends activemagiceffect Hidden

; Legacy VMAD/save contract. Always refreshed from the active quest at dose entry.
MilkQUEST Property MilkQ Auto

Event OnEffectStart( Actor akTarget, Actor akCaster )
	MilkQ = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
	Actor PlayerRef = Game.Getplayer()
    If MilkQ == None || akTarget == None
        MMELog.Alarm("[MME Lactacid] dose failed | actor=" + akTarget + " | reason=missing MilkQUEST or target")
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Lactacid] dose entry | actor=" + akTarget + " | already maid=" + (MilkQ.MilkMaid.Find(akTarget) >= 0))
	
	if MilkQ.Plugin_SlSW && akTarget == PlayerREF && !MilkQ.DisableSkoomaLactacid
		akTarget.equipitem(Game.GetFormFromFile(0x57A7A, "Skyrim.esm"),false,true)
	endif
	
	if akTarget.GetLeveledActorBase().GetSex() == 1 || MilkQ.MaleMaids == true
		String MaidName = akTarget.GetLeveledActorBase().getname()
		if MilkQ.MILKmaid.find(akTarget) != -1; || MilkQ.MILKSlave.Find(akTarget) != -1
			if akTarget.HasSpell(MilkQ.MME_Spells_Buffs.GetAt(3) as Spell)\
			|| akTarget.HasSpell(MilkQ.MME_Spells_Buffs.GetAt(4) as Spell)
			
				if akTarget.HasSpell(MilkQ.MME_Spells_Buffs.GetAt(3) as Spell)
					akTarget.RemoveSpell(MilkQ.MME_Spells_Buffs.GetAt(3) as Spell)
				endif
				
				if akTarget.HasSpell(MilkQ.MME_Spells_Buffs.GetAt(4) as Spell)
					akTarget.RemoveSpell( MilkQ.MME_Spells_Buffs.GetAt(4) as Spell )
				endif
				
				Debug.Notification(MilkQ.formatString(JsonUtil.GetStringValue("/MME/Strings", "exhaustiongone"), MaidName))
			endif
			
			MME_Storage.changeLactacidCurrent(akTarget, 1)
			MilkQ.CurrentSize(akTarget)
		elseif !akTarget.IsInCombat() && !akTarget.IsOnMount() && MilkQ.MILKSlave.Find(akTarget) == -1
			int ButtonPressed
			int count = 0
			int C = 0
		
			if akTarget != PlayerREF
				While C+1 < MilkQ.MilkMaid.Length
					C += 1
					If MilkQ.MilkMaid[C] != None
						count += 1
					EndIf
				EndWhile
			EndIf
			
			if akTarget == MilkQ.PlayerREF || count < MilkQ.Milklvl0fix()
				if akTarget != PlayerREF
					ButtonPressed = (MilkQ.MakeMilkMaid).Show()
				EndIf
				
				if akTarget == PlayerREF || ButtonPressed == 0
					;insert quest here
					MilkQ.AssignSlotMaid(akTarget)
					Utility.Wait( 1.0 )
					
					if MilkQ.MILKmaid.find(akTarget) != -1 
						MME_Storage.changeLactacidCurrent(akTarget, 1)
						MilkQ.CurrentSize(akTarget)
					EndIf
				EndIf
			EndIf
			
			If (MilkQ.SexLab.IsValidActor(akTarget))
				If !(akTarget.GetSitState() <= 3 && akTarget.GetSitState() > 0)
					if (akTarget == PlayerREF)
						If MilkQ.MilkStory
							Debug.Messagebox(JsonUtil.GetStringValue("/MME/Strings", "lactacidstory"))
						EndIf
						
						Utility.Wait(1.0)
						
						Game.DisablePlayerControls(1, 1, 0, 0, 1, 1, 0) ;(True,True,False,False,True,True,True,True,0)
						Game.ForceThirdPerson()
						Game.ShakeCamera(none, Utility.RandomFloat(0.5 , 1), 10)
					endif
					
					Debug.SendAnimationEvent(akTarget,"ZaZAPCHorFd")
					akTarget.Setunconscious(true)
					
					MMEExtPlayVoiceSafe(MilkQ, akTarget)
					
					if akTarget == PlayerREF
						MilkQ.SendModEvent("PlayerOrgasmStart")
					endIf
					
					Utility.Wait( 10.0 )
					
					if akTarget == PlayerREF
						MilkQ.SendModEvent("PlayerOrgasmEnd")
					endIf
					
					If MilkQ.MilkStory
						Debug.Messagebox(MilkQ.formatString(JsonUtil.GetStringValue("/MME/Strings", "lactacidorgasm"), MaidName))
					EndIf
					
					Debug.SendAnimationEvent(akTarget,"IdleForceDefaultState")
					akTarget.Setunconscious(false)
                    MMELog.MasterDiagnostic("[MME Lactacid] reaction cleanup | actor=" + akTarget)
					
					if akTarget == PlayerREF && !MilkQ.SexLab.IsActorActive(akTarget)
						Game.EnablePlayerControls() ;(True,True,True,True,True,True,True,True,0)
					endif
				endif
			endif
		endif
	endif
EndEvent
; Presentation failure must never bypass animation/control cleanup or change the dose.
Function MMEExtPlayVoiceSafe(MilkQUEST MilkQ, Actor akTarget)
    If !MMEReactionSounds.Enabled("enableNewMilkMaidMoans")
        MMELog.MasterDiagnostic("[MME Lactacid] conversion voice skipped | reason=" + MMEReactionSounds.MuteReason("enableNewMilkMaidMoans") + " | actor=" + akTarget)
        Return
    EndIf
    If MilkQ.SexLab == None
        MMEExtPlayVoiceFallback(akTarget, "SexLab framework unavailable")
        Return
    EndIf
    sslBaseVoice voice = MilkQ.SexLab.PickVoice(akTarget)
    If voice == None
        MMEExtPlayVoiceFallback(akTarget, "SexLab returned no voice")
        Return
    EndIf
    StorageUtil.UnsetIntValue(akTarget, "MME.Extensions.Lactacid.VoiceFailure")
    voice.Moan(akTarget, Utility.RandomInt(70, 100), False)
    MMELog.MasterDiagnostic("[MME Lactacid] voice dispatched | actor=" + akTarget)
EndFunction

Function MMEExtVoiceFailure(Actor akTarget, String reason)
    If StorageUtil.GetIntValue(akTarget, "MME.Extensions.Lactacid.VoiceFailure", 0) == 0
        StorageUtil.SetIntValue(akTarget, "MME.Extensions.Lactacid.VoiceFailure", 1)
        MMELog.Alarm("[MME Lactacid] play conversion voice failed | actor=" + akTarget + " | reason=" + reason)
    EndIf
EndFunction

Function MMEExtPlayVoiceFallback(Actor akTarget, String reason)
    Int result = MMEReactionSounds.PlayNewMilkMaidMoan(akTarget)
    MMELog.MasterDiagnostic("[MME Lactacid] conversion voice fallback | actor=" + akTarget + " | reason=" + reason + " | result=" + result + " | zero=disabled or already played")
    If result < 0
        MMEExtVoiceFailure(akTarget, "shared conversion sound fallback unavailable")
    Else
        StorageUtil.UnsetIntValue(akTarget, "MME.Extensions.Lactacid.VoiceFailure")
    EndIf
EndFunction
