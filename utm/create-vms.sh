#!/bin/sh
# UTM'de lab VM'lerini oluşturur (var olanları atlar). Hiçbirini başlatmaz.
#   ./utm/create-vms.sh [windows-server-2022.iso] [alpine-virt-aarch64.iso]
# ISO verilmezse ~/Downloads içinde arar.
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)

SERVER_ISO=${1:-$(ls ~/Downloads/*SERVER*EVAL*x64*.iso ~/Downloads/*[Ss]erver*2022*.iso 2>/dev/null | head -1 || true)}
ALPINE_ISO=${2:-$(ls ~/Downloads/alpine-virt-*-aarch64.iso 2>/dev/null | head -1 || true)}
# Yarım inmiş ISO'yu VM'e takmamak için boyut kontrolü (tam ISO ~4.7 GB)
WIN_OK=1
if [ ! -f "$SERVER_ISO" ] || [ "$(stat -f %z "$SERVER_ISO")" -lt 4500000000 ]; then
  echo "Windows Server ISO yok ya da inmesi bitmemiş: Windows VM'leri atlanıyor, sadece RTR01 oluşturulacak."
  WIN_OK=0
fi
[ -f "$ALPINE_ISO" ] || { echo "Alpine aarch64 virt ISO bulunamadı. ~/Downloads'a indir ya da yolunu ver."; exit 1; }
[ -f "$ROOT/out/iso/LAB_ISTDC01.iso" ] || ./utm/build-isos.sh
echo "Server ISO: $SERVER_ISO"
echo "Alpine ISO: $ALPINE_ISO"

ISO="$ROOT/out/iso"

# Not: «class DiPs» = displays, «class SrPt» = serial ports. UTM sözlüğünde bu adlar başka sınıflarla çakıştığı için ham kodla yazıldı.
# Ekran belirtilmezse UTM VM'i ekransız oluşturur (siyah pencere).
# ad | RAM MB | çekirdek | disk MB | not
win_vm() {
  osascript - "$1" "$2" "$3" "$4" "$5" "$SERVER_ISO" "$ISO/LAB_$(echo "$1" | tr -d '-').iso" <<'EOF'
on run argv
  set {vmName, mem, cores, disk, vmNotes, serverIso, labIso} to argv
  tell application "UTM"
    if exists virtual machine named vmName then return "  " & vmName & ": zaten var, atlandı"
    make new virtual machine with properties {backend:qemu, configuration:{name:vmName, notes:vmNotes, architecture:"x86_64", memory:(mem as integer), cpu cores:(cores as integer), hypervisor:false, uefi:false, drives:{{removable:true, interface:IDE, source:(POSIX file serverIso)}, {removable:true, interface:IDE, source:(POSIX file labIso)}, {interface:IDE, guest size:(disk as integer)}}, «class DiPs»:{{hardware:"VGA"}}, network interfaces:{{hardware:"e1000e", mode:host}}}}
    return "  " & vmName & ": oluşturuldu"
  end tell
end run
EOF
}

if [ "$WIN_OK" = 1 ]; then
win_vm IST-DC01   4096 4 61440 "Kök DC, DNS, GC, FSMO - Desktop Experience - 192.168.10.10"
win_vm KOC-DC01   2048 2 40960 "Ek DC (Kocaeli) - Server Core - 192.168.20.10"
win_vm IZM-RODC01 2048 2 40960 "RODC (İzmir) - Server Core - 192.168.30.10"
win_vm IST-FS01   2048 2 40960 "Dosya sunucusu - Server Core - 192.168.10.20"
fi

osascript - "$ALPINE_ISO" "$ISO/LAB_RTR01.iso" <<'EOF'
on run argv
  set {alpineIso, labIso} to argv
  tell application "UTM"
    if exists virtual machine named "RTR01" then return "  RTR01: zaten var, atlandı"
    make new virtual machine with properties {backend:qemu, configuration:{name:"RTR01", notes:"Router + NAT + WAN gecikmesi (Alpine). eth0 = internet, eth1 = lab", architecture:"aarch64", memory:512, cpu cores:1, hypervisor:true, uefi:true, drives:{{removable:true, source:(POSIX file alpineIso)}, {removable:true, source:(POSIX file labIso)}, {guest size:2048}}, «class DiPs»:{{hardware:"virtio-ramfb"}}, «class SrPt»:{{«class InTf»:«constant ****TcP », «class PoRt»:4555}}, network interfaces:{{mode:shared}, {mode:host}}}}
    return "  RTR01: oluşturuldu"
  end tell
end run
EOF

[ "$WIN_OK" = 1 ] && echo "Bitti. UTM'de 5 VM görünmeli." || echo "Bitti. Server ISO inince bu scripti tekrar çalıştır; Windows VM'leri eklenir."
