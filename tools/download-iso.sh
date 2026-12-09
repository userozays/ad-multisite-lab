#!/bin/sh
# Download the Windows Server 2022 Evaluation ISO with parallel HTTP range requests.
#
# Microsoft's CDN throttles each connection to ~0.3 MB/s (≈4–5 hours for 4.7 GB).
# Splitting the file into N ranges and fetching them concurrently brought it down to
# ~15 minutes on a normal connection. Resumable: rerun after an interruption.
#
#   tools/download-iso.sh [parts]        (default 16)
set -eu

N=${1:-16}
OUT="$HOME/Downloads/SERVER_EVAL_x64FRE_en-us.iso"
PARTS="$OUT.parts"
FWLINK="https://go.microsoft.com/fwlink/p/?LinkID=2195280&clcid=0x409&culture=en-us&country=US"

URL=$(curl -sIL -o /dev/null -w '%{url_effective}' "$FWLINK")
TOTAL=$(curl -sI -r 0-0 "$URL" | tr -d '\r' | awk -F/ 'tolower($0) ~ /^content-range/ {print $NF}')
[ -n "$TOTAL" ] || { echo "Server does not support range requests: $URL"; exit 1; }
echo "URL:   $URL"
echo "Size:  $TOTAL bytes, $N parallel parts"

if [ -f "$OUT" ] && [ "$(stat -f %z "$OUT")" -eq "$TOTAL" ]; then echo "Already complete: $OUT"; exit 0; fi

mkdir -p "$PARTS"
CHUNK=$(( (TOTAL + N - 1) / N ))
i=0
while [ $i -lt $N ]; do
  s=$((i * CHUNK)); e=$((s + CHUNK - 1)); [ $e -ge $TOTAL ] && e=$((TOTAL - 1))
  want=$((e - s + 1))
  (
    f="$PARTS/p$(printf %03d $i)"; tries=0
    while :; do
      have=0; [ -f "$f" ] && have=$(stat -f %z "$f")
      [ "$have" -ge "$want" ] && break
      curl -sf -r "$((s + have))-$e" "$URL" >> "$f" || true
      tries=$((tries + 1)); [ $tries -gt 50 ] && { echo "part $i failed"; exit 1; }
    done
  ) &
  i=$((i + 1))
done
wait

cat "$PARTS"/p* > "$OUT"
SIZE=$(stat -f %z "$OUT")
[ "$SIZE" -eq "$TOTAL" ] || { echo "Size mismatch: $SIZE != $TOTAL"; exit 1; }
rm -rf "$PARTS"
echo "Done: $OUT"
echo "Verify: hdiutil attach -readonly -nobrowse \"$OUT\"  (sources/install.wim must list 4 images)"
