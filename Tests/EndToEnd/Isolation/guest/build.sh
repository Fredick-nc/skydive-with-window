#!/bin/sh
# Builds the test guest (kernel and initrd) from Ubuntu packages into the given directory. Runs on Ubuntu.
set -eu
output="$(realpath "$1")"
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cd "$work"
kernel="$(apt-cache depends linux-image-virtual | sed -n 's/.*Depends: linux-image-\([0-9].*\)/\1/p' | head -1)"
apt-get download -qq "linux-image-$kernel" "linux-modules-$kernel" busybox-static
for package in *.deb; do dpkg-deb -x "$package" unpacked; done

mkdir -p initrd/bin initrd/dev initrd/proc initrd/modules
cp "$(find unpacked -path '*bin/busybox')" initrd/bin/busybox
cp "$here/init" initrd/init
chmod +x initrd/init
# The keyboard and the pointer, and the display: without a picture the view does not pass the pointer on.
depmod -b unpacked "$kernel"
for module in xhci-pci usbhid hid-generic virtio-gpu; do
  modprobe -d unpacked -S "$kernel" --show-depends "$module"
done | awk '$1 == "insmod" && !seen[$2]++ { print $2 }' | while read -r file; do
  name="$(basename "$file" .zst)"
  zstd -dq "$file" -o "initrd/modules/$name"
  echo "$name" >>initrd/modules/order
done

(cd initrd && find . | cpio -o -H newc --quiet) | gzip >"$output/initrd"
cp "unpacked/boot/vmlinuz-$kernel" "$output/vmlinuz"
