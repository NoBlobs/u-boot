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
apply.sh          applies the series with git am into build/u-boot
build/u-boot      (generated, ignored) worktree with the series applied
```

Keeping only the patches means the series is always shown against a known
upstream commit, and moving to a newer U-Boot is a submodule bump plus a
rebase of the patches, not a merge into a long-lived fork.

## The series

**RFC v2** (not yet posted). v1 was posted to the U-Boot list on
2026-11-21:
<https://lore.kernel.org/u-boot/20261121185739.531651-1-thallescampagnani@gmail.com/>.
The cover letter lists what changed in v2.

| Patch | Subject |
|-------|---------|
| 0000 | cover letter (not applied) |
| 0001 | ram: spacemit: add K1 DDR init native driver |
| 0002 | riscv: spacemit: k1: use native SPL DDR driver instead of blob |
| 0003 | doc: spacemit: update K1 build instructions for native DDR init |

Base: **v2027.01-rc3** (`ee1b3477e3af`). The series applies cleanly there
and on upstream `main` as of 2026-12-01.

## Applying

```sh
git clone --recurse-submodules --shallow-submodules https://github.com/NoBlobs/u-boot.git
cd u-boot
./apply.sh
```

`apply.sh` fetches the pinned submodule commit (shallow), creates a git
worktree of it in `build/u-boot` and runs `git am --3way` for each patch
there, so `build/u-boot` holds the series as three commits on top of the
base. The worktree is recreated on every run. Options:

- `./apply.sh --reset` discards local changes in `build/u-boot` (and an
  interrupted `git am`) before applying;
- `./apply.sh <ref>` applies on another upstream ref instead, for example
  `./apply.sh main` or `./apply.sh v2027.01`.

`u-boot/` itself always stays on the pinned upstream commit. If `git
status` (or GitHub Desktop) ever shows `u-boot` as changed, do not commit
it: a pin to a local commit cannot be fetched by clones or CI. Restore it
with `git submodule update u-boot`.

## Prebuilt SPL

The `build` workflow publishes `u-boot-spl-ddr.bin` (with `SHA256SUMS`) in
[Releases](https://github.com/NoBlobs/u-boot/releases):

- **nightly**: pre-release rebuilt on every push to `main`;
- **v\***: a fixed release for each `v*` tag (`git tag v2 && git push origin v2`).

The image is the unsigned first stage from `spacemit_k1_defconfig`; it must be
signed before the BootROM accepts it.

## Building

```sh
cd build/u-boot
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
./apply.sh v2027.01                   # or main; resolve with git am --continue
# edit / rebase inside build/u-boot, then regenerate the patches:
rm patches-k1-ddr/*.patch
git -C build/u-boot format-patch -v3 --subject-prefix="RFC PATCH" --cover-letter \
    --base=<base> -o ../../patches-k1-ddr <base>..HEAD
(cd patches-k1-ddr && for f in v3-*; do mv "$f" "${f#v3-}"; done)
```

Then move the pin to the new base and commit it together with the
regenerated patches:

```sh
git -C u-boot checkout --detach <base>
git add u-boot
```

The `upstream-check` workflow tries the series on upstream `main` every week,
so drift is reported before a rebase is due.

## Status

- RFC v2, build-tested on v2027.01-rc3 with `CONFIG_SPL_SPACEMIT_K1_DDR`
  enabled (default) and disabled (legacy `ddr_fw.bin` path). Not yet re-run
  on silicon; v1 was tested on two BPI-F3 boards (see the cover letter).
- `git diff --check` is clean. `checkpatch.pl` gives one warning, "does
  MAINTAINERS need updating?", on patch 1: the new files are listed in
  `board/spacemit/k1/MAINTAINERS`, which checkpatch does not read, and the
  top-level `RISC-V SPACEMIT` entry already matches them through
  `N: spacemit`.

## License

GPL-2.0, the same as U-Boot (see [LICENSE](LICENSE)). The patches add files
under `GPL-2.0-or-later`.
