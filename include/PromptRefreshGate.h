#pragma once
#include <cstdint>
#include <mutex>
#include <unordered_map>
namespace MME::PromptRefresh {
class Gate {
    struct Entry { std::int32_t token; bool dirty; };
    std::mutex mutex;
    std::unordered_map<std::uint32_t, Entry> active;
    std::uint32_t epoch = 0;
    std::uint32_t sequence = 0;
public:
    void Reset(std::uint32_t value) { std::scoped_lock lock(mutex); active.clear(); epoch = value; }
    std::int32_t Begin(std::uint32_t actor, std::uint32_t value) {
        std::scoped_lock lock(mutex);
        if (value != epoch) { active.clear(); epoch = value; }
        if (!actor) return -1;
        if (auto it = active.find(actor); it != active.end()) { it->second.dirty = true; return 0; }
        if (active.size() >= 256) return -1;
        sequence = (sequence + 1) & 0x7fffffffU;
        if (!sequence) ++sequence;
        auto token = static_cast<std::int32_t>(sequence);
        active.emplace(actor, Entry{token, false}); return token;
    }
    // 0 released; 1 keep ownership for one replay; 2 released, schedule retry; -1 stale.
    std::int32_t End(std::uint32_t actor, std::int32_t token, std::uint32_t value, bool replay) {
        std::scoped_lock lock(mutex);
        auto it = active.find(actor);
        if (value != epoch || it == active.end() || it->second.token != token) return -1;
        if (it->second.dirty && replay) { it->second.dirty = false; return 1; }
        auto result = it->second.dirty ? 2 : 0;
        active.erase(it); return result;
    }
};
}
