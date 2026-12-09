#include "BCDecode.h"
#include <algorithm>
#include <array>
#include <cstring>
#include <limits>
namespace nfs::ios {
namespace {
uint16_t word(const uint8_t* p) { return uint16_t(p[0]) | uint16_t(p[1]) << 8; }
void rgb(uint16_t v, uint8_t* p) {
    const unsigned r = v >> 11, g = (v >> 5) & 63, b = v & 31;
    p[0] = uint8_t((r << 3) | (r >> 2));
    p[1] = uint8_t((g << 2) | (g >> 4));
    p[2] = uint8_t((b << 3) | (b >> 2)); p[3] = 255;
}
void color(const uint8_t* b, bool transparent_mode, uint8_t (&pixels)[16][4]) {
    uint8_t palette[4][4]{};
    const auto a = word(b), c = word(b + 2);
    rgb(a, palette[0]); rgb(c, palette[1]);
    if (!transparent_mode || a > c) {
        for (int k = 0; k < 3; ++k) {
            palette[2][k] = uint8_t((2 * palette[0][k] + palette[1][k]) / 3);
            palette[3][k] = uint8_t((palette[0][k] + 2 * palette[1][k]) / 3);
        }
        palette[2][3] = palette[3][3] = 255;
    } else {
        for (int k = 0; k < 3; ++k) palette[2][k] = uint8_t((palette[0][k] + palette[1][k]) / 2);
        palette[2][3] = 255;
    }
    uint32_t bits = uint32_t(b[4]) | uint32_t(b[5]) << 8 | uint32_t(b[6]) << 16 | uint32_t(b[7]) << 24;
    for (int i = 0; i < 16; ++i) std::memcpy(pixels[i], palette[(bits >> (2 * i)) & 3], 4);
}
std::array<uint8_t, 16> scalar(const uint8_t* b, bool is_signed) {
    const auto endpoint = [is_signed](uint8_t v) {
        if (!is_signed) return int(v);
        return std::max(-127, v >= 128 ? int(v) - 256 : int(v));
    };
    int palette[8]{endpoint(b[0]), endpoint(b[1])};
    if (palette[0] > palette[1]) {
        for (int i = 1; i <= 6; ++i) palette[i + 1] = ((7 - i) * palette[0] + i * palette[1]) / 7;
    } else {
        for (int i = 1; i <= 4; ++i) palette[i + 1] = ((5 - i) * palette[0] + i * palette[1]) / 5;
        palette[6] = is_signed ? -127 : 0;
        palette[7] = is_signed ? 127 : 255;
    }
    uint64_t bits = 0;
    for (int i = 0; i < 6; ++i) bits |= uint64_t(b[2 + i]) << (8 * i);
    std::array<uint8_t, 16> output{};
    for (int i = 0; i < 16; ++i) output[i] = static_cast<uint8_t>(palette[(bits >> (3 * i)) & 7]);
    return output;
}
}
size_t bc_channels(BCFormat f) {
    switch (f) {
    case BCFormat::bc1: case BCFormat::bc2: case BCFormat::bc3: return 4;
    case BCFormat::bc4: case BCFormat::bc4_signed: return 1;
    case BCFormat::bc5: case BCFormat::bc5_signed: return 2;
    }
    return 0;
}
bool decode_bc(BCFormat f, std::span<const uint8_t> src, uint32_t width, uint32_t height,
               std::span<uint8_t> dst, size_t row) {
    const size_t channels = bc_channels(f);
    // Metal's maximum supported 2D texture dimension; reject corrupt descriptors
    // before arithmetic or walking guest-provided block data.
    if (!channels || !width || !height || width > 16384 || height > 16384) return false;
    const size_t nx = (width + 3) / 4, ny = (height + 3) / 4;
    const size_t block_bytes = f == BCFormat::bc1 || channels == 1 ? 8 : 16;
    if (src.size() < nx * ny * block_bytes || row < size_t(width) * channels) return false;
    if (row > std::numeric_limits<size_t>::max() / height || dst.size() < row * height) return false;
    const bool signed_format = f == BCFormat::bc4_signed || f == BCFormat::bc5_signed;
    for (size_t by = 0; by < ny; ++by) for (size_t bx = 0; bx < nx; ++bx) {
        const uint8_t* block = src.data() + (by * nx + bx) * block_bytes;
        uint8_t pixels[16][4]{};
        if (channels == 4) {
            color(block + (f == BCFormat::bc1 ? 0 : 8), f == BCFormat::bc1, pixels);
            if (f == BCFormat::bc2) {
                for (int i = 0; i < 16; ++i) pixels[i][3] = uint8_t(((block[i / 2] >> ((i % 2) * 4)) & 15) * 17);
            } else if (f == BCFormat::bc3) {
                const auto alpha = scalar(block, false);
                for (int i = 0; i < 16; ++i) pixels[i][3] = alpha[i];
            }
        } else {
            const auto red = scalar(block, signed_format);
            for (int i = 0; i < 16; ++i) pixels[i][0] = red[i];
            if (channels == 2) {
                const auto green = scalar(block + 8, signed_format);
                for (int i = 0; i < 16; ++i) pixels[i][1] = green[i];
            }
        }
        for (size_t i = 0; i < 16; ++i) {
            const size_t x = bx * 4 + i % 4, y = by * 4 + i / 4;
            if (x < width && y < height) std::memcpy(dst.data() + y * row + x * channels, pixels[i], channels);
        }
    }
    return true;
}
}
