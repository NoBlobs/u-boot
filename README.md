<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Native K1 DDR init for mainline U-Boot

Patch series that adds a native DDR initialization driver for the
**SpacemiT K1** to the mainline U-Boot SPL, so the SPL no longer needs the
proprietary `ddr_fw.bin` blob. The driver is the U-Boot port of the free
firmware in [NoBlobs/SpacemiT_K1_DDR](https://github.com/NoBlobs/SpacemiT_K1_DDR).

This repository does not carry a U-Boot fork. It holds:

```
u-boot/            mainline U-Boot (submodule, pinned to the series' base)
patches-k1-ddr/    the series, in git format-patch form
patches-community/ patches by other authors, taken from the list until merged
patches-local/     board patches for this repository's firmware
apply.sh           applies all three with git am into build/u-boot
build/u-boot       (generated, ignored) worktree with the series applied
tools/bootchain.sh assembles the boot chain (bootinfo, FSBL, u-boot.itb, images)
tools/sign/        SpacemiT's FSBL/bootinfo tool (vendor code, see its README)
```

Keeping only the patches means the series is always shown against a known
upstream commit, and moving to a newer U-Boot is a submodule bump plus a
rebase of the patches, not a merge into a long-lived fork.

## The series

**v2** (not yet posted, no longer an RFC). v1, an RFC, was posted to the
U-Boot list on 2026-11-21:
<https://lore.kernel.org/u-boot/20261121185739.531651-1-thallescampagnani@gmail.com/>.
The cover letter lists what changed in v2.

| Patch | Subject |
|-------|---------|
| 0000 | cover letter (not applied) |
| 0001 | ram: spacemit: add K1 DDR init native driver |
| 0002 | riscv: spacemit: k1: use native SPL DDR driver instead of blob |
| 0003 | doc: spacemit: update K1 build instructions for native DDR init |
| 0004 | ram: spacemit: k1: let the configuration override training values |
| 0005 | ram: spacemit: k1: add a DDR shell to SPL |

Patches 0004 and 0005 are optional features, off by default: with the
defaults `u-boot-spl.bin` is the same with and without them.
`CONFIG_SPL_SPACEMIT_K1_DDR_OVERRIDE_*` replaces the data rate, timings, drive
strengths and voltages at build time, with `CONFIG_SPL_SPACEMIT_K1_DDR_OVERRIDE=y`;
without it these values are ignored. `CONFIG_SPL_SPACEMIT_K1_DDR_SHELL=3` adds
a shell on the serial console to try such values by hand, after a key pressed
in the first 3 seconds. Both are described in `doc/board/spacemit/k1-spl.rst`.

Base: the **`next`** branch of U-Boot at `1f8da958b8a0` (2026-12-29), where new
drivers go while v2027.01 is being finished. The series does not apply on
v2027.01-rc5 or `main`: `next` has a DDR driver for the SpacemiT K3 in the same
directory, and patches 0001 and 0002 are made on top of it. The version for
v2027.01-rc5 is in the history of this repository.

## Community patches

`patches-community/` holds patches by other authors, taken from the U-Boot
list, that this repository's firmware needs but that the pinned base does
not have yet. Each one is dropped once the base includes it.

There are none now, so the directory does not exist. The last one, "usb:
onboard-hub: Add support for VIA Labs VL817" (Hung-Chun Tseng), which the
BPI-F3 needs for its USB ports, has been in U-Boot since v2027.01-rc5.

## Local patches

`patches-local/` holds changes this repository's firmware needs but that are
not part of the DDR series (and not sent with it):

| Patch | Subject |
|-------|---------|
| 0001 | board: spacemit: k1: load u-boot.itb from the eMMC boot partition |
| 0002 | configs: spacemit_k1: boot automatically with standard boot (UEFI) |
| 0003 | mmc: spacemit: use CMD23 for multi-block transfers |
| 0004 | power: domain: add SpacemiT K1 power domain driver |
| 0005 | video: spacemit: add K1 DPU and HDMI driver |
| 0006 | riscv: spacemit: k1: enable HDMI output |
| 0007 | configs: spacemit_k1: use the devicetree chosen by SPL |
| 0008 | configs: spacemit_k1: default to the BPI-F3 devicetree |
| `pending/0009` | riscv: spacemit: k1: enable USB keyboard input (not applied) |

Patch 0003 makes eMMC multi-block reads announce their length with CMD23
instead of ending with CMD12. In HS400 the response to CMD12 sometimes
arrived with a CRC error, and GRUB then failed to read the kernel or initrd
("mmc fail to send stop cmd"). This also happens on plain mainline with the
vendor DDR firmware, only less often; the HDMI output makes it frequent.
The patch does not depend on the others and can go upstream on its own.

Patches 0004-0006 port the HDMI display path from SpacemiT's vendor U-Boot
(`uboot-2022.10`, branch `k1-bl-v2.2.y`; GPL-2.0, vendor copyright kept): the
K1 power domains, the DPU scanning a 32 bpp framebuffer out at a fixed
1920x1080@60, and the HDMI transmitter PHY/PLL. U-Boot then shows its console
on HDMI and hands the framebuffer to EFI applications through GOP, so GRUB
draws on screen and Linux can keep it with `efifb`; the framebuffer is
reserved in the device tree passed to the OS. These patches are derived from
vendor code, unlike the clean-room DDR series.

Patches 0007 and 0008 make U-Boot run with the right devicetree. SPL
chooses it from the product name in the TLV EEPROM, but U-Boot proper
ignored that choice and always used the default, the MusePi Pro's (0007).
And the EEPROM of some BPI-F3 boards has no product name at all, only the
MAC address, so SPL fell back to the MusePi Pro too (0008 makes the BPI-F3
the default). With the MusePi Pro devicetree on a BPI-F3 the onboard USB hub
stays off, so U-Boot finds no USB storage. 0007 can go upstream; 0008 is
specific to this firmware.

`patches-local/pending/` holds patches that are not ready and that
`apply.sh` does not apply. `pending/0009` enables USB keyboards in U-Boot and
GRUB, but with the xHCI controller every poll of an idle keyboard waits
5 s, which makes the autoboot delay and GRUB very slow. It needs
nonblocking interrupt polling in the xHCI driver first. To try it:
`git -C build/u-boot am "$PWD"/patches-local/pending/0009-*.patch`.

`apply.sh` applies the series, then the community patches, then the local
patches; `./apply.sh --series-only` leaves the last two groups out.

## Applying

```sh
git clone --recurse-submodules --shallow-submodules https://github.com/NoBlobs/u-boot.git
cd u-boot
./apply.sh
```

`apply.sh` fetches the pinned submodule commit (shallow), creates a git
worktree of it in `build/u-boot` and runs `git am --3way` for each patch
there, so `build/u-boot` holds the series, the community patches and the
local patches as commits on top of the base. The worktree is recreated on every run. Options:

- `./apply.sh --reset` discards local changes in `build/u-boot` (and an
  interrupted `git am`) before applying;
- `./apply.sh <ref>` applies on another upstream ref instead, for example
  `./apply.sh next`.

`u-boot/` itself always stays on the pinned upstream commit. If `git
status` (or GitHub Desktop) ever shows `u-boot` as changed, do not commit
it: a pin to a local commit cannot be fetched by clones or CI. Restore it
with `git submodule update u-boot`.

## Boot chain

The K1 boots in four steps:

1. the BootROM reads **bootinfo** (80 bytes at offset 0 of the boot medium),
   which tells it where the first stage is;
2. it loads and verifies **`FSBL.bin`**, the signed SPL. SPL brings up the
   DDR with the native driver;
3. SPL loads **`u-boot.itb`** (eMMC boot partition at 256 KiB if a FIT is
   there, otherwise GPT partition 4 of the eMMC or SD card; SPI NOR offset
   0xa0000), a FIT with upstream OpenSBI, U-Boot
   and the DTBs for the BPI-F3 and MusePi Pro, and starts OpenSBI, which
   starts U-Boot, which lights up HDMI (console on screen, framebuffer
   offered to EFI as GOP);
4. U-Boot boots the OS with UEFI (`bootflow scan`): the EFI boot manager
   (`Boot####` variables) first, then `EFI/BOOT/BOOTRISCV64.EFI` (or
   `extlinux.conf`) on eMMC, SD, NVMe and USB storage. EFI variables are kept
   in `ubootefi.var` on the ESP.

## Firmware in eMMC boot0, ESP in the user area

The intended setup treats U-Boot like a PC's UEFI firmware: everything up to
U-Boot lives in the eMMC **boot0** hardware partition, and the eMMC user area
is an ordinary disk with a GPT, an EFI system partition and the OS.

```
eMMC boot0                         eMMC user area
0x00000  bootinfo_emmc (80 B)      GPT
0x00200  FSBL.bin                  p1  ESP (FAT32, EF00)  EFI/BOOT/BOOTRISCV64.EFI
0x40000  u-boot.itb                p2  root ...
```

Install the firmware from Linux running on the board (from an SD card, for
example); `mmc` is in `mmc-utils`:

```sh
echo 0 | sudo tee /sys/block/mmcblk0boot0/force_ro
sudo dd if=emmc-boot0.img of=/dev/mmcblk0boot0 conv=fsync
echo 1 | sudo tee /sys/block/mmcblk0boot0/force_ro
sudo mmc bootpart enable 1 1 /dev/mmcblk0     # boot from boot0, ack on
```

Check that boot0 is large enough first: `emmc-boot0.img` (about 1.3 MiB) must
fit in `/sys/block/mmcblk0boot0/size` x 512 (usually 4 MiB).
`/dev/mmcblk0` is assumed to be the eMMC; confirm with `lsblk`.

The user area is then partitioned like any UEFI machine, e.g. by a
distribution installer, or by hand:

```sh
sudo sgdisk -o -n 1:0:+512M -t 1:ef00 -c 1:ESP -n 2:0:0 -t 2:8300 /dev/mmcblk0
sudo mkfs.vfat -F 32 -n ESP /dev/mmcblk0p1
```

Any OS whose EFI loader is in `EFI/BOOT/BOOTRISCV64.EFI` on that ESP (or
registered with `efibootmgr`) then boots without touching the firmware.
The BootROM's boot-source selection (strap/switch) must be set to eMMC.

## Prebuilt images

The `build` workflow builds everything, OpenSBI included, and publishes it in
[Releases](https://github.com/NoBlobs/u-boot/releases):

| File | Contents | Where it goes |
|------|----------|---------------|
| `emmc-boot0.img` | bootinfo + FSBL + u-boot.itb | eMMC boot0 (see above) |
| `sdcard.img` | bootinfo + GPT + FSBL + u-boot.itb | start of an SD card |
| `spinor.img` | bootinfo + FSBL + u-boot.itb | SPI NOR, offset 0 |
| `k1-bootchain-components.zip` | the parts below, with their `SHA256SUMS` | to flash or replace one part |
| `SHA256SUMS` | checksums of the files above | - |

`k1-bootchain-components.zip` contains:

| File | Contents | Where it goes |
|------|----------|---------------|
| `FSBL.bin` | signed SPL | FSBL slot, or `fastboot stage` |
| `u-boot.itb` | U-Boot + OpenSBI + DTBs | boot0 0x40000 / SD partition 4 (sector 0x1000) / NOR 0xa0000 |
| `bootinfo_{sd,emmc,spinor}.bin` | BootROM boot info | offset 0 (eMMC: boot0) |
| `fw_dynamic.bin` | upstream OpenSBI (already in u-boot.itb) | - |
| `u-boot-spl.bin` | SPL, unsigned | - |

Two kinds of release:

- **nightly**: pre-release rebuilt on every push to `main`;
- **v\***: a fixed release for each `v*` tag. Tags follow the U-Boot base
  plus a revision, `v<u-boot version>-<n>`, e.g. `v2027.01-rc5-1` for the
  first release on v2027.01-rc5
  (`git tag -a v2027.01-rc5-1 && git push origin v2027.01-rc5-1`).

`FSBL.bin` is signed with SpacemiT's public default keys, so it only boots on
boards without secure boot fused (such as the BPI-F3).

To make an SD card with the firmware (this replaces the card's partition
table); U-Boot then boots any UEFI OS it finds on the other disks:

```sh
sudo dd if=sdcard.img of=/dev/sdX bs=1M conv=fsync
```

`sdcard.img` uses the partition layout of `doc/board/spacemit/k1-mmc.rst`
(1 fsbl, 2 env, 3 opensbi (unused: OpenSBI is inside u-boot.itb), 4 uboot),
so a distribution's bootfs and rootfs can follow as partitions 5 and 6.

## Building

```sh
git clone --depth 1 -b v1.9 https://github.com/riscv-software-src/opensbi.git build/opensbi
make -C build/opensbi PLATFORM=generic CROSS_COMPILE=riscv64-linux-gnu-

cd build/u-boot
make spacemit_k1_defconfig
make CROSS_COMPILE=riscv64-linux-gnu- -j"$(nproc)" \
     OPENSBI=../opensbi/build/platform/generic/firmware/fw_dynamic.bin
cd ../..
tools/bootchain.sh build/u-boot out     # needs python3, openssl, sgdisk
```

`spl/u-boot-spl.bin` is the SPL with the DDR driver built in
(`CONFIG_SPL_SPACEMIT_K1_DDR=y`); no `DDR_FW_FILE` is needed. Binman also
writes it as `u-boot-spl-ddr.bin` with its symbols filled in; this SPL does
not use them (U-Boot is loaded as a FIT and `ddr_fw` only matters for the
legacy blob), so the boot chain signs `spl/u-boot-spl.bin`. To build only the
SPL, drop `OPENSBI=` and add `BINMAN_ALLOW_MISSING=1`.

Host notes:

- **OpenSSL 4.x** removed the ENGINE API that U-Boot's `mkimage` still
  references. Add `HOSTCFLAGS=-DOPENSSL_ENGINE_STUBS` (OpenSSL's own switch
  that turns the removed calls into stubs).
- Without `swig`, add `CONFIG_PYLIBFDT=` to use the system python `libfdt`.

## Updating the series

To send a new revision or move to a newer U-Boot:

```sh
./apply.sh next                       # or a tag; resolve with git am --continue
# edit / rebase inside build/u-boot, then regenerate the patches:
rm patches-k1-ddr/*.patch
git -C build/u-boot format-patch -v3 --cover-letter \
    --base=<base> -o ../../patches-k1-ddr <base>..HEAD
(cd patches-k1-ddr && for f in v3-*; do mv "$f" "${f#v3-}"; done)
```

Then move the pin to the new base and commit it together with the
regenerated patches:

```sh
git -C u-boot checkout --detach <base>
git add u-boot
```

The `upstream-check` workflow tries the series on upstream `next` every week,
so drift is reported before a rebase is due.

## Status

- **On the current base (`next`)** (2026-12-30) the SPL was tested on the 8 GiB
  BPI-F3, from eMMC: 2666 MT/s by default, 3200 MT/s in the shell, and Linux
  memory tests of 6000 MiB without errors. U-Boot proper on this base is only
  build-tested, and the 16 GiB board was not tested on it. Also built: each
  patch of the series, the shell with overrides, the legacy `ddr_fw.bin` path,
  and the SpacemiT K3 board, whose SPL stays the same. The hardware tests below
  were made on v2027.01-rc5; the code of the driver is the same.
- v2, tested on two BPI-F3 boards on v2027.01-rc5 with OpenSBI v1.9
  (2026-12-27, 2400 MT/s):
  - both boot from eMMC boot0 (SPL and `u-boot.itb`) through UEFI and GRUB
    into the installed Arch Linux, which reports this U-Boot version;
  - the memory checks below ran after the boot from eMMC on the 8 GiB board,
    and after a RAM boot (SPL over USB download mode, `u-boot.itb` over the
    UART) on the 16 GiB one.

  On both, one address in each 1 GiB of DRAM (8 and 16 of them) keeps its
  own value after the caches are evicted, the USB hub and the eMMC are
  detected, and Linux 7.4.0-rc4 memory soaks of 1 to 6 GiB (up to eight
  processes, about four minutes in total) finish with 0 errors.
- The DDR driver now trains at 2666 MT/s when the board EEPROM has no DDR data
  rate, and retries at 2400, 2133, 1333, 1200 and 1066 if the training fails.
  Tested from RAM on both boards (2026-12-27, same checks, 0 errors): 2666 by
  default, and 2133 after a forced failure of 2666 and 2400. Both boards
  also passed at 2666 with `CONFIG_SPL_SPACEMIT_K1_DDR_CENTERING_EYE` disabled.
  The steps below 2133 have not been run in this chain, and this version has
  not been written to eMMC. `CONFIG_SPL_SPACEMIT_K1_DDR_OVERRIDE_RATE`, with
  `CONFIG_SPL_SPACEMIT_K1_DDR_OVERRIDE=y`, sets another rate; `CONFIG_SPL_SPACEMIT_K1_DDR_SHOW_TIMINGS` prints CL, tRCD and
  the other DRAM timings.
- The legacy `ddr_fw.bin` path (`CONFIG_SPL_SPACEMIT_K1_DDR` disabled) was
  last build-tested on `next` at `1f8da958b8a0`.
- `git diff --check` is clean. `checkpatch.pl` gives one warning, "does
  MAINTAINERS need updating?", on patches 1, 4 and 5: the new files are listed in
  `board/spacemit/k1/MAINTAINERS`, which checkpatch does not read, and the
  top-level `RISC-V SPACEMIT` entry already matches them through
  `N: spacemit`.
- Validated on a 16 GiB BPI-F3 (2026-12-01) from `emmc-boot0.img` in eMMC
  boot0: native DDR init (16384 MB, 2400 MT/s), U-Boot from boot0, HDMI
  console at 1920x1080, UEFI autoboot into GRUB drawn on the HDMI
  framebuffer. The BootROM reads boot0 with the eMMC's `PARTITION_CONFIG` at
  0, so no `mmc bootpart enable` was needed on that board.
- The BootROM always prefers an SD card with a valid bootinfo; to boot from
  eMMC, start without the card.
- `sdcard.img` and `spinor.img` are built and layout-checked, not yet booted.
- Known gaps: `reset` is not implemented for the K1 in mainline U-Boot;
  switching the eMMC to a boot partition from U-Boot proper (`mmc dev 0 1`)
  fails in HS400ES mode, so write boot0 from Linux.

## License

GPL-2.0, the same as U-Boot (see [LICENSE](LICENSE)). The patches add files
under `GPL-2.0-or-later`.
