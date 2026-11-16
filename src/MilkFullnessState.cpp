#include "../include/MilkFullnessState.h"
#include "../include/MilkFullnessNative.h"
#include <SKSE/SKSE.h>
#include <nlohmann/json.hpp>
#include <chrono>

namespace MME::Fullness
{
    namespace
    {
        Cache cache;
        double Now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
        Snapshot Read(RE::Actor* actor, double now) {
            return actor && actor->Is3DLoaded() && !actor->IsDead() && !actor->IsDisabled() ? cache.Read(actor->GetFormID(), now) : Snapshot{};
        }
        int Epoch(RE::StaticFunctionTag*) { return static_cast<int>(cache.Epoch()); }
        void Clear(RE::StaticFunctionTag*) { cache.Reset(); }
        void Enable(RE::StaticFunctionTag*, bool enabled) { cache.Enable(enabled); }
        int Publish(RE::StaticFunctionTag*, RE::Actor* actor, int epoch, float current, float maximum, bool safe, float lifetime)
        {
            if (!actor) return -3;
            const int previous = cache.Publish(actor->GetFormID(), static_cast<std::uint32_t>(epoch), current, maximum, safe, lifetime, Now());
            return EncodeChange(previous, Classify(current, maximum));
        }
        void Block(RE::StaticFunctionTag*, RE::Actor* actor, int epoch, std::string owner, bool blocked)
        {
            if (actor) cache.Block(actor->GetFormID(), static_cast<std::uint32_t>(epoch), owner, blocked);
        }
        int GetState(RE::StaticFunctionTag*, RE::Actor* actor) { return Read(actor, Now()).state; }
        float GetPercent(RE::StaticFunctionTag*, RE::Actor* actor) { return Read(actor, Now()).percent; }
        float GetAge(RE::StaticFunctionTag*, RE::Actor* actor)
        {
            const auto value = Read(actor, Now());
            return value.state == Unknown ? -1.0F : static_cast<float>(Now() - value.sampled);
        }
        std::string GetSnapshot(RE::StaticFunctionTag*, RE::Actor* actor)
        {
            const double now = Now();
            const auto value = Read(actor, now);
            return nlohmann::json{{"schemaVersion",1},{"valid",value.state != Unknown},{"state",value.state},
                {"current",value.current},{"maximum",value.maximum},{"percent",value.percent},
                {"ageSeconds",value.state == Unknown ? -1.0 : now-value.sampled}}.dump();
        }
    }
    void Reset() { cache.Reset(); }
    bool IdleEligible(RE::TESObjectREFR* actor, bool full)
    {
        return actor && cache.IdleEligible(actor->GetFormID(), full, Now());
    }
    void Register(RE::BSScript::IVirtualMachine* vm)
    {
        constexpr auto script = "MMEExtensionsNative";
        vm->RegisterFunction("GetFullnessEpoch",script,Epoch);
        vm->RegisterFunction("ResetFullnessState",script,Clear);
        vm->RegisterFunction("SetMilkFullnessIdlesEnabled",script,Enable);
        vm->RegisterFunction("PublishFullnessState",script,Publish);
        vm->RegisterFunction("BlockFullnessIdle",script,Block);
        vm->RegisterFunction("GetMilkFullnessState",script,GetState);
        vm->RegisterFunction("GetMilkFullnessPercent",script,GetPercent);
        vm->RegisterFunction("GetMilkFullnessAgeSeconds",script,GetAge);
        vm->RegisterFunction("GetMilkFullnessSnapshot",script,GetSnapshot);
    }
}
