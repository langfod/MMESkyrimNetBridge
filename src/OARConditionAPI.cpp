#include <RE/Skyrim.h>
#include <SKSE/SKSE.h>
// Official interface implementations, installed unmodified by the oar-api vcpkg port.
// The upstream code passes plain narrow text to GetModuleHandle; this build defines UNICODE, so pick the narrow
// version for these includes only.
#pragma push_macro("GetModuleHandle")
#undef GetModuleHandle
#define GetModuleHandle GetModuleHandleA
#include <oar-api/OpenAnimationReplacer-ConditionTypes.cpp>
#include <oar-api/OpenAnimationReplacerAPI-Conditions.cpp>

#pragma pop_macro("GetModuleHandle")
