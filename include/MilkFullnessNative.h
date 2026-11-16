#pragma once
#include <RE/Skyrim.h>
namespace MME::Fullness
{
    void Register(RE::BSScript::IVirtualMachine*);
    void Reset();
    void RegisterOAR();
    bool IdleEligible(RE::TESObjectREFR*, bool full);
}
