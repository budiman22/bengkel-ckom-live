# Resep bangun Bengkel C-Kom Live

Ringkasan cara ISO ini dibangun, supaya siapa pun bisa memeriksa dan
membangun ulang. Build asli dilakukan bertahap (v1–v8); ini garis besarnya.

## 1. Sistem dasar (chroot Debian 13)

```
debootstrap --arch=amd64 trixie chroot http://deb.debian.org/debian
```

Di dalam chroot, pasang antara lain: `linux-image-amd64 live-boot
systemd-sysv`, Xfce + LightDM, NetworkManager (+ nm-applet), OpenSSH
server, Firefox ESR, firmware (`firmware-linux`, `firmware-mediatek`,
`firmware-iwlwifi`, `firmware-realtek`, `firmware-atheros`,
`firmware-brcm80211`, `firmware-sof-signed`), dan alat bengkel
(gparted, testdisk, gddrescue, partclone, nvme-cli, smartmontools,
memtester, stress-ng, inxi, lshw, dmidecode, gnome-disk-utility,
gsmartcontrol, flashrom, picocom, minicom, adb, fastboot, chntpw,
dislocker, zenity, papirus-icon-theme, conky-all, upower, rfkill,
memtest86+).

Buat user `bengkel` (uid 1000) dengan kata sandi cadangan `bengkel`,
autologin LightDM, sudo tanpa kata sandi (lihat `overlay/etc/`).

## 2. Overlay

Salin `overlay/` ke chroot **tanpa menimpa izin direktori sistem**
(`rsync -r --no-perms --no-owner --no-group`), lalu atur izin berkas
`ckom-*` menjadi 755. Pelajaran v2: izin direktori sistem yang tertimpa
2770 membuat desktop tidak bisa tampil.

Kompilasi ulang skema GSettings di chroot (`glib-compile-schemas`) dan
pastikan `gschemas.compiled` berizin 644 (pelajaran v7).

SSH: hanya kunci (`overlay/etc/ssh/sshd_config.d/ckom.conf`), kunci host
dibuat sekali per boot (`ckom-ssh-hostkeys.service`), **tidak ada
authorized_keys bawaan** — pengguna menambahkan kuncinya sendiri dengan
`ckom-tambah-kunci-ssh`.

WAJIB sebelum squashfs (kalau tidak, semua pengunduh berbagi identitas sama):
hapus kunci host SSH dan machine-id dari chroot, lalu aktifkan layanan ssh:

```
rm -f chroot/etc/ssh/ssh_host_*_key chroot/etc/ssh/ssh_host_*_key.pub
echo uninitialized > chroot/etc/machine-id
ln -sf /etc/machine-id chroot/var/lib/dbus/machine-id
chroot chroot systemctl enable ssh
rm -f chroot/home/bengkel/.ssh/authorized_keys
```

`ssh-keygen -A` tidak mengganti kunci yang sudah ada, jadi penghapusan di
atas tidak boleh dilewati. Normalkan izin repo/overlay: direktori 755,
berkas 644, skrip `ckom-*` 755.

## 3. Squashfs dan ISO hybrid

```
mksquashfs chroot iso/live/filesystem.squashfs -comp zstd -b 1M -noappend
cp chroot/boot/vmlinuz-* iso/live/vmlinuz
cp chroot/boot/initrd.img-* iso/live/initrd.img
```

ESP 128 MiB FAT32 (`iso/boot/grub/efi.img`) berisi shim + GRUB UEFI +
`grub.cfg` + kernel/initrd + Memtest86+ EFI, supaya boot jalan dari dd,
Ventoy, dan Rufus (mode ISO maupun DD), BIOS dan UEFI. `grub.cfg`
mencari partisi live berlabel `CKOM_BENGKEL`.

```
xorriso -as mkisofs -iso-level 3 -full-iso9660-filenames \
  -volid CKOM_BENGKEL \
  -eltorito-boot boot/grub/bios.img -no-emul-boot -boot-load-size 4 \
  -boot-info-table --grub2-boot-info \
  --grub2-mbr /usr/lib/grub/i386-pc/boot_hybrid.img \
  -eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot \
  -append_partition 2 c12a7328-f81f-11d2-ba4b-00a0c93ec93b iso/boot/grub/efi.img \
  -o Bengkel-CKom-Live-v8-publik-amd64.iso iso
```

## 4. Verifikasi

Boot ISO di QEMU (UEFI/OVMF dan BIOS), pastikan desktop tampil, layanan
dbus/lightdm/NetworkManager/ssh aktif, dan tidak ada kunci SSH bawaan.
Uji di laptop asli tetap penentu terakhir — lulus di VM bukan jaminan
lulus di hardware nyata.
