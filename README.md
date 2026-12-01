<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Native K1 DDR init for mainline U-Boot

Patch series that adds a native DDR initialization driver for the
**SpacemiT K1** to the mainline U-Boot SPL, so the SPL no longer needs the
proprietary `ddr_fw.bin` blob. The driver is the U-Boot port of the free
firmware in [NoBlobs/SpacemiT_K1_DDR](https://github.com/NoBlobs/SpacemiT_K1_DDR).

This repository does not carry a U-Boot fork. It holds:

```
u-boot/           mainline U-Boot (submodule, pinned to the series' base)
patches-k1-ddr/   the series, in git format-patch form
apply.sh          checks out u-boot/ and applies the series with git am
```

Keeping only the patches means the series is always shown against a known
upstream commit, and moving to a newer U-Boot is a submodule bump plus a
rebase of the patches, not a merge into a long-lived fork.

## The series

[RFC PATCH 0/3] posted to the U-Boot list on 2026-11-21:
<https://lore.kernel.org/u-boot/20261121185739.531651-1-thallescampagnani@gmail.com/>

| Patch | Subject |
|-------|---------|
| 0000 | cover letter (not applied) |
| 0001 | ram: spacemit: add K1 DDR init native driver |
| 0002 | riscv: spacemit: k1: use native SPL DDR driver instead of blob |
| 0003 | doc: spacemit: update K1 build instructions for native DDR init |

Base: **v2027.01-rc2** (`ecdcf9e365df`). The series applies cleanly there.

## Applying

```sh
git clone --recurse-submodules --shallow-submodules https://github.com/NoBlobs/u-boot.git
cd u-boot
./apply.sh
```

`apply.sh` fetches the pinned submodule commit (shallow), checks it out and
runs `git am --3way` for each patch, so `u-boot/` ends up with the series as
three commits on top of the base. Options:

- `./apply.sh --reset` discards local changes in `u-boot/` (and an
  interrupted `git am`) before applying;
- `./apply.sh <ref>` applies on another upstream ref instead, for example
  `./apply.sh main` or `./apply.sh v2027.01-rc3`.

After applying, `git status` here shows `u-boot` as modified, because the
submodule now sits on the local patch commits. That is expected; do not
`git add u-boot` unless you are bumping the base (see below).

## Building

```sh
cd u-boot
make spacemit_k1_defconfig
make CROSS_COMPILE=riscv64-linux-gnu- BINMAN_ALLOW_MISSING=1 -j"$(nproc)"
```

The result is `u-boot-spl-ddr.bin` (SPL with the DDR driver built in,
`CONFIG_SPL_SPACEMIT_K1_DDR=y`); no `DDR_FW_FILE` is needed.
`BINMAN_ALLOW_MISSING=1` only lets binman finish the full image without an
OpenSBI binary; pass `OPENSBI=` to build a bootable `u-boot.itb`.

Host notes:

- **OpenSSL 4.x** removed the ENGINE API that U-Boot's `mkimage` still
  references. Add `HOSTCFLAGS=-DOPENSSL_ENGINE_STUBS` (OpenSSL's own switch
  that turns the removed calls into stubs).
- Without `swig`, add `CONFIG_PYLIBFDT=` to use the system python `libfdt`.

## Updating the series

To send a new revision or move to a newer U-Boot:

```sh
./apply.sh v2027.01-rc3               # or main; resolve with git am --continue
# edit / rebase inside u-boot/, then regenerate the patches:
git -C u-boot format-patch --cover-letter -o ../patches-k1-ddr -v2 <base>..HEAD
```

When the new base is final, pin it by checking out the base commit in
`u-boot/` and committing the gitlink (`git add u-boot`) together with the
regenerated patches.

The `upstream-check` workflow tries the series on upstream `main` every week,
so drift is reported before a rebase is due.

## Status

- RFC v1. On v2027.01-rc3 and current `main`, patches 1 and 2 still apply
  (with 3-way merge); patch 3 conflicts in `doc/board/spacemit/k1-spl.rst`
  and needs a rebase.
- To fix in v2: `git diff --check` reports a blank line at end of file in
  five new files (`drivers/ram/spacemit/{Kconfig,Makefile,k1_ddr_spl.c,k1_ddrt_io.h}`,
  `include/spacemit/k1_ddr.h`); `checkpatch.pl` warns about five lines over
  100 columns and two `#ifdef`s that could be `IS_ENABLED()`.

## License

GPL-2.0, the same as U-Boot (see [LICENSE](LICENSE)). The patches add files
under `GPL-2.0-or-later`.
