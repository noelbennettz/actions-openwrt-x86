# actions-openwrt-x86 — OpenWrt x86/64 images built by GitHub Actions

> This tree documents the current `main`. A release pins the sources it was built
> from in `SOURCES.txt`, whose `build-config` line names the commit of this
> repository; the `DOCS.md` at that commit is the documentation of that release.

[![OpenWrt](https://img.shields.io/badge/OpenWrt-branch%20openwrt--25.12-00B5E2)](https://github.com/openwrt/openwrt/tree/openwrt-25.12)
[![Target](https://img.shields.io/badge/target-x86%2F64%20generic-lightgrey)](DOCS.md#what-you-get)
[![NIC drivers](https://img.shields.io/badge/NIC%20drivers-92-blueviolet)](DOCS.md#network-drivers)
[![Licence](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

Two images come out of this repository, both for PCs, mini PCs and virtual
machines:

- **`default`** — Passwall with sing-box and Hysteria 2, configuration in
  [`.diffconfig`](.diffconfig).
- **`amneziawg`** — AmneziaWG with pbr for split routing, no Passwall,
  configuration in [`.diffconfig.awg`](.diffconfig.awg).

An image carries exactly one split-routing engine, so the two are alternatives
rather than halves of one system. Both are ordinary OpenWrt: the stock kernel and
package set plus what the configuration selects, with no forked or private
package and no patch file. [DOCS.md](DOCS.md) describes what each one contains.

## Requirements

64-bit x86 hardware or a hypervisor, UEFI or Legacy BIOS boot, and a way to write
an image to a disk: `dd`, balenaEtcher or Rufus. Nothing is installed on the
machine that runs the image.

To build it yourself: a GitHub account with Actions enabled. The build runs on a
GitHub-hosted runner with the built-in token, so no secret and no local toolchain
is needed. A local build needs a Linux host with the usual OpenWrt build
dependencies (`gawk`, `flex`, `bison`, `build-essential`).

## Use

Download one image from the newest release and write it to the target disk.

| Machine | Root filesystem | File |
| --- | --- | --- |
| UEFI | squashfs and overlay (recommended) | `openwrt-x86-64-generic-squashfs-combined-efi.img.gz` |
| Legacy BIOS | squashfs and overlay | `openwrt-x86-64-generic-squashfs-combined.img.gz` |
| UEFI | ext4 | `openwrt-x86-64-generic-ext4-combined-efi.img.gz` |
| Legacy BIOS | ext4 | `openwrt-x86-64-generic-ext4-combined.img.gz` |

Boot it. LuCI answers on `http://192.168.1.1` without a password; set one on the
first page before the router reaches a network. **System → System** names the
OpenWrt release, and **Network → Interfaces** lists `wan` and `lan`.

To update a running router, flash a newer image with "Keep settings" on. To move
between the two firmwares, flash with it off. To wipe the configuration or return
to another image, see [Removing it](DOCS.md#removing-it).

Images are built by hand: **Actions → Build OpenWrt → Run workflow**. The first
run takes about an hour; later runs are quicker because the package downloads and
the compiler cache are reused. Each release carries the images, their checksums,
an SBOM, the package list (`PACKAGES.txt`), the licence inventory
(`NOTICES.txt`), `SOURCES.txt` with every source commit it pinned, and
`REPRODUCE.txt`. To rebuild a release from exactly those sources, paste the values
of its `REPRODUCE.txt` into the two commit inputs — see
[DOCS.md#reproducing-a-release](DOCS.md#reproducing-a-release).

## Documentation

| File | Contents |
| --- | --- |
| [DOCS.md](DOCS.md) | What each firmware contains, the 92 network drivers, virtual machines and cloud guests, WAN protocols and IPv6, iptables, Passwall, AmneziaWG, languages, themes, releases, rebuilding, retention, repository layout, removal, FAQ |
| [SOURCE.md](SOURCE.md) | Where the source of a published image is (GPL-2.0 offer, `SOURCES.txt`) |
| [SECURITY.md](SECURITY.md) | What is maintained here and what belongs upstream, the supported release, how to report a vulnerability |
| [.diffconfig](.diffconfig) | Complete build configuration of the `default` firmware |
| [.diffconfig.awg](.diffconfig.awg) | Complete build configuration of the `amneziawg` firmware |
| [`.github/workflows/build-openwrt.yml`](.github/workflows/build-openwrt.yml) | The build: checkout, feeds, compile, attest, publish, housekeeping |
| [`.github/workflows/validate.yml`](.github/workflows/validate.yml) | Pull-request checks: lint, config validation, `make defconfig` dry run (no compile) |
| [`.github/workflows/smoke-qemu.yml`](.github/workflows/smoke-qemu.yml) | Boots a published image in QEMU and checks that LuCI answers |

## Licence

The build recipe in this repository — `.diffconfig`, `.diffconfig.awg`,
`diy-part1.sh`, `diy-part2.sh`, `files/` and the workflows — is [MIT](LICENSE),
inherited from the P3TERX template. A firmware image is an aggregate of OpenWrt
(GPL-2.0) and of packages that keep their own upstream licences, so an image is
not MIT; [SOURCE.md](SOURCE.md) states where the corresponding source of a given
image is.
