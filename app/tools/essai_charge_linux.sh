#!/usr/bin/env bash
# Essai de charge du lecteur sur Linux (bureau), sans écran : Xvfb + Mesa.
#
# Prérequis (Ubuntu/Debian) :
#   apt-get install ffmpeg libgtk-3-dev libmpv-dev mpv xvfb libgl1-mesa-dri libegl1 clang cmake ninja-build
# Usage : essai_charge_linux.sh [vidéo.mp4]
# Sans argument, génère une vidéo de 75 min hors du dépôt.
#
# Le binaire (build release) ouvre la vidéo, lit 15 s, fait 30 sauts de
# position pseudo-aléatoires (graine fixe) puis se ferme. Le script relève en
# plus la mémoire résidente du processus chaque seconde (pic et moyenne).
set -euo pipefail

ICI="$(cd "$(dirname "$0")" && pwd)"
APP="$ICI/.."
DOSSIER="${TMPDIR:-/tmp}/dictasub_essai"
VIDEO="${1:-$DOSSIER/essai_75min.mp4}"
[ -f "$VIDEO" ] || "$ICI/generer_video_essai.sh" 4500 "$VIDEO"

( cd "$APP" && flutter build linux --release )
BIN="$APP/build/linux/x64/release/bundle/dictasub"

JOURNAL="$DOSSIER/journal_essai.txt"
RSS="$DOSSIER/rss_kio.txt"
: > "$JOURNAL"; : > "$RSS"

ESSAI_CHEMIN="$VIDEO" ESSAI_QUITTER=1 xvfb-run -a -s "-screen 0 1280x800x24" "$BIN" >"$JOURNAL" 2>&1 &
PID_XVFB=$!
# Échantillonnage de la mémoire résidente du binaire dictasub.
while kill -0 "$PID_XVFB" 2>/dev/null; do
  P="$(pgrep -n -x dictasub || true)"
  [ -n "$P" ] && awk '/VmRSS/ {print $2}' "/proc/$P/status" 2>/dev/null >>"$RSS" || true
  sleep 1
done
wait "$PID_XVFB" || true

grep '^ESSAI ' "$JOURNAL" || { echo "Aucune ligne ESSAI : voir $JOURNAL"; exit 1; }
sort -n "$RSS" | awk '{a[NR]=$1} END {if (NR) printf "Mémoire résidente externe : pic %.0f Mo, médiane %.0f Mo, %d échantillons\n", a[NR]/1024, a[int((NR+1)/2)]/1024, NR}'
