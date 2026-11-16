#include <RE/Skyrim.h>
#include <SKSE/SKSE.h>
#include "../include/MilkFullnessNative.h"
#include "../extern/oar-api/OpenAnimationReplacerAPI-Conditions.h"

namespace MME::Fullness
{
    template<bool Full> class MilkIdleCondition final : public Conditions::CustomCondition
    {
    public:
        static constexpr std::string_view CONDITION_NAME = Full ? "MMEFullMilkIdle" : "MMEAboveHalfMilkIdle";
        RE::BSString GetName() const override { return CONDITION_NAME.data(); }
        RE::BSString GetDescription() const override { return "Fresh, valid MME Milk Maid fullness and cooperative idle eligibility."; }
        REL::Version GetRequiredVersion() const override { return {0,5,0,0}; }
    protected:
        bool EvaluateImpl(RE::TESObjectREFR* actor, RE::hkbClipGenerator*, void*) const override
        {
            return IdleEligible(actor, Full);
        }
    };
    void RegisterOAR()
    {
        // Optional DLL discovery only. Never statically link or require OAR for status API users.
        if (!GetModuleHandleA("OpenAnimationReplacer.dll")) return;
        const auto full = OAR_API::Conditions::AddCustomCondition<MilkIdleCondition<true>>();
        const auto half = OAR_API::Conditions::AddCustomCondition<MilkIdleCondition<false>>();
        if (full != OAR_API::Conditions::APIResult::OK || half != OAR_API::Conditions::APIResult::OK)
            SKSE::log::error("[MME Fullness] optional OAR condition registration failed | full={} half={}", static_cast<int>(full), static_cast<int>(half));
        else SKSE::log::info("[MME Fullness] OAR fullness idle conditions registered");
    }
}
