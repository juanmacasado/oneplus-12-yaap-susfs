#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Tests for module/lib.sh with fake phone commands. Also runs on a phone:
#   adb push module tests /data/local/tmp/hrm/ && adb shell sh /data/local/tmp/hrm/tests/run.sh
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/web" "$T/block" "$T/state/kernels" "$T/mod" "$T/proc"
export STATE="$T/state" SYSMOD="$T/sysmod" BLOCK="$T/block" MOUNTINFO="$T/mountinfo" SUSFSCTL="$T/bin/susfsctl" MODDIR="$T/mod" URL=http://x SETTLE=61 PROC="$T/proc" T
SH=$(command -v sh) SLEEP=$(command -v sleep)
fake() { { echo "#!$SH"; cat; } > "$T/bin/$1"; chmod 755 "$T/bin/$1"; }
fake getprop << 'X'
cat "$T/prop.$1" 2> /dev/null
X
fake uname << 'X'
cat "$T/krel"
X
fake susfsctl << 'X'
exit "$(cat "$T/susfs_rc")"
X
fake sync < /dev/null
fake sleep << 'X'
[ ! -f "$T/crash" ] # the minute after a load: with this file the phone does not live to see it end
X
# What a process without root reads: "self" for the shell, the PID inside an app.
fake runcon << 'X'
cat "$T/seen.${NS:-self}"
X
fake nsenter << 'X'
NS=$2; export NS; shift 4; exec "$@"
X
fake ksud << 'X'
echo "$*" >> "$T/ksud.log"
case $1 in insmod) [ -f "$T/refuse" ] && exit 1; mkdir "$SYSMOD" ;; esac
X
fake curl << 'X'
w=; while [ $# -gt 0 ]; do case $1 in -w) w=1; shift ;; -o) out=$2; shift ;; http*) f=$T/web/${1##*/} ;; esac; shift; done
if [ -f "$T/offline" ]; then [ -z "$w" ] || printf 000; exit 6; fi
if [ -f "$f" ]; then cp "$f" "$out"; c=200; else echo missing > "$out"; c=404; fi; [ -z "$w" ] || printf $c
X
PATH=$T/bin:$PATH
. "$ROOT/module/lib.sh"

fails=0 count=0
check() { # check NAME EXPECTED ACTUAL
  count=$((count + 1))
  [ "$2" = "$3" ] || { fails=$((fails + 1)); echo "FAIL $1: expected '$2', got '$3'"; }
}
rc() { "$@" > /dev/null 2>&1; echo $?; }
settled() { # the timer of a load runs in the background: wait for it
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do [ -f "$STATE/tries" ] || { echo yes; return; }; "$SLEEP" 0.1; done; echo no
}
publish() { # publish RELEASE
  n=waffle-${1##*-@}-r2.ko
  printf 'ELF\0vermagic=%s SMP preempt\0' "$1" > "$T/web/$n"
  (cd "$T/web" && sha256sum "$n" > "$n.sha256")
}
reset() { rm -rf "$STATE" "$SYSMOD" "$T"/web/* "$T/ksud.log" "$T/refuse" "$T/offline" "$T/crash"; mkdir -p "$STATE/kernels"; }
A=6.1.192-@347fe1bc B=6.1.195-@1b9cccc6
echo "$A" > "$T/krel"; echo 0 > "$T/susfs_rc"

check "file name" "$STATE/kernels/waffle-347fe1bc-r2.ko" "$(file_for $A)"
check "release without a hash" 1 "$(rc file_for 7.3.11-infinity)"
check "release with a bad hash" 1 "$(rc file_for '6.1.1-@../../x')"

if [ -f "$ROOT/kernel/waffle.conf" ]; then # not on the phone
  check "same revision here and there" "$REVISION" "$(sed -n 's/^REVISION=//p' "$ROOT/kernel/waffle.conf")"
fi

reset; check "not published" 2 "$(rc fetch $A)"
check "nothing left behind" "" "$(ls "$STATE/kernels")"
touch "$T/offline"; check "offline" 1 "$(rc fetch $A)"; rm "$T/offline"
publish $A; check "download" 0 "$(rc fetch $A)"; check "stored" waffle-347fe1bc-r2.ko "$(ls "$STATE/kernels")"
reset; publish $A; echo tampered >> "$T/web/waffle-347fe1bc-r2.ko"; check "bad checksum" 1 "$(rc fetch $A)"
check "bad file dropped" "" "$(ls "$STATE/kernels")"
reset; publish $B; mv "$T/web/waffle-1b9cccc6-r2.ko" "$T/web/waffle-347fe1bc-r2.ko"
(cd "$T/web" && sha256sum waffle-347fe1bc-r2.ko > waffle-347fe1bc-r2.ko.sha256); check "module of another kernel" 1 "$(rc fetch $A)"

reset; check "load without file" 1 "$(rc load $A)"; check "ksud not called" "" "$(cat "$T/ksud.log" 2> /dev/null)"
publish $A; publish $B; fetch $A; fetch $B; touch "$T/crash"
check "load for a kernel that is not running" 1 "$(rc load $B)"; check "still not called" "" "$(cat "$T/ksud.log" 2> /dev/null)"
check "load" 0 "$(rc load $A)"; check "one insmod" 1 "$(grep -c insmod "$T/ksud.log")"
check "all mount names" 1 "$(grep -c "hide_mounts=/data/adb/,KSU,opcamera,overlay" "$T/ksud.log")"
seen() { echo "$1" | grep -cE "$ROOT_MOUNT"; }
check "unnamed overlay counts" 1 "$(seen "263 41 0:58 / /system/lib rw shared:52 - overlay overlay ro,lowerdir=/mnt/x/m/system/lib")"
check "ROM mount does not" 0 "$(seen "41 1 253:5 / / ro,relatime shared:1 - erofs /dev/block/dm-5 ro")"
check "already loaded" 0 "$(rc load $A)"; check "no second insmod" 1 "$(grep -c insmod "$T/ksud.log")"
rmdir "$SYSMOD"; check "after one crash" 0 "$(rc load $A)"
rmdir "$SYSMOD"; check "after two crashes" 3 "$(rc load $A)"; check "blocked: no insmod" 2 "$(grep -c insmod "$T/ksud.log")"
echo "$B" > "$T/krel"; check "a new kernel is not blocked" 0 "$(rc load $B)"; echo "$A" > "$T/krel"
rmdir "$SYSMOD"; rm "$STATE/tries"; touch "$T/refuse"
# A corrected module for the same kernel starts from zero.
rm -f "$T/refuse"; load $A; rmdir "$SYSMOD"; load $A; rmdir "$SYSMOD"; check "blocked again" 3 "$(rc load $A)"
r=$REVISION; REVISION=9; cp "$STATE/kernels/waffle-347fe1bc-r$r.ko" "$(file_for $A)"; check "a new revision is not blocked" 0 "$(rc load $A)"
rm "$(file_for $A)"; REVISION=$r; rmdir "$SYSMOD"; rm -f "$STATE/tries"
rm "$T/crash"; check "loads" 0 "$(rc load $A)"; check "a minute without a crash clears the count" yes "$(settled)"
echo "waffle-other-r3.ko 1" > "$STATE/tries"; (forget_try waffle-347fe1bc-r2.ko); check "the count of another module stays" "waffle-other-r3.ko 1" "$(cat "$STATE/tries")"; rm "$STATE/tries"; rmdir "$SYSMOD"; touch "$T/crash" "$T/refuse"
check "refused by the kernel" 1 "$(rc load $A)"; check "a refusal is not a crash" 1 "$(rc blocked $A)"

prune $B; check "prune keeps both" 2 "$(find "$STATE/kernels" -name '*.ko' | wc -l | tr -d ' ')"
cp "$STATE/kernels/waffle-347fe1bc-r2.ko" "$STATE/kernels/waffle-347fe1bc.ko" # an older revision
prune; check "prune keeps the running one" waffle-347fe1bc-r2.ko "$(ls "$STATE/kernels")"

printf 'junk\0Linux version %s (build@host)\0Linux version %%s\0' "$B" > "$T/block/boot_a"
echo _b > "$T/prop.ro.boot.slot_suffix"
check "no update waiting" 1 "$(rc next_release)"
echo abc > "$T/prop.ota.other.vbmeta_digest"; check "kernel of the waiting update" "$B" "$(next_release)"
check "root in the update: no image" 2 "$(rc next_has_root)"
o=$(other_slot); printf 'ANDROID!\0stock' > "$BLOCK/init_boot$o"; check "update without KernelSU" 1 "$(rc next_has_root)"
printf 'ANDROID!\0\1\2kernelsu.ko\3' > "$BLOCK/init_boot$o"; check "update with KernelSU" 0 "$(rc next_has_root)"
printf 'garbage kernelsu.ko' > "$BLOCK/init_boot$o"; check "not a boot image" 2 "$(rc next_has_root)"

# service.sh from start to end. The fake sleep moves the world on and stops the service.
fake sleep << 'X'
[ "$1" != "$SETTLE" ] || { [ ! -f "$T/crash" ]; exit; }
echo "$1" >> "$T/sleeps"
n=$(wc -l < "$T/sleeps")
[ "$n" -ne "$(cat "$T/online_at" 2> /dev/null || echo 2)" ] || rm -f "$T/offline"
[ "$n" -lt "$(cat "$T/stop")" ] || kill "$PPID"
X
service() { rm -f "$T/sleeps"; echo "$1" > "$T/stop"; cp "$ROOT/module/lib.sh" "$ROOT/module/service.sh" "$ROOT/module/module.prop" "$T/mod/"; "$SH" "$T/mod/service.sh" 2> /dev/null; }
fake susfsctl << 'X'
[ -d "$SYSMOD" ] || exit 2
exit "$(cat "$T/susfs_rc")"
X
echo 1 > "$T/prop.sys.boot_completed"; rm -f "$T/prop.ota.other.vbmeta_digest"
reset; chmod -R a+rwX "$STATE"; publish $A; touch "$T/crash"; service 5
check "service: a crash in the first minute would count" "waffle-347fe1bc-r2.ko 1" "$(cat "$STATE/tries")"
# Loaded but not hiding is a failure of its own, not a crash.
reset; publish $A; echo 3 > "$T/susfs_rc"
for _ in 1 2 3; do service 6; settled > "$T/settled"; rm -rf "$SYSMOD"; done
check "service: hiding refused, never a crash" yes "$(cat "$T/settled")"
check "service: hiding refused, says so" 1 "$(grep -c 'loaded, but' "$T/mod/module.prop")"
check "service: hiding refused, logged once per boot" 3 "$(grep -c 'code 3' "$STATE/log")"
check "service: hiding refused, still loads" 3 "$(grep -c insmod "$T/ksud.log")"
echo 0 > "$T/susfs_rc"
# The network arrives when the long waits have started.
reset; publish $A; touch "$T/offline"; echo 22 > "$T/online_at"; service 24; rm "$T/online_at"
check "service: a late load" 1 "$(grep -c insmod "$T/ksud.log")"; check "service: is proven in a minute too" yes "$(settled)"
reset; publish $A; service 4
check "service: KernelSU's settings are left alone" "" "$(grep -E "^(feature|kernel)" "$T/ksud.log")"
reset; chmod -R a+rwX "$STATE"; publish $A; touch "$T/offline"; service 8
check "service: loads once the network is there" 1 "$(grep -c "Root mounts hidden" "$T/mod/module.prop")"
check "service: only root can touch the stored files" "" "$(find "$STATE" -perm /077)"
check "service: short waits at first" 15 "$(head -n 1 "$T/sleeps")"
check "service: the module counts as good" "" "$(cat "$STATE/tries" 2> /dev/null)"
reset; service 24
check "service: long waits after 5 minutes" "15 600" "$(sort -un "$T/sleeps" | tr '\n' ' ' | sed 's/ $//')"
check "service: says what it waits for" 1 "$(grep -c 'waiting for the SUSFS module' "$T/mod/module.prop")"
echo 6.1.192-custom > "$T/krel"; reset; service 3
check "service: not a YAAP kernel" 1 "$(grep -c 'not a YAAP kernel' "$T/mod/module.prop")"
echo "$A" > "$T/krel"

# action.sh, with an update waiting and two apps. Real lines from the phone, shortened.
ROM='41 1 253:5 / / ro,relatime shared:1 - erofs /dev/block/dm-5 ro'
JDSP='263 41 0:58 / /system/lib rw,relatime shared:52 - overlay overlay ro,lowerdir=/mnt/xM0/Sh9/ainur_jamesdsp/system/lib:/system/lib'
BIND='301 41 253:55 /adb/modules/x/base.apk /data/app/x/base.apk rw,relatime - f2fs /dev/block/dm-55 rw'
KSU='302 57 0:42 / /odm/etc rw,relatime shared:48 - overlay KSU ro,lowerdir=/mnt/xM0/m/odm/etc'
CAM='303 52 0:82 / /system_ext/lib64 rw,relatime - overlay opcamera ro,lowerdir=/data/adb/modules/c/lib64'
app() { mkdir -p "$PROC/$1"; printf 'Name:\tx\nUid:\t%s\t%s\n' "$2" "$2" > "$PROC/$1/status"; printf '%s\0--arg\0' "$3" > "$PROC/$1/cmdline"; echo "$ROM" > "$T/seen.$1"; }
action() { cp "$ROOT/module/lib.sh" "$ROOT/module/action.sh" "$ROOT/module/module.prop" "$T/mod/"; "$SH" "$T/mod/action.sh" 2> /dev/null > "$T/out"; }
says() { grep -cF -- "$1" "$T/out"; }
reset; publish $A; printf '%s\n' "$ROM" "$JDSP" "$BIND" "$KSU" "$CAM" > "$MOUNTINFO"; echo "$ROM" > "$T/seen.self"
app 1 0 init; app 200 10101 com.a; app 300 10202 com.b
action; check "action: active" 1 "$(says '[OK]   SUSFS module for this kernel is active')"
check "action: counts every kind of root mount" 1 "$(says '0 of 4 root mounts visible')"
check "action: looks inside the apps, not at root processes" 1 "$(says 'none of the 2 running app processes')"
check "action: no update" 1 "$(says 'No system update waiting')"
echo "$JDSP" >> "$T/seen.300"; echo "$KSU" >> "$T/seen.self"; action
check "action: names the app that can see one" 1 "$(says '[--]   root mounts visible inside: com.b')"
check "action: the shell can see one" 1 "$(says '[--]   without root: 1 root mounts visible')"
rm "$PROC/300/cmdline"; action; check "action: an app that closes meanwhile still has a name" 1 "$(says 'visible inside: x')"
rm "$T"/seen.*; action; check "action: does not take silence for a yes" 2 "$(says '[??]')"
echo 3 > "$T/susfs_rc"; action; check "action: loaded but not hiding" 1 "$(says 'loaded, but it did not hide the mounts (code 3)')"
check "action: and the manager does not show success" 1 "$(grep -c '^description=.*loaded, but' "$T/mod/module.prop")"; echo 0 > "$T/susfs_rc"
rmdir "$SYSMOD"; touch "$T/refuse"; action; check "action: refused" 1 "$(says 'the kernel refused')"; rm "$T/refuse"
echo "waffle-347fe1bc-r2.ko 2" > "$STATE/tries"; action; check "action: tries again after two crashes" 1 "$(says 'trying once more')"
echo abc > "$T/prop.ota.other.vbmeta_digest"; printf 'ANDROID!\0stock' > "$BLOCK/init_boot_a"; action
check "action: update without KernelSU" 1 "$(says 'DO NOT REBOOT YET')"; check "action: its module is missing" 1 "$(says 'not published yet: it will')"
rm "$T/prop.ota.other.vbmeta_digest"

if [ -f "$ROOT/kernel/pending.sh" ]; then # not on the phone
  fake gh << 'X'
printf '%s\n' aaaaaaa1 aaaaaaa2 aaaaaaa3 aaaaaaa4 aaaaaaa5
X
  r=$REVISION; all=$(for h in aaaaaaa1 aaaaaaa2 aaaaaaa3 aaaaaaa4 $(sed -n 's/^\([0-9a-f]\{8\}\) .*/\1/p' "$ROOT/kernel/waffle.shipped"); do echo "waffle-$h-r$r.ko"; done)
  check "pending: nothing, and the fifth is too old" "[]" "$(HAVE=$all sh "$ROOT/kernel/pending.sh" waffle)"
  check "pending: one" '["aaaaaaa2"]' "$(HAVE=$(echo "$all" | grep -v aaaaaaa2) sh "$ROOT/kernel/pending.sh" waffle)"
  check "pending: an older revision does not count" '["aaaaaaa1"]' "$(HAVE=$(echo "$all" | sed "s/aaaaaaa1-r$r/aaaaaaa1/") sh "$ROOT/kernel/pending.sh" waffle)"
  check "pending: a kernel that was not pushed" '["1b9cccc6 9931f365"]' "$(HAVE=$(echo "$all" | grep -v 9931f365) sh "$ROOT/kernel/pending.sh" waffle)"

  # update.json is changed after the release, so it can be one version behind, never ahead.
  prop() { sed -n "s/^$1=//p" "$ROOT/module/module.prop"; }
  json() { python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$ROOT/update.json" "$1"; }
  v=$(prop version) c=$(prop versionCode) jv=$(json version) jc=$(json versionCode)
  check "changelog has this version" 1 "$(grep -c "^## \[$v\] - 20" "$ROOT/CHANGELOG.md")"
  if [ "$v" = "$jv" ]; then check "update.json: same version, same code" "$c" "$jc"
  else check "a new version has a higher code" yes "$([ "$c" -gt "$jc" ] && echo yes)"; fi
  check "update.json: the link is of its version" "https://github.com/juanmacasado/oneplus-12-yaap-susfs/releases/download/$jv/OnePlus-12-YAAP-SUSFS-$jv.zip" "$(json zipUrl)"
fi

printf 'id=x\ndescription=old\nversion=1\n' > "$MODDIR/module.prop"; describe "✅ new (a/b)"
check "no temporary files left" "" "$(find "$MODDIR" -name "module.prop.*")"
check "description" "id=x description=✅ new (a/b) version=1" "$(tr '\n' ' ' < "$MODDIR/module.prop" | sed 's/ $//')"

echo "$((count - fails))/$count passed"
[ $fails = 0 ]
