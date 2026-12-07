# actions-openwrt-x86

> This tree documents the current `main`. A release pins the sources it was built
> from in `SOURCES.txt`, whose `build-config` line names the commit of this
> repository; the `DOCS.md` at that commit documents that release.

The repository builds two OpenWrt images for x86/64 machines from the official
source. Both use the stock kernel, the stock package set and the official feeds,
plus what their configuration selects: no forked package, no private feed, no
patch file.

| | `default` | `amneziawg` |
| --- | --- | --- |
| Split routing | Passwall, sing-box and Hysteria 2 | pbr, policies by address |
| Configuration | [`.diffconfig`](.diffconfig) | [`.diffconfig.awg`](.diffconfig.awg) |
| LuCI entry | **Services → Passwall** | **Network → AmneziaWG** |
| Release tag | `OpenWrt_openwrt-25.12_<stamp>` | the same with `_awg` appended |

An image carries exactly one split-routing engine. Two would write rules into the
same firewall tables and compete for the same packets, so the pair is a choice,
not a set. The workflow's `variant` input decides which configuration is built,
and moving between them is a clean install (`sysupgrade -n`): the UCI sections of
the engine that is not there would otherwise survive into an image without the
package that owns them.

## Contents

- [What you get](#what-you-get)
- [Flash an image](#flash-an-image)
- [Passwall (the `default` image)](#passwall-the-default-image)
- [AmneziaWG (the `amneziawg` image)](#amneziawg-the-amneziawg-image)
- [Network drivers](#network-drivers)
- [Virtual machines and cloud guests](#virtual-machines-and-cloud-guests)
- [WAN protocols and IPv6](#wan-protocols-and-ipv6)
- [iptables and ip6tables](#iptables-and-ip6tables)
- [Languages and themes](#languages-and-themes)
- [Releases and artefacts](#releases-and-artefacts)
- [Boot smoke test](#boot-smoke-test)
- [Updating and rebuilding](#updating-and-rebuilding)
- [Reproducing a release](#reproducing-a-release)
- [Building locally](#building-locally)
- [Retention](#retention)
- [Repository layout](#repository-layout)
- [Removing it](#removing-it)
- [FAQ](#faq)
- [Credits](#credits)

## What you get

A router that boots, answers on `http://192.168.1.1` and needs no driver hunting:
the network adapters of nearly every PC, mini PC, server and virtual machine are
probed on first boot. On top of a stock OpenWrt come one split-routing UI, the
legacy iptables stack that third-party plug-ins still expect, full IPv6 with
prefix delegation, seven LuCI languages and three themes.

| Component | Choice |
| --- | --- |
| Source | official `openwrt/openwrt`, the branch named in the build workflow |
| Target | `x86/64`, device `generic`, 16 MB kernel partition, 1024 MB rootfs |
| Package manager | `apk`; the branch this repository tracks replaced `opkg`, so a plug-in script that calls `opkg` fails |
| Configuration | `.diffconfig` or `.diffconfig.awg`, each complete on its own; the workflow picks one with its `variant` input |
| Feeds | the official `feeds.conf.default`, plus what `diy-part1.sh` adds per variant (see [SOURCE.md](SOURCE.md#feeds)) |
| LuCI | the official `luci` collection, HTTPS with a self-signed certificate, UPnP IGD via `luci-app-upnp` and `miniupnpd-nftables` |
| Themes | Material (default), OpenWrt 2020, Bootstrap |
| Languages | Arabic, English, Spanish, French, Russian, Simplified Chinese, Traditional Chinese |
| Microcode | `intel-microcode` and `amd64-microcode`, loaded at boot |
| Firewall | `firewall4` (nftables), plus the full legacy xtables stack |
| Extras | no serial console by default, `accept_ra=2` on WAN for SLAAC |

`diy-part2.sh` is the only place that touches upstream sources: three `sed`
expressions on the x86 image Makefile remove the serial console, two LuCI
protocol modules are deleted because their back end is not in the image, and for
`amneziawg` the menu file of `luci-proto-amneziawg` goes as well. There is no
patch file anywhere in the repository.

The image boots on the VGA console. Upstream x86 images append
`console=ttyS0,<baud>n8` last, which makes `/dev/console` the serial port; on a
board that exposes a COM port or serial redirection (Intel AMT SOL, IPMI, a
phantom SuperIO UART) a write to that UART can stall and the boot hangs for
minutes. `ENABLE_SERIAL_CONSOLE=1` at the top of `diy-part2.sh` restores the
upstream behaviour.

LuCI can flash an image by itself: **System → Backup / Flash Firmware** from
`luci-mod-system` uploads the file to `/tmp/firmware.bin`, validates it with
`sysupgrade --test`, prints its SHA-256 and offers a forced upgrade.

## Flash an image

Download one file from the newest release.

| Machine | Root filesystem | File |
| --- | --- | --- |
| UEFI | squashfs and overlay | `openwrt-x86-64-generic-squashfs-combined-efi.img.gz` |
| Legacy BIOS | squashfs and overlay | `openwrt-x86-64-generic-squashfs-combined.img.gz` |
| UEFI | ext4 | `openwrt-x86-64-generic-ext4-combined-efi.img.gz` |
| Legacy BIOS | ext4 | `openwrt-x86-64-generic-ext4-combined.img.gz` |

Write it to the target disk with `dd`, balenaEtcher or Rufus, or from an OpenWrt
that already runs with `sysupgrade -n <file>`. Squashfs keeps the root filesystem
read-only and puts changes in an overlay, which is what makes a factory reset and
"keep settings" possible; ext4 is a plain writable root and gives that path up.
Most machines want the squashfs UEFI image.

After the first boot:

- LuCI answers on `http://192.168.1.1` without a password. Set one before the
  router reaches a network.
- **System → System** names the OpenWrt release, and the theme selector and the
  language selector are on the same page.
- **Network → Interfaces** lists `wan` as a DHCP client and `lan` on
  `192.168.1.1/24`.
- The package manager lists the packages that came with the image.

The HTTPS certificate is self-signed, so a browser warns once. A machine that
never answers on `192.168.1.1` is usually booting from another disk, or holds a
serial console setting that this firmware does not use.

There is no rollback partition and no second slot. To go back, flash another
image the same way: a stock image from `downloads.openwrt.org`, or an earlier
release of this repository. Keep the previous file until the new one has booted.
Keeping settings is safe within the same variant and filesystem type; a switch
between squashfs and ext4, or between the two firmwares, needs
`sysupgrade -n <file>`.

## Passwall (the `default` image)

`diy-part1.sh` prepends two feeds from the Openwrt-Passwall organisation to
`feeds.conf.default`:

```
src-git passwall_packages https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git;main
src-git passwall_luci     https://github.com/Openwrt-Passwall/openwrt-passwall.git;main
```

They go first so that their `xray-core`, `sing-box`, `microsocks` and `smartdns`
win over the identically named packages in the official feeds.

Only the sing-box and Hysteria 2 cores are built. Every other core option is
switched off — Xray, the V2ray and Xray plug-ins, both Shadowsocks variants,
Simple-Obfs, SmartDNS, Haproxy, NaiveProxy and Shadow-TLS; Shadowsocks-Rust alone
would pull the whole Rust toolchain into the build. The lines that do it are in
`.diffconfig`, and the versions that came out are in the release's
`PACKAGES.txt` and `feeds.buildinfo`.

Two extra packages exist so that split routing works on a router that cannot
reach GitHub:

- `geoview` converts the geosite and geoip tags that Passwall's rule lists use
  into sing-box rule-sets. Without the binary, Passwall switches split routing
  off.
- `v2ray-geodata` puts `geoip.dat` and `geosite.dat` in the image, so the rule
  sets are there before Passwall's online rule update has ever run.

Transparent proxying uses the nftables path, selected automatically because the
image runs `firewall4`. `dnsmasq-full`, `ip-full` and the `kmod-nft-tproxy` /
`kmod-nft-socket` packages it needs are part of the configuration; so are
`kmod-inet-diag` and `kmod-netlink-diag`, which sing-box uses to read connection
state. The UI is **Services → Passwall**.

## AmneziaWG (the `amneziawg` image)

Configuration in [`.diffconfig.awg`](.diffconfig.awg); `diy-part1.sh` appends the
`awg_openwrt` and `awgsplit` feeds for this variant only. There is no Passwall
package, no sing-box, no Hysteria 2 and no Geoview in the image.

| Piece | What it provides |
| --- | --- |
| `kmod-amneziawg` | the kernel module. It is bound to the kernel it was built against, so an AmneziaWG update arrives with a new firmware, not as a package upgrade |
| `amneziawg-tools` | `awg` and the netifd handler `/lib/netifd/proto/amneziawg.sh`, which exposes the protocol's options as UCI: header protection, random trailers, cookies, `awg_i1`–`awg_i5`, the rekey and keepalive timings, and the handshake attempt limit |
| `luci-proto-amneziawg` | the interface and peer form, the parameter editor and the `vpn://` / `.conf` importer. Its own menu entry is removed so that one page remains; a raw interface is still editable under **Network → Interfaces** |
| `pbr` | the split-routing engine: policy rules whose `src_addr` and `dest_addr` take IPv4, IPv6 and domain names in the same list, grouped into nft sets by type. `luci-app-pbr` is not installed, so policies are written by the page below |
| `dnsmasq`'s nft-set support | what pbr uses for domain and `nftset` policies. Routing here is by address only, so nothing depends on it; pbr logs `warningResolverNotSupported` and carries on when the support is absent |
| `/etc/awg-variant` | marks the image; without the file the image is the `default` one |

`route_allowed_ips` stays `0`. The tunnel must not take over the main routing
table: policy, and with it failover, is decided in one place, by pbr, instead of
being split between the peer configuration and the rules.

Two behaviours sit outside the UI and are worth knowing before you debug a
tunnel. `awg setconf` rejects `Address` and `MTU` — they are wg-quick keys, and
the netifd handler sets them separately, so pasting a `.conf` into `awg setconf`
by hand fails on those two lines. A configuration that netifd rejects is retried
every five seconds for as long as the interface stays up, and
`ubus call network.interface.<name> status` reports only `errors[0].code`; the
reason itself is in `logread`.

### The one-page UI

**Network → AmneziaWG** is the whole interface; the raw protocol form is one
click away inside it. It comes from the `awgsplit` feed
([luci-app-awg-split](https://github.com/noelbennettz/luci-app-awg-split)), which
`diy-part1.sh` adds for this variant, so a release pins the UI commit in
`SOURCES.txt` like any other feed.

- **Connection**: paste a `vpn://` link or an AmneziaWG `.conf` and press Add. The
  interface and its peer are created and brought up; the row shows live state,
  traffic counters, and a Settings fold with the display name, the `DNS =`
  server that connection carried, the boot switch and a `.conf` download.
  The first connection starts in all-traffic mode, so the tunnel carries
  something without a second step; connections added later join the egress
  order. Nothing has to be typed into a protocol form.
- **Split routing**: two modes, all traffic or only the list, and one paste box
  that takes IPv4 and IPv6 addresses and networks with `#` comments and mixed
  separators. Apply writes the pbr policy. The list decides what uses the VPN,
  not the `AllowedIPs` of the pasted file. Lines that cannot be read, domain
  names among them, are reported with their number and left out; the rest is
  applied.
- **DNS**: one switch, on by default, sends the router's own lookups to the
  `DNS =` server of the pasted file, through the connection that currently
  carries traffic. It follows failover: with no fresh handshake the resolver
  falls back to the WAN, so the router stays usable while the VPN is down. A file
  without a `DNS =` line cannot carry lookups, and the page says so.
- **Failover**: the egress order is a list. A procd watchdog (`failover.sh`)
  keeps the policy on the first tunnel whose handshake is fresh, switches only
  after two dead rounds, comes back after `recover_after` seconds, and on total
  loss either lets traffic use the WAN (`fail_open`) or keeps the listed
  destinations blocked. Reordering and changing fail-open apply immediately.
  "Currently using" appears only for a tunnel that has answered recently;
  otherwise the page says the destinations are blocked or using the WAN.

The page carries a catalogue for each non-English language of the image and
follows the LuCI language setting; English is its source language. It is a
package of its own, so its strings change when its feed changes, not with the
firmware.

## Network drivers

92 driver packages: 69 Ethernet controllers, 20 Ethernet PHYs, and 3 that belong
to a virtual machine, a cloud host or an AMD SoC. They are counted per package,
not per chip — `r8169` alone covers the Realtek RTL8111/8168/8125 family — and the
set is the same in both configurations. Every wired adapter a PC, mini PC, server
or virtual machine is likely to present is therefore probed at boot.

| Vendor | Drivers | Count |
| --- | --- | --- |
| Intel | `e100` `e1000` `e1000e` `igb` `igbvf` `igc` `ixgbe` `ixgbevf` `i40e` `iavf` `ice` `dwmac-intel` | 12 |
| Realtek | `r8169` (RTL8111/8168/8125) `8139too` `8139cp` | 3 |
| Atheros/Qualcomm Attansic | `atl1` `atl1c` `atl1e` `atl2` `alx` | 5 |
| Aquantia / Marvell AQtion | `atlantic` (AQC107/108/111/112) | 1 |
| Broadcom | `tg3` `bnx2` `bnx2x` `bnxt-en` `b44` | 5 |
| NVIDIA nForce | `forcedeth` | 1 |
| Marvell / SysKonnect | `skge` `sky2` | 2 |
| Mellanox ConnectX | `mlx4-core` `mlx5-core` | 2 |
| Server / 10G+ | `qlcnic` `be2net` `sfc` `sfc-falcon` `sfc-siena` `hinic` `lan743x` `et131x` `mhi-net` | 9 |
| Legacy / soft-router | `natsemi` `ne2k-pci` `pcnet32` `tulip` `3c59x` `via-rhine` `via-velocity` `sis190` `sis900` `r6040` | 10 |
| USB Ethernet | `usb-net` `asix` `asix-ax88179` `aqc111` `cdc-ether` `cdc-eem` `cdc-ncm` `cdc-subset` `dm9601-ether` `kaweth` `lan78xx` `mcs7830` `pegasus` `rndis` `rtl8150` `rtl8152` `smsc75xx` `smsc95xx` `sr9700` | 19 |
| Virtual machine / cloud | `vmxnet3` `amazon-ena` | 2 |
| On-board 10G | `amd-xgbe` | 1 |
| PHY | `phy-realtek` `phy-marvell` `phy-marvell-10g` `phy-broadcom` `phy-aquantia` `phy-micrel` `phy-motorcomm` `phy-microchip` `phy-smsc` `phy-vitesse` `phy-amd` `phy-aeonsemi-as21xxx` `phy-airoha-en8811h` `phy-ax88796b` `phy-bcm7xxx` `phy-bcm84881` `phy-intel-xway` `phy-maxlinear` `phy-qca83xx` `phy-rtl8261n` | 20 |

Every name in the table appears in both configuration files as
`CONFIG_PACKAGE_kmod-<name>=y`, with the USB row spelled `kmod-usb-net-<name>`.
The package definitions come from the OpenWrt tree and not from a feed:
`package/kernel/linux/modules/netdevices.mk` and `.../usb.mk`, plus
`target/linux/x86/modules.mk` for `kmod-dwmac-intel` and `kmod-amd-xgbe`.

Notes:

- `virtio-net`, `hv_netvsc` and `xen-netfront` are built into the x86/64 kernel,
  so no package is needed for them; `veth` is a module and comes from
  `kmod-veth`.
- The official tree has no `r8125` or `r8168`. 2.5G Realtek adapters are handled
  by `r8169`.
- `kmod-niu` is absent because `niu` is SPARC-only and its package would be
  empty on x86.
- `kmod-phy-at803x` is absent because `AT803X_PHY` depends on `REGULATOR` and the
  x86 kernel configuration leaves the regulator framework off, so the symbol can
  never be built here. AR803x PHYs sit on ARM and embedded boards.
- Every driver in the table ships with the OpenWrt tree, so the kernel
  configuration step needs no hand-written symbol.

### Adapters this image does not carry

Nine server and cloud adapters have no `kmod-*` package anywhere in the OpenWrt
branch this repository tracks: no `KernelPackage/` is defined for `enic`,
`ionic`, `idpf`, `libwx`, `ngbe`, `txgbe`, `nfp`, `gve` or `mana` in
`package/kernel/linux/modules/`. `scripts/validate-diffconfig.sh` fails a pull
request that asks for a `kmod-*` without an upstream definition, so a
configuration cannot drift into asking for one.

| Driver | Hardware | What to use instead |
| --- | --- | --- |
| `enic` | Cisco VIC (UCS B/C series) | a supported PCIe NIC passed through, or `e1000e` / `vmxnet3` in a VM |
| `ionic` | AMD Pensando DSC-100/200 | the NIC's management port, or a supported card |
| `idpf` | Intel Infrastructure Processing Unit (E2000) | `ice` / `i40e` on the host-facing port |
| `libwx`, `ngbe`, `txgbe` | Wangxun 1G/10G (NGBe/TXGBe) | another PCIe NIC; `r8169` for common desktop cards |
| `nfp` | Netronome Agilio SmartNIC | the host's onboard NIC |
| `gve` | Google gVNIC (Compute Engine) | a machine type with `virtio-net`, the default NIC there |
| `mana` | Microsoft Azure MANA | an Azure size that exposes `hv_netvsc`, which is built into the kernel |

Writing a package for one of them in a local `package/kernel/extra-nics/` tree
does not work either. Those drivers expose kernel Kconfig prompts that no shipped
configuration answers, and OpenWrt builds with `FAIL_ON_UNCONFIGURED=1`, so the
build stops at the first unanswered prompt instead of producing a bigger image. A
`default y` in the driver's own Kconfig does not help: `conf` looks for a value
in `.config`, not for a default.

In your own fork the recipe is a `KernelPackage` whose `KCONFIG` names the
driver's kernel symbol, an explicit answer for every symbol that driver depends
on, and the matching `CONFIG_PACKAGE_kmod-<driver>=y` in both configuration
files. `scripts/validate-diffconfig.sh` objects until the package exists in the
tree it checks against, which is the point of the gate.

## Virtual machines and cloud guests

Nothing has to be patched for a virtual machine: for every selected `kmod-*`
package, OpenWrt writes that package's `KCONFIG` entry into the kernel `.config`
itself.

| Hypervisor / cloud | NIC | State |
| --- | --- | --- |
| KVM, QEMU, Proxmox, OpenStack, OCI, Alibaba, Tencent, Huawei Cloud, Hetzner | `virtio-net` | built into the kernel |
| Hyper-V, Azure Gen2 VMs | `hv_netvsc` | built into the kernel |
| Xen (older EC2, some VPS) | `xen-netfront` | built into the kernel |
| VMware ESXi / vSphere | `vmxnet3` | `kmod-vmxnet3`, `e1000e` also works |
| AWS Nitro (c5/m5/r5/t3 …) | `ena` | `kmod-amazon-ena` |
| Azure MANA, newer Azure sizes | `mana` | not shipped, see above |
| Google Compute Engine with gVNIC only | `gve` | not shipped, see above |
| Intel IPU / Mount Evans | `idpf` | not shipped, see above |

The Hyper-V and Xen drivers are compiled in rather than loaded, because the
x86/64 kernel configuration of the branch already sets them to `=y`, so a guest
gets its NIC before any module is loaded. An Azure size whose NIC is `mana`, and
a Compute Engine machine type that offers only gVNIC, boot without a network;
choose a generation or machine type that exposes `hv_netvsc`, `virtio-net` or
`e1000e`.

Also installed for guest use: `kmod-tun`, `kmod-veth`, `kmod-macvlan`,
`kmod-ipvlan`, `kmod-ifb` and `kmod-dummy`, which is what containers, tunnels and
traffic shaping need.

## WAN protocols and IPv6

**Network → Interfaces → Add new interface** offers the protocols that have both
a handler and a UI module in the image: the intersection of
`ubus call network get_proto_handlers` and the installed protocol pages. Nothing
whose back end is missing is offered.

| Entry | proto | Back end |
| --- | --- | --- |
| Static address | `static` | netifd |
| DHCP client | `dhcp` | netifd and busybox `udhcpc` |
| Unmanaged | `none` | LuCI |
| PPP | `ppp` | `ppp` |
| PPPoE | `pppoe` | `ppp` and `ppp-mod-pppoe` |
| DHCPv6 client | `dhcpv6` | `odhcp6c`, address and prefix delegation |
| Relay bridge | `relay` | `relayd` and `luci-proto-relay` |

**PPTP** and **PPPoA** are the exception, and `diy-part2.sh` handles it:
`ppp.sh` from the `ppp` package registers both handlers, but `ppp-mod-pptp` and
`ppp-mod-pppoa` are not selected, so the two entries would appear and then fail.
Their UI modules are deleted instead (`HIDE_UNUSABLE_PROTOS=1`).

`ppp` and `ppp-mod-pppoe` are not named in either configuration file: they arrive
through the `router` default package set in `include/target.mk`, which also brings
`dnsmasq`, `firewall4`, `nftables`, `odhcp6c` and `odhcpd-ipv6only`;
`dnsmasq-full` replaces `dnsmasq`.

Bonding is a device, not an interface protocol. With `kmod-bonding` installed,
LuCI offers **Bonding/Aggregation device** in **Devices → Add device
configuration** — the entry appears when `/sys/module/bonding` exists. Create the
bond there and put one of the protocols above on top of it. `proto-bonding`, the
legacy UCI protocol, is installed too, but upstream has no LuCI page for it.

IPv6 is complete out of the box. The kernel has IPv6 built in, `odhcp6c` is the
DHCPv6 client, `odhcpd-ipv6only` provides router advertisements and the DHCPv6
server for the LAN, and `luci-proto-ipv6` provides the UI. `firewall4` covers both
families and no NAT66 rule is installed, so a globally addressed IPv6 stays
end-to-end routable. The default `wan` is a DHCP client, for which
`bin/config_generate` creates `wan6`; with no `reqprefix` set, `odhcp6c` sends
IA_PD without a length hint and accepts what the ISP delegates.

One adjustment is shipped: OpenWrt's `/etc/init.d/sysctl` sets `accept_ra` to `0`
on every interface at boot, which would leave a WAN interface without an address
from a router advertisement. `files/etc/sysctl.d/20-ipv6-accept-ra.conf` sets
`net.ipv6.conf.all.accept_ra=2` and `...default.accept_ra=2` so that SLAAC works
out of the box. Comment those lines out for strict RA filtering.

### Prefix delegation to child routers

`odhcpd-ipv6only` is also a DHCPv6-PD server. A downstream router that asks with
IA_PD receives a sub-prefix of the prefix on the LAN interface, and odhcpd
installs the route back to that router's link-local address; no extra route or
firewall rule is needed. It works when all of these hold:

- the ISP delegates more than a single `/64` — `/60`, `/56` and larger;
- `network.lan.ip6assign` is shorter than 64. `bin/config_generate` sets `60` for
  a static LAN, which leaves room to delegate;
- `dhcp.lan.dhcpv6` and `dhcp.lan.ra` are `server` (`odhcpd.defaults` sets both
  at first boot for a static LAN) and `dhcp.lan.dhcpv6_pd` is `1`, odhcpd's
  default.

`dhcpv6_pd_min_len`, default 62, caps how large a block a single requesting
router can take. With the default `/60` LAN a child router gets at most a `/62`,
and the pool holds four of them. Lower the value together with a shorter
`ip6assign` when downstream routers need more room:

```
uci set network.lan.ip6assign='56'
uci set dhcp.lan.dhcpv6_pd_min_len='60'
uci commit; /etc/init.d/network reload; /etc/init.d/odhcpd restart
```

With only a `/64` from the ISP there is nothing left to delegate; use relay mode
(`relayd` is installed) or ask the ISP for a larger prefix. To inspect a running
box, use `ifstatus wan6 | jsonfilter -e '@["ipv6-prefix"][*]'`,
`ubus call dhcp ipv6ra` and `ubus call dhcp ipv6leases`. On the child router,
`ifstatus wan6` shows the delegated prefix and its routes.

## iptables and ip6tables

`firewall4` stays the system firewall, and the complete legacy xtables stack is
installed next to it, because most plug-ins still insert their rules with the
classic tools.

- Userspace: `iptables-zz-legacy`, `ip6tables-zz-legacy`, `arptables-legacy`,
  `ebtables-legacy` with its utils, and `ipset`. The nft variants are not
  installed, so `/usr/sbin/{ip,ip6,ar,eb}tables` resolve to the legacy back end
  and `iptables -V` reports `(legacy)`.
- Tables: filter, mangle, nat and raw for IPv4 and IPv6, the bridge and ARP
  tables, ipset, and flow offload (`kmod-ipt-offload`).
- 21 IPv4 extension packages from iptables itself, plus `ip6tables-extra` and
  `ip6tables-mod-nat` for IPv6.
- 22 extension packages from xtables-addons, from `account` to `tarpit`.
- `CONFIG_IPTABLES_CONNLABEL=y`, which `iptables-mod-conntrack-label` needs.

`iptables-mod-lua` is not installed because it pulls a full Lua runtime. Add
`CONFIG_PACKAGE_iptables-mod-lua=y` when a plug-in needs the Lua PacketScript
match.

## Languages and themes

Seven languages: Arabic, English, French, Russian, Spanish, Simplified Chinese and
Traditional Chinese. The first six are the official languages of the United
Nations; Traditional Chinese is what this repository adds to them. English is the
source language of both LuCI and the AmneziaWG page, so it needs no package.

Both configuration files set `CONFIG_LUCI_LANG_{ar,es,fr,ru,zh_Hans,zh_Hant}`. In
`luci.mk` every translation package is declared as
`DEFAULT:=LUCI_LANG_<lang>||(ALL&&m)`, and kconfig only honours that default when
its parent component is selected as well, so exactly the components that are
built get the six translation packages and no unused app is pulled in:

| Component | Languages |
| --- | --- |
| `luci-base`, which covers `luci-mod-system`, `-network` and `-status` (their strings live in `luci-base`) | all six |
| `luci-app-firewall` | all six |
| `luci-app-upnp` | all six |
| `luci-app-package-manager` | all six |
| `luci-app-passwall` | Simplified Chinese only: upstream ships no other translation |
| `luci-app-awg-split` | all six, in the `amneziawg` image |

The language and the theme are selected in **System → System → Language and
Style**; Arabic switches the theme to right-to-left by itself. Adding a language
is one `CONFIG_LUCI_LANG_<lang>` line, with the known names in
`feeds/luci/luci.mk`, plus a rebuild.

`luci-app-passwall/po/` holds only `zh-cn` upstream, so its pages stay English in
the other six. Translating it means committing a `.po` file to the Passwall
feed — a feed change rather than a configuration change, so it is not done here.

Three themes are installed:

| Theme | `mediaurlbase` | Notes |
| --- | --- | --- |
| Material | `/luci-static/material` | Material Design, colourful, dark mode toggle; the default |
| OpenWrt 2020 | `/luci-static/openwrt2020` | flat design with the OpenWrt accent colour |
| Bootstrap | `/luci-static/bootstrap` | the stock OpenWrt theme, dark mode from `prefers-color-scheme` |

Each theme package ships a `30_luci-theme-*` script that writes
`luci.main.mediaurlbase`, and `/etc/init.d/boot` sources `/etc/uci-defaults` in
file-name order. `files/etc/uci-defaults/50-luci-theme` therefore runs after all
of them and sets Material, so the default does not depend on which package sorts
last. To switch at runtime:

```
uci set luci.main.mediaurlbase=/luci-static/openwrt2020   # or /luci-static/bootstrap
uci commit luci
```

`luci-theme-openwrt`, the classic theme, is not installed. Neither is a
third-party theme such as Argon: it would mean cloning its repository into
`package/` from `diy-part1.sh`, together with `luci-app-argon-config`.

## Releases and artefacts

A build publishes the target directory as an Actions artefact named
`OpenWrt_firmware_generic_<stamp>`, and the same files as a GitHub Release
tagged `OpenWrt_openwrt-25.12_<stamp>`, with `_awg` appended for the AmneziaWG
image. Both stamps are the build time in Shanghai time.

The assets are the contents of `openwrt/bin/targets/x86/64/` without its
`packages/` subdirectory, plus `SOURCES.txt`, `REPRODUCE.txt` and four generated
files:

| File | What it is |
| --- | --- |
| `SHA256SUMS` | SHA-256 of every other file in the release; check with `sha256sum -c SHA256SUMS` |
| `sbom.spdx.json` | SPDX SBOM of the release directory, produced by `syft` through `anchore/sbom-action` |
| `PACKAGES.txt` | installed packages and their versions, from the target `.manifest` |
| `NOTICES.txt` | licence inventory grouped by licence, from the `apk` database in the rootfs staging tree |

The flash images are listed in [Flash an image](#flash-an-image). The remaining
assets are the individual root filesystem images, the container rootfs tarballs,
the kernel bundle, and the build metadata (`profiles.json`, `config.buildinfo`,
`feeds.buildinfo`, `version.buildinfo`).

OpenWrt also writes its own `sha256sums` into `bin/targets/*/*/`. That file is
dropped before the upload: GitHub treats release asset names as unique whatever
their case, so it would collide with `SHA256SUMS`. Ours covers every asset in the
release, the SBOM included; the upstream one covers the image directory only.

There is no signing key and no secret. Provenance comes from
`actions/attest-build-provenance`, which signs a statement with the workflow's
OIDC identity and stores it as a repository attestation:

```sh
gh attestation verify openwrt-x86-64-generic-squashfs-combined-efi.img.gz \
  -R <owner>/<repo>
gh attestation verify --help   # --format json, --predicate-type, ...
```

`PACKAGES.txt` and `NOTICES.txt` report what the package metadata declares. They
are an inventory, not a legal review of the aggregate, and `NOTICES.txt` says so
at the top.

The release notes carry the `git log --since=24.hour` of OpenWrt and of every feed
the run cloned, then a `## Source` section naming the branch and the
configuration file of that image. A feed is cloned one commit deep, so it
contributes its head commit only.

## Boot smoke test

`.github/workflows/smoke-qemu.yml` boots a published image and checks that it
comes up. It is a separate workflow, so a hypervisor problem cannot block a
release.

- It runs after every `Build OpenWrt` whose `build` job succeeded, and on demand
  with a run id from **Actions → QEMU boot smoke test → Run workflow**. A run that
  failed while publishing still has firmware, so that case is tested too; only a
  cancelled or failed build is skipped.
- It downloads the `OpenWrt_firmware*` artefact of that run, which holds the same
  bytes the release carries, and boots the squashfs Legacy BIOS image under
  `qemu-system-x86_64 -machine q35 -m 512M -display none`.
- The guest's LAN subnet is handed to QEMU's user networking
  (`net=192.168.1.0/24,host=192.168.1.2`), and a `hostfwd` maps the guest's
  `192.168.1.1:80` to port 8080 on the host. The test passes when `/` answers with
  200, 302, 303, 307 or 308 and `/cgi-bin/luci/` serves a page that mentions
  LuCI.
- Serial output goes to `qemu-serial.log` and is uploaded as the `qemu-serial-log`
  artefact. It is usually empty, and that is expected: the image has no serial
  console. The HTTP probe is the real check, and the log exists for a build made
  with `ENABLE_SERIAL_CONSOLE=1`.
- Hosted runners have no KVM, so the boot runs under TCG with a 15-minute budget.
  `scripts/qemu-smoke.sh <dir>` runs the same test locally and exits 0 with a
  warning when `qemu-system-x86_64` is not installed.

The test does not check the guest's package list or its listening sockets:
without a serial console and without a password there is no way in. `PACKAGES.txt`
in the release covers the package list from the target manifest instead.

## Updating and rebuilding

The build has two triggers, `workflow_dispatch` and `repository_dispatch`, both
on the built-in token. **Build OpenWrt**
(`.github/workflows/build-openwrt.yml`) builds on demand, with two optional
pins: `source_commit` for OpenWrt and `feed_commit` for the feeds. Nothing builds
on a schedule and nothing dispatches a build when upstream moves, so a release
exists only after someone starts a run. Pushing to `main` builds nothing; it runs
the checks below.

`repository_dispatch` takes no inputs and therefore always builds the `default`
image, so a script can start the same build without the UI:

```sh
gh api repos/<owner>/<repo>/dispatches -f event_type=build
```

No workflow uses a personal access token or a stored secret: release upload,
pruning and cache cleanup all run on the built-in `GITHUB_TOKEN`, and both
dispatch events start a run even when the token belongs to the workflow itself,
so a fresh fork works as it is.

The build job runs on `ubuntu-24.04` and reuses two caches: the package downloads
in `openwrt/dl`, keyed by a hash of both configuration files, and the
ccache/staging tree that `klever1988/cachewrtbuild` keeps.

### Permissions

`Build OpenWrt` is split into five jobs so that writing stays scoped:

| Job | Permissions | Why |
| --- | --- | --- |
| `build` | `contents: read`, `id-token: write`, `attestations: write` | compiles and attests the images; it cannot create, delete or overwrite anything in the repository |
| `release` | `contents: write` | the only job that creates a release |
| `prune` | `actions: write`, `contents: write` | deletes caches, artefacts and old releases |
| `prune-runs-before`, `prune-runs-after` | `actions: write`, `contents: read` | keep the three newest runs of the workflow, at the start and again at the end of every run |

`Validate` and `QEMU boot smoke test` give `actions: write` to their prune jobs
only. On a pull request from a fork the token is read-only; `scripts/prune-runs.sh`
then warns and the job still passes.

There is no interactive session input: a shell in the runner would hand anyone who
can read the run log a session with the job token, and gating it needs a
deployment environment with required reviewers, which is a repository setting
rather than a workflow one.

## Reproducing a release

Every run resolves the source revisions before it clones anything, then checks
out exactly those commits, so a rebuild cannot drift to a newer branch head.

1. `Resolve the source revision` pins the commit of `openwrt/openwrt` — the head
   of the branch, or `source_commit` when the input is given.
2. `Update feeds` clones the feeds one commit deep, as `./scripts/feeds` does.
   `Pin feeds to the requested revisions` fetches the requested commit first,
   unshallowing the clone if the server will not serve a bare SHA, then checks
   each feed out.
3. `Record source revisions` writes `SOURCES.txt`, one `name ref commit url` line
   per repository plus the `build-config` line of this repository, and fails the
   build if a recorded commit differs from the checked-out tree.
4. `REPRODUCE.txt` carries the same revisions as the two workflow inputs and is
   attached to the release next to `SOURCES.txt`.

To rebuild an existing release, take the `openwrt` line of its `SOURCES.txt` for
`source_commit` and its feed lines as `name=sha` pairs for `feed_commit`:

```
source_commit=2ad8f1c…            (the third column of the 'openwrt' line)
feed_commit=packages=5f3a… luci=9c1… routing=… telephony=… video=… \
            passwall_packages=… passwall_luci=…
```

`REPRODUCE.txt` holds both values ready to paste. The result is built from the
same sources but is not bit-identical: ccache hits, the state of the download
mirror and the timestamps inside the archive all differ.

## Building locally

```sh
git clone https://github.com/openwrt/openwrt -b openwrt-25.12 openwrt
cd openwrt

# VARIANT decides which feeds diy-part1.sh adds and what diy-part2.sh does.
export VARIANT=default          # or: export VARIANT=amneziawg
cp /path/to/this/repository/.diffconfig .config   # .diffconfig.awg for amneziawg
bash /path/to/this/repository/diy-part1.sh
./scripts/feeds update -a && ./scripts/feeds install -a
cp -a /path/to/this/repository/files .
bash /path/to/this/repository/diy-part2.sh
make defconfig && make download -j"$(nproc)" && make -j"$(nproc)"
```

That is the order the workflow uses, so a local image matches the CI one:
`diy-part1.sh` before `feeds update`, the `files/` overlay and `diy-part2.sh`
after `feeds install`, `make defconfig` last. On Ubuntu the kernel Kconfig step
needs `gawk` (`mawk` has no `asort`), so install `gawk flex bison` before the
first `make`; the workflow installs the same packages.

### Changing a configuration

The kernel Kconfig step fails on any visible prompt that no value answers
(`FAIL_ON_UNCONFIGURED=1`), and a `default y` in a driver's Kconfig is not an
answer. Check in this order, in a local checkout of the branch:

```sh
cp /path/to/this/repository/.diffconfig .config
make defconfig          # a malformed file fails here already
make prepare-tmpinfo    # only after touching package/ or adding a feed
```

The gate that bites is the kernel configuration stage. OpenWrt merges the
selected `kmod-*` `KCONFIG` entries into the kernel `.config` and then runs
`scripts/kconfig/conf` in the unpacked kernel tree with
`FAIL_ON_UNCONFIGURED=1`, so the first unanswered prompt ends the build. To find
all of them at once, start from a freshly generated kernel `.config` and run:

```sh
ARCH=x86_64 SRCARCH=x86 srctree="$PWD" \
  scripts/kconfig/conf --listnewconfig Kconfig < /dev/null   # must print nothing
```

`--listnewconfig` lists every symbol that would be asked instead of stopping at
the first one. Each run writes its answers back into `.config`, so copy a fresh
`.config` before every run: validating against the previous run's file hides
exactly the prompt that breaks CI.

## Retention

All of it is automatic:

| Object | Policy | Enforced by |
| --- | --- | --- |
| ccache caches (`cache-openwrt*`) | all but the newest deleted after every successful build | `prune` job |
| `openwrt-dl-*` caches | only the one matching the current hash of both configuration files is kept | `prune` job |
| workflow runs | newest three per workflow, at the start and at the end of every run | `scripts/prune-runs.sh 3` |
| artefacts | deleted after 30 days, and with every deleted run | `scripts/prune-artifacts.sh 30` |
| releases | newest five kept | `prune` job |

The run count is the main lever, because deleting a run also deletes its logs and
artefacts; it never touches a release. A failed build still trims the run list,
since that job runs with `always()`, while caches and artefacts are pruned only
after a successful build: the cache from the last good build is what makes the
next attempt cheap.

## Repository layout

| File | Description |
| --- | --- |
| `.diffconfig` | Target and package configuration of the `default` image |
| `.diffconfig.awg` | The same for the `amneziawg` image: AmneziaWG and pbr, no Passwall |
| `diy-part1.sh` | Runs before `feeds update`: adds the feeds of the selected variant |
| `diy-part2.sh` | Runs after `feeds install`: serial console, unusable protocol pages, the AmneziaWG menu entry |
| `files/` | Files copied into the image: the theme default and the IPv6 sysctl drop-in |
| `.github/workflows/build-openwrt.yml` | The build: source, feeds, compile, attest, publish, housekeeping |
| `.github/workflows/validate.yml` | Checks on pull requests, `main` and a weekly schedule; no compile |
| `.github/workflows/smoke-qemu.yml` | Boots a published image in QEMU and probes LuCI |
| `.github/dependabot.yml` | Weekly pull requests that move the pinned actions to their next release |
| `scripts/validate-diffconfig.sh` | Static check of a configuration file: syntax, duplicates, `kmod-*` names against upstream |
| `scripts/check-defconfig.sh` | Verifies that every requested symbol survived `make defconfig` |
| `scripts/image-inventory.sh` | Writes `PACKAGES.txt` and `NOTICES.txt` from the build tree |
| `scripts/prune-runs.sh` | Keeps the newest N runs of the running workflow |
| `scripts/prune-artifacts.sh` | Deletes artefacts older than N days |
| `scripts/qemu-smoke.sh` | Boots a built image in QEMU and probes LuCI from the host |
| `.editorconfig` | Editor defaults: UTF-8, LF, final newline |
| `README.md` | The short version: requirements, use, documentation index, licence |
| `DOCS.md` | This file |
| `SOURCE.md` | Where the source of a published image is |
| `SECURITY.md` | What is maintained here and what belongs upstream |
| `LICENSE` | MIT, from the P3TERX template |

Every third-party action in `.github/workflows/` is pinned by full commit SHA with
its release tag in a trailing comment, so a run executes exactly the code that was
reviewed; a moved tag cannot change what runs. `.github/dependabot.yml` opens a
weekly pull request that rewrites the SHA and the comment. The one action without
tags, `klever1988/cachewrtbuild`, is bumped by hand.

### What a pull request runs

`.github/workflows/validate.yml` runs on every pull request, on `main` and weekly,
and takes minutes rather than hours:

| Job | Checks |
| --- | --- |
| `lint` | `actionlint` on the workflows, which also runs `shellcheck` on every `run:` block; `shellcheck` on `scripts/*.sh` and the hooks; every YAML parses; every action is pinned to a 40-character SHA; `git diff --check` and a conflict-marker scan |
| `config` | syntax and duplicate symbols of both configuration files, the target and device selection, the feed lines in `diy-part1.sh`, and every `kmod-*` package against the `KernelPackage/…` definitions of the branch |
| `config-dry` | one run per variant: clone OpenWrt, add that variant's feeds, `feeds update -a`, `feeds install -a`, `diy-part2.sh`, `make defconfig`, then `scripts/check-defconfig.sh`, which fails if any requested symbol did not survive |

Nothing in that workflow compiles a package, publishes an artefact or touches a
release, and it runs with `contents: read`.

`Build OpenWrt` runs `scripts/check-defconfig.sh` itself right after
`make defconfig` and before `make download`. Without that, a package that
upstream renamed or dropped between two weekly runs would disappear from a
release without a word.

## Removing it

Nothing on the router belongs to this repository: an image is OpenWrt with
packages from the official feeds, so removing it means flashing something else.

| Action | Removes | Keeps |
| --- | --- | --- |
| **System → Backup / Flash Firmware → Perform reset**, squashfs only | every configuration file; the overlay is wiped | the firmware, which comes back on `192.168.1.1` with no password |
| `sysupgrade -n <image>` from LuCI or SSH | the root filesystem and every settings file | the bootloader and the partition table |
| `dd` of an image onto the disk | the partition table as well | nothing on that disk |

The commands and the squashfs/ext4 caveat are in
[Flash an image](#flash-an-image). On the machine that builds an image there is
nothing to uninstall: no local toolchain, no service, no cache outside GitHub
Actions. On GitHub, releases and artefacts are pruned as described above;
deleting a fork removes its workflows, not the releases of this repository.

## FAQ

### Which image should I flash?

The squashfs UEFI one, unless the machine boots in Legacy BIOS mode. Both are
listed in [Flash an image](#flash-an-image).

### Why does this track its branch and not an older release branch?

Because of Go. The Go programs in the Passwall feed need a Go toolchain newer than
the one older OpenWrt branches ship, and the branch this repository tracks
provides it. Building against an older branch stops at the first package whose
`go.mod` asks for more. The price of the newer branch is `apk` instead of `opkg`,
so instructions written for `opkg` do not apply.

### Why are some server and cloud NIC drivers missing?

`enic`, `ionic`, `idpf`, `libwx`, `ngbe`, `txgbe`, `nfp`, `gve` and `mana` have
no `kmod-*` package upstream, and a hand-written one stops the build at the first
kernel prompt that nothing answers. Use a machine type that exposes `virtio-net`,
`hv_netvsc`, `vmxnet3`, `e1000e` or `amazon-ena`; the per-driver alternatives are
in [Adapters this image does not carry](#adapters-this-image-does-not-carry).

### Why is the serial console disabled, and how do I get it back?

Official x86 images boot with `console=tty1 console=ttyS0,<baud>n8`, which makes
`/dev/console` the serial port; on a board whose firmware exposes a COM port or
serial redirection, a write to that UART can stall and the boot hangs for minutes.
`diy-part2.sh` removes it from the kernel command line and from the GRUB terminal
list. To get it back, set `ENABLE_SERIAL_CONSOLE=1` at the top of that script and
rebuild. On a running box:

```
cat /proc/cmdline     # expect only console=tty1
cat /proc/consoles
```

### Do I need a personal access token or a repository secret?

No. Everything runs on the built-in `GITHUB_TOKEN`, so a fresh fork builds
without setup. See [Permissions](#permissions) for what each job may write.

### How do I update the firmware on a running box?

Start **Actions → Build OpenWrt → Run workflow** and flash the newer image with
"Keep settings" on. The configuration is the file in this repository, so an update
changes the upstream sources and the packages, not your local settings. Switching
between the two firmwares is the one case that needs `sysupgrade -n`.

### How do I change the default theme or language?

Theme: `uci set luci.main.mediaurlbase=…; uci commit luci`, or edit
`files/etc/uci-defaults/50-luci-theme` and rebuild. Language: the selector under
**System → System → Language and Style**; all seven languages are already
installed.

### Why `apk` and not `opkg`?

The branch this repository tracks replaced `opkg` with `apk`: `apk add`,
`apk del`, `apk info`. LuCI's Software page and Passwall work with it, while a
third-party plug-in whose script calls `opkg` fails; change the script or skip the
plug-in.

### Is Attended Sysupgrade supported?

No. It downloads images from a build server instead of using this repository's
configuration, so it is left out. The workflow and the releases are the update
path here.

### How do I add a package?

Add `CONFIG_PACKAGE_<name>=y` to `.diffconfig`, to `.diffconfig.awg`, or to both,
run the checks in [Changing a configuration](#changing-a-configuration), and
start a build. A package from a new feed also needs a `src-git` line in
`diy-part1.sh` or in `feeds.conf.default`.

### Does this run on any x86 CPU?

The target is `x86/64` with the `generic` device: 64-bit x86 with SSE2, which any
x86 CPU that boots a current OS provides. It does not boot on 32-bit-only
hardware or on a device with a locked bootloader; this is PC firmware, not a
router-vendor image.

## Credits

- [P3TERX](https://github.com/P3TERX/Actions-OpenWrt) — the original Actions build template
- [OpenWrt](https://github.com/openwrt/openwrt) — the source, feeds and packages
- [Openwrt-Passwall](https://github.com/Openwrt-Passwall) — Passwall packages and LuCI app
- [Slava-Shchipunov/awg-openwrt](https://github.com/Slava-Shchipunov/awg-openwrt) — AmneziaWG kernel module, tools and protocol handler
- [pbr](https://github.com/mossdef-org/pbr) — policy-based routing for the AmneziaWG image
