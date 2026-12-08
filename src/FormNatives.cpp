#include "FormNatives.h"

namespace MME::FormNatives {
namespace {
    RE::TESForm* GetFormByEditorID(RE::StaticFunctionTag*, RE::BSFixedString editorID)
    {
        if (editorID.empty()) {
            return nullptr;
        }
        return RE::TESForm::LookupByEditorID(editorID.data());
    }

    std::vector<RE::TESForm*> GetTopicInfos(RE::StaticFunctionTag*, RE::TESForm* form)
    {
        std::vector<RE::TESForm*> result;
        auto* topic = form && form->GetFormType() == RE::FormType::Dialogue ?
                          static_cast<RE::TESTopic*>(form) :
                          nullptr;
        if (!topic || !topic->topicInfos) {
            return result;
        }
        result.reserve(topic->numTopicInfos);
        for (std::uint32_t i = 0; i < topic->numTopicInfos; ++i) {
            if (topic->topicInfos[i]) {
                result.push_back(topic->topicInfos[i]);
            }
        }
        return result;
    }

    RE::TESForm* GetPreviousTopicInfo(RE::StaticFunctionTag*, RE::TESForm* form)
    {
        auto* info = form && form->GetFormType() == RE::FormType::Info ?
                         static_cast<RE::TESTopicInfo*>(form) :
                         nullptr;
        return info ? info->dataInfo : nullptr;
    }

    bool EvaluateTopicInfo(RE::StaticFunctionTag*, RE::TESForm* form, RE::Actor* subject, RE::Actor* target)
    {
        auto* info = form && form->GetFormType() == RE::FormType::Info ?
                         static_cast<RE::TESTopicInfo*>(form) :
                         nullptr;
        // Preserve engine role order exactly: dialogue speaker is Subject and
        // Player is Target. Papyrus callers provide both explicitly.
        return info && subject && target && info->objConditions.IsTrue(subject, target);
    }

    std::vector<std::int32_t> EvaluateTopicInfoConditions(
        RE::StaticFunctionTag*, RE::TESForm* form, RE::Actor* subject, RE::Actor* target)
    {
        std::vector<std::int32_t> result;
        auto* info = form && form->GetFormType() == RE::FormType::Info ?
                         static_cast<RE::TESTopicInfo*>(form) :
                         nullptr;
        if (!info || !subject || !target) {
            return result;
        }

        // Return each CTDA result in record order. The aggregate engine result is
        // exposed separately so OR chains retain Skyrim's real semantics.
        for (auto* condition = info->objConditions.head; condition; condition = condition->next) {
            RE::ConditionCheckParams params(subject, target);
            result.push_back(condition->IsTrue(params) ? 1 : 0);
        }
        return result;
    }

    std::vector<RE::BSFixedString> DescribeTopicInfoConditions(RE::StaticFunctionTag*, RE::TESForm* form)
    {
        std::vector<RE::BSFixedString> result;
        auto* info = form && form->GetFormType() == RE::FormType::Info ?
                         static_cast<RE::TESTopicInfo*>(form) :
                         nullptr;
        if (!info) {
            return result;
        }

        // Descriptions are diagnostic-only. Prefer EditorID, then source/local ID
        // so overridden and master records remain identifiable in Papyrus logs.
        const auto formLabel = [](RE::TESForm* parameter) {
            if (!parameter) {
                return std::string("<none>");
            }
            const auto* editorID = parameter->GetFormEditorID();
            if (editorID && editorID[0] != '\0') {
                return std::string(editorID);
            }
            auto* file = parameter->GetFile(0);
            return fmt::format(
                "{}:{:06X}", file ? file->GetFilename().data() : "<dynamic>",
                parameter->GetLocalFormID());
        };
        const auto objectLabel = [](RE::CONDITIONITEMOBJECT object) {
            switch (object) {
            case RE::CONDITIONITEMOBJECT::kSelf:
                return "subject";
            case RE::CONDITIONITEMOBJECT::kTarget:
                return "target";
            case RE::CONDITIONITEMOBJECT::kRef:
                return "reference";
            default:
                return "run-on";
            }
        };
        const auto opLabel = [](RE::CONDITION_ITEM_DATA::OpCode op) {
            switch (op) {
            case RE::CONDITION_ITEM_DATA::OpCode::kEqualTo:
                return "==";
            case RE::CONDITION_ITEM_DATA::OpCode::kNotEqualTo:
                return "!=";
            case RE::CONDITION_ITEM_DATA::OpCode::kGreaterThan:
                return ">";
            case RE::CONDITION_ITEM_DATA::OpCode::kGreaterThanOrEqualTo:
                return ">=";
            case RE::CONDITION_ITEM_DATA::OpCode::kLessThan:
                return "<";
            case RE::CONDITION_ITEM_DATA::OpCode::kLessThanOrEqualTo:
                return "<=";
            default:
                return "?";
            }
        };

        for (auto* condition = info->objConditions.head; condition; condition = condition->next) {
            const auto functionID = condition->data.functionData.function.get();
            const char* functionName = "Function";
            bool formParameter = false;
            switch (functionID) {
            case RE::FUNCTION_DATA::FunctionID::kGetItemCount:
                functionName = "GetItemCount";
                formParameter = true;
                break;
            case RE::FUNCTION_DATA::FunctionID::kGetGlobalValue:
                functionName = "GetGlobalValue";
                formParameter = true;
                break;
            case RE::FUNCTION_DATA::FunctionID::kHasSpell:
                functionName = "HasSpell";
                formParameter = true;
                break;
            case RE::FUNCTION_DATA::FunctionID::kGetVMQuestVariable:
                functionName = "GetVMQuestVariable";
                formParameter = true;
                break;
            default:
                break;
            }
            std::string parameter;
            if (formParameter) {
                parameter = " " + formLabel(static_cast<RE::TESForm*>(condition->data.functionData.params[0]));
            } else {
                parameter = fmt::format(" #{}", static_cast<std::uint16_t>(functionID));
            }
            result.emplace_back(fmt::format(
                "{}{} on {} {} {:.2f}{}", functionName, parameter,
                objectLabel(condition->data.object.get()),
                opLabel(condition->data.flags.opCode),
                condition->data.comparisonValue.f,
                condition->data.flags.isOR ? " [OR]" : ""));
        }
        return result;
    }

    std::vector<RE::BSFixedString> GetFormSourceFiles(RE::StaticFunctionTag*, RE::TESForm* form)
    {
        std::vector<RE::BSFixedString> result;
        if (!form || !form->sourceFiles.array) {
            return result;
        }
        result.reserve(form->sourceFiles.array->size());
        for (auto* file : *form->sourceFiles.array) {
            if (file) {
                result.emplace_back(file->GetFilename());
            }
        }
        return result;
    }

    RE::TESForm* GetParentTopic(RE::StaticFunctionTag*, RE::TESForm* form)
    {
        auto* info = form && form->GetFormType() == RE::FormType::Info ?
                         static_cast<RE::TESTopicInfo*>(form) : nullptr;
        return info ? info->parentTopic : nullptr;
    }
}

void Register(RE::BSScript::IVirtualMachine* vm)
{
    vm->RegisterFunction("GetFormByEditorID", "MMEExtensionsNative", GetFormByEditorID);
    vm->RegisterFunction("GetTopicInfos", "MMEExtensionsNative", GetTopicInfos);
    vm->RegisterFunction("GetPreviousTopicInfo", "MMEExtensionsNative", GetPreviousTopicInfo);
    vm->RegisterFunction("EvaluateTopicInfo", "MMEExtensionsNative", EvaluateTopicInfo);
    vm->RegisterFunction("EvaluateTopicInfoConditions", "MMEExtensionsNative", EvaluateTopicInfoConditions);
    vm->RegisterFunction("DescribeTopicInfoConditions", "MMEExtensionsNative", DescribeTopicInfoConditions);
    vm->RegisterFunction("GetFormSourceFiles", "MMEExtensionsNative", GetFormSourceFiles);
    vm->RegisterFunction("GetParentTopic", "MMEExtensionsNative", GetParentTopic);
}
}
