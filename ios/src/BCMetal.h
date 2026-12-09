#pragma once
#include "BCDecode.h"
#include <cstdlib>
#include <TargetConditionals.h>
#include <vulkan/vulkan.h>
#import <Metal/Metal.h>
namespace cafe::gpu::mtl {
inline bool ios_software_bc() {
    static const bool fallback = ![MTLCreateSystemDefaultDevice() supportsBCTextureCompression]
        || std::getenv("NFS_FORCE_SOFTWARE_BC") != nullptr;
    return fallback;
}
inline nfs::ios::BCFormat ios_bc_format(VkFormat f) {
    using B = nfs::ios::BCFormat;
    switch (f) {
    case VK_FORMAT_BC2_UNORM_BLOCK: case VK_FORMAT_BC2_SRGB_BLOCK: return B::bc2;
    case VK_FORMAT_BC3_UNORM_BLOCK: case VK_FORMAT_BC3_SRGB_BLOCK: return B::bc3;
    case VK_FORMAT_BC4_UNORM_BLOCK: return B::bc4;
    case VK_FORMAT_BC4_SNORM_BLOCK: return B::bc4_signed;
    case VK_FORMAT_BC5_UNORM_BLOCK: return B::bc5;
    case VK_FORMAT_BC5_SNORM_BLOCK: return B::bc5_signed;
    default: return B::bc1; // caller only passes compressed GX2 BC1..5 formats
    }
}
inline MTLPixelFormat ios_bc_metal_format(VkFormat f) {
    if (!ios_software_bc()) return MTLPixelFormatInvalid;
    switch (f) {
    case VK_FORMAT_BC1_RGBA_UNORM_BLOCK: case VK_FORMAT_BC2_UNORM_BLOCK: case VK_FORMAT_BC3_UNORM_BLOCK:
        return MTLPixelFormatRGBA8Unorm;
    case VK_FORMAT_BC1_RGBA_SRGB_BLOCK: case VK_FORMAT_BC2_SRGB_BLOCK: case VK_FORMAT_BC3_SRGB_BLOCK:
        return MTLPixelFormatRGBA8Unorm_sRGB;
    case VK_FORMAT_BC4_UNORM_BLOCK: return MTLPixelFormatR8Unorm;
    case VK_FORMAT_BC4_SNORM_BLOCK: return MTLPixelFormatR8Snorm;
    case VK_FORMAT_BC5_UNORM_BLOCK: return MTLPixelFormatRG8Unorm;
    case VK_FORMAT_BC5_SNORM_BLOCK: return MTLPixelFormatRG8Snorm;
    default: return MTLPixelFormatInvalid;
    }
}
}
