#pragma once

#include <atomic>
#include <chrono>
#include <cstdint>

namespace MME::NativeSession {
 // Audio IDs are session-local and must never be trusted after loading a
 // save. Seed per process, then advance before every load/new game.
 inline std::atomic<std::uint32_t> value{
  static_cast<std::uint32_t>(std::chrono::steady_clock::now().time_since_epoch().count()) & 0x7FFFFFFFU };
 inline std::uint32_t Current() { return value.load(); }
 inline void Advance() { value.fetch_add(1); }
}
