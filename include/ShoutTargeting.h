#pragma once
#include <cmath>
namespace MME::ShoutTargeting {
inline bool InsideCone(float dx, float dy, float yaw, float halfAngle) {
    const float length = std::sqrt(dx * dx + dy * dy);
    if (!std::isfinite(length) || length < 0.001F) return false;
    const float dot = (dx * std::sin(yaw) + dy * std::cos(yaw)) / length;
    return dot >= std::cos(halfAngle * 0.01745329252F) - 0.000001F;
}
}
