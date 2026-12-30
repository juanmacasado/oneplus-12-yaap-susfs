# Changelog

## [Unreleased]

## [v0.3.7] - 2026-12-30

- Fixed: when the module loaded but did not hide the mounts, Action said so but left the
  earlier "hidden" text in the module's description.
- Action always names the app that can read a root mount, even if it closes meanwhile. It
  looks at user apps, not at the few that run with a system user ID.
- The check for a load without a crash only clears the count of its own module.

## [v0.3.6] - 2026-12-30

- Fixed: when SUSFS loaded later than five minutes after the boot, it took 40 minutes
  instead of one to count as good. Two normal reboots in that time turned it off.
- Fixed: when the module loaded but did not hide the mounts, nothing said so and it counted
  as a crash. It now has a message of its own, and only a crash counts as one.
- Fixed: a corrected module for the same kernel stayed off after two crashes of the old one.
- Action also looks inside every running app for root mounts it can read.
- Action and the service no longer write the module's description over each other.

## [v0.3.5] - 2026-12-30

- Action warns when an update is waiting for the reboot and KernelSU is not patched into it
  yet, for instance because the patcher app failed. Rebooting then would lose root.

## [v0.3.4] - 2026-12-29

- Fixed: overlay mounts whose source is plain `overlay` stayed visible to apps. Hybrid Mount
  6.3.0 names most of its mounts `KSU` but left four of JamesDSP's that way. Action did not
  count them either, so it could report that nothing was visible.
- The project is now called OnePlus 12 YAAP SUSFS, before YAAP OP12 SUSFS. Installed
  modules keep updating: the module id is the same and the old addresses still work.

## [v0.3.3] - 2026-12-24

- Fixed: v0.3.0 to v0.3.2 turned on KernelSU's own unmounting at every boot, against the
  saved setting. KernelSU then also detached the system folders other modules had listed
  (Hybrid Mount 6.3.0 lists `/odm/lib64` and more), and a ported camera app opened with a
  black preview. SUSFS hides the mounts without it, so that layer is gone and KernelSU's
  setting is left alone.

## [v0.3.2] - 2026-12-24

- Only root can write to the module's data folder. `/data/adb` already kept others out.
- Patched apps mounted after the boot are detached in other apps within 15 seconds, also
  right after SUSFS starts.

## [v0.3.1] - Not released

- KernelSU Next shows SUSFS on its home screen: the kernel module answers the question
  the manager asks, and lists only what it has (mount hiding).
- Installing or updating downloads the kernel module right away, ready for the reboot.

## [v0.3.0] - 2026-12-24

First version, for the OnePlus 12 (waffle) with YAAP.

- SUSFS mount hiding with a kernel module built for each YAAP kernel. The phone
  downloads the one it needs by itself, also before the reboot of a system update.
- KernelSU detaches patched APKs (Morphe) in the apps that have "Umount modules" on.
- The Action button shows what a process without root can see.
- After two crashes in a row the kernel module stays off.
