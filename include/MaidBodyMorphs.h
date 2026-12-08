#pragma once
#include <SKSE/SKSE.h>
namespace RE::BSScript { class IVirtualMachine; }
namespace MME::MaidBodyMorphs {
 void SetLoadInterface(const SKSE::LoadInterface* skse);
 void Register(RE::BSScript::IVirtualMachine* vm);
 void ResetSession();
}
