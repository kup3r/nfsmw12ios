#include "IOSHost.h"
#include "cafe/export.h"
#include "cafe/generated.h"
#include "cafe/runtime.h"
#include "cafe/sysmem.h"
#include "cafe/vfs.h"
#include "host/audio.h"
#include "host/window.h"
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <thread>
namespace cafe::os {
void init_heaps(uint32_t);
int run_main_thread(uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t);
void set_system_language(uint32_t);
}
namespace nfs::ios {
int run_game(const char* path, const char* documents) {
    using namespace cafe;
    const std::filesystem::path root(documents);
    const auto config = root / "Config";
    const auto cache = root / "Cache";
    std::filesystem::create_directories(config);
    std::filesystem::create_directories(cache);
    const auto save = root / "Saves";
    std::filesystem::create_directories(save);
    setenv("XDG_CONFIG_HOME", config.c_str(), 1);
    setenv("XDG_CACHE_HOME", cache.c_str(), 1);
    setenv("TTT2_SAVE_DIR", save.c_str(), 1);
    setenv("CAFE_RPX", "Hawaii.rpx", 1);
    setenv("TTT2_GPU", "metal", 1);
    setenv("TTT2_SCALE", "0.5", 1);
    setenv("TTT2_FPS", "30", 1);
    setenv("NFS_ANALOG_TRIGGERS", "1", 1);
    setenv("NFS_GUEST_LOCK", "1", 1);
    setenv("NFS_LOCK_SPLIT", "one", 1);
    setenv("NFS_SURROUND", "0", 1);
    install_fault_handler();
    vfs::open_game(path);
    vfs::set_save_root(save);
    auto rpx = vfs::read_whole("/vol/code/Hawaii.rpx");
    if (!rpx) { std::fprintf(stderr, "iOS boot: no code/Hawaii.rpx in game source\n"); return 2; }
    // load_image enforces an exact SHA256 match to the program compiled into the app.
    reserve_guest_memory();
    init_system_heap();
    const LoadedImage image = load_image(*rpx);
    build_dispatch_table();
    os::init_heaps(image.data_end);
    os::set_system_language(1); // English; other language packs are not assumed present.
    for (size_t i = 0; i < cafe_guest_import_count; ++i) {
        const auto& symbol = cafe_guest_imports[i];
        if (symbol.is_data) {
            if (const auto* data = find_data_export(symbol.module, symbol.name)) data->initialize(symbol.address);
            else std::fprintf(stderr, "iOS boot: data import unavailable: %s:%s\n", symbol.module, symbol.name);
        }
    }
    if (!host::open_window("Most Wanted U")) return 3;
    host::open_audio();
    const uint32_t name = system_alloc(16);
    std::memcpy(guest_pointer(name), "Hawaii.rpx", 11);
    const uint32_t argv = system_alloc(8);
    auto* args = reinterpret_cast<uint32_t*>(guest_pointer(argv));
    args[0] = __builtin_bswap32(name); args[1] = 0;
    std::fprintf(stderr, "iOS boot: entering Hawaii.rpx at %08X; %zu/%zu entries compiled\n",
        image.entry_point, cafe_program_info.compiled_entries, cafe_program_info.total_entries);
    std::atomic<bool> finished{false};
    int result = 0;
    std::thread game([&] {
        result = os::run_main_thread(image.entry_point, 1, argv, image.stack_size, image.sda_base, image.sda2_base);
        finished = true;
    });
    host::run_event_loop([&] { return finished.load(); });
    game.join();
    host::close_audio();
    return result;
}
}
