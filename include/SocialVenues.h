#pragma once
#include <RE/Skyrim.h>
namespace MME::SocialVenues {
 void Initialize();
 void PublishLocationChange(RE::BGSLocation* oldLocation, RE::BGSLocation* newLocation);
}
