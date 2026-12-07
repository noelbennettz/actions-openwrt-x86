# Security policy

This repository builds images; it does not write the software inside them. The
kernel, LuCI, netifd, the driver packages and the split-routing engines come from
OpenWrt and from the feeds the build clones — the official feeds, plus the
Passwall feeds for the `default` image and the AmneziaWG and AwgSplit feeds for
the `amneziawg` image. A vulnerability in any of them belongs to its own upstream:
this repository pins the commits and builds them, it does not patch them.

What is maintained here is the build: the two configuration files, the edits
`diy-part2.sh` makes, the workflows that compile and boot-test the images, the
files they publish, and this documentation. A report belongs here when an image
differs from what this documentation says it does.

## Reporting a vulnerability

Use GitHub's private reporting form: **Security → Report a vulnerability** on
<https://github.com/noelbennettz/actions-openwrt-x86>. It creates an advisory only
the maintainer can see, which is the right place for technical detail and for a
proof of concept.

If that form is unavailable, open a normal issue titled exactly
`Security contact request` and keep the body free of technical detail; a
maintainer will open a private channel from there.

Do not open a public issue that describes a way into LuCI or into the network
without credentials, and do not test against routers you do not own.

There is no response-time guarantee: this is a one-person project maintained
alongside a full-time job, and reports are read in the order they arrive.

## Supported releases

The newest release is supported. Each release is tagged with the time of its
build and records the OpenWrt commit and the feed commits it was built from in
`SOURCES.txt`, so a running router can be traced back to source. An older release
is a snapshot of upstream at that moment, not a branch: a fix lands on `main` and
in the next build.

## Scope

- In scope: the build configuration, the `diy-part2.sh` edits, the workflow
  permissions and artefacts, the checksums and the provenance attestation, and
  documentation that no longer matches an image.
- Out of scope: vulnerabilities in OpenWrt, the Linux kernel, Passwall, sing-box,
  Hysteria 2, AmneziaWG, pbr or a driver package. Report those upstream; this
  repository picks up their fixes when it rebuilds.
