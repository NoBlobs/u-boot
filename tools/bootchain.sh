#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (c) 2026 Thalles Campagnani <thallescampagnani@gmail.com>
#
# Assemble the SpacemiT K1 boot chain from a U-Boot build that was given
# OPENSBI=fw_dynamic.bin:
#
#   tools/bootchain.sh <u-boot build dir> <output dir>
#
# Output:
#   FSBL.bin              signed SPL (BootROM first stage)
#   u-boot.itb            FIT loaded by SPL: U-Boot + OpenSBI + DTBs
#   bootinfo_sd.bin       BootROM boot info, SD card    (offset 0)
#   bootinfo_emmc.bin     BootROM boot info, eMMC boot0 (offset 0)
#   bootinfo_spinor.bin   BootROM boot info, SPI NOR    (offset 0)
#   emmc-boot0.img        eMMC boot0 image: bootinfo + FSBL + u-boot.itb
#   sdcard.img            SD card image: bootinfo + GPT + FSBL + u-boot.itb
#   spinor.img            SPI NOR image: bootinfo + FSBL + u-boot.itb
set -eu

[ $# -eq 2 ] || { sed -n '4,18p' "$0"; exit 2; }
ub=$1
out=$2
here=$(cd "$(dirname "$0")" && pwd)
sign="$here/sign"

for f in spl/u-boot-spl.bin u-boot.itb; do
	[ -s "$ub/$f" ] || { echo "bootchain.sh: $ub/$f missing" >&2; exit 1; }
done
mkdir -p "$out"

"$sign/sign.sh" "$ub/spl/u-boot-spl.bin" "$out/FSBL.bin"
cp "$ub/u-boot.itb" "$out/u-boot.itb"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
for m in sd emmc spinor; do
	cp "$sign/bootinfo_$m.json" "$tmp/"
	python3 "$sign/build_binary_file.py" -c "$tmp/bootinfo_$m.json" \
		-o "$out/bootinfo_$m.bin" >/dev/null
	[ "$(wc -c < "$out/bootinfo_$m.bin")" -eq 80 ] || {
		echo "bootchain.sh: bad bootinfo_$m.bin" >&2; exit 1; }
done

size_le() { # file, limit in bytes, name
	s=$(wc -c < "$1")
	[ "$s" -le "$2" ] || { echo "bootchain.sh: $3 is $s B, over $2 B" >&2; exit 1; }
}

# eMMC boot0: the whole firmware lives in the boot hardware partition, so the
# user area is free for the OS (GPT + ESP). bootinfo_emmc.bin points the
# BootROM at 0x200 for the FSBL (at most 0x36000 bytes); SPL loads u-boot.itb
# from sector 0x200 = 256 KiB of the boot partition (patches-local/0001).
# eMMC boot partitions are usually 4 MiB.
size_le "$out/FSBL.bin" $((0x36000)) FSBL.bin
size_le "$out/u-boot.itb" $((0x400000 - 0x40000)) u-boot.itb
img="$out/emmc-boot0.img"
rm -f "$img"
head -c $((0x40000)) /dev/zero > "$img"
dd if="$out/bootinfo_emmc.bin" of="$img" bs=1 conv=notrunc status=none
dd if="$out/FSBL.bin"   of="$img" bs=512 seek=1 conv=notrunc status=none
dd if="$out/u-boot.itb" of="$img" bs=512 seek=$((0x200)) status=none

# SD card. bootinfo_sd.bin points the BootROM at sector 256 (0x20000) for the
# FSBL; SPL loads u-boot.itb from GPT partition 4, which starts at sector
# 0x1000 (also SYS_MMCSD_RAW_MODE_U_BOOT_SECTOR, used if there is no GPT).
# The partition numbers and sectors follow doc/board/spacemit/k1-mmc.rst, so
# partitions 5 (bootfs) and 6 (rootfs) of a distribution image can be
# appended.
size_le "$out/FSBL.bin" $((512 * 512)) FSBL.bin
size_le "$out/u-boot.itb" $((4096 * 512)) u-boot.itb
img="$out/sdcard.img"
rm -f "$img"
truncate -s $(((8192 + 2048) * 512)) "$img"
sgdisk -o "$img" >/dev/null
sgdisk -a 128 \
	-n 1:256:767   -t 1:8300 -c 1:fsbl \
	-n 2:768:895   -t 2:8300 -c 2:env \
	-n 3:2048:4095 -t 3:8300 -c 3:opensbi \
	-n 4:4096:8191 -t 4:8300 -c 4:uboot \
	"$img" >/dev/null
dd if="$out/FSBL.bin"   of="$img" bs=512 seek=256  conv=notrunc status=none
dd if="$out/u-boot.itb" of="$img" bs=512 seek=4096 conv=notrunc status=none
# bootinfo sits in the boot code area of the protective MBR (bytes 0..79).
dd if="$out/bootinfo_sd.bin" of="$img" bs=1 conv=notrunc status=none

# SPI NOR. bootinfo_spinor.bin: FSBL at 0x20000; SPL loads u-boot.itb from
# SYS_SPI_U_BOOT_OFFS (0xa0000).
size_le "$out/FSBL.bin" $((0xa0000 - 0x20000)) FSBL.bin
img="$out/spinor.img"
nor_end=$((0xa0000 + $(wc -c < "$out/u-boot.itb")))
rm -f "$img"
head -c "$nor_end" /dev/zero | tr '\0' '\377' > "$img"
dd if="$out/bootinfo_spinor.bin" of="$img" bs=1 conv=notrunc status=none
dd if="$out/FSBL.bin"   of="$img" bs=1024 seek=$((0x20000 / 1024)) conv=notrunc status=none
dd if="$out/u-boot.itb" of="$img" bs=1024 seek=$((0xa0000 / 1024)) conv=notrunc status=none

ls -l "$out"
