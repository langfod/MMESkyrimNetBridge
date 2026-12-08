#pragma once
#include <RE/Skyrim.h>
namespace RE::BSScript { class IVirtualMachine; }
namespace MME::DungeonChestEvents {
 void Register(RE::BSScript::IVirtualMachine* vm);
 void Initialize();
 void ProcessOpened(RE::TESObjectREFR* chest, RE::Actor* activator);
}
