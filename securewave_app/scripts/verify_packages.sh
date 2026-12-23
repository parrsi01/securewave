#!/usr/bin/env bash
# Verify the downloaded archives, not just the build staging directory.
set -euo pipefail
cd "$(dirname "$0")/.."
app=$PWD
arch="${1:?Expected Debian CPU name}"
rpm_arch="${2:?Expected RPM CPU name}"
version="$(awk '/^version:/ {print $2; exit}' pubspec.yaml)"
sha="$(git rev-parse HEAD)"
test -z "$(git status --porcelain --untracked-files=all)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd build/packaging
deb="securewave-vpn_${version}_$arch.deb"
rpmfile="securewave-vpn-$version-1.$rpm_arch.rpm"
sha256sum -c "$deb.sha256" "$rpmfile.sha256"
test "$(dpkg-deb -f "$deb" Architecture)" = "$arch"
test "$(dpkg-deb -f "$deb" Version)" = "$version"
test "$(rpm -qp --qf '%{ARCH} %{VERSION}' "$rpmfile")" = "$rpm_arch $version"
dpkg-deb -R "$deb" "$tmp/deb"
mkdir "$tmp/rpm"
rpm2cpio "$rpmfile" | (cd "$tmp/rpm" && cpio --quiet -idm)
diff -qr "$tmp/deb/usr" "$tmp/rpm/usr"
for file in "$deb" "$rpmfile"; do
  grep -Fxq "commit=$sha" "$file.source-sha256"
  grep -Fxq 'dirty=false' "$file.source-sha256"
done
for format in deb rpm; do
  root="$tmp/$format/usr"
  release="$root/share/securewave/release"
  test "$(cat "$release/source-sha")" = "$sha"
  test "$(cat "$release/source-tree-state")" = clean
  test "$(cat "$release/package-architecture")" = "$arch"
  test "$(cat "$release/helper-contract")" = 15
  test "$(cat "$release/app-version")" = "$version"
  test -x "$root/bin/securewave-vpn"
  test -x "$root/sbin/securewave-authorize"
  cmp "$root/share/securewave/packaging/linux/securewave-helperd" "$root/lib/securewave/packaging/linux/securewave-helperd"
  python3 "$app/scripts/check_linux_bundle.py" "$root/lib/securewave" "$arch"
done
echo "Verified $arch and $rpm_arch packages at $sha."
