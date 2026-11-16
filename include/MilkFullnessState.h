#pragma once
#include <cmath>
#include <cstdint>
#include <map>
#include <mutex>
#include <set>
#include <shared_mutex>
#include <string>

namespace MME::Fullness
{
    enum State : int { Unknown = -1, Empty = 0, BelowHalf = 1, Half = 2, AboveHalf = 3, Full = 4 };
    struct Snapshot
    {
        int state = Unknown;
        float current = -1, maximum = -1, percent = -1;
        double sampled = 0, expires = 0;
        bool safe = false;
    };
    inline int Classify(float current, float maximum)
    {
        if (!std::isfinite(current) || !std::isfinite(maximum) || current < 0 || maximum <= 0) return Unknown;
        if (current == 0) return Empty;
        if (current >= maximum) return Full;
        if (current < maximum * .5F) return BelowHalf;
        if (current == maximum * .5F) return Half;
        return AboveHalf;
    }
    inline int EncodeChange(int previous, int next) { return previous >= -1 ? (previous + 1) * 8 + next + 1 : previous; }
    // Contains only copied scalar data; readers never call the VM or inspect actors.
    class Cache
    {
    public:
        std::uint32_t Epoch() const { std::shared_lock lock(mutex_); return epoch_; }
        void Reset() { std::unique_lock lock(mutex_); ++epoch_; entries_.clear(); blocks_.clear(); enabled_ = false; }
        void Enable(bool value) { std::unique_lock lock(mutex_); enabled_ = value; }
        Snapshot Read(std::uint32_t actor, double now) const
        {
            std::shared_lock lock(mutex_);
            return ReadLocked(actor, now);
        }
        // -2 = same state; -3 = stale generation. Otherwise previous public state.
        int Publish(std::uint32_t actor, std::uint32_t epoch, float current, float maximum,
                    bool safe, double lifetime, double now)
        {
            std::unique_lock lock(mutex_);
            if (epoch != epoch_) return -3;
            const int previous = ReadLocked(actor, now).state;
            const int next = Classify(current, maximum);
            if (next == Unknown) { entries_.erase(actor); return previous == Unknown ? -2 : previous; }
            const float percent = static_cast<float>(100.0 * static_cast<double>(current) / maximum);
            if (!std::isfinite(percent) || !std::isfinite(lifetime) || lifetime <= 0) return -3;
            entries_[actor] = {next, current, maximum, percent, now, now + lifetime, safe};
            // Lazy bounded cleanup; no expiry timer or polling thread.
            for (auto it = entries_.begin(); it != entries_.end();) {
                if (it->second.expires < now) it = entries_.erase(it); else ++it;
            }
            return next == previous ? -2 : previous;
        }
        void Block(std::uint32_t actor, std::uint32_t epoch, const std::string& owner, bool blocked)
        {
            std::unique_lock lock(mutex_);
            if (epoch != epoch_ || owner.empty()) return;
            if (blocked) blocks_[actor].insert(owner);
            else if (auto it = blocks_.find(actor); it != blocks_.end()) {
                it->second.erase(owner);
                if (it->second.empty()) blocks_.erase(it);
            }
        }
        bool IdleEligible(std::uint32_t actor, bool full, double now) const
        {
            std::shared_lock lock(mutex_);
            const auto value = ReadLocked(actor, now);
            return enabled_ && value.safe && !blocks_.contains(actor) &&
                (full ? value.state == Full : value.state == AboveHalf);
        }
    private:
        Snapshot ReadLocked(std::uint32_t actor, double now) const
        {
            const auto it = entries_.find(actor);
            return it != entries_.end() && now < it->second.expires ? it->second : Snapshot{};
        }
        mutable std::shared_mutex mutex_;
        std::map<std::uint32_t, Snapshot> entries_;
        std::map<std::uint32_t, std::set<std::string>> blocks_;
        std::uint32_t epoch_ = 1;
        bool enabled_ = false;
    };
}
