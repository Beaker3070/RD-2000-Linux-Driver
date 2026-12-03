# RD-2000 USB Audio on Linux (unofficial quirk)

> **Unofficial / 非公式:** This is an independent, personal project.
> It is not affiliated with, endorsed by, or sponsored by Roland Corporation.
> "Roland" and "RD-2000" are trademarks of Roland Corporation, used here
> only to identify the hardware this quirk is for.
>
> **Created by Muse:** This repository — including the patch formatting,
> scripts, and this documentation — was created by Muse, an AI assistant
> from Meta, at the owner's request and under the owner's direction.
> No Roland firmware, proprietary driver code, or other Roland
> copyrighted material is included.

A single `snd-usb-audio` quirk that makes the RD-2000
(USB `0582:01e7`) usable on Linux.

## What this does

The RD-2000 is a vendor-class USB device (`bDeviceClass 255`), so
the stock kernel driver does not claim it by default. The patch in
[`patches/`](patches/) adds one composite quirk to
`sound/usb/quirks-table.h`:

| Interface | Binding |
|---|---|
| 1 | Standard audio (playback) |
| 2 | Standard audio (capture) |
| 3 | Roland MIDI |

Everything else — formats, rates, and clocking — is stock kernel
behavior.

## Notes

- The device's USB descriptors advertise **44100 Hz only**
  (24-bit, 2ch, playback and capture). That is all ALSA exposes
  with this quirk.
- Verified by the owner on Fedora 44 (kernel 7.0.14, 2026-11-30):
  playback and capture work, and `/proc/asound/card1/stream0`
  reports `Rates: 44100` for both directions.

A summary of the measurements and static analysis behind this
design (wire-rate measurement, firmware audit, and official
Windows/macOS driver analysis, with facts and inferences kept
separate) is in [`docs/analysis-summary.md`](docs/analysis-summary.md).

## Usage

Prerequisites: the RD-2000 must be in **VENDOR** USB mode (GENERIC
is MIDI-only), and kernel headers for the running kernel must be
installed (`kernel-devel` on Fedora).

```sh
bash scripts/build.sh      # out-of-tree build against running kernel headers
bash scripts/install.sh    # install into updates/, reload module
bash scripts/uninstall.sh  # remove / restore previous module
```

Caveat: an out-of-tree module is tied to one kernel version. After
a kernel update, re-run build + install (or wire the build into
DKMS).

To use the patch in a full kernel tree instead:

```sh
cd <kernel source>
git apply patches/0001-ALSA-usb-audio-Add-quirk-for-Roland-RD-2000.patch
```

## License

This repository is licensed under the GNU General Public License
v2.0 — see the [LICENSE](LICENSE) file for the full text.

The patch is a derivative of the Linux kernel's `snd-usb-audio`
driver and is licensed under GPL-2.0, same as the kernel.

---

## 日本語まとめ

Roland RD-2000（USB `0582:01e7`）を Linux で使うための、非公式の
quirk 追加です。本リポジトリは Roland Corporation とは関係のない
個人プロジェクトであり、Roland のファームウェアや proprietary な
コードは含みません。

内容は Muse（Meta の AI アシスタント）が所有者の依頼・指示のもとで
作成しました。

RD-2000 はベンダークラスのデバイスで、標準カーネルでは掴まれません。
パッチは quirks-table.h に複合 quirk を1つ追加し、IF1/IF2 を標準
オーディオ、IF3 を Roland MIDI として割り当てます。それ以外は
標準カーネルの挙動です。

ディスクリプタ上の公開レートは 44100 Hz のみで、Fedora 44 実機で
再生・録音が動作しました。測定と解析（ファームウェア全監査、
Windows/macOS公式ドライバ解析）の要約は
`docs/analysis-summary.md` にあります。
