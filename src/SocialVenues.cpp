#include "SocialVenues.h"

#include <cstdint>
#include <unordered_map>
#include <unordered_set>

namespace MME::SocialVenues {
namespace {
    constexpr auto kInnPalaceEnteredEvent = "MMEExtensions_InnPalaceEntered";
    constexpr auto kInnPalaceExitedEvent = "MMEExtensions_InnPalaceExited";

    enum class SocialVenueKind : std::uint32_t
    {
        kNone = 0,
        kInn = 1,
        kGuildTavern = 2,
        kJarlResidence = 3,
        kTown = 4
    };

    struct SocialVenue
    {
        RE::BGSLocation* location{ nullptr };
        SocialVenueKind kind{ SocialVenueKind::kNone };
    };

    RE::BGSKeyword* g_locTypeInn = nullptr;
    RE::BGSKeyword* g_locTypeCity = nullptr;
    std::unordered_map<RE::FormID, SocialVenueKind> g_socialVenueForms;

    SocialVenue FindSocialVenue(RE::BGSLocation* location)
    {
        // Location parent chains are shallow in vanilla. Bound traversal so a
        // malformed modded cycle can never trap the event sink.
        std::unordered_set<RE::FormID> visited;
        for (std::uint32_t depth = 0; location && depth < 16; ++depth) {
            if (!visited.insert(location->GetFormID()).second) {
                break;
            }
            if (const auto it = g_socialVenueForms.find(location->GetFormID()); it != g_socialVenueForms.end()) {
                return { location, it->second };
            }
            if (g_locTypeInn && location->HasKeyword(g_locTypeInn)) {
                return { location, SocialVenueKind::kInn };
            }
            if (g_locTypeCity && location->HasKeyword(g_locTypeCity)) {
                return { location, SocialVenueKind::kTown };
            }
            location = location->parentLoc;
        }
        return {};
    }

    void SendSocialVenueEvent(const char* eventName, const SocialVenue& venue)
    {
        auto* source = SKSE::GetModCallbackEventSource();
        if (!source || !venue.location || venue.kind == SocialVenueKind::kNone) {
            return;
        }
        SKSE::ModCallbackEvent event{
            RE::BSFixedString(eventName),
            RE::BSFixedString(""),
            static_cast<float>(venue.kind),
            venue.location
        };
        source->SendEvent(&event);
        SPDLOG_INFO(
            "social venue event sent: {} location {:08X}, kind {}",
            eventName, venue.location->GetFormID(), static_cast<std::uint32_t>(venue.kind));
    }
}

void Initialize()
{
    auto* dataHandler = RE::TESDataHandler::GetSingleton();
    if (!dataHandler) {
        SPDLOG_ERROR("social venue forms unavailable: TESDataHandler missing");
        return;
    }

    g_locTypeInn = dataHandler->LookupForm<RE::BGSKeyword>(0x01CB87, "Skyrim.esm");
    g_locTypeCity = dataHandler->LookupForm<RE::BGSKeyword>(0x013168, "Skyrim.esm");
    g_socialVenueForms.clear();
    const auto addVenue = [&](RE::FormID localID, SocialVenueKind kind) {
        if (auto* location = dataHandler->LookupForm<RE::BGSLocation>(localID, "Skyrim.esm")) {
            g_socialVenueForms.insert_or_assign(location->GetFormID(), kind);
        } else {
            SPDLOG_WARN("social venue location missing: Skyrim.esm:{:06X}", localID);
        }
    };

    // Public guild/tavern spaces which vanilla does not tag LocTypeInn.
    addVenue(0x01F877, SocialVenueKind::kGuildTavern);  // Jorrvaskr
    addVenue(0x02264A, SocialVenueKind::kGuildTavern);  // Ragged Flagon
    addVenue(0x01F872, SocialVenueKind::kGuildTavern);  // Drunken Huntsman

    // Exact jarl residences avoid the unrelated Castle Dour locations that
    // also carry LocTypeCastle. Parent traversal covers subordinate cells.
    addVenue(0x01F871, SocialVenueKind::kJarlResidence);  // Dragonsreach
    addVenue(0x020086, SocialVenueKind::kJarlResidence);  // Blue Palace
    addVenue(0x0209F2, SocialVenueKind::kJarlResidence);  // Palace of the Kings
    addVenue(0x022646, SocialVenueKind::kJarlResidence);  // Mistveil Keep
    addVenue(0x01F316, SocialVenueKind::kJarlResidence);  // Understone Keep
    addVenue(0x020062, SocialVenueKind::kJarlResidence);  // White Hall
    addVenue(0x01EB9A, SocialVenueKind::kJarlResidence);  // Highmoon Hall
    addVenue(0x0200C9, SocialVenueKind::kJarlResidence);  // Falkreath Jarl's Longhouse
    addVenue(0x01EB7D, SocialVenueKind::kJarlResidence);  // Winterhold Jarl's Longhouse

    SPDLOG_INFO(
        "social venue forms initialized: LocTypeInn={}, LocTypeCity={}, explicit locations={}",
        g_locTypeInn != nullptr, g_locTypeCity != nullptr, g_socialVenueForms.size());
}

void PublishLocationChange(RE::BGSLocation* oldLocation, RE::BGSLocation* newLocation)
{
    const auto oldVenue = FindSocialVenue(oldLocation);
    const auto newVenue = FindSocialVenue(newLocation);
    if (oldVenue.location != newVenue.location) {
        // Publish the destination first. Papyrus can retain one
        // shared pending drink across city/inn/palace boundaries,
        // then safely ignore the following exit for the old venue.
        SendSocialVenueEvent(kInnPalaceEnteredEvent, newVenue);
        SendSocialVenueEvent(kInnPalaceExitedEvent, oldVenue);
    }
}
}
