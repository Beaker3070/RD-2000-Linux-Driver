#!/bin/bash
# Install the RD-2000 quirk snd-usb-audio module built by build.sh
# into the running kernel's updates/ directory (which takes priority
# over the stock module). The previously installed module, if any, is
# kept as a timestamped backup for uninstall.sh / manual recovery.
#
# NOTE: the module is tied to the kernel it was built for. After a
# kernel update, re-run build.sh and install.sh (or use DKMS).
set -euo pipefail

KREL=$(uname -r)
WORK=${WORK:-"$HOME/rd2000-build-ext"}
KO=${1:-"$WORK/sound-usb/snd-usb-audio.ko"}
DEST="/lib/modules/$KREL/updates"

if [ ! -f "$KO" ]; then
    echo "Module not found: $KO (run scripts/build.sh first)" >&2
    exit 1
fi

# Stop the audio stack so the module can be reloaded cleanly.
systemctl --user stop pipewire wireplumber 2>/dev/null || true

sudo mkdir -p "$DEST"
if [ -f "$DEST/snd-usb-audio.ko" ]; then
    sudo cp -a "$DEST/snd-usb-audio.ko" \
        "$DEST/snd-usb-audio.ko.backup-$(date +%Y%m%d-%H%M%S)"
    echo "Backed up existing module in $DEST"
fi
sudo cp "$KO" "$DEST/snd-usb-audio.ko"
sudo depmod -a "$KREL"

# Reload: unbind the RD-2000 interfaces is handled by removing the
# module; if it is busy, replug the RD-2000 or reboot instead.
if lsmod | grep -q '^snd_usb_audio'; then
    sudo modprobe -r snd_usb_audio || {
        echo "Could not unload the old module; replug the RD-2000 or reboot." >&2
        exit 1
    }
fi
sudo modprobe snd_usb_audio

systemctl --user start pipewire wireplumber 2>/dev/null || true

echo
echo "Installed. Verify with:"
echo "  cat /proc/asound/card*/stream0   # RD-2000 must show: Rates: 44100"
