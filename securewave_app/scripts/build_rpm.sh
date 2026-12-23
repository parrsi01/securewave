#!/usr/bin/env bash
# Use the exact app, helper and lifecycle scripts from the checked Debian package.
set -euo pipefail
deb="$(realpath "${1:?Pass the path to the candidate .deb}")"
out="$(dirname "$deb")"
test "$(dpkg-deb -f "$deb" Package)" = securewave-vpn
(cd "$out" && sha256sum -c "$(basename "$deb").sha256")
version="$(dpkg-deb -f "$deb" Version)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
arch="$(dpkg-deb -f "$deb" Architecture)"
case "$arch" in
  arm64) target=aarch64 ;;
  amd64) target=x86_64 ;;
  *) exit 1 ;;
esac
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
dpkg-deb -R "$deb" "$tmp/payload"
python3 "$(dirname "$0")/check_linux_bundle.py" "$tmp/payload/usr/lib/securewave" "$arch"
test "$(cat "$tmp/payload/usr/share/securewave/release/package-architecture")" = "$arch"
# The lifecycle scripts use positional parameters and percent signs. Translate
# only the package-manager verbs, escaping literal RPM macro characters.
scriptlet() { sed -e '1d' -e 's/%/%%/g' "$tmp/payload/DEBIAN/$1"; }
{
cat <<SPEC
%global debug_package %{nil}
%global _build_id_links none
%global __os_install_post %{nil}
%global __requires_exclude ^libflutter_.*$
Name: securewave-vpn
Version: $version
Release: 1
Summary: SecureWave WireGuard desktop client
License: LicenseRef-Proprietary
Requires: bash, ca-certificates, python3, systemd, systemd-resolved, shadow-utils
Requires: iproute, iptables, wireguard-tools, gtk3, libsecret, libglvnd-egl, libglvnd-gles
Recommends: gnome-keyring

%description
SecureWave Linux client with systemd WireGuard helper and usage reporter.

%install
mkdir -p %{buildroot}
cp -a %{_topdir}/payload/usr %{buildroot}/

%pre -p /bin/bash
if ip link show dev sw-wg >/dev/null 2>&1; then
  echo "Disconnect SecureWave before installing." >&2
  exit 1
fi

%post -p /bin/bash
set -- configure
SPEC
scriptlet postinst
cat <<'SPEC'
%preun -p /bin/bash
[[ "$1" == 0 ]] || exit 0
set -- remove
SPEC
scriptlet prerm
cat <<'SPEC'
%postun -p /bin/bash
[[ "$1" == 0 ]] || exit 0
set -- remove
SPEC
scriptlet postrm
cat <<'SPEC'
%files
/usr/bin/securewave-vpn
/usr/sbin/securewave-authorize
/usr/lib/securewave
/usr/lib/tmpfiles.d/securewave-helper.conf
/usr/share/securewave
/usr/share/icons/hicolor/256x256/apps/securewave-vpn.png
/usr/share/applications/securewave-vpn.desktop
SPEC
} > "$tmp/securewave.spec"
rpmbuild --define "_topdir $tmp" --target "$target" -bb "$tmp/securewave.spec"
rpmfile="securewave-vpn-$version-1.$target.rpm"
test "$(rpm -qp --qf '%{ARCH}' "$tmp/RPMS/$target/$rpmfile")" = "$target"
cp "$tmp/RPMS/$target/$rpmfile" "$out/"
cp "$deb.source-sha256" "$out/$rpmfile.source-sha256"
(cd "$out" && sha256sum "$rpmfile" > "$rpmfile.sha256")
