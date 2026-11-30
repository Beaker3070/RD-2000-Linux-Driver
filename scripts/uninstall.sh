#!/bin/bash
# Remove the out-of-tree snd-usb-audio module installed by install.sh.
# If install.sh left a timestamped backup, the newest backup is
# restored; otherwise the stock in-kernel module takes over again
# (note: the stock driver has no RD-2000 quirk, so the RD-2000 will
# no longer be claimed until the module is reinstalled).
set -euo pipefail

KREL=$(uname -r)
DEST="/lib/modules/$KREL/updates"

systemctl --user stop pipewire wireplumber 2>/dev/null || true

if lsmod | grep -q '^snd_usb_audio'; then
    sudo modprobe -r snd_usb_audio || {
        echo "Could not unload the module; replug the RD-2000 or reboot, then re-run." >&2
        exit 1
    }
fi

BACKUP=$(ls -t "$DEST"/snd-usb-audio.ko.backup-* 2>/dev/null | head -1 || true)
if [ -n "${BACKUP:-}" ]; then
    sudo cp -a "$BACKUP" "$DEST/snd-usb-audio.ko"
    echo "Restored backup: $BACKUP"
else
    sudo rm -f "$DEST/snd-usb-audio.ko"
    echo "Removed $DEST/snd-usb-audio.ko (stock module will be used)"
fi
sudo depmod -a "$KREL"
sudo modprobe snd_usb_audio || true

systemctl --user start pipewire wireplumber 2>/dev/null || true
echo "Done."
