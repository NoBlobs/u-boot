#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Check out the pinned mainline U-Boot submodule and apply the K1 native DDR
# series on top of it, as commits (git am).
#
#   ./apply.sh            apply on the pinned submodule commit
#   ./apply.sh --reset    discard local changes in u-boot/ first
#   ./apply.sh <ref>      apply on another upstream ref (tag/branch/sha),
#                         fetched from the submodule's remote
set -eu

top=$(cd "$(dirname "$0")" && pwd)
cd "$top"
patches="$top/patches-k1-ddr"
reset=0
ref=

for a in "$@"; do
	case "$a" in
	--reset) reset=1 ;;
	-h|--help) sed -n '3,11p' "$0"; exit 0 ;;
	*) ref=$a ;;
	esac
done

# An interrupted git am would block the submodule checkout below.
if [ $reset -eq 1 ] && [ -e u-boot/.git ]; then
	git -C u-boot am --abort 2>/dev/null || true
fi

git submodule update --init --depth 1 u-boot

if [ -n "$(git -C u-boot status --porcelain)" ] || \
   [ -d "$(git -C u-boot rev-parse --absolute-git-dir)/rebase-apply" ]; then
	if [ $reset -eq 1 ]; then
		git -C u-boot am --abort 2>/dev/null || true
		git -C u-boot reset -q --hard
		git -C u-boot clean -qfdx
	else
		echo "u-boot/ has local changes or an am in progress; use --reset" >&2
		exit 1
	fi
fi

if [ -n "$ref" ]; then
	git -C u-boot fetch --depth 50 origin "$ref"
	base=$(git -C u-boot rev-parse FETCH_HEAD)
else
	# the pinned upstream commit, as recorded in the index
	base=$(git ls-files -s u-boot | awk '{print $2}')
fi
git -C u-boot checkout -q --detach "$base"

# git am needs an identity to write commits; keep the one from the patches.
git -C u-boot config user.name >/dev/null 2>&1 || \
	git -C u-boot config user.name "k1-ddr apply.sh"
git -C u-boot config user.email >/dev/null 2>&1 || \
	git -C u-boot config user.email "apply.sh@localhost"

set -- "$patches"/[0-9][0-9][0-9][0-9]-*.patch
for p in "$@"; do
	case "$(basename "$p")" in 0000-*) continue ;; esac
	echo "applying $(basename "$p")"
	git -C u-boot am -q --3way --committer-date-is-author-date "$p"
done

echo
echo "base $(git -C u-boot describe --tags --always "$base" 2>/dev/null || echo "$base")"
git -C u-boot log --oneline "$base"..HEAD
