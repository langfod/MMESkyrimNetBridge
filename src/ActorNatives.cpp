#include "ActorNatives.h"

#include "ShoutTargeting.h"

#include <cmath>
#include <unordered_set>
#include <vector>

namespace MME::ActorNatives {
namespace {
    std::vector<RE::Actor*> GetNearbyActors(RE::StaticFunctionTag*, float radius)
    {
        // Build one deduplicated, current-cell snapshot from ProcessLists. The
        // Player is always first so Papyrus can process Player/NPC uniformly.
        std::vector<RE::Actor*> result;
        auto* player = RE::PlayerCharacter::GetSingleton();
        auto* processLists = RE::ProcessLists::GetSingleton();
        if (!player || !processLists) {
            return result;
        }

        result.push_back(player);
        const auto playerPosition = player->GetPosition();
        const auto radiusSquared = radius * radius;
        const auto* playerCell = player->GetParentCell();
        std::unordered_set<RE::FormID> seen{ player->GetFormID() };

        processLists->ForAllActors([&](RE::Actor* actor) {
            // Require loaded 3D and the Player's exact cell before measuring
            // squared distance; this avoids handles that Papyrus cannot use.
            if (!actor || actor == player || !actor->Is3DLoaded() || actor->GetParentCell() != playerCell) {
                return RE::BSContainer::ForEachResult::kContinue;
            }
            const auto delta = actor->GetPosition() - playerPosition;
            if (delta.SqrLength() > radiusSquared || !seen.insert(actor->GetFormID()).second) {
                return RE::BSContainer::ForEachResult::kContinue;
            }
            result.push_back(actor);
            return RE::BSContainer::ForEachResult::kContinue;
        });

        // Arousal effects may request this shared snapshot every five seconds.
        // Keep successful scans below the production info threshold; failures
        // and feature-level state remain visible through gated Papyrus traces.
        SPDLOG_DEBUG("Native nearby scan returned {} actors within {:.0f} units", result.size(), radius);
        return result;
    }

    std::vector<RE::Actor*> GetShoutActors(RE::StaticFunctionTag* tag, float radius, float halfAngle)
    {
        auto* player = RE::PlayerCharacter::GetSingleton();
        if (!player || !std::isfinite(radius) || radius <= 0 || radius > 10000 ||
            !std::isfinite(halfAngle) || halfAngle <= 0 || halfAngle > 90) return {};
        auto actors = GetNearbyActors(tag, radius);
        const auto origin = player->GetPosition();
        const float yaw = player->GetAngleZ();
        std::erase_if(actors, [&](RE::Actor* actor) {
            if (actor == player) return false; // Caster may participate once.
            const auto delta = actor->GetPosition() - origin;
            return !MME::ShoutTargeting::InsideCone(delta.x, delta.y, yaw, halfAngle);
        });
        return actors; // Frozen facing/position snapshot; visibility checked by caller.
    }

    bool IsActorMovingOnFoot(RE::StaticFunctionTag*, RE::Actor* player)
    {
        auto* ui = RE::UI::GetSingleton();
        if (!player || !ui || ui->GameIsPaused() ||
            ui->IsMenuOpen("Dialogue Menu") || player->IsDead() || player->IsDisabled() ||
            !player->Is3DLoaded() || player->IsOnMount() || player->IsInMidair()) {
            return false;
        }
        // Use the versioned base accessor: ActorState moves across SE/AE/VR.
        // Direction flags cover walking, running, sneaking, analog sticks and
        // auto-move without depending on physical keyboard mappings.
        const auto* state = player->AsActorState();
        if (!state || state->IsSwimming() || state->IsUnconscious() ||
            state->GetKnockState() != RE::KNOCK_STATE_ENUM::kNormal ||
            state->GetSitSleepState() != RE::SIT_SLEEP_STATE::kNormal) {
            return false;
        }
        const auto& movement = state->actorState1;
        return movement.movingForward || movement.movingBack ||
               movement.movingLeft || movement.movingRight;
    }

    bool IsPlayerMovingOnFoot(RE::StaticFunctionTag* tag)
    {
        return IsActorMovingOnFoot(tag, RE::PlayerCharacter::GetSingleton());
    }
}

void Register(RE::BSScript::IVirtualMachine* vm)
{
    vm->RegisterFunction("GetNearbyActors", "MMEExtensionsNative", GetNearbyActors);
    vm->RegisterFunction("GetShoutActors", "MMEExtensionsNative", GetShoutActors);
    vm->RegisterFunction("IsPlayerMovingOnFoot", "MMEExtensionsNative", IsPlayerMovingOnFoot);
    vm->RegisterFunction("IsActorMovingOnFoot", "MMEExtensionsNative", IsActorMovingOnFoot);
}
}
