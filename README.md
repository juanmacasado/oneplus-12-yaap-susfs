# OnePlus 12 YAAP SUSFS

[![CI](https://github.com/juanmacasado/oneplus-12-yaap-susfs/actions/workflows/ci.yml/badge.svg)](https://github.com/juanmacasado/oneplus-12-yaap-susfs/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/juanmacasado/oneplus-12-yaap-susfs)](https://github.com/juanmacasado/oneplus-12-yaap-susfs/releases/latest)
[![License: GPL-3.0-or-later and GPL-2.0-only](https://img.shields.io/badge/license-GPL--3.0--or--later%20%2B%20GPL--2.0--only-blue.svg)](#license)

KernelSU Next module that keeps apps from seeing root mounts: patched APKs mounted by
Morphe or ReVanced modules, module overlays and anything else that comes from
`/data/adb`. It is made to keep working after a system update.

**Only for the OnePlus 12 (`waffle`) with [YAAP](https://github.com/yaap).** It does
not install on anything else: the kernel modules here fit YAAP's kernels and no others.

## How it hides

[SUSFS](https://gitlab.com/simonpunk/susfs4ksu) leaves root mounts out of the lists apps
can read (`/proc/self/mountinfo`, `mounts` and `mountstats`). YAAP's kernel does not have
SUSFS, and the one KernelSU Next brings does not load on it, so this repository builds it
as a kernel module for each YAAP kernel. The phone downloads the file it needs from the
[`kernels`](https://github.com/juanmacasado/oneplus-12-yaap-susfs/releases/tag/kernels) release.

The mounts stay in place and only disappear from those lists, so apps that need them keep
working. KernelSU's own "Umount modules" settings are left as they are.

Root still sees everything, and patched apps stay patched.

## Install

1. Install the ZIP and reboot.
2. Tap **Action** to see the status. It also checks what a process without root can read,
   on its own and inside each running user app. This takes a few seconds.

If the module's description says "Not hidden", SUSFS is loaded but could not hide the
mounts, so apps can see them. Action shows the error code.

## System updates

A kernel module only fits the exact kernel it was built for. A workflow checks YAAP's
kernel every six hours and publishes a module for each new one. If a build ships a kernel
that YAAP has not pushed, as on 2026-12-29, its module is added by hand after checking it
against that build.

1. Install the update and patch KernelSU Next into the other slot as usual, for instance
   with [KSUPatcher](https://github.com/RealJohnGalt/ksupatcher).
2. Optional: tap **Action** before the reboot. It warns if KernelSU is missing from the
   update, which would lose root, and downloads the module for its kernel. The phone also
   does the download by itself within ten minutes.
3. Reboot. If the module was not ready, it downloads once there is a network and loads
   without another reboot.

Until then apps can see the mounts, so step 2 is worth it. If a big kernel
change breaks the build, SUSFS stays off until it is fixed here.

## Safety

- A module is loaded only if its checksum matches and it was built for the running
  kernel release. The kernel then checks a fingerprint of its own structures.
- It loads after the boot has finished. After two crashes in a row it stays off
  until you tap Action.
- It is still code running in the kernel: a bug can crash the phone.

It hides mounts, not every trace of root. It cannot promise that an app will not detect
root or ban an account.

[How it works](docs/how-it-works.md) covers the details and how to build it.

## Related projects

- [OnePlus 12 YAAP FOD Color Fix](https://github.com/juanmacasado/oneplus-12-yaap-fod-color-fix): keeps the display colors of the OnePlus 12 after a fingerprint unlock.
- [OnePlus Music Visualizer](https://github.com/juanmacasado/oneplus-music-visualizer): album artwork and an audio visualizer on the lock screen of OnePlus phones with YAAP, LineageOS or Infinity-X.

## Credits

- [simonpunk](https://gitlab.com/simonpunk/susfs4ksu): SUSFS.
- [KernelSU Next](https://github.com/KernelSU-Next/KernelSU-Next): the kernel module version of SUSFS that this project trims and builds.
- [YAAP](https://github.com/yaap): the ROM and its kernel source.

This is an independent project, not affiliated with or endorsed by any of them, or by OnePlus.

## License

Copyright (C) 2026 juanmacasado. Licensed under the [GNU General Public License v3.0 or later](LICENSE), except `kernel/trim.py` and the kernel modules, which derive from
[KernelSU Next](https://github.com/KernelSU-Next/KernelSU-Next)'s `kernel/susfs` and are
[GPL-2.0-only](LICENSES/GPL-2.0-only.txt).
