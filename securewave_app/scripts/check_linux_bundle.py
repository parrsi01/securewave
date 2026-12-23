#!/usr/bin/env python3
"""Verify the Flutter bundle, including each native library, before packaging."""
import argparse
from pathlib import Path
import struct

MACHINES = {"arm64": 183, "amd64": 62}


def check_bundle(bundle: Path, architecture: str) -> None:
    required = {"securewave_app", "lib/libapp.so", "lib/libflutter_linux_gtk.so",
                "lib/libflutter_secure_storage_linux_plugin.so",
                "packaging/linux/securewave-helperd"}
    for name in required:
        if not (bundle / name).is_file():
            raise ValueError(f"Missing binary {name}")
    for binary in bundle.rglob("*"):
        if binary.is_symlink():
            raise ValueError(f"Unexpected symlink in bundle: {binary}")
        if not binary.is_file():
            continue
        with binary.open("rb") as stream:
            header = stream.read(20)
        if header[:4] != b"\x7fELF" and str(binary.relative_to(bundle)) not in required:
            continue
        if (len(header) != 20 or header[:6] != b"\x7fELF\x02\x01" or
                struct.unpack_from("<H", header, 18)[0] != MACHINES[architecture]):
            raise ValueError(f"Expected a 64-bit {architecture} ELF in {binary}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("architecture", choices=MACHINES)
    args = parser.parse_args()
    check_bundle(args.bundle, args.architecture)
