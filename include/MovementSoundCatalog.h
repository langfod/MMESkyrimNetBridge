#pragma once
#include <nlohmann/json.hpp>
#include <charconv>
#include <algorithm>
#include <cctype>
#include <cstdint>
#include <stdexcept>
#include <string>
#include <unordered_set>
#include <vector>
namespace MME::MovementPlayback {
struct CatalogEntry { std::int32_t id; std::string key, label, plugin; std::uint32_t form; };
inline std::vector<CatalogEntry> ParseCatalog(const nlohmann::json& root) {
    if (root.at("schemaVersion") != 1 || !root.at("sounds").is_array() || root.at("sounds").empty() || root.at("sounds").size() > 127)
        throw std::runtime_error("unsupported/empty/oversized movement catalog");
    std::vector<CatalogEntry> out;
    std::unordered_set<std::int32_t> ids;
    std::unordered_set<std::string> keys, forms;
    for (const auto& row : root.at("sounds")) {
        if (!row.at("id").is_number_integer()) throw std::runtime_error("noninteger sound ID");
        const auto raw = row.at("id").get<std::int64_t>();
        if (raw <= 0 || raw > 2147483647 || !ids.insert(static_cast<std::int32_t>(raw)).second)
            throw std::runtime_error("duplicate/invalid stable sound ID");
        CatalogEntry e{static_cast<std::int32_t>(raw), row.at("key").get<std::string>(), row.at("label").get<std::string>(), row.at("plugin").get<std::string>(), 0};
        auto label = e.label;
        const auto first = label.find_first_not_of(" \t\r\n");
        const auto last = label.find_last_not_of(" \t\r\n");
        label = first == std::string::npos ? "" : label.substr(first, last-first+1);
        std::transform(label.begin(), label.end(), label.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
        if (e.key.empty() || !keys.insert(e.key).second || e.label.empty() || label == "none" || label == "off" || e.label.find_first_not_of(" \t\r\n") == std::string::npos)
            throw std::runtime_error("duplicate key/reserved label");
        const auto hex = row.at("form").get<std::string>();
        const auto [end, error] = std::from_chars(hex.data(), hex.data()+hex.size(), e.form, 16);
        if (hex.size()!=6 || error!=std::errc{} || end!=hex.data()+hex.size() || !e.form || e.plugin.empty() || e.plugin.find_first_of("/\\")!=std::string::npos || !forms.insert(e.plugin+":"+hex).second)
            throw std::runtime_error("invalid/duplicate sound form");
        out.push_back(std::move(e));
    }
    return out;
}
}
