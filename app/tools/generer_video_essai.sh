#!/usr/bin/env bash
# Génère une vidéo d'essai de longue durée avec ffmpeg, HORS du dépôt.
# Usage : generer_video_essai.sh [durée_secondes] [fichier_sortie]
# Par défaut : 4500 s (1 h 15) dans ${TMPDIR:-/tmp}/dictasub_essai/essai_75min.mp4
#
# Vidéo synthétique : mire avec compteur de temps incrusté (visible à l'écran,
# pratique pour vérifier un saut de position), 640x360, 15 i/s, H.264 + AAC,
# image clé toutes les 2 s (comme une vidéo de téléphone : aucune
# optimisation pour les sauts), moov en tête.
set -euo pipefail

DUREE="${1:-4500}"
SORTIE="${2:-${TMPDIR:-/tmp}/dictasub_essai/essai_75min.mp4}"
mkdir -p "$(dirname "$SORTIE")"

ffmpeg -hide_banner -y \
  -f lavfi -i "testsrc2=size=640x360:rate=15" \
  -f lavfi -i "sine=frequency=440:sample_rate=44100" \
  -t "$DUREE" \
  -vf "drawtext=text='%{pts\\:hms}':fontsize=48:fontcolor=white:box=1:boxcolor=black@0.6:x=(w-text_w)/2:y=h-80" \
  -c:v libx264 -preset ultrafast -crf 30 -g 30 -pix_fmt yuv420p \
  -c:a aac -b:a 64k -ac 1 \
  -movflags +faststart \
  "$SORTIE"

ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$SORTIE"
echo "Vidéo écrite : $SORTIE"
