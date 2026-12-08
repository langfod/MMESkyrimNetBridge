#pragma once
namespace RE::BSScript { class IVirtualMachine; }
namespace MME::ActorPromptRefresh {
 void Register(RE::BSScript::IVirtualMachine* vm);
 void ResetSession();
}
