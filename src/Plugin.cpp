
#include <SKSE/SKSE.h>
#include <spdlog/sinks/basic_file_sink.h>

#include <filesystem>
#include <fstream>
#include <mutex>
#include <nlohmann/json.hpp>
#include <stdexcept>
#include <string_view>

#include "ActorNatives.h"
#include "ActorPreparation.h"
#include "ActorPromptRefresh.h"
#include "ArousalNatives.h"
#include "DungeonChestEvents.h"
#include "DwemerAttachmentRegistry.h"
#include "FormNatives.h"
#include "LifecycleEvents.h"
#include "LocalizationNatives.h"
#include "LockProtection.h"
#include "MaidBodyMorphs.h"
#include "MilkFullnessNative.h"
#include "MimicSafety.h"
#include "MovementSoundPlayback.h"
#include "NarrationEditor.h"
#include "NativeSession.h"
#include "SocialVenues.h"

namespace
{
    RE::BSFixedString ExportPapyrusLog(RE::StaticFunctionTag*)
    {
        static std::mutex exportMutex;
        static std::string lastFailure;
        const std::lock_guard lock(exportMutex);
        try {
            const auto skseDirectory = SKSE::log::log_directory();
            if (!skseDirectory) {
                throw std::runtime_error("Skyrim Documents directory unavailable");
            }
            const auto source = skseDirectory->parent_path() / "Logs" / "Script" / "Papyrus.0.log";
            if (!std::filesystem::exists(source)) {
                return "missing";
            }

            const auto directory = *skseDirectory / "MME Extensions Diagnostics";
            std::filesystem::create_directories(directory);
            const auto report = directory / "MME-Papyrus-Report.log";
            const auto temporary = directory / "MME-Papyrus-Report.tmp";
            try {
                std::filesystem::copy_file(source, temporary, std::filesystem::copy_options::overwrite_existing);
                std::filesystem::rename(temporary, report);
            } catch (...) {
                std::error_code ignored;
                std::filesystem::remove(temporary, ignored);
                throw;
            }
            lastFailure.clear();
            const auto utf8 = report.u8string();
            return reinterpret_cast<const char*>(utf8.c_str());
        } catch (const std::exception& failure) {
            if (lastFailure != failure.what()) {
                lastFailure = failure.what();
                SPDLOG_ERROR("[MME Bug Report] Export failed: {}", lastFailure);
            }
            return "";
        }
    }

    const char* SavedMasterLoggingState()
    {
        const std::filesystem::path path = "Data/SKSE/Plugins/StorageUtilData/MMEAlerts/Settings.json";
        std::ifstream input(path);
        if (!input) {
            std::error_code error;
            const bool exists = std::filesystem::exists(path, error);
            return !exists && !error ? "OFF (default)" : "unknown (settings unreadable)";
        }
        const auto settings = nlohmann::json::parse(input, nullptr, false);
        if (!settings.is_object()) return "unknown (invalid settings)";
        const auto ints = settings.find("int");
        if (ints == settings.end()) return "OFF (default)";
        if (!ints->is_object()) return "unknown (invalid settings)";
        const auto flag = ints->find("enablepapyrustrace");
        if (flag == ints->end()) return "OFF (default)";
        if (!flag->is_number_integer()) return "unknown (invalid setting)";
        return *flag == 1 ? "ON" : "OFF";
    }

    void ReportMasterLoggingState(RE::StaticFunctionTag*, bool enabled, RE::BSFixedString reason)
    {
        MME::ArousalNatives::SetMasterTrace(enabled);
        SPDLOG_INFO("MME master Papyrus logging={} | {}", enabled ? "ON" : "OFF", reason.c_str());
    }

    bool RegisterPapyrus(RE::BSScript::IVirtualMachine* vm)
    {
        MME::ActorPreparation::Register(vm);
        MME::LockProtection::Register(vm);
        MME::DwemerAttachments::Register(vm);
        vm->RegisterFunction("QueueNarrationEditorRequest", "MMEExtensionsNative", MME::NarrationEditor::Queue);
        vm->RegisterFunction("GetGeneralLoreOverride", "MMEExtensionsNative", MME::NarrationEditor::GeneralLore);
        vm->RegisterFunction("GetNarrationOverrideValues", "MMEExtensionsNative", MME::NarrationEditor::Values);
        vm->RegisterFunction("HasNarrationPoolOverrides", "MMEExtensionsNative", MME::NarrationEditor::HasPools);
        vm->RegisterFunction("GetNarrationRevision", "MMEExtensionsNative", MME::NarrationEditor::Revision);
        vm->RegisterFunction("GetNarrationEditorFailure", "MMEExtensionsNative", MME::NarrationEditor::Failure);
        vm->RegisterFunction("ReloadNarrationEditor", "MMEExtensionsNative", MME::NarrationEditor::Reload);
        vm->RegisterFunction("DescribeNarrationEditorReply", "MMEExtensionsNative", MME::NarrationEditor::Describe);
        vm->RegisterFunction("ExportPapyrusLog", "MMEExtensionsNative", ExportPapyrusLog);
        MME::LocalizationNatives::Register(vm);
        // Keep registration names synchronized with MMEExtensionsNative.psc.
        // Renaming either side is an API break for existing compiled scripts.
        MME::ActorNatives::Register(vm);
        MME::FormNatives::Register(vm);
        vm->RegisterFunction("GetMovementAudioAPIVersion", "MMEExtensionsNative", MME::MovementPlayback::APIVersion);
        vm->RegisterFunction("GetMovementSoundIDs", "MMEExtensionsNative", MME::MovementPlayback::SoundIDs);
        vm->RegisterFunction("GetMovementSoundIDsForPace", "MMEExtensionsNative", MME::MovementPlayback::SoundIDsForPace);
        vm->RegisterFunction("GetMovementSoundNames", "MMEExtensionsNative", MME::MovementPlayback::SoundNames);
        vm->RegisterFunction("GetMovementSoundName", "MMEExtensionsNative", MME::MovementPlayback::SoundName);
        vm->RegisterFunction("GetMovementSoundForm", "MMEExtensionsNative", MME::MovementPlayback::SoundForm);
        vm->RegisterFunction("ReportMasterLoggingState", "MMEExtensionsNative", ReportMasterLoggingState);
        MME::DungeonChestEvents::Register(vm);
        vm->RegisterFunction("ConfigureMovementAudio", "MMEExtensionsNative", MME::MovementPlayback::Configure);
        vm->RegisterFunction("RemoveMovementAudio", "MMEExtensionsNative", MME::MovementPlayback::Remove);
        vm->RegisterFunction("GetMovementAudioInstance", "MMEExtensionsNative", MME::MovementPlayback::Instance);
        MME::Fullness::Register(vm);
        vm->RegisterFunction("IsOrdinaryMimicChest", "MMEExtensionsNative", MME::MimicSafety::Ordinary);
        vm->RegisterFunction("SetMimicPathSprint", "MMEExtensionsNative", MME::MimicSafety::SetPathSprint);
        vm->RegisterFunction("IsSafeMimicChest", "MMEExtensionsNative", MME::MimicSafety::Eligible);
        vm->RegisterFunction("GetWormChestBlockReason", "MMEExtensionsNative", MME::MimicSafety::WormReason);
        vm->RegisterFunction("IsSafeWormChest", "MMEExtensionsNative", MME::MimicSafety::WormEligible);
        MME::ActorPromptRefresh::Register(vm);
        MME::ArousalNatives::Register(vm);
        MME::MaidBodyMorphs::Register(vm);
        SPDLOG_INFO("Native scanner registered");
        return true;
    }

    bool InitializeLogging()
    {
        const auto logDirectory = SKSE::log::log_directory();
        if (!logDirectory) {
            SKSE::stl::report_and_fail("Unable to locate the SKSE log directory");
            return false;
        }

        auto pluginName = SKSE::PluginDeclaration::GetSingleton()->GetName();
        const auto logPath = *logDirectory /std::format("{}.log", pluginName);
        std::shared_ptr<spdlog::sinks::basic_file_sink_mt> sink;
    try {
        sink =  std::make_shared<spdlog::sinks::basic_file_sink_mt>(logPath.string(), true);
    } catch (const std::exception& e) {
        SKSE::stl::report_and_fail(std::format("Failed to open log file '{}': {}", logPath.string(), e.what()));
        return false;
    }
    auto logger = std::make_shared<spdlog::logger>("global", std::move(sink));
    logger->set_level(spdlog::level::trace);
    logger->flush_on(spdlog::level::debug);
   // pattern: [2024-01-01 12:00:00.000] [threadid#] [log_level] [sourcefile.cpp:123] Log message
    logger->set_pattern("[%Y-%m-%d %T.%e] [%t] [%l] [%s:%#] %v");
    spdlog::set_default_logger(std::move(logger));
        return true;
    }

    void OnSKSEMessage(SKSE::MessagingInterface::Message* message)
    {
        if (message->type == SKSE::MessagingInterface::kPostLoad) MME::Fullness::RegisterOAR();
        if (message->type == SKSE::MessagingInterface::kPreLoadGame ||
            message->type == SKSE::MessagingInterface::kNewGame) {
            MME::ActorPreparation::Reset();
            MME::Fullness::Reset();
            MME::MovementPlayback::Reset();
            MME::DwemerAttachments::Invalidate();
            MME::NativeSession::Advance();
            MME::ActorPromptRefresh::ResetSession();
            MME::LockProtection::ResetSession();
            MME::NarrationEditor::ResetSession();
            MME::MaidBodyMorphs::ResetSession();
        }
        // Event sources and loaded forms are ready only after DataLoaded.
        if (message->type == SKSE::MessagingInterface::kDataLoaded) {
            MME::NarrationEditor::Invalidate();
            MME::SocialVenues::Initialize();
            MME::DungeonChestEvents::Initialize();
            MME::MovementPlayback::Initialize();
            MME::LifecycleEvents::RegisterSinks();
            MME::DwemerAttachments::Initialize();
        }
    }
}

SKSEPluginLoad(const SKSE::LoadInterface* skse)
{
    InitializeLogging();
    SKSE::Init(skse, false );
    MME::MaidBodyMorphs::SetLoadInterface(skse);

    SKSE::GetMessagingInterface()->RegisterListener(OnSKSEMessage);
    SKSE::GetPapyrusInterface()->Register(RegisterPapyrus);
    const auto* savedLogging = SavedMasterLoggingState();
    MME::ArousalNatives::SetMasterTrace(std::string_view(savedLogging) == "ON");
    SPDLOG_INFO("MME master Papyrus logging={} | startup (saved setting)", savedLogging);
    SPDLOG_INFO("MME Extensions native bridge loaded");
    SPDLOG_INFO("Runtime version: {}", skse->RuntimeVersion().string());
    SPDLOG_INFO("Runtime family: {}", REL::Module::IsVR() ? "VR" : (REL::Module::IsAE() ? "AE" : "SE"));
    return true;
}
