#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (c) 2026 Thalles Campagnani <thallescampagnani@gmail.com>
#
# Wrap the K1 SPL (spl/u-boot-spl.bin) into the signed FSBL image the BootROM
# loads, with SpacemiT's build_binary_file.py and its default keys.
#
#   tools/sign/sign.sh <u-boot-spl.bin> <FSBL.bin>
set -eu

[ $# -eq 2 ] || { sed -n '4,8p' "$0"; exit 2; }
in=$1
out=$2
here=$(cd "$(dirname "$0")" && pwd)

# build_binary_file.py only logs a missing input and signs nothing in its place.
[ -s "$in" ] || { echo "sign.sh: $in: missing or empty" >&2; exit 1; }

# The tool resolves "source" paths relative to the JSON file (the vendor
# fsbl.json reads ../u-boot-spl.bin) and writes derived key files next to the
# keys, so run it on a scratch copy laid out the way it expects.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
mkdir "$tmp/configs"
cp "$here/fsbl.json" "$tmp/configs/"
cp -r "$here/key" "$tmp/configs/"
cp "$in" "$tmp/u-boot-spl.bin"

python3 "$here/build_binary_file.py" -c "$tmp/configs/fsbl.json" -o "$tmp/FSBL.bin"

insize=$(wc -c < "$in")
outsize=$(wc -c < "$tmp/FSBL.bin" 2>/dev/null || echo 0)
if [ "$outsize" -le "$insize" ]; then
	echo "sign.sh: FSBL.bin ($outsize B) is not larger than the input ($insize B)" >&2
	exit 1
fi
cp "$tmp/FSBL.bin" "$out"
echo "signed $in -> $out ($outsize B)"
