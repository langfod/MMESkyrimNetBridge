#pragma once
#include <RE/Skyrim.h>
namespace MME::MovementPlayback
{
    void Initialize();
    std::int32_t APIVersion(RE::StaticFunctionTag*);
    std::vector<std::int32_t> SoundIDs(RE::StaticFunctionTag*);
    std::vector<std::int32_t> SoundIDsForPace(RE::StaticFunctionTag*, std::int32_t pace);
    std::vector<std::string> SoundNames(RE::StaticFunctionTag*);
    std::string SoundName(RE::StaticFunctionTag*, std::int32_t);
    RE::TESSound* SoundForm(RE::StaticFunctionTag*, std::int32_t);
    void Reset();
    void Pause();
    void Configure(RE::StaticFunctionTag*, RE::Actor*, std::vector<std::int32_t>,
                   std::vector<float>, std::vector<float>, std::int32_t, bool, bool);
    void Remove(RE::StaticFunctionTag*, RE::Actor*);
    std::int32_t Instance(RE::StaticFunctionTag*, RE::Actor*);
}
