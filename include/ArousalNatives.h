#pragma once
namespace RE::BSScript { class IVirtualMachine; }
namespace MME::ArousalNatives {
 void Register(RE::BSScript::IVirtualMachine* vm);
 void SetMasterTrace(bool enabled);
}
