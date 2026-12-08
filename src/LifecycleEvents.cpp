#include "LifecycleEvents.h"

#include "DungeonChestEvents.h"
#include "MimicSafety.h"
#include "MovementSoundPlayback.h"
#include "SocialVenues.h"

#include <cstdint>
#include <unordered_map>

namespace MME::LifecycleEvents {
namespace {
    // ------------------------------------------------------------------------
    // Native/Papyrus boundary contracts
    // ------------------------------------------------------------------------
    // The DLL observes engine events and publishes load-order-independent form
    // identity (source filename + local FormID). Gameplay decisions stay in
    // Papyrus. These event names are therefore a stable cross-language API.
    constexpr auto kLifecycleEvent = "MMEExtensions_Lifecycle";
    constexpr auto kMMEEffectEvent = "MMEExtensions_MMEEffectApplied";
    constexpr auto kMMEEffectRemovedEvent = "MMEExtensions_MMEEffectRemoved";
    constexpr auto kPotionEvent = "MMEExtensions_PotionConsumed";
    constexpr auto kArmorEvent = "MMEExtensions_ArmorEquipped";
    constexpr auto kArmorUnequippedEvent = "MMEExtensions_ArmorUnequipped";

    void SendLifecycleEvent(const char* reason)
    {
        auto* source = SKSE::GetModCallbackEventSource();
        if (!source) {
            SPDLOG_ERROR("Mod callback source unavailable for {}", reason);
            return;
        }

        SKSE::ModCallbackEvent event{
            RE::BSFixedString(kLifecycleEvent),
            RE::BSFixedString(reason),
            0.0F,
            RE::PlayerCharacter::GetSingleton()
        };
        source->SendEvent(&event);
        SPDLOG_INFO("Lifecycle event sent: {}", reason);
    }

    void SendMMEEffectEvent(RE::TESObjectREFR* target, RE::TESForm* effect)
    {
        auto* source = SKSE::GetModCallbackEventSource();
        if (!source || !target || !effect) {
            return;
        }

        SKSE::ModCallbackEvent event{
            RE::BSFixedString(kMMEEffectEvent),
            RE::BSFixedString("MilkModNEW.esp"),
            static_cast<float>(effect->GetLocalFormID()),
            target
        };
        source->SendEvent(&event);
        SPDLOG_INFO("MME magic effect sent: target {:08X}, effect {:06X}", target->GetFormID(), effect->GetLocalFormID());
    }

    void SendMMEEffectRemovedEvent(RE::TESObjectREFR* target, RE::TESForm* effect)
    {
        auto* source = SKSE::GetModCallbackEventSource();
        if (!source || !target || !effect) {
            return;
        }

        SKSE::ModCallbackEvent event{
            RE::BSFixedString(kMMEEffectRemovedEvent),
            RE::BSFixedString("MilkModNEW.esp"),
            static_cast<float>(effect->GetLocalFormID()),
            target
        };
        source->SendEvent(&event);
        SPDLOG_INFO("MME magic effect removed: target {:08X}, effect {:06X}", target->GetFormID(), effect->GetLocalFormID());
    }

    std::uint64_t ActiveEffectKey(RE::TESObjectREFR* target, std::uint16_t uniqueID)
    {
        return (static_cast<std::uint64_t>(target->GetFormID()) << 16) | uniqueID;
    }

    std::unordered_map<std::uint64_t, RE::FormID> g_mmeActiveEffects;
    std::unordered_map<RE::FormID, RE::FormID> g_pendingMMEEffects;

    // MagicEffectApply identifies the base MGEF; ActiveEffectApplyRemove supplies
    // the unique runtime instance. Pairing both lets removal events name the exact
    // MME effect without unsafe VR ActiveEffect-list traversal.

    void SendPotionEvent(RE::Actor* actor, RE::TESForm* potion)
    {
        auto* source = SKSE::GetModCallbackEventSource();
        auto* sourceFile = potion ? potion->GetFile(0) : nullptr;
        if (!source || !actor || !potion || !sourceFile) {
            return;
        }
        // Source filename + local ID survives arbitrary load order and is safely
        // reconstructed with Game.GetFormFromFile on the Papyrus side.
        SKSE::ModCallbackEvent event{
            RE::BSFixedString(kPotionEvent),
            RE::BSFixedString(sourceFile->GetFilename()),
            static_cast<float>(potion->GetLocalFormID()),
            actor
        };
        source->SendEvent(&event);
        SPDLOG_INFO("potion equip sent: actor {:08X}, {}:{:06X}", actor->GetFormID(), sourceFile->GetFilename(), potion->GetLocalFormID());
    }

    void SendArmorEvent(RE::Actor* actor, RE::TESForm* armor, bool equipped)
    {
        auto* source = SKSE::GetModCallbackEventSource();
        auto* sourceFile = armor ? armor->GetFile(0) : nullptr;
        if (!source || !actor || !armor || !sourceFile) {
            return;
        }
        SKSE::ModCallbackEvent event{
            RE::BSFixedString(equipped ? kArmorEvent : kArmorUnequippedEvent),
            RE::BSFixedString(sourceFile->GetFilename()),
            static_cast<float>(armor->GetLocalFormID()),
            actor
        };
        source->SendEvent(&event);
        SPDLOG_INFO("armor {} sent: actor {:08X}, {}:{:06X}", equipped ? "equip" : "unequip", actor->GetFormID(), sourceFile->GetFilename(), armor->GetLocalFormID());
    }

    class LifecycleEventSink final :
        public RE::BSTEventSink<RE::TESWaitStopEvent>,
        public RE::BSTEventSink<RE::TESSleepStopEvent>,
        public RE::BSTEventSink<RE::TESActorLocationChangeEvent>,
        public RE::BSTEventSink<RE::TESLoadGameEvent>,
        public RE::BSTEventSink<RE::TESMagicEffectApplyEvent>,
        public RE::BSTEventSink<RE::TESActiveEffectApplyRemoveEvent>,
        public RE::BSTEventSink<RE::TESEquipEvent>,
        public RE::BSTEventSink<RE::TESActivateEvent>,
        public RE::BSTEventSink<RE::MenuOpenCloseEvent>
    {
    public:
        static LifecycleEventSink* GetSingleton()
        {
            static LifecycleEventSink singleton;
            return std::addressof(singleton);
        }

        void Register()
        {
            // One singleton observes all engine sources. The sink never performs
            // gameplay or calls Papyrus directly; it only emits ModCallbackEvents.
            auto* holder = RE::ScriptEventSourceHolder::GetSingleton();
            holder->AddEventSink<RE::TESCellFullyLoadedEvent>(MME::MimicSafety::CellSink::Get());
            holder->AddEventSink<RE::TESWaitStopEvent>(this);
            holder->AddEventSink<RE::TESSleepStopEvent>(this);
            holder->AddEventSink<RE::TESActorLocationChangeEvent>(this);
            holder->AddEventSink<RE::TESLoadGameEvent>(this);
            holder->AddEventSink<RE::TESMagicEffectApplyEvent>(this);
            holder->AddEventSink<RE::TESActiveEffectApplyRemoveEvent>(this);
            holder->AddEventSink<RE::TESEquipEvent>(this);
            holder->AddEventSink<RE::TESActivateEvent>(this);
            RE::UI::GetSingleton()->AddEventSink<RE::MenuOpenCloseEvent>(this);
            SPDLOG_INFO("Lifecycle event sinks registered");
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESWaitStopEvent*, RE::BSTEventSource<RE::TESWaitStopEvent>*) override
        {
            SendLifecycleEvent("wait");
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESSleepStopEvent*, RE::BSTEventSource<RE::TESSleepStopEvent>*) override
        {
            SendLifecycleEvent("sleep");
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESActorLocationChangeEvent* event,
            RE::BSTEventSource<RE::TESActorLocationChangeEvent>*) override
        {
            if (event && event->actor.get() == RE::PlayerCharacter::GetSingleton() && event->oldLoc != event->newLoc) {
                MME::SocialVenues::PublishLocationChange(event->oldLoc, event->newLoc);
                SendLifecycleEvent("location");
            }
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESLoadGameEvent*, RE::BSTEventSource<RE::TESLoadGameEvent>*) override
        {
            // Runtime ActiveEffect unique IDs do not survive load. Clear both
            // pairing maps before asking Papyrus to rebuild controller state.
            g_mmeActiveEffects.clear();
            g_pendingMMEEffects.clear();
            SendLifecycleEvent("load");
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESMagicEffectApplyEvent* event,
            RE::BSTEventSource<RE::TESMagicEffectApplyEvent>*) override
        {
            if (!event || !event->target) {
                return RE::BSEventNotifyControl::kContinue;
            }

            // Publish immediately and cache per actor. The following active-effect
            // event may need this base form, especially on VR.
            auto* effect = RE::TESForm::LookupByID(event->magicEffect);
            auto* sourceFile = effect ? effect->GetFile(0) : nullptr;
            if (sourceFile && _stricmp(sourceFile->GetFilename().data(), "MilkModNEW.esp") == 0) {
                g_pendingMMEEffects[event->target->GetFormID()] = effect->GetFormID();
                SendMMEEffectEvent(event->target.get(), effect);
            }
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESActiveEffectApplyRemoveEvent* event,
            RE::BSTEventSource<RE::TESActiveEffectApplyRemoveEvent>*) override
        {
            if (!event || !event->target) {
                return RE::BSEventNotifyControl::kContinue;
            }

            const auto key = ActiveEffectKey(event->target.get(), event->activeEffectUniqueID);
            if (event->isApplied) {
                bool tracked = false;
                // CommonLibSSE-NG documents active-effect traversal as unsafe
                // on VR. TESMagicEffectApplyEvent has already published and
                // cached the exact MME effect, so VR pairs that cache with this
                // unique active-effect ID instead of touching the incompatible
                // ActiveEffect list layout.
                if (!REL::Module::IsVR()) {
                    auto* actor = event->target->As<RE::Actor>();
                    auto* magicTarget = actor ? actor->AsMagicTarget() : nullptr;
                    auto* effects = magicTarget ? magicTarget->GetActiveEffectList() : nullptr;
                    if (effects) {
                        for (auto* activeEffect : *effects) {
                            if (!activeEffect || activeEffect->usUniqueID != event->activeEffectUniqueID) {
                                continue;
                            }
                            auto* effect = activeEffect->GetBaseObject();
                            auto* sourceFile = effect ? effect->GetFile(0) : nullptr;
                            if (sourceFile && _stricmp(sourceFile->GetFilename().data(), "MilkModNEW.esp") == 0) {
                                g_mmeActiveEffects[key] = effect->GetFormID();
                                tracked = true;
                            }
                            break;
                        }
                    }
                }
                const auto pending = g_pendingMMEEffects.find(event->target->GetFormID());
                if (!tracked && pending != g_pendingMMEEffects.end()) {
                    g_mmeActiveEffects[key] = pending->second;
                    tracked = true;
                }
                if (pending != g_pendingMMEEffects.end()) {
                    g_pendingMMEEffects.erase(pending);
                }
                if (REL::Module::IsVR() && !tracked) {
                    SPDLOG_DEBUG(
                        "VR active-effect apply had no paired MME magic-effect event: target {:08X}, unique {}",
                        event->target->GetFormID(), event->activeEffectUniqueID);
                }
            } else {
                const auto found = g_mmeActiveEffects.find(key);
                if (found != g_mmeActiveEffects.end()) {
                    auto* effect = RE::TESForm::LookupByID(found->second);
                    SendMMEEffectRemovedEvent(event->target.get(), effect);
                    g_mmeActiveEffects.erase(found);
                }
            }
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESEquipEvent* event,
            RE::BSTEventSource<RE::TESEquipEvent>*) override
        {
            if (!event || !event->actor) {
                return RE::BSEventNotifyControl::kContinue;
            }
            // Player potion consumption is owned by the quest alias because the
            // engine does not consistently publish it through TESEquipEvent.
            // This global sink covers NPC consumables plus all armor candidates.
            auto* actor = event->actor->As<RE::Actor>();
            auto* item = RE::TESForm::LookupByID(event->baseObject);
            if (event->equipped && actor && item && item->GetFormType() == RE::FormType::AlchemyItem &&
                actor != RE::PlayerCharacter::GetSingleton()) {
                SendPotionEvent(actor, item);
            } else if (actor && item && item->GetFormType() == RE::FormType::Armor) {
                SendArmorEvent(actor, item, event->equipped);
            }
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::TESActivateEvent* event,
            RE::BSTEventSource<RE::TESActivateEvent>*) override
        {
            if (!event || !event->objectActivated || !event->actionRef) {
                return RE::BSEventNotifyControl::kContinue;
            }
            auto* activator = event->actionRef->As<RE::Actor>();
            // Player activation fires before lockpicking succeeds. Dispatch the
            // player's trap only when ContainerMenu proves the chest opened.
            if (activator && activator != RE::PlayerCharacter::GetSingleton()) {
                MME::DungeonChestEvents::ProcessOpened(event->objectActivated.get(), activator);
            }
            return RE::BSEventNotifyControl::kContinue;
        }

        RE::BSEventNotifyControl ProcessEvent(
            const RE::MenuOpenCloseEvent* event,
            RE::BSTEventSource<RE::MenuOpenCloseEvent>*) override
        {
            // Papyrus OnUpdate pauses with the game. Publish menu entry so the
            // owned movement loop is stopped even while its watchdog is paused.
            if (event && event->opening) {
                SKSE::GetTaskInterface()->AddTask([] { MME::MovementPlayback::Pause(); });
                if (auto* source = SKSE::GetModCallbackEventSource()) {
                    const SKSE::ModCallbackEvent pauseEvent{
                        "MMEExtensions_MovementSlapPause", event->menuName, 0.0F, nullptr };
                    source->SendEvent(&pauseEvent);
                }
            }
            if (!event || !event->opening || event->menuName != RE::ContainerMenu::MENU_NAME) {
                return RE::BSEventNotifyControl::kContinue;
            }
            const auto targetHandle = RE::ContainerMenu::GetTargetRefHandle();
            RE::NiPointer<RE::TESObjectREFR> target;
            RE::LookupReferenceByHandle(targetHandle, target);
            MME::DungeonChestEvents::ProcessOpened(target.get(), RE::PlayerCharacter::GetSingleton());
            return RE::BSEventNotifyControl::kContinue;
        }
    };
}

void RegisterSinks()
{
    LifecycleEventSink::GetSingleton()->Register();
}
}
