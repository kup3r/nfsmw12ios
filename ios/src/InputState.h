#pragma once
#include <cstdint>
#include <mutex>

namespace nfs::ios {
struct Pad {
    uint32_t buttons = 0;
    float lx = 0, ly = 0, rx = 0, ry = 0, brake = 0, throttle = 0;
};
// Touch and physical controllers have independent state: releasing one must
// never release a button still held by the other input source.
class InputState {
public:
    void set_touch(Pad pad);
    void set_controller(Pad pad);
    Pad snapshot();
    void reset();
private:
    std::mutex mutex_;
    Pad touch_, controller_;
};
InputState& input();
}
