#!/bin/sh
# Her VM için küçük bir "lab-tools" ISO'su üretir: out/iso/LAB_<VM>.iso
#   /autounattend.xml   (Windows VM'ler: otomatik kurulum, ad = VM adı)
#   /lab/...            (scriptler + config + router; Windows'ta ilk girişte C:\lab'a kopyalanır)
# Config değişince tekrar çalıştır.
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)
OUT="$ROOT/out/iso"
mkdir -p "$OUT"

# ad:imaj_indeksi   (1 = Server Core, 2 = Desktop Experience; RTR01 = Windows değil)
VMS="IST-DC01:2 KOC-DC01:1 IZM-RODC01:1 IST-FS01:1 RTR01:0"

for entry in $VMS; do
  name=${entry%%:*}; index=${entry##*:}
  stage=$(mktemp -d)
  mkdir -p "$stage/lab"
  cp -R config scripts router README.tr.md "$stage/lab/"
  if [ "$index" != "0" ]; then
    sed -e "s/{{COMPUTERNAME}}/$name/" -e "s/{{IMAGEINDEX}}/$index/" utm/autounattend.template.xml > "$stage/autounattend.xml"
  fi
  label="LAB_$(echo "$name" | tr -d '-')"
  # Aynı dosyanın üzerine yaz: UTM'in dosya erişim izni (bookmark) dosyaya bağlı, silinip yeniden oluşursa VM açılmaz
  hdiutil makehybrid -quiet -iso -joliet -default-volume-name "$label" -o "$stage.iso" "$stage"
  cat "$stage.iso" > "$OUT/$label.iso"
  rm -rf "$stage" "$stage.iso"
  echo "  $OUT/$label.iso"
done
