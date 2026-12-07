# Source of a published firmware image

The repository itself — the workflows, `.diffconfig`, `.diffconfig.awg`,
`diy-part1.sh`, `diy-part2.sh` and the `files/` overlay — is MIT (see
[LICENSE](LICENSE)) and is the complete build recipe. **An image built from it is
GPL-2.0 and friends**: the OpenWrt build system, the kernel and every package
keep their upstream licence. Nothing in an image is closed, and each release
states where its source is.

## What a release carries

1. `SOURCES.txt` pins the exact commit of OpenWrt and of every feed the build
   cloned. One line per repository, `name ref commit url`, so it names the
   branch, the full commit and where to fetch it; the `build-config` line does
   the same for this repository.
2. `REPRODUCE.txt` repeats those revisions in the form the `Build OpenWrt`
   workflow takes: `source_commit=` and `feed_commit=`.
3. `config.buildinfo` is the full `.config` the image was built with, and
   `feeds.buildinfo` lists the feeds it was built from.
4. `PACKAGES.txt` lists every installed package with its version, `NOTICES.txt`
   groups them by the licence they declare, and `sbom.spdx.json` is the SPDX SBOM
   of the release directory.
5. `SHA256SUMS` covers all of it, and every file is bound to the workflow run
   that produced it by a GitHub artifact attestation
   (`gh attestation verify <file> -R <owner>/<repo>`).

The build configuration of an image is the file named for its variant, read at
the `build-config` commit of `SOURCES.txt`: `.diffconfig` for the `default`
image, `.diffconfig.awg` for the `amneziawg` image. Flashing the image and
reading that file is enough to rebuild it.

## Feeds

Both variants start from the official `feeds.conf.default` (packages, luci,
routing, telephony, video), whose commits `SOURCES.txt` records like any other
repository. `diy-part1.sh` adds one set or the other:

| Image | Feeds added |
| --- | --- |
| `default` | `passwall_packages` and `passwall_luci` from the Openwrt-Passwall organisation, prepended so that their packages win over the identically named ones in the official feeds |
| `amneziawg` | `awg_openwrt` (kernel module, tools, protocol handler) and `awgsplit` (the one-page LuCI app), appended so that the official feeds keep their versions |

Every one of them is pinned at the commit the release was built from, not at
whatever its branch points to on the day someone reads this. The feeds are
cloned one commit deep, as `./scripts/feeds` does.

## Reading or rebuilding a component

```
git clone https://github.com/openwrt/openwrt -b openwrt-25.12
cd openwrt
git checkout "$(awk '$1=="openwrt"{print $3}' SOURCES.txt)"
./scripts/feeds update -a
./scripts/feeds install -a
```

For a given image, set `VARIANT` and run `diy-part1.sh` from this repository
before the feeds are installed; [DOCS.md](DOCS.md#building-locally) has the full
order, which matches what the workflow does.

## Changes to upstream sources

There are no patch files and no private packages. `diy-part2.sh` makes the edits,
and [DOCS.md](DOCS.md#what-you-get) lists them: it strips the serial console from
the x86 image Makefile, removes two LuCI protocol modules whose back end is not
in the image, and, for `amneziawg` only, removes the menu file of
`luci-proto-amneziawg` so that one LuCI page remains. They live in this
repository as a readable script, not as an opaque patch queue.
