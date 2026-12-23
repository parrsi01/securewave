#!/usr/bin/env bash
# Called after the ARM64 release build. Reuse only assets and the matching
# Linux kernel IR. Every native executable and shared library targets x86-64.
set -euo pipefail
cd "$(dirname "$0")/.."
sysroot="${SECUREWAVE_AMD64_SYSROOT:?Set the extracted amd64 sysroot}"
engine="${SECUREWAVE_X64_ENGINE:?Set the matching x64 Flutter engine directory}"
qemu="${QEMU_X86_64:-qemu-x86_64-static}"
compiler="${CLANGXX:-clang++}"
native=build/linux/arm64/release/bundle
out=build/linux/cross-amd64/release/bundle
plugin=linux/flutter/ephemeral/.plugin_symlinks/flutter_secure_storage_linux/linux
kernel=
for snapshot in .dart_tool/flutter_build/*/app.so; do
  if cmp -s "$snapshot" "$native/lib/libapp.so"; then
    kernel="$(dirname "$snapshot")/app.dill"
    break
  fi
done
[[ -f "$kernel" ]] || { echo "No matching Flutter kernel IR." >&2; exit 1; }
[[ "$sysroot" = /* && "$engine" = /* && -f "$sysroot/usr/lib64/ld-linux-x86-64.so.2" ]] ||
  { echo "Expected absolute engine and sysroot paths with the x64 loader." >&2; exit 1; }
rm -rf "$out"
mkdir -p "$out/lib"
cp -a "$native/data" "$native/packaging" "$out/"
rm -f "$out/packaging/linux/securewave-helperd"
cp "$engine/libflutter_linux_gtk.so" "$out/lib/"
export PKG_CONFIG_SYSROOT_DIR="$sysroot"
export PKG_CONFIG_LIBDIR="$sysroot/usr/lib/x86_64-linux-gnu/pkgconfig:$sysroot/usr/share/pkgconfig"
unset PKG_CONFIG_PATH
pkg-config --exists gtk+-3.0 libsecret-1 gio-2.0
read -r -a gtk <<<"$(pkg-config --cflags --libs gtk+-3.0)"
read -r -a glib <<<"$(pkg-config --cflags --libs gio-2.0)"
read -r -a secret <<<"$(pkg-config --cflags --libs libsecret-1)"
cxx=("$compiler" --target=x86_64-linux-gnu --sysroot="$sysroot" -fuse-ld=lld
     -std=c++14 -O3 -DNDEBUG -fPIC -Wall -Werror -Wl,-z,relro,-z,now
     -I"$engine" -Ilinux -I"$plugin/include" '-DAPPLICATION_ID="com.example.securewave_app"')
"${cxx[@]}" linux/helperd/securewave_helperd.cc "${glib[@]}" -o "$out/packaging/linux/securewave-helperd"
"${cxx[@]}" -shared -fvisibility=hidden -DFLUTTER_PLUGIN_IMPL -Wno-error=deprecated-literal-operator \
  "$plugin/flutter_secure_storage_linux_plugin.cc" "${gtk[@]}" "${secret[@]}" \
  -L"$out/lib" -lflutter_linux_gtk -Wl,-soname,libflutter_secure_storage_linux_plugin.so \
  -o "$out/lib/libflutter_secure_storage_linux_plugin.so"
"${cxx[@]}" linux/runner/main.cc linux/runner/my_application.cc linux/flutter/generated_plugin_registrant.cc \
  -L"$out/lib" -lflutter_secure_storage_linux_plugin -lflutter_linux_gtk "${gtk[@]}" \
  '-Wl,-rpath,$ORIGIN/lib' -o "$out/securewave_app"
"$qemu" -L "$sysroot" "$engine/gen_snapshot" --deterministic --snapshot_kind=app-aot-elf \
  --elf="$out/lib/libapp.so" --strip "$kernel"
python3 scripts/check_linux_bundle.py "$out" amd64
