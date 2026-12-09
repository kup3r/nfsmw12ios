#pragma once
#include <cstdint>
namespace nfs::ios {
void attach_layer(void* layer, uint32_t width, uint32_t height, float hz);
void resize(uint32_t width, uint32_t height);
void set_active(bool active);
void wait_until_active();
int run_game(const char* game_path, const char* documents_path);
}
