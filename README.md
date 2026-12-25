# Bengkel C-Kom Live

ISO live USB untuk teknisi komputer, berbahasa Indonesia. Boot dari flashdisk
4 GB, periksa laptop pelanggan sebelum Windows jalan: kesehatan baterai dan
charger, disk SMART, RAM, suhu, WiFi, baterai CMOS, keyboard, layar, speaker,
mikrofon, kamera — semua diakhiri kotak **KESIMPULAN** bahasa manusia
(hijau/kuning/merah), bukan cuma angka mentah.

Basis: Debian 13 (Trixie) + live-boot, kernel 6.12, Xfce, user `bengkel`
autologin. Alat di dalamnya dari repositori resmi Debian (GParted, testdisk, ddrescue,
flashrom, chntpw, dislocker, adb/fastboot, picocom, memtester, stress-ng,
inxi, lshw, dan lain-lain), umumnya perangkat lunak bebas. Pengecualian:
firmware WiFi/chip dari bagian non-free resmi Debian (biner dari pabrikan,
perlu agar WiFi laptop pelanggan jalan). Tidak ada program bajakan.

## Unduh dan burn

Unduh ISO dari halaman Releases, periksa SHA256-nya, lalu:

- **Ventoy**: pasang Ventoy sekali ke flashdisk 4 GB, salin ISO apa adanya.
- **Rufus** (Windows): pilih ISO, mode ISO atau DD sama-sama didukung.
- **dd** (Linux): `sudo dd if=Bengkel-CKom-Live-v8-publik-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync`
  Ganti `/dev/sdX` dengan flashdisk tujuan — semua isinya terhapus, periksa dua kali.

## Pakai

1. Colok flashdisk, boot dari flashdisk (F12/Esc/F9/F2 tergantung laptop).
2. Menu GRUB: GUI+SSH (utama), Cek RAM (Memtest86+ — matikan Secure Boot
   dulu), mode teks, GUI aman nomodeset.
3. Desktop terbuka otomatis. User `bengkel`, kata sandi cadangan `bengkel`.
4. Klik **Cek Semua Kondisi** untuk pemeriksaan satu klik + laporan
   `.txt` dan `.html` berwarna di Desktop.
5. **Sambung WiFi** untuk menyambung jaringan dari aplikasi sendiri.

## SSH (kunci milikmu sendiri)

Server SSH aktif, tetapi **tanpa kunci bawaan** dan login kata sandi
dimatikan — tidak ada orang lain yang bisa masuk. Untuk masuk dari komputer
lain, di laptop yang terboot ISO ini jalankan di Terminal:

```
ckom-tambah-kunci-ssh
```

lalu tempel kunci **publik** SSH milikmu. Sesudah itu:
`ssh bengkel@<IP laptop>` (IP terlihat lewat ikon "Info SSH dan IP").

## Peringatan

- Flash BIOS dan Reset Password Windows **mengubah** perangkat pelanggan:
  wajib izin pemilik dan cadangan dulu. Flash BIOS: verifikasi ukuran file
  = kapasitas chip, cocokkan SHA256 dengan sumbernya, dan verifikasi isi
  chip sesudah menulis (menu Tulis memandu ini).
- GParted/testdisk/ddrescue bisa mengubah data; periksa disk tujuan dua kali.
- Sesi live tidak persisten: salin laporan ke disk lain sebelum shutdown.
- **Peringatan keamanan:** autologin + sudo tanpa kata sandi + kata sandi
  cadangan umum berarti siapa pun yang memegang laptop terboot ISO ini
  menjadi root. Jangan tinggalkan tanpa pengawasan, jangan sambungkan ke
  jaringan asing, cabut flashdisk sesudah selesai. SSH tidak bisa dimasuki
  dengan kata sandi itu, tapi akses fisik = akses penuh.
- amd64 saja, RAM disarankan ≥ 2 GB untuk GUI.

## Isi repo

- `overlay/` — semua berkas khas Bengkel C-Kom (skrip `ckom-*`, ikon,
  tema, konfigurasi) yang ditimpakan ke sistem Debian saat build.
- `BANGUN.md` — resep membangun ISO-nya sendiri dari Debian.

Dibuat di Bengkel C Komputer. Ilmu milik semesta — silakan pakai,
pelajari, dan bagikan. Komponen Debian dan program di dalamnya tunduk pada
lisensi masing-masing (umumnya GPL dan sejenisnya).

Lisensi skrip/ikon/wallpaper buatan sendiri: MIT (lihat `LICENSE`).
