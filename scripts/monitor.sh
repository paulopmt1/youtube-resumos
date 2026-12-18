#!/bin/bash
# Varre os canais de config/canais.json e processa (transcrição + resumo) os
# vídeos que ainda não foram processados. A "fila" é simplesmente o que ainda
# não tem pasta com resumo.md ou sem-legenda.txt — por isso o mesmo comando
# serve para o backfill inicial de um canal e para a checagem diária.
#
# Uso: monitor.sh [limite_de_videos]   (padrão: 10 por execução)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CANAIS_FILE="${CANAIS_FILE:-$ROOT/config/canais.json}"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT/videos}"
LOG_DIR="${LOG_DIR:-$ROOT/logs}"
LIMITE="${1:-10}"
PAUSA_SEGUNDOS=3  # entre vídeos, para evitar bloqueio (HTTP 429) do YouTube

mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/monitor.log"

processados=0
pendentes_total=0

while IFS=$'\t' read -r slug nome url; do
  echo "=== Canal: $nome ($slug) ==="

  # --flat-playlist lista rápido, mais novos primeiro.
  mapfile -t linhas < <(yt-dlp --extractor-args "youtube:lang=${YT_LANG:-pt}" --flat-playlist \
    --print "%(id)s|||%(title)s" --no-warnings "$url" 2>>"$LOG" || true)

  for linha in "${linhas[@]}"; do
    video_id="${linha%%|||*}"
    titulo="${linha#*|||}"
    [ -z "$video_id" ] && continue

    dir="$OUTPUT_DIR/$slug/$video_id"
    if [ -f "$dir/resumo.md" ] || [ -f "$dir/sem-legenda.txt" ]; then
      continue
    fi

    pendentes_total=$((pendentes_total + 1))
    [ "$processados" -ge "$LIMITE" ] && continue

    bash "$ROOT/scripts/processar_video.sh" "$video_id" "$titulo" "$slug" "$nome" 2>>"$LOG"
    processados=$((processados + 1))
    sleep "$PAUSA_SEGUNDOS"
  done
done < <(python3 -c '
import json, sys
for c in json.load(open(sys.argv[1])):
    print(c["slug"], c["nome"], c["url"], sep="\t")
' "$CANAIS_FILE")

echo "Processados nesta execução: $processados. Ainda pendentes: $((pendentes_total - processados))."
