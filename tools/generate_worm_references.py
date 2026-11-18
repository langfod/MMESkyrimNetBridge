"""Generate the conservative worm reference list from its reviewed input."""
from pathlib import Path
import json,re
R=Path(__file__).resolve().parents[1]
refs=json.loads((R/'tools/worm-approved-references.json').read_text(encoding='utf-8'))['references']
assert refs and len(refs)==len(set(refs))
assert all(re.fullmatch(r'[0-9A-Fa-f]{6}:[A-Za-z0-9_. -]+\.(?:esm|esp|esl)',key) for key in refs)
lines=['// Generated from tools/worm-approved-references.json; runtime safety remains mandatory.','#pragma once','namespace MME::MimicSafety {','inline bool ApprovedWormReference(RE::TESObjectREFR* chest) {','    const auto* source = chest ? chest->GetFile(0) : nullptr;','    if (!source) return false;','    const auto localID = chest->GetLocalFormID();','    const auto filename = source->GetFilename();','    struct Ref { RE::FormID id; const char* plugin; };','    static constexpr Ref refs[] = {']
for key in refs:
 id,plugin=key.split(':',1);lines.append('        {0x'+id+'u, "'+plugin+'"},')
lines+=['    };','    for (const auto& ref : refs) {','        if (ref.id == localID && _stricmp(ref.plugin, filename.data()) == 0) return true;','    }','    return false;','}','}']
(R/'include/WormApprovedReferences.h').write_text('\n'.join(lines)+'\n',encoding='utf-8')
print('Generated',len(refs),'reviewed worm references.')
