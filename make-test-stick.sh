#!/bin/bash
# Makes a USB stick image for hardware testing from a Gooseberry OS ISO:
# the ISO as it is, plus a FAT32 partition labelled GBREPORTS after it,
# where "Test this computer" (gooseberry-hwtest) saves its reports. The
# reports can then be read on any computer.
#
#   ./make-test-stick.sh [ISO] [REPORT_MIB]   -> ISO name with -stick.img
#
# Nothing is written to a device: write the image yourself, e.g.
#   sudo dd if=IMAGE of=/dev/sdX bs=4M conv=fsync status=progress
# Needs: sfdisk, mkfs.fat (no root rights).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ISO="${1:-$(ls -t "$HERE"/dist/*.iso | head -1)}"
MIB="${2:-512}"
IMG="${ISO%.iso}-stick.img"
SFDISK=$(command -v sfdisk || echo /usr/sbin/sfdisk)
MKFAT=$(command -v mkfs.fat || echo /usr/sbin/mkfs.fat)

cp --reflink=auto "$ISO" "$IMG"
# room for the partition, then 1 MiB for the backup GPT; start on a MiB
iso_sectors=$(($(stat -c %s "$ISO") / 512))
start=$(((iso_sectors + 2047) / 2048 * 2048))
size=$((MIB * 2048))
truncate -s $(((start + size + 2048) * 512)) "$IMG"
# the ISO's backup GPT moves to the new end, then the partition is added
"$SFDISK" --quiet --relocate gpt-bak-std "$IMG"
echo "start=$start, size=$size, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name=\"GBREPORTS\"" |
	"$SFDISK" --quiet --append --no-reread --no-tell-kernel "$IMG"
"$MKFAT" -F 32 -n GBREPORTS --offset="$start" "$IMG" $((size / 2)) >/dev/null
"$SFDISK" --list "$IMG" | tail -5
echo "Image: $IMG ($(du -h --apparent-size "$IMG" | cut -f1))"
