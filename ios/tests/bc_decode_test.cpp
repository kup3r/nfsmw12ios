#include "BCDecode.h"
#include <array>
#include <cassert>
#include <vector>
using nfs::ios::BCFormat;
using nfs::ios::decode_bc;
int main() {
    // BC1: red endpoint, 5x3 texture crossing a block boundary, padded output rows.
    std::array<uint8_t, 16> red{0x00,0xf8,0xe0,0x07,0,0,0,0, 0x00,0xf8,0xe0,0x07,0,0,0,0};
    std::vector<uint8_t> out(3 * 256, 0xCD);
    assert(decode_bc(BCFormat::bc1, red, 5, 3, out, 256));
    for (int y = 0; y < 3; ++y) {
        for (int x = 0; x < 5; ++x) { assert(out[y*256+x*4] == 255); assert(out[y*256+x*4+1] == 0); assert(out[y*256+x*4+3] == 255); }
        assert(out[y*256+20] == 0xCD); // decoder cannot overwrite row padding
    }
    std::array<uint8_t, 8> transparent{0,0,255,255,255,255,255,255};
    std::array<uint8_t, 64> rgba{};
    assert(decode_bc(BCFormat::bc1, transparent, 4, 4, rgba, 16));
    for (auto byte : rgba) assert(byte == 0);
    // BC2 forces four-color mode even with endpoint 0 <= endpoint 1.
    std::array<uint8_t, 16> bc2{0xff,0xff,0xff,0xff,0xff,0xff,0xff,0xff, 0,0,255,255,255,255,255,255};
    assert(decode_bc(BCFormat::bc2, bc2, 4, 4, rgba, 16));
    assert(rgba[0] == 170 && rgba[1] == 170 && rgba[2] == 170 && rgba[3] == 255);
    // BC3 endpoint alpha, BC4 low/high special palette, signed endpoint clamping.
    auto bc3 = bc2; bc3[0] = 137; bc3[1] = 20;
    for (int i = 2; i < 8; ++i) bc3[i] = 0;
    assert(decode_bc(BCFormat::bc3, bc3, 4, 4, rgba, 16)); assert(rgba[3] == 137);
    std::array<uint8_t, 8> scalar{0,127,0,0,0,0,0,0};
    // Select palette index 6 at pixel 0 and index 7 at pixel 1.
    scalar[2] = 6 | (7 << 3);
    std::array<uint8_t, 16> r{};
    assert(decode_bc(BCFormat::bc4, scalar, 4, 4, r, 4)); assert(r[0] == 0 && r[1] == 255);
    scalar[0] = 128; scalar[1] = 127;
    assert(decode_bc(BCFormat::bc4_signed, scalar, 4, 4, r, 4)); assert(r[0] == 129 && r[1] == 127);
    scalar[2] = 0;
    assert(decode_bc(BCFormat::bc4_signed, scalar, 4, 4, r, 4)); assert(r[0] == 129);
    std::array<uint8_t, 16> bc5{}; bc5[0] = 30; bc5[8] = 220;
    std::array<uint8_t, 32> rg{};
    assert(decode_bc(BCFormat::bc5, bc5, 4, 4, rg, 8)); assert(rg[0] == 30 && rg[1] == 220);
    bc5[0] = 128; bc5[8] = 127;
    assert(decode_bc(BCFormat::bc5_signed, bc5, 4, 4, rg, 8)); assert(rg[0] == 129 && rg[1] == 127);
    assert(!decode_bc(BCFormat::bc1, std::span(red).first(7), 4, 4, rgba, 16));
    assert(!decode_bc(BCFormat::bc1, red, 4, 4, rgba, 15));
    assert(!decode_bc(BCFormat::bc1, red, 4, 4, std::span(rgba).first(63), 16));
    assert(!decode_bc(BCFormat::bc1, red, 0, 4, rgba, 16));
    assert(!decode_bc(BCFormat::bc1, red, 0xffffffff, 4, rgba, 16));
}
