#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part1.sh
# Description: OpenWrt DIY script part 1 (Before Update feeds)
#

# This script runs before './scripts/feeds update -a'.
#
# One firmware variant, one proxy engine. VARIANT is set by the workflow
# (.github/workflows/build-openwrt.yml) from its 'variant' input:
#
#   default    Passwall feeds (sing-box + Hysteria 2 + Geoview). Unchanged
#              behaviour; this is what the repository shipped before.
#   amneziawg  awg-openwrt feed (kmod/tools/luci-proto AmneziaWG 3.1) and NO
#              Passwall feeds at all. The AWG image must never contain a second
#              split-routing engine, and a feed that is never cloned cannot leak
#              one in.
#
# 'scripts/feeds install' skips a package that is already installed from an
# earlier feed, so a feed's position matters when two of them ship the same
# package name. Neither set collides: the three AmneziaWG package names do not
# exist in the official feeds, and the Passwall feeds are prepended for exactly
# that reason (xray-core, sing-box, microsocks, smartdns).
VARIANT=${VARIANT:-default}

case "$VARIANT" in
  default)
    # Passwall moved from the 'xiaorouji' account to the 'Openwrt-Passwall'
    # organisation (the old URLs return 404). Both feeds must be listed FIRST so
    # that their package versions win over the identically named packages
    # shipped by the official feeds.
    if ! grep -q 'passwall_luci' feeds.conf.default; then
      {
        printf '%s\n' \
          'src-git passwall_packages https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git;main' \
          'src-git passwall_luci https://github.com/Openwrt-Passwall/openwrt-passwall.git;main'
        cat feeds.conf.default
      } > feeds.conf.new
      mv feeds.conf.new feeds.conf.default
      echo "diy-part1: added Passwall feeds"
    else
      echo "diy-part1: Passwall feeds already present"
    fi
    ;;
  amneziawg)
    # Appended, not prepended: no package in this feed shadows an official one,
    # so leaving the official feeds first keeps their versions authoritative.
    if ! grep -q 'awg_openwrt' feeds.conf.default; then
      printf '%s\n' \
        'src-git awg_openwrt https://github.com/Slava-Shchipunov/awg-openwrt.git;master' \
        >> feeds.conf.default
      echo "diy-part1: added the AmneziaWG feed"
    else
      echo "diy-part1: AmneziaWG feed already present"
    fi

    # The one-page UI lives in its own feed, so the firmware repository does not
    # vendor it. 'Record source revisions' walks every feeds/*/.git, which pins
    # the UI commit in SOURCES.txt of each release without extra work.
    if ! grep -q 'awgsplit' feeds.conf.default; then
      printf '%s\n' \
        'src-git awgsplit https://github.com/noelbennettz/luci-app-awg-split.git;main' \
        >> feeds.conf.default
      echo "diy-part1: added the awg-split UI feed"
    else
      echo "diy-part1: awg-split UI feed already present"
    fi
    ;;
  *)
    echo "diy-part1: ERROR - unknown VARIANT '$VARIANT' (default|amneziawg)" >&2
    exit 1
    ;;
esac

exit 0
