#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (c) 2026 Thalles Campagnani <thallescampagnani@gmail.com>
#
# Apply the K1 native DDR series (patches-k1-ddr/), then patches by other
# authors taken from the mailing list (patches-community/), then this
# repository's local board patches (patches-local/) on mainline U-Boot, as
# commits (git am), in a separate worktree: build/u-boot. The u-boot/
# submodule itself is left on the pinned upstream commit, so committing in
# this repository never records a local commit as the submodule pin.
#
#   ./apply.sh            apply on the pinned submodule commit
#   ./apply.sh <ref>      apply on another upstream ref (tag/branch/sha),
#                         fetched from the submodule's remote
#   ./apply.sh --reset    discard local changes in build/u-boot first
#   ./apply.sh --series-only   apply patches-k1-ddr/ only
set -eu

top=$(cd "$(dirname "$0")" && pwd)
cd "$top"
dirs="$top/patches-k1-ddr $top/patches-community $top/patches-local"
work="$top/build/u-boot"
reset=0
ref=

for a in "$@"; do
	case "$a" in
	--reset) reset=1 ;;
	--series-only) dirs="$top/patches-k1-ddr" ;;
	-h|--help) sed -n '4,16p' "$0"; exit 0 ;;
	*) ref=$a ;;
	esac
done

# Fetch the pinned commit (shallow) and keep u-boot/ checked out on it.
git submodule update --init --depth 1 u-boot

if [ -n "$ref" ]; then
	git -C u-boot fetch --depth 50 origin "$ref"
	base=$(git -C u-boot rev-parse FETCH_HEAD)
else
	base=$(git -C u-boot rev-parse HEAD)
fi

# Recreate the worktree from scratch on every run.
if [ -e "$work/.git" ]; then
	if [ $reset -eq 0 ] && { [ -n "$(git -C "$work" status --porcelain)" ] || \
	   [ -d "$(git -C "$work" rev-parse --absolute-git-dir)/rebase-apply" ]; }; then
		echo "build/u-boot has local changes or an am in progress; use --reset" >&2
		exit 1
	fi
	git -C u-boot worktree remove --force "$work"
fi
git -C u-boot worktree prune
mkdir -p "$(dirname "$work")"
git -C u-boot worktree add -q --detach "$work" "$base"

# git am needs an identity to write commits; the authors come from the patches.
git -C "$work" config user.name >/dev/null 2>&1 || \
	git -C "$work" config user.name "k1-ddr apply.sh"
git -C "$work" config user.email >/dev/null 2>&1 || \
	git -C "$work" config user.email "apply.sh@localhost"

for d in $dirs; do
	for p in "$d"/[0-9][0-9][0-9][0-9]-*.patch; do
		[ -e "$p" ] || continue
		case "$(basename "$p")" in 0000-*) continue ;; esac
		echo "applying $(basename "$d")/$(basename "$p")"
		git -C "$work" am -q --3way --committer-date-is-author-date "$p"
	done
done

echo
echo "base $(git -C u-boot describe --tags --always "$base" 2>/dev/null || echo "$base")"
git -C "$work" log --oneline "$base"..HEAD
echo "tree: build/u-boot"
