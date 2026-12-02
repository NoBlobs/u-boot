<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# K1 FSBL signing and bootinfo tool (vendor code)

The K1 BootROM only boots a first stage wrapped in SpacemiT's signed image
format, found through a bootinfo block at the start of the boot medium.
Mainline U-Boot has no tool for either, so this directory carries the one
from SpacemiT's vendor U-Boot, used only to package the SPL and generate
bootinfo (`tools/bootchain.sh` runs both). **It is not
part of the K1 DDR driver** and none of the driver code is derived from it.

```sh
tools/sign/sign.sh build/u-boot/spl/u-boot-spl.bin FSBL.bin
```

Needs `python3` and the `openssl` command.

## Origin

Copied from <https://gitee.com/spacemit-buildroot/uboot-2022.10>, branch
`k1-bl-v2.2.y`, commit `6745ddb51da773bb5d559462c111bba1270e0451`
(2026-10-27), the tree that mainline's `doc/board/spacemit/k1-spl.rst`
points to:

| Here | Vendor tree | Changes |
|------|-------------|---------|
| `build_binary_file.py` | `tools/build_binary_file.py` | license and origin header added |
| `common_decorator.py` | `tools/common_decorator.py` | license and origin header added |
| `fsbl.json` | `board/spacemit/k1-x/configs/fsbl.json` | none |
| `bootinfo_{sd,emmc,spinor}.json` | `board/spacemit/k1-x/configs/` | none |
| `key/*.key` | `board/spacemit/k1-x/configs/key/` | only the five keys `fsbl.json` uses |

`sign.sh` is new: it runs the tool on a scratch copy and checks that the
input exists, which the tool itself does not do.

## License

The vendor files carry no license header upstream. They come from a U-Boot
tree, which is distributed under GPL-2.0 (`Licenses/README`), and are
redistributed here under the same terms. The two Python files got a
`SPDX-License-Identifier: GPL-2.0-only` header recording this, plus their
origin; the JSON files and the keys cannot carry comments, so this README is
their license record.

## Keys

`key/` holds the default keys that SpacemiT publishes in that repository.
`rsakeypair0_prv.key` and `spl_pubkey_prv.key` are private keys, but they are
public knowledge: the signature only satisfies BootROMs that have not been
fused for secure boot (such as the BPI-F3), and it proves nothing about who
built the image. Do not use these keys for a board with secure boot enabled.
