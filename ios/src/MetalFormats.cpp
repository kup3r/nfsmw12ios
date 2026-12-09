// Shared GX2 color-slice layout used by the native Metal backend. The Vulkan
// renderer is not linked into the iOS app; format identifiers are headers only.
#include "gpu/vulkan/formats.h"
namespace cafe::gpu::vk {
uint32_t slice_base(uint32_t base, uint32_t size, uint32_t info, uint32_t slice) {
    if (!slice) return base;
    const uint32_t pitch = ((size & 0x3FF) + 1) * 8;
    const uint32_t height = (((size >> 10) & 0xFFFFF) + 1) * 64 / pitch;
    const uint32_t bytes = color_format(color_buffer_surface_format(info)).bytes;
    return base + static_cast<uint32_t>((uint64_t{slice} * pitch * height * bytes) >> 8);
}
}
