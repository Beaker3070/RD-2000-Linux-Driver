#!/bin/bash
# Build snd-usb-audio with the Roland RD-2000 quirk as an out-of-tree
# module against the running kernel's headers.
#
# Method verified on Fedora 44 / kernel 7.0.14.
# The kernel source branch must match the
# running kernel's major.minor version; adjust KBRANCH if needed.
# Prepared by Muse (AI assistant) at the owner's request.
set -euo pipefail

KBRANCH=${KBRANCH:-linux-7.0.y}
WORK=${WORK:-"$HOME/rd2000-build-ext"}
PATCH="$(cd "$(dirname "$0")/.." && pwd)/patches/0001-ALSA-usb-audio-Add-quirk-for-Roland-RD-2000.patch"
KREL=$(uname -r)

if [ ! -d "/lib/modules/$KREL/build" ]; then
    echo "Kernel headers for $KREL not found. Install them first, e.g.:" >&2
    echo "  sudo dnf install kernel-devel-$KREL" >&2
    exit 1
fi

mkdir -p "$WORK"
if [ ! -d "$WORK/linux" ]; then
    git clone --depth 1 --filter=blob:none --sparse \
        --branch "$KBRANCH" \
        https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git \
        "$WORK/linux"
    git -C "$WORK/linux" sparse-checkout set sound/usb
fi

# Start from a pristine copy of sound/usb and apply the quirk patch.
rm -rf "$WORK/sound-usb"
cp -r "$WORK/linux/sound/usb" "$WORK/sound-usb"
mkdir -p "$WORK/apply"
cp -r "$WORK/linux/sound" "$WORK/apply/"
(cd "$WORK/apply" && patch -p1 < "$PATCH")
cp -r "$WORK/apply/sound/usb/." "$WORK/sound-usb/"
rm -rf "$WORK/apply"

# Build the whole sound/usb directory as external modules.
echo 'obj-m += snd-usb-audio.o' >> "$WORK/sound-usb/Makefile"
make -C "/lib/modules/$KREL/build" M="$WORK/sound-usb" modules

echo
echo "Built: $WORK/sound-usb/snd-usb-audio.ko"
modinfo "$WORK/sound-usb/snd-usb-audio.ko" | grep -E '^(filename|vermagic)'
echo "The vermagic above must match: $KREL"
