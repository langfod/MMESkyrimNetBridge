#include "../include/ActorPreparation.h"
#include <SKSE/SKSE.h>
#include <RE/N/NativeFunction.h>
#include <atomic>
#include <memory>
#include <mutex>
#include <unordered_map>

namespace MME::ActorPreparation {
namespace {
 struct Request {
  RE::ActorHandle actor;
  std::uint32_t generation;
  std::atomic<int> state{0}; // queued=0, interruption dispatched=1, blocked=-2
  std::atomic<bool> cancelled{false};
 };
 std::mutex mutex;
 std::unordered_map<std::int32_t,std::shared_ptr<Request>> requests;
 std::atomic<std::uint32_t> generation{1};
 std::int32_t nextID=0;
 bool capacityAlarm=false;
 std::int32_t Begin(RE::StaticFunctionTag*, RE::Actor* actor, bool aggressive) {
  if (!actor || !SKSE::GetTaskInterface()) return 0;
  auto request=std::make_shared<Request>();
  request->actor=actor->GetHandle(); request->generation=generation.load();
  std::int32_t id;
  {
   std::scoped_lock lock(mutex);
   if (requests.size()>=64) {
    if (!capacityAlarm) { capacityAlarm=true; SKSE::log::error("[MME Actor Preparation] request capacity exhausted"); }
    return 0;
   }
   if (nextID>=2000000000) nextID=0;
   id=++nextID; requests.emplace(id,request);
  }
  SKSE::GetTaskInterface()->AddTask([request,aggressive] {
   if (request->cancelled || request->generation!=generation.load()) return;
   auto ref=request->actor.get(); auto* target=ref.get();
   if (!target || target->IsDead() || target->IsDisabled() || !target->Is3DLoaded() || target->IsInCombat() || target->IsOnMount()) {
    request->state=-2; return;
   }
   auto* actorState=target->AsActorState();
   if (!actorState) { request->state=-2; return; }
   const auto life=actorState->GetLifeState();
   if (life != RE::ACTOR_LIFE_STATE::kAlive && life != RE::ACTOR_LIFE_STATE::kReanimate) {
    request->state=-2; return;
   }
   auto* process=target->GetActorRuntimeData().currentProcess;
   if (!process) { request->state=-2; return; }
   if (aggressive) {
    // Engine-supported furniture exit and ordinary idle cancellation. Never
    // ragdoll, teleport, clear restraints, consume items or stop other scenes.
    target->StopInteractingQuick(true);
    if (request->cancelled || request->generation!=generation.load()) return;
    process=target->GetActorRuntimeData().currentProcess;
    if (!process) { request->state=-2; return; }
    process->StopCurrentIdle(target,true);
   }
   request->state=1; // not a claim that a framework scene has started
  });
  return id;
 }
 std::int32_t State(RE::StaticFunctionTag*, std::int32_t id) {
  std::scoped_lock lock(mutex); auto it=requests.find(id);
  return it==requests.end() ? -1 : it->second->state.load();
 }
 void Forget(RE::StaticFunctionTag*, std::int32_t id) {
  std::scoped_lock lock(mutex); auto it=requests.find(id);
  if (it!=requests.end()) {it->second->cancelled=true; requests.erase(it);}
 }
}
void Reset() {
 generation.fetch_add(1); std::scoped_lock lock(mutex);
 for (auto& [id,request]:requests) { (void)id; request->cancelled=true; }
 requests.clear(); capacityAlarm=false;
}
void Register(RE::BSScript::IVirtualMachine* vm) {
 vm->RegisterFunction("BeginActorPreparation","MMEExtensionsNative",Begin);
 vm->RegisterFunction("GetActorPreparationState","MMEExtensionsNative",State);
 vm->RegisterFunction("ForgetActorPreparation","MMEExtensionsNative",Forget);
}
}
