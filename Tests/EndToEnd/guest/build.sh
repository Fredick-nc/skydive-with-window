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
for module in hid hid-generic usbhid xhci-pci-renesas xhci-pci; do
  file="$(find unpacked -name "$module.ko*")"
  [ -n "$file" ] || continue # built into this kernel
  case "$file" in *.zst) zstd -dq "$file" -o "initrd/modules/$module.ko" ;; *) cp "$file" initrd/modules/ ;; esac
  echo "$module.ko" >>initrd/modules/order
done

(cd initrd && find . | cpio -o -H newc --quiet) | gzip >"$output/initrd"
cp "unpacked/boot/vmlinuz-$kernel" "$output/vmlinuz"
