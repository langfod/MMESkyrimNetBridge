#include "LocalizationNatives.h"

#include "Localization.h"

namespace MME::LocalizationNatives {
namespace {
    RE::BSFixedString Localize(RE::StaticFunctionTag*, RE::BSFixedString english)
    { return MME::Localization::Text(english.c_str()).c_str(); }
    void ReloadLocalization(RE::StaticFunctionTag*) { MME::Localization::Reload(); }
    RE::BSFixedString GetLocalizationLanguage(RE::StaticFunctionTag*) { return MME::Localization::Language().c_str(); }
    RE::BSFixedString GetLocalizationError(RE::StaticFunctionTag*) { return MME::Localization::Error().c_str(); }
}

void Register(RE::BSScript::IVirtualMachine* vm)
{
    vm->RegisterFunction("Localize", "MMEExtensionsNative", Localize);
    vm->RegisterFunction("ReloadLocalization", "MMEExtensionsNative", ReloadLocalization);
    vm->RegisterFunction("GetLocalizationLanguage", "MMEExtensionsNative", GetLocalizationLanguage);
    vm->RegisterFunction("GetLocalizationError", "MMEExtensionsNative", GetLocalizationError);
}
}
