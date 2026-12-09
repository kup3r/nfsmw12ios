#!/usr/bin/env python3
"""Fetch pinned source dependencies and apply the macOS and iOS adaptations."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
WIIU = ROOT / "tools/wiiu"


def run(*args, cwd=None):
    subprocess.run([str(a) for a in args], cwd=cwd, check=True)


def checkout(url, revision, path):
    if not (path / ".git").exists():
        path.mkdir(parents=True, exist_ok=True)
        run("git", "init", "-q", path)
        run("git", "-C", path, "fetch", "--depth", "1", url, revision)
        run("git", "-C", path, "checkout", "--detach", "FETCH_HEAD")
    actual = subprocess.check_output(["git", "-C", str(path), "rev-parse", "HEAD"], text=True).strip()
    expected = subprocess.check_output(["git", "-C", str(path), "rev-parse", revision], text=True).strip()
    if actual != expected:
        raise SystemExit(f"Unexpected revision in {path}; preserving existing checkout.")


def main():
    runtime = WIIU / "tekken"
    revision = (WIIU / "tekken_base_commit.txt").read_text().strip()
    checkout("https://github.com/Petexy/Golden-Fist-Launcher.git", revision, runtime)
    patch = WIIU / "tekken_nfs_probe.patch"
    # Apply once, refuse silently mixing revisions or overwriting local work.
    check = subprocess.run(["git", "-C", str(runtime), "apply", "--reverse", "--check", str(patch)], capture_output=True)
    if check.returncode:
        run("git", "-C", runtime, "apply", "--ignore-whitespace", patch)
    run(sys.executable, runtime / "tools/setup_deps.py")
    checkout("https://github.com/oneam/h264bsd.git", (WIIU / "h264bsd_commit.txt").read_text().strip(), WIIU / "h264bsd")
    # Derived copies live only under the ignored dependency tree. Never rewrite the upstream patch.
    destination = runtime / "ios-derived"
    destination.mkdir(exist_ok=True)
    def adapt(relative, edits):
        content = (runtime / relative).read_text(encoding="utf-8")
        for old, new in edits:
            if old not in content:
                raise SystemExit(f"Port adaptation no longer matches {relative}: {old[:60]}")
            content = content.replace(old, new)
        (destination / Path(relative).name).write_text(content, encoding="utf-8")
    adapt("runtime/src/gpu/metal/renderer.mm", [
        ('#import <QuartzCore/CAMetalLayer.h>', '#import <QuartzCore/CAMetalLayer.h>\n#include "BCMetal.h"'),
        ('MTLPixelFormat metal_format(VkFormat f) {',
         'MTLPixelFormat metal_format(VkFormat f) {\n    if (const auto decoded = ios_bc_metal_format(f); decoded != MTLPixelFormatInvalid) return decoded;'),
        ('#if __has_include(<MetalFX/MTLFXFrameInterpolator.h>)', '#if !NFS_IOS && __has_include(<MetalFX/MTLFXFrameInterpolator.h>)'),
        ('spvc_compiler_options_set_uint(opts, SPVC_COMPILER_OPTION_MSL_VERSION,',
         'spvc_compiler_options_set_bool(opts, SPVC_COMPILER_OPTION_MSL_IOS_FRAMEBUFFER_FETCH_SUBPASS, SPVC_FALSE);\n'
         '        spvc_compiler_options_set_uint(opts, SPVC_COMPILER_OPTION_MSL_PLATFORM, SPVC_MSL_PLATFORM_IOS);\n'
         '        spvc_compiler_options_set_uint(opts, SPVC_COMPILER_OPTION_MSL_VERSION,'),
        ('@available(macOS 13.0, *)', '@available(iOS 16.0, *)'),
        ('        layer_.displaySyncEnabled = sync && !std::getenv("NFS_METAL_NO_VSYNC");',
         '        // iOS presentation is synchronized by Core Animation.\n#if !NFS_IOS\n        layer_.displaySyncEnabled = sync && !std::getenv("NFS_METAL_NO_VSYNC");'),
        ('layer_.displaySyncEnabled ? "on" : "off");', 'layer_.displaySyncEnabled ? "on" : "off");\n#endif'),
        ('    void queue_drawable(id<CAMetalDrawable> drawable, double interval, double hz, bool generated) {',
         '    void queue_drawable(id<CAMetalDrawable> drawable, double interval, double hz, bool generated) {\n'
         '#if TARGET_OS_SIMULATOR\n        // Simulator SDK omits timed presentation and presented-frame callbacks.\n'
         '        [cmd() presentDrawable:drawable];\n#else'),
        ('        [cmd() presentDrawable:drawable afterMinimumDuration:std::max(0.0, minimum)];',
         '        [cmd() presentDrawable:drawable afterMinimumDuration:std::max(0.0, minimum)];\n#endif'),
        ('                        [d addPresentedHandler:^(id<MTLDrawable> x) {',
         '#if !TARGET_OS_SIMULATOR\n                        [d addPresentedHandler:^(id<MTLDrawable> x) {'),
        ('                                counts->presented(x.presentedTime);\n'
         '                            }\n'
         '                        }];',
         '                                counts->presented(x.presentedTime);\n'
         '                            }\n'
         '                        }];\n#endif'),
        ('            const size_t row = size_t{ew} * f.bytes, image = row * eh;\n'
         '            id<MTLBuffer> buffer = nil;\n'
         '            size_t offset = 0;\n'
         '            uint8_t* staging = upload(image * slices, 256, buffer, offset);\n'
         '            detile(tl, ew, eh, 0, slices, staging);',
         '            size_t row = size_t{ew} * f.bytes, image = row * eh;\n'
         '            id<MTLBuffer> buffer = nil;\n'
         '            size_t offset = 0;\n'
         '            uint8_t* staging = nullptr;\n'
         '            if (f.compressed && ios_software_bc()) {\n'
         '                const size_t encoded_image = image;\n'
         '                std::vector<uint8_t> encoded(encoded_image * slices);\n'
         '                detile(tl, ew, eh, 0, slices, encoded.data());\n'
         '                const auto bc = ios_bc_format(f.format);\n'
         '                row = (size_t{width} * nfs::ios::bc_channels(bc) + 255) & ~size_t{255};\n'
         '                image = row * height;\n'
         '                staging = upload(image * slices, 256, buffer, offset);\n'
         '                std::memset(staging, 0, image * slices);\n'
         '                for (uint32_t z = 0; z < slices; ++z) {\n'
         '                    if (!nfs::ios::decode_bc(bc, std::span<const uint8_t>(encoded.data() + z * encoded_image, encoded_image),\n'
         '                            width, height, std::span<uint8_t>(staging + z * image, image), row))\n'
         '                        fatal("iOS BC texture decode failed for fmt %u, %ux%u", r.format, width, height);\n'
         '                }\n'
         '            } else {\n'
         '                staging = upload(image * slices, 256, buffer, offset);\n'
         '                detile(tl, ew, eh, 0, slices, staging);\n'
         '            }'),
    ])
    adapt("runtime/src/gpu/command_processor.cpp", [
        ('#include "gpu/backend.h"', '#include "gpu/backend.h"\n#include "IOSHost.h"'),
        ('        Submission s;', '        nfs::ios::wait_until_active();\n        Submission s;'),
        ('        batch_ts.clear();', '        nfs::ios::wait_until_active();\n        batch_ts.clear();'),
        ('#ifdef __APPLE__\n        if (host::window_open()', '#if NFS_IOS\n        g_backend = make_metal_backend();\n#elif defined(__APPLE__)\n        if (host::window_open()'),
        ('        if (host::window_open() && !(choice', '#if !NFS_IOS\n        if (host::window_open() && !(choice'),
        ('        else g_backend = make_null_backend();', '        else g_backend = make_null_backend();\n#endif'),
    ])
    adapt("runtime/src/gpu/vulkan/formats.cpp", [
        ('    VkFormatProperties p;', '#if NFS_IOS\n    return false; // Metal uses the portable fallback formats, no Vulkan device exists.\n#else\n    VkFormatProperties p;'),
        ('    return (p.optimalTilingFeatures & features) == features;', '    return (p.optimalTilingFeatures & features) == features;\n#endif'),
    ])
    adapt("runtime/src/host/display_settings.cpp", [
        ('#include <charconv>', '#include <charconv>\n#include <locale>\n#include <sstream>'),
        ('    const auto [end, error] = std::from_chars(text.data(), text.data() + text.size(), value);\n'
         '    if (text.empty() || error != std::errc{} || end != text.data() + text.size()) return std::nullopt;',
         '    // Floating-point from_chars is only available starting with iOS 26.\n'
         '    std::istringstream parser{std::string(text)};\n'
         '    parser.imbue(std::locale::classic());\n'
         '    parser >> std::noskipws >> value;\n'
         '    if (text.empty() || text.front() == \'+\' || parser.fail() || parser.peek() != std::char_traits<char>::eof()) return std::nullopt;'),
    ])
    info = {"runtime": revision, "nfs_patch_sha256": hashlib.sha256(patch.read_bytes()).hexdigest()}
    (destination / "source-info.json").write_text(json.dumps(info, indent=2))


if __name__ == "__main__":
    main()
