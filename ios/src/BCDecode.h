#pragma once
#include <cstddef>
#include <cstdint>
#include <span>
namespace nfs::ios {
enum class BCFormat { bc1, bc2, bc3, bc4, bc4_signed, bc5, bc5_signed };
size_t bc_channels(BCFormat format);
// Tight source block rows -> caller-owned R8, RG8 or RGBA8 rows. Signed BC4/5
// produce signed normalized bytes, not a biased UNORM approximation.
bool decode_bc(BCFormat format, std::span<const uint8_t> source, uint32_t width, uint32_t height,
               std::span<uint8_t> destination, size_t row_stride);
}
