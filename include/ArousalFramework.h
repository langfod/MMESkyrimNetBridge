#pragma once
#include <cstring>

namespace MME
{
    template<class Type>
    int ClassifyArousalFramework(const Type* type)
    {
        if (!type || _stricmp(type->GetName(), "slaFrameworkScr") != 0) return -1;
        const auto* parent = type->GetParent();
        if (!parent) return -1;
        if (_stricmp(parent->GetName(), "Quest") == 0) return 0;
        if (_stricmp(parent->GetName(), "slaUtilScr") != 0) return -1;
        const auto* base = parent->GetParent();
        return base && _stricmp(base->GetName(), "Quest") == 0 ? 1 : -1;
    }
}
