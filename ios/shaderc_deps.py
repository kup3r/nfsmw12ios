#!/usr/bin/env python3
"""Fetch the three compiler dependencies pinned by shaderc v2024.4.

The upstream sync helper clones complete histories and test-only dependencies.
An iOS release build needs these exact three source checkouts only.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import sys
from prepare import checkout

DEPENDENCIES = (
    ("glslang", "https://github.com/KhronosGroup/glslang.git", "a0995c49ebcaca2c6d3b03efbabf74f3843decdb"),
    ("spirv-headers", "https://github.com/KhronosGroup/SPIRV-Headers.git", "3f17b2af6784bfa2c5aa5dbb8e0e74a607dd8b3b"),
    ("spirv-tools", "https://github.com/KhronosGroup/SPIRV-Tools.git", "4d2f0b40bfe290dea6c6904dafdf7fd8328ba346"),
)

if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    manifest = (root / "DEPS").read_text()
    for _, _, revision in DEPENDENCIES:
        if revision not in manifest:
            raise SystemExit("shaderc DEPS changed: update the pinned dependency list explicitly")
    def fetch(dependency):
        name, url, revision = dependency
        checkout(url, revision, root / "third_party" / name)
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(fetch, DEPENDENCIES))
