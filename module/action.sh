#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
MODDIR=${MODDIR:-${0%/*}}
# shellcheck source=module/lib.sh
. "$MODDIR/lib.sh"
mkdir -p "$STATE/kernels"
krel=$(uname -r)
echo "OnePlus 12 YAAP SUSFS - $krel"
echo
if file_for "$krel" > /dev/null; then
  if blocked "$krel"; then
    rm -f "$STATE/tries"
    echo "  [..]   SUSFS was off after two crashes: trying once more"
  fi
  fetch "$krel"
  case $? in
    0)
      if ! load "$krel"; then
        echo "  [--]   the kernel refused the SUSFS module (see $STATE/log)"
      else
        hide
        code=$?
        if [ $code = 0 ]; then
          echo "  [OK]   SUSFS module for this kernel is active"
          describe "✅ Root mounts hidden from apps (SUSFS module for $krel)"
        else
          echo "  [--]   the SUSFS module is loaded, but it did not hide the mounts (code $code)"
          log "the module is loaded, but it did not hide the mounts (code $code)"
        fi
      fi ;;
    2) echo "  [--]   the SUSFS module for this kernel is not published yet" ;;
    *) echo "  [--]   could not download the SUSFS module" ;;
  esac
else
  echo "  [--]   this is not a YAAP kernel: there is no SUSFS module for it"
fi

# What a process without root reads right now.
seen=$(seen_here)
if [ -n "$seen" ]; then
  n=$(echo "$seen" | grep -cE "$ROOT_MOUNT")
  if [ "$n" = 0 ]; then
    echo "  [OK]   without root: 0 of $(grep -cE "$ROOT_MOUNT" "$MOUNTINFO") root mounts visible"
  else
    echo "  [--]   without root: $n root mounts visible"
  fi
else
  echo "  [??]   could not check what a process without root sees"
fi
# And inside the running apps: each has a mount list of its own.
check_apps
if [ -n "$leaks" ]; then
  echo "  [--]   root mounts visible inside:$leaks"
elif [ $apps -gt 0 ]; then
  echo "  [OK]   inside apps: none of the $apps running app processes can read one"
else
  echo "  [??]   could not check inside the apps"
fi

echo
if next=$(next_release); then
  echo "An update is waiting for the reboot: $next"
  next_has_root
  case $? in
    0) echo "  [OK]   KernelSU is patched into it" ;;
    1) echo "  [!!]   DO NOT REBOOT YET: KernelSU is not in it and root would be lost. Patch it first" ;;
    *) echo "  [??]   could not check whether KernelSU is patched into it" ;;
  esac
  fetch "$next"
  case $? in
    0) echo "  [OK]   its SUSFS module is ready" ;;
    2) echo "  [--]   its SUSFS module is not published yet: it will download after the reboot" ;;
    *) echo "  [--]   could not download its SUSFS module: it will be tried again" ;;
  esac
else
  echo "No system update waiting for a reboot."
fi
