#include "IOSHost.h"
#include "InputState.h"
#include "host/window.h"
#include "host/display_settings.h"
#include "cafe/input.h"
#import <QuartzCore/CAMetalLayer.h>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <mutex>
#include <thread>

void nfs_set_triggers(float, float);
namespace {
CAMetalLayer* g_layer;
std::atomic<uint32_t> g_width{1280}, g_height{720};
std::atomic<float> g_hz{60};
std::mutex g_activity_mutex;
std::condition_variable g_activity_cv;
bool g_active = true;
}
namespace nfs::ios {
void attach_layer(void* layer, uint32_t width, uint32_t height, float hz) {
    g_layer = (__bridge CAMetalLayer*)layer; // owned by the game view for the entire session
    resize(width, height); g_hz = hz;
}
void resize(uint32_t w, uint32_t h) { g_width = w; g_height = h; }
void set_active(bool active) {
    { std::lock_guard lock(g_activity_mutex); g_active = active; }
    if (!active) {
        input().reset();
        cafe::os::set_gamepad_state({});
        nfs_set_triggers(0, 0);
    }
    g_activity_cv.notify_all();
}
void wait_until_active() {
    std::unique_lock lock(g_activity_mutex);
    g_activity_cv.wait(lock, [] { return g_active; });
}
}
namespace cafe::host {
bool open_window(const char*) {
    display::Active a;
    a.scale = 0.5f; a.fps = 30; // NFS's original 30 Hz simulation, no frame interpolation
    display::set_active(a);
    return g_layer != nil;
}
bool window_open() { return g_layer != nil; }
void set_window_icon(const std::vector<uint8_t>&, uint32_t, uint32_t) {}
Controller active_controller() { return Controller::kNintendo; }
void on_controller_change(std::function<void(Controller)>) {}
void on_own_controllers(std::function<bool(bool)>) {}
std::array<std::optional<Device>, kControllers> controller_devices() {
    std::array<std::optional<Device>, kControllers> result{};
    result[0] = Device::kNintendo; return result;
}
void on_controller_devices_change(std::function<void()>) {}
void on_touch_screen(std::function<TouchScreen()>, std::function<void(const std::optional<TouchCursor>&)>) {}
bool run_event_loop(const std::function<bool()>& finished) {
    while (!finished()) {
        nfs::ios::wait_until_active();
        auto pad = nfs::ios::input().snapshot();
        os::set_gamepad_state({pad.buttons, pad.lx, pad.ly, pad.rx, pad.ry});
        nfs_set_triggers(pad.brake, pad.throttle);
        std::this_thread::sleep_for(std::chrono::milliseconds(4));
    }
    return true;
}
std::vector<const char*> vulkan_instance_extensions() { return {}; }
VkSurfaceKHR create_vulkan_surface(VkInstance) { return VK_NULL_HANDLE; }
void* create_metal_layer() { return (__bridge void*)g_layer; }
void drawable_size(uint32_t& w, uint32_t& h) { w = g_width.load(); h = g_height.load(); }
void display_size(uint32_t& w, uint32_t& h) { drawable_size(w, h); }
float display_refresh_rate() { return g_hz.load(); }
float window_refresh_rate() { return g_hz.load(); }
void note_picture(const touch::Rect&, int32_t, int32_t) {}
}
