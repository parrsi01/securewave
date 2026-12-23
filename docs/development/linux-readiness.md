# Linux desktop readiness

## Read-only baseline on 23 December 2026

The public catalog offered the 1.0.0 Ubuntu 24.04 **ARM64** Debian installer
from `a941ebd15e2a`. The website verifier passed four catalogs, three full
downloads with matching SHA-256, 45 retired routes, six device recommendations
and API readiness. The development VM had an older 1.0.0 installation from
`a9181ea8`, two active services and no active SecureWave interface. This
survey did not change the installation, account, routes or production data.

| Area | Capabilities at baseline | Limits and acceptance still required |
| --- | --- | --- |
| Accounts | Registration, sign-in, token restore, expired-session handling, local logout | Desktop Secret Service required. The app has no password reset flow. |
| VPN | Linux WireGuard, per-account local keys, automatic endpoint, recent peer handshake, route, traffic and public IP verification at connect | No manual server selection or alternative protocols. The external IP check depends on api.ipify.org. Verify DNS, IPv6 behavior and route restoration on each target. |
| Usage | 5 GB per UTC month for Free, cumulative session counters, local pending preview, persistent reporter | Check the usage ledger after disconnect, reconnect, quota exhaustion and account change. |
| Distribution | One published Ubuntu ARM64 package with desktop entry and system services | No automatic updater. There was no clean-install and reboot proof for the December package. |

## Candidate changes

The desktop now offers retry after keyring failures, password visibility controls,
the remaining allowance in plain view, measured byte rates and read-only API and
helper checks under Settings. Installation does not grant VPN access to all users.
If a graphical installer cannot identify the intended user, an administrator can
run `sudo securewave-authorize USER` for the correct desktop account. Sign out
of Linux and back in so group membership takes effect.

| CPU reported by Linux | Debian package | RPM candidate |
| --- | --- | --- |
| x86_64 | amd64 | x86_64 |
| aarch64 | arm64 | aarch64 |

The [Linux candidates workflow](../../.github/workflows/linux-packages.yml)
builds separately on native Ubuntu 24.04 runners. It tests the app and helper,
checks the ELF architecture of every binary, compares both extracted payloads
and records the clean source commit and checksums. Workflow artifacts are for
testing only. No workflow changes a download catalog or deploys a package.

The initial targets are Ubuntu 24.04 and compatible recent Debian desktops
with t64 libraries, and recent Fedora desktops for the experimental RPM. Test
each distribution separately. A Linux desktop needs compatible glibc, GTK 3,
OpenGL, Secret Service, systemd, systemd-resolved, iproute, iptables and
WireGuard. Check SELinux and the resolver on the actual target. An AppImage
alone cannot install the system services. Alpine/musl, 32-bit ARM, RISC-V,
non-systemd systems, immutable desktops and headless devices have no supported
installer in this release path.

## Building from a clean checkout

Install Flutter 3.41.4, clang, CMake, Ninja, pkg-config, GTK 3 and libsecret
development headers, dpkg, Python 3, rpm and cpio. From `securewave_app`,
run the commands below on each native CPU.

```sh
bash scripts/build_deb.sh
bash scripts/build_rpm.sh build/packaging/securewave-vpn_1.0.0_$(dpkg --print-architecture).deb
bash scripts/verify_packages.sh "$(dpkg --print-architecture)" "$(uname -m)"
```

For local x64 testing from ARM64, `bash scripts/build_deb.sh --cross-amd64`
also works with Clang/LLD, an extracted Ubuntu 24.04 amd64 sysroot with
libgtk-3-dev, libsecret-1-dev, libstdc++-13-dev and their dependencies,
and an x64 engine matching the Flutter SDK revision. Set
`SECUREWAVE_AMD64_SYSROOT` to the absolute merged-/usr sysroot,
`SECUREWAVE_X64_ENGINE` to the directory extracted from
`https://storage.googleapis.com/flutter_infra_release/flutter/<engine.stamp>/linux-x64-release/linux-x64-flutter-gtk.zip`
and `QEMU_X86_64` to the QEMU 10 user-mode executable. The script recompiles
the runner, plugin and helper, then compiles the matching Flutter kernel IR
with the x64 snapshot compiler. QEMU 8.2 crashed in the snapshot compiler
during validation. Use the native workflow for distribution candidates.

## Before publishing each exact package

1. Confirm CI, clean source and embedded metadata. Confirm the selected
   package upgrades the currently published version. Assign a new package
   revision before general release so existing 1.0.0 installs can upgrade.
2. Install in a clean desktop guest. Check both services, socket permissions,
   keyring, user authorization, launcher and cold start. Check behavior when
   a service, the network or the keyring becomes unavailable.
3. With an authorized test account, verify authentication, real handshake,
   tunnel traffic, changed egress, DNS, IPv6 behavior, usage reconciliation,
   disconnect and reconnect. Confirm normal routes, DNS and egress return.
4. Confirm the boot ID changes and repeat installed checks after reboot.
   Validate upgrades and clean removal. Follow the
   [installed test procedure](testing.md) and [release procedure](releasing.md).
5. Publish only accepted artifacts. For additional platforms, update catalog
   selection and website tests together. Verify actual public downloads,
   checksums and source markers. Keep untested platforms unavailable.
