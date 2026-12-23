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

## Installer evidence for the December 23 candidates

The [app commit](https://github.com/parrsi01/securewave/commit/23094b44e6911e156e7317dc2a3069445dbda406)
passed [all five review jobs](https://github.com/parrsi01/securewave/actions/runs/51436405765),
including desktop tests. Local analysis was clean, 162 Flutter tests passed
and the isolated native helper and wrapper tests passed.

Both [native packaging jobs](https://github.com/parrsi01/securewave/actions/runs/51436405665)
passed. All four downloaded packages matched their SHA-256 sidecars. The
[window checks](https://github.com/parrsi01/securewave/actions/runs/51438665950)
ran those exact extracted Debian apps as regular users on native Ubuntu runners.
Both produced the same readable 1280 × 720 registration screenshot.
The workflow accepts a successful Linux candidates push run ID on master.
The matching screenshot SHA-256 was
`68ecac8798700e2bb0ebde3bd6e6f36a466cd68c8641fba41c11ba5dd5cd552a`.

| Candidate | SHA-256 of downloaded artifact |
| --- | --- |
| `securewave-vpn_1.0.0_arm64.deb` | `00beb5b3a45920324941f3aaf8ab015099fff4573caa8f8505f936afa4a3800e` |
| `securewave-vpn_1.0.0_amd64.deb` | `169ae05510162ba1b7518755d8680be4c10c85111013290d2e6a1f167c496f0b` |
| `securewave-vpn-1.0.0-1.x86_64.rpm` | `94da51922ed7eadbd29b31e80c1ee2a1f26498ec83345b560d225d00e0822788` |
| `securewave-vpn-1.0.0-1.aarch64.rpm` | `f1e25310888bc90fe6a0fe02d790476cd408514d64b32f6a0c75cd395837ce9b` |

| Environment | Evidence | Remaining work |
| --- | --- | --- |
| Ubuntu 24.04.5 x64, isolated QEMU guest | Fresh install, both services, authorized helper probe, changed boot ID, repeat service and probe checks, rendered account form with Softpipe, removal | Investigate a rendering crash with the default emulated software driver. Exercise hardware graphics and authenticated traffic. |
| Ubuntu 24.04.5 ARM64, isolated QEMU guest | Fresh install, changed boot ID, both services active, authorized helper probe and identical registration screens before and after reboot | Verify the same package with authenticated traffic and test removal. |
| Fedora 44 ARM64 container | RPM digest, DNF dependency resolution and shared libraries checked with installation scripts disabled | Install on a full systemd desktop with SELinux enabled. Check authorization, traffic, reboot and removal. |
| RPM x86_64 | Native package, payload comparison and ELF checks | Full distribution and desktop acceptance |

For a black window in a VM, try the following one-launch graphics workaround.
It produced a readable screen in the emulated x64 guest. The native x64 check
passed without the Softpipe override.

```sh
LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=softpipe securewave-vpn
```

On the development VM, the updated native debug window accepted a sign-in
against an isolated local API, displayed the Free account and 5 GB quota and
passed both in-app readiness checks. The VPN remained disconnected. This does not establish production WireGuard
acceptance. No new public release was made. Resolve outstanding backend
dependency alerts and review the product's free-use terms before broad public
rollout. The [repository license](../../LICENSE) currently reserves all rights.

## Follow-up on the connection failure

A local test account could sign in while its database listed zero VPN servers.
The API and Linux helper checks both passed in that state. Reproducing Connect
in the updated isolated Linux window showed the missing server in diagnostics
and a test-service message on the VPN screen. The app now checks eligible
WireGuard servers before opening a tunnel on a test backend. The production
configuration request remains authoritative for live connections.

The package results above apply to the linked app commit. Repeat installed
and authenticated tests on builds that include the redesigned screens and
server check before publishing them.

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
