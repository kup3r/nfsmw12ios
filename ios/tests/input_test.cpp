#include "InputState.h"
#include <cassert>
#include <cmath>
#include <limits>
#include <thread>
int main() {
    nfs::ios::InputState state;
    state.set_touch({0x8000, -0.8f, 0.6f, 0, 0, 0, 1});
    auto pad = state.snapshot();
    assert((pad.buttons & (0x8000 | 0x0040 | 0x40000000 | 0x10000000)) ==
        (0x8000 | 0x0040 | 0x40000000 | 0x10000000));
    assert(pad.throttle == 1 && pad.lx == -0.8f);
    // Releasing the touch button must preserve the same button held on a controller.
    state.set_controller({0x8000, 0.2f, 0, 0.9f, 0, 0.5f, 0});
    state.set_touch({});
    pad = state.snapshot();
    assert(pad.buttons & 0x8000);
    assert(pad.buttons & 0x0080);
    assert(pad.throttle == 0 && pad.brake == 0.5f && pad.rx == 0.9f);
    state.reset();
    pad = state.snapshot();
    assert(pad.buttons == 0 && pad.brake == 0 && pad.rx == 0);
    state.set_touch({0, 7, -7, std::numeric_limits<float>::quiet_NaN(), 0, -1, 7});
    pad = state.snapshot();
    assert(pad.lx == 1 && pad.ly == -1 && pad.rx == 0 && pad.brake == 0 && pad.throttle == 1);
    // Writers run on UIKit and GameController callbacks; runtime polls concurrently.
    std::thread writer([&] { for (int i = 0; i < 10000; ++i) state.set_touch({0x2000, 0.4f, 0.2f, 0, 0, 0, 1}); });
    for (int i = 0; i < 10000; ++i) { pad = state.snapshot(); assert(std::isfinite(pad.lx)); }
    writer.join();
}
