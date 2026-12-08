#pragma once
namespace RE::BSScript { class IVirtualMachine; }
namespace MME::MaidBodyMorphs {
 void Register(RE::BSScript::IVirtualMachine* vm);
 void ResetSession();
}
