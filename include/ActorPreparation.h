#pragma once
namespace RE::BSScript { class IVirtualMachine; }
namespace MME::ActorPreparation {
 void Register(RE::BSScript::IVirtualMachine* vm);
 void Reset();
}
