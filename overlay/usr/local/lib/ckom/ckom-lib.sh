# Pustaka kesimpulan bahasa manusia Bengkel C-Kom (v7).
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# Aturan jujur: persen hanya bila ada ukurannya; yang tidak terdeteksi
# ditulis tidak terdeteksi, tidak dikarang.
# Setiap fungsi verdict mencetak satu baris: STATUS|teks
# STATUS: BAIK (hijau) / KURANG (kuning) / BURUK (merah) / INFO (tanpa warna)

ckom_warna() { # $1 status, $2 teks
  case "$1" in
    BAIK)   printf '\033[1;32m%s\033[0m\n' "$2" ;;
    KURANG) printf '\033[1;33m%s\033[0m\n' "$2" ;;
    BURUK)  printf '\033[1;31m%s\033[0m\n' "$2" ;;
    *)      printf '%s\n' "$2" ;;
  esac
}

# Kotak KESIMPULAN: argumen baris-baris "STATUS|teks"
ckom_kesimpulan() {
  echo
  echo "=================================================="
  echo " KESIMPULAN"
  echo "=================================================="
  for baris in "$@"; do
    ckom_warna "${baris%%|*}" " ${baris#*|}"
  done
  echo "=================================================="
}

# --- Baterai: kesehatan % = energy-full / energy-full-design (upower) ---
ckom_verdict_baterai() {
  local dev info full design pct
  dev=$(upower -e 2>/dev/null | grep -i BAT | head -1)
  if [ -n "$dev" ]; then
    info=$(upower -i "$dev" 2>/dev/null)
    full=$(echo "$info" | awk '/energy-full:/{print $2}')
    design=$(echo "$info" | awk '/energy-full-design:/{print $2}')
  fi
  if [ -z "$full" ]; then
    # Cadangan sysfs bila upower tidak menjawab
    local bat
    for bat in /sys/class/power_supply/BAT*; do
      [ -d "$bat" ] || continue
      if [ -r "$bat/energy_full" ] && [ -r "$bat/energy_full_design" ]; then
        full=$(awk '{printf "%.2f", $1/1000000}' "$bat/energy_full")
        design=$(awk '{printf "%.2f", $1/1000000}' "$bat/energy_full_design")
      elif [ -r "$bat/charge_full" ] && [ -r "$bat/charge_full_design" ]; then
        full=$(awk '{printf "%.2f", $1/1000000}' "$bat/charge_full")
        design=$(awk '{printf "%.2f", $1/1000000}' "$bat/charge_full_design")
      fi
      break
    done
  fi
  if [ -z "$full" ] && [ -z "$dev" ]; then
    echo "INFO|Baterai: tidak terdeteksi (PC desktop, baterai dilepas, atau di mesin virtual)."
    return
  fi
  if [ -z "$full" ] || [ -z "$design" ] || [ "$design" = "0" ]; then
    echo "INFO|Baterai: terdeteksi, tapi data kesehatan tidak dilaporkan baterai ini."
    return
  fi
  pct=$(awk -v f="$full" -v d="$design" 'BEGIN{printf "%d", (f/d)*100}')
  if [ "$pct" -ge 80 ]; then
    echo "BAIK|Baterai: kondisi bagus, kesehatan ${pct}% (kapasitas penuh ${full} Wh dari desain ${design} Wh). Batas bagus >=80%."
  elif [ "$pct" -ge 60 ]; then
    echo "KURANG|Baterai: kondisi kurang bagus, kesehatan ${pct}% (kapasitas penuh ${full} Wh dari desain ${design} Wh). Mulai aus (60-79%), waktu pakai memendek; rencanakan ganti."
  else
    echo "BURUK|Baterai: kondisi rusak/aus berat, kesehatan ${pct}% (kapasitas penuh ${full} Wh dari desain ${design} Wh). Di bawah 60%: sarankan ganti baterai."
  fi
}

# --- Suhu: suhu tertinggi yang MASUK AKAL dari sensors / thermal zone ---
# Bacaan sampah dibuang: Acer asli pernah melaporkan 65261,8°C dari satu
# sensor rusak padahal CPU 34°C (uji v6, 2026-12-24). Hanya 0 < t <= 120.
ckom_suhu_tertinggi() {
  local t
  t=$(sensors 2>/dev/null | grep -oE '[+-][0-9]+\.[0-9]+°C' | tr -d '+°C' \
      | awk '$1 > 0 && $1 <= 120' | sort -rn | head -1)
  if [ -z "$t" ]; then
    t=$(for z in /sys/class/thermal/thermal_zone*/temp; do
          [ -r "$z" ] && awk '{printf "%.1f\n", $1/1000}' "$z"
        done 2>/dev/null | awk '$1 > 0 && $1 <= 120' | sort -rn | head -1)
  fi
  echo "$t"
}
ckom_verdict_suhu() {
  local t ti
  t=$(ckom_suhu_tertinggi)
  if [ -z "$t" ]; then
    echo "INFO|Suhu: sensor suhu tidak terdeteksi di perangkat ini."
    return
  fi
  ti=${t%.*}
  if [ "$ti" -lt 70 ]; then
    echo "BAIK|Suhu: normal, tertinggi ${t}°C (batas normal di bawah 70°C)."
  elif [ "$ti" -le 85 ]; then
    echo "KURANG|Suhu: hangat, tertinggi ${t}°C (70-85°C). Bersihkan kipas/heatsink, periksa pasta termal bila sering begini."
  else
    echo "BURUK|Suhu: PANAS, tertinggi ${t}°C (di atas 85°C). Periksa kipas, heatsink, dan pasta termal; jangan dipakai berat dulu."
  fi
}

# --- Disk: perkiraan SMART, satu baris verdict per disk ---
ckom_verdict_disk() { # $1 = nama disk mis. sda / nvme0n1
  local d="$1" out health wear realloc pending model
  out=$(sudo smartctl -H -A "/dev/$d" 2>/dev/null)
  model=$(lsblk -dno MODEL "/dev/$d" 2>/dev/null | sed 's/ *$//')
  [ -z "$model" ] && model="$d"
  if [ -z "$out" ] || echo "$out" | grep -qi "Unable to detect device type\|SMART support is: Unavailable"; then
    echo "INFO|Disk $model (/dev/$d): SMART tidak bisa dibaca (flashdisk/USB atau disk tidak mendukung). Kesehatan tidak bisa diperkirakan."
    return
  fi
  health=$(echo "$out" | grep -iE "SMART overall-health|SMART Health Status" | head -1)
  # NVMe: Percentage Used = persen umur terpakai
  wear=$(echo "$out" | awk -F: '/Percentage Used/{gsub(/[^0-9]/,"",$2); print $2}')
  # SSD SATA: atribut Wear_Leveling_Count / SSD_Life_Left (nilai VALUE = sisa %)
  if [ -z "$wear" ]; then
    local sisa
    sisa=$(echo "$out" | awk '$2 ~ /Wear_Leveling_Count|SSD_Life_Left|Media_Wearout_Indicator/{print $4; exit}')
    [ -n "$sisa" ] && wear=$((100 - sisa))
  fi
  realloc=$(echo "$out" | awk '$2=="Reallocated_Sector_Ct"{print $10; exit}')
  pending=$(echo "$out" | awk '$2=="Current_Pending_Sector"{print $10; exit}')
  if echo "$health" | grep -qiE "FAILED|FAIL"; then
    echo "BURUK|Disk $model (/dev/$d): SMART menyatakan GAGAL. Selamatkan data sekarang, disk harus diganti."
    return
  fi
  if [ -n "$wear" ]; then
    local sisa=$((100 - wear))
    if [ "$sisa" -ge 50 ]; then
      echo "BAIK|Disk $model (/dev/$d): kondisi bagus, perkiraan sisa umur ${sisa}% (terpakai ${wear}%, dari SMART)."
    elif [ "$sisa" -ge 20 ]; then
      echo "KURANG|Disk $model (/dev/$d): kondisi kurang bagus, perkiraan sisa umur ${sisa}% (terpakai ${wear}%, dari SMART). Rencanakan ganti, rajin cadangkan data."
    else
      echo "BURUK|Disk $model (/dev/$d): kondisi buruk, perkiraan sisa umur ${sisa}% (terpakai ${wear}%, dari SMART). Sarankan ganti dan selamatkan data."
    fi
    return
  fi
  if [ -n "$realloc" ] || [ -n "$pending" ]; then
    realloc=${realloc:-0}; pending=${pending:-0}
    if [ "$pending" -gt 0 ]; then
      echo "BURUK|Disk $model (/dev/$d): ada ${pending} sektor pending (menunggu rusak) dan ${realloc} sektor sudah diganti. Sarankan ganti disk, selamatkan data dulu."
    elif [ "$realloc" -gt 0 ]; then
      echo "KURANG|Disk $model (/dev/$d): kondisi kurang bagus, ${realloc} sektor rusak sudah diganti cadangan. Pantau terus, rencanakan ganti."
    else
      echo "BAIK|Disk $model (/dev/$d): kondisi bagus, tidak ada sektor rusak/pending, SMART lulus. (HDD tidak punya persen umur yang jujur.)"
    fi
    return
  fi
  echo "INFO|Disk $model (/dev/$d): SMART terbaca dan lulus, tapi tidak ada angka umur/sektor untuk diperkirakan."
}
ckom_verdict_semua_disk() {
  local d ada=0
  for d in $(lsblk -dno NAME,TYPE 2>/dev/null | awk '$2=="disk"{print $1}'); do
    ada=1; ckom_verdict_disk "$d"
  done
  [ "$ada" = 0 ] && echo "INFO|Disk: tidak ada disk terdeteksi."
}

# --- RAM: tanpa persen karangan; dari hasil memtester bila ada ---
ckom_verdict_ram_info() {
  local total
  total=$(free -h 2>/dev/null | awk '/^Mem:/{print $2}')
  echo "INFO|RAM: terpasang ${total:-?}. Kesehatan RAM tidak punya angka persen; buktikan lewat uji (Cek RAM / Memtest86+ di menu boot)."
}

# --- WiFi / jaringan ---
ckom_verdict_wifi() {
  local kartu dev state ssid
  kartu=$(lspci 2>/dev/null | grep -iE "network controller|wireless" | head -1 | sed 's/^[^ ]* //')
  dev=$(nmcli -t -f DEVICE,TYPE device status 2>/dev/null | awk -F: '$2=="wifi"{print $1; exit}')
  if [ -z "$dev" ]; then
    if [ -n "$kartu" ]; then
      echo "BURUK|WiFi: kartu ada ($kartu) tapi tidak muncul sebagai perangkat. Kemungkinan firmware/driver belum termuat; cek dmesg."
    else
      echo "INFO|WiFi: kartu WiFi tidak terdeteksi di perangkat ini."
    fi
    return
  fi
  state=$(nmcli -t -f DEVICE,STATE device status 2>/dev/null | awk -F: -v d="$dev" '$1==d{print $2}')
  ssid=$(nmcli -t -f ACTIVE,SSID device wifi list ifname "$dev" 2>/dev/null | awk -F: '$1=="yes"{print $2; exit}')
  if [ "$state" = "connected" ]; then
    echo "BAIK|WiFi: terdeteksi dan tersambung${ssid:+ ke \"$ssid\"}."
  else
    echo "KURANG|WiFi: kartu terdeteksi ($dev) tapi belum tersambung ke jaringan mana pun."
  fi
}
ckom_verdict_jaringan() {
  local ip
  ip=$(ip -brief address 2>/dev/null | awk '$2=="UP" && $1!="lo"{print $1" "$3}' | head -3 | tr '\n' ' ')
  if [ -n "$ip" ]; then
    echo "BAIK|Jaringan: tersambung ($ip)."
  else
    echo "KURANG|Jaringan: belum ada sambungan aktif (kabel/WiFi belum tersambung)."
  fi
}

# --- USB ---
ckom_verdict_usb() {
  local n
  n=$(lsusb 2>/dev/null | grep -vc "root hub")
  echo "INFO|USB: ${n:-0} perangkat USB terbaca (di luar root hub)."
}

# --- Charger: vonis dari perilaku ngecas, bukan label adaptor ---
# Membaca /sys/class/power_supply: adaptor (Mains online), status baterai,
# tegangan/arus/daya masuk. Watt label adaptor TIDAK dikarang: laptop
# umumnya tidak melaporkannya.
ckom_charger_data() { # mencetak: ac_online status capacity volt amp watt rate_persen_jam
  local ps ac="" bat="" status="" cap="" volt="" amp="" watt="" rate=""
  for ps in /sys/class/power_supply/*; do
    [ -r "$ps/type" ] || continue
    case "$(cat "$ps/type" 2>/dev/null)" in
      Mains) ac=$(cat "$ps/online" 2>/dev/null) ;;
      Battery) bat="$ps" ;;
    esac
  done
  if [ -n "$bat" ]; then
    status=$(cat "$bat/status" 2>/dev/null)
    cap=$(cat "$bat/capacity" 2>/dev/null)
    [ -r "$bat/voltage_now" ] && volt=$(awk '{printf "%.2f", $1/1000000}' "$bat/voltage_now")
    [ -r "$bat/current_now" ] && amp=$(awk '{printf "%.3f", $1/1000000}' "$bat/current_now")
    if [ -r "$bat/power_now" ]; then
      watt=$(awk '{printf "%.1f", $1/1000000}' "$bat/power_now")
    elif [ -n "$volt" ] && [ -n "$amp" ]; then
      watt=$(awk -v v="$volt" -v a="$amp" 'BEGIN{printf "%.1f", v*a}')
    fi
    # Perkiraan kecepatan ngecas %/jam = daya masuk / kapasitas penuh
    if [ -n "$watt" ] && [ -r "$bat/energy_full" ]; then
      rate=$(awk -v w="$watt" '{f=$1/1000000; if (f>0) printf "%.0f", (w/f)*100}' "$bat/energy_full")
    fi
  fi
  echo "${ac:-?} ${status:-?} ${cap:-?} ${volt:-?} ${amp:-?} ${watt:-?} ${rate:-?}"
}
ckom_verdict_charger() {
  local ac status cap volt amp watt rate
  read -r ac status cap volt amp watt rate <<EOF2
$(ckom_charger_data)
EOF2
  if [ "$ac" = "?" ] && [ "$status" = "?" ]; then
    echo "INFO|Charger: adaptor dan baterai tidak terdeteksi (PC desktop atau mesin virtual)."
    return
  fi
  if [ "$ac" != "1" ]; then
    echo "KURANG|Charger: adaptor tidak terdeteksi masuk, baterai ${cap}% dan ${status}. Colok charger untuk memeriksa ngecasnya."
    return
  fi
  case "$status" in
    Charging)
      echo "BAIK|Charger: masuk dan ngecas normal, baterai ${cap}%, daya masuk sekitar ${watt} W (${volt} V, ${amp} A)${rate:+, perkiraan naik ${rate}% per jam}." ;;
    Full|"Not charging")
      if [ "$cap" != "?" ] && [ "$cap" -ge 95 ] 2>/dev/null; then
        echo "BAIK|Charger: masuk, baterai sudah penuh (${cap}%), jadi tidak ngecas lagi. Itu normal."
      else
        echo "BURUK|Charger: adaptor masuk tapi baterai tidak ngecas (${cap}%, status ${status}). Curigai baterai, sirkuit cas, atau adaptor lemah."
      fi ;;
    Discharging)
      echo "BURUK|Charger: adaptor terdeteksi tapi baterai tetap berkurang (${cap}%). Charger tidak mengisi; curigai adaptor/kabel/soket cas." ;;
    *)
      echo "INFO|Charger: adaptor masuk, status baterai ${status} (${cap}%). Perilaku ngecas belum bisa disimpulkan." ;;
  esac
}

# --- Baterai CMOS/RTC: tegangan jarang diekspos hardware, jangan dikarang ---
# Bukti tidak langsung: RTC terdeteksi, jam RTC terbaca dan wajar, selisih
# jam RTC vs jam sistem. Jam reset ke masa lalu / selisih jauh = tanda
# baterai CMOS lemah/mati (atau jam memang belum pernah disetel).
ckom_verdict_cmos() {
  local rtc="" nama="" rtc_epoch sys_epoch selisih tahun
  for r in /sys/class/rtc/rtc*; do [ -d "$r" ] && rtc="$r" && break; done
  if [ -z "$rtc" ] && [ ! -e /dev/rtc0 ]; then
    echo "INFO|Baterai CMOS: RTC tidak terdeteksi, kondisi baterai CMOS tidak bisa dipastikan dari software. Ukur fisik baterai CR2032 (normal sekitar 3 V)."
    return
  fi
  nama=$(cat "$rtc/name" 2>/dev/null)
  rtc_epoch=$(cat "$rtc/since_epoch" 2>/dev/null)
  case "$rtc_epoch" in ''|*[!0-9]*) rtc_epoch="" ;; esac
  if [ -z "$rtc_epoch" ]; then
    # Cadangan: hwclock mencetak tanggal, urai jadi epoch
    local hw
    hw=$(sudo hwclock --get --utc 2>/dev/null)
    [ -n "$hw" ] && rtc_epoch=$(date -u -d "$hw" +%s 2>/dev/null)
  fi
  case "$rtc_epoch" in ''|*[!0-9]*) rtc_epoch="" ;; esac
  if [ -z "$rtc_epoch" ]; then
    echo "KURANG|Baterai CMOS: RTC terdeteksi${nama:+ ($nama)} tapi jamnya tidak terbaca. Curigai baterai CMOS lemah/mati; ukur fisik CR2032 (normal sekitar 3 V)."
    return
  fi
  sys_epoch=$(date +%s)
  selisih=$(( sys_epoch - rtc_epoch )); [ "$selisih" -lt 0 ] && selisih=$(( -selisih ))
  tahun=$(date -d "@$rtc_epoch" +%Y 2>/dev/null)
  if [ -n "$tahun" ] && [ "$tahun" -lt 2020 ]; then
    echo "BURUK|Baterai CMOS: jam RTC reset ke tahun $tahun, tanda kuat baterai CMOS mati/lemah. Ganti CR2032 lalu setel ulang jam BIOS."
  elif [ "$selisih" -gt 86400 ]; then
    echo "KURANG|Baterai CMOS: jam RTC selisih $((selisih/3600)) jam dari jam sistem. Curigai baterai CMOS lemah (atau jam BIOS memang belum disetel); ukur fisik CR2032 bila ragu."
  else
    echo "BAIK|Baterai CMOS: RTC terdeteksi${nama:+ ($nama)}, jam RTC wajar dan dekat jam sistem (selisih ${selisih} detik). Kemungkinan baterai CMOS masih bagus; tegangan pastinya hanya bisa diukur fisik."
  fi
}
