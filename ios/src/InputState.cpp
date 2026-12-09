#include "InputState.h"
#include <algorithm>
#include <cmath>
namespace nfs::ios {
namespace {
float axis(float v) { return std::isfinite(v) ? std::clamp(v, -1.0f, 1.0f) : 0; }
float trigger(float v) { return std::isfinite(v) ? std::clamp(v, 0.0f, 1.0f) : 0; }
Pad sanitize(Pad p) {
    p.lx = axis(p.lx); p.ly = axis(p.ly); p.rx = axis(p.rx); p.ry = axis(p.ry);
    p.brake = trigger(p.brake); p.throttle = trigger(p.throttle);
    return p;
}
float combine(float a, float b) { return std::abs(a) >= std::abs(b) ? a : b; }
}
void InputState::set_touch(Pad pad) { std::lock_guard lock(mutex_); touch_ = sanitize(pad); }
void InputState::set_controller(Pad pad) { std::lock_guard lock(mutex_); controller_ = sanitize(pad); }
Pad InputState::snapshot() {
    std::lock_guard lock(mutex_);
    Pad p{touch_.buttons | controller_.buttons,
        combine(touch_.lx, controller_.lx), combine(touch_.ly, controller_.ly),
        combine(touch_.rx, controller_.rx), combine(touch_.ry, controller_.ry),
        std::max(touch_.brake, controller_.brake), std::max(touch_.throttle, controller_.throttle)};
    // VPAD is digital; NFS's analog trigger hook receives the fractional values too.
    if (p.brake > 0.03f) p.buttons |= 0x0080;
    if (p.throttle > 0.03f) p.buttons |= 0x0040;
    if (p.lx < -0.5f) p.buttons |= 0x40000000;
    if (p.lx > 0.5f) p.buttons |= 0x20000000;
    if (p.ly > 0.5f) p.buttons |= 0x10000000;
    if (p.ly < -0.5f) p.buttons |= 0x08000000;
    if (p.rx < -0.5f) p.buttons |= 0x04000000;
    if (p.rx > 0.5f) p.buttons |= 0x02000000;
    if (p.ry > 0.5f) p.buttons |= 0x01000000;
    if (p.ry < -0.5f) p.buttons |= 0x00800000;
    return p;
}
void InputState::reset() { std::lock_guard lock(mutex_); touch_ = {}; controller_ = {}; }
InputState& input() { static InputState state; return state; }
}
