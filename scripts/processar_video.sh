#!/bin/bash
# Processa UM vídeo: baixa a legenda, limpa, salva a transcrição e gera um
# resumo com o Claude em modo headless. O Claude só LÊ a transcrição e devolve
# o texto; quem grava os arquivos é o script (mais previsível).
#
# Uso: processar_video.sh <video_id> <titulo> <canal_slug> <canal_nome>
set -euo pipefail

if [ "$#" -lt 4 ]; then
  echo "uso: $0 <video_id> <titulo> <canal_slug> <canal_nome>" >&2
  exit 1
fi

VIDEO_ID="$1"
TITULO="$2"
CANAL_SLUG="$3"
CANAL_NOME="$4"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT/videos}"
LOG_DIR="${LOG_DIR:-$ROOT/logs}"
YT_LANG="${YT_LANG:-pt}"
SUB_LANGS="${SUB_LANGS:-pt,pt-BR,en}"
CLAUDE_BIN="${CLAUDE_BIN:-claude}"
TZ_LOCAL="${TZ_LOCAL:-America/Sao_Paulo}"

VIDEO_URL="https://www.youtube.com/watch?v=${VIDEO_ID}"
DIR="$OUTPUT_DIR/$CANAL_SLUG/$VIDEO_ID"
mkdir -p "$DIR" "$LOG_DIR"

if [ -f "$DIR/resumo.md" ] || [ -f "$DIR/sem-legenda.txt" ]; then
  echo "[pulado] $VIDEO_ID já processado."
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# O YouTube às vezes devolve a faixa traduzida para inglês mesmo pedindo
# português, de forma intermitente. Para YT_LANG=pt, valida o idioma com uma
# heurística simples (frequência da palavra "que") e tenta até 3 vezes.
VTT_FILE=""
IDIOMA_SUSPEITO=0
for tentativa in 1 2 3; do
  rm -f "$TMP"/legenda.*.vtt
  yt-dlp --extractor-args "youtube:lang=$YT_LANG" --skip-download --write-auto-sub \
    --sub-lang "$SUB_LANGS" --sub-format vtt --no-warnings \
    -o "$TMP/legenda" "$VIDEO_URL" > "$TMP/yt-dlp.log" 2>&1 || true

  VTT_FILE="$(ls "$TMP"/legenda.*.vtt 2>/dev/null | head -1)"
  [ -z "$VTT_FILE" ] && break

  python3 "$ROOT/scripts/clean_vtt.py" "$VTT_FILE" > "$TMP/transcricao.txt"
  [ "$YT_LANG" != "pt" ] && { IDIOMA_SUSPEITO=0; break; }

  total_palavras="$(wc -w < "$TMP/transcricao.txt")"
  ocorrencias_que="$(grep -o -i '\bque\b' "$TMP/transcricao.txt" | wc -l)"
  if [ "$total_palavras" -lt 50 ] || [ "$ocorrencias_que" -ge 5 ]; then
    IDIOMA_SUSPEITO=0
    break
  fi

  echo "[aviso] $VIDEO_ID: legenda veio em outro idioma (tentativa $tentativa/3), tentando de novo..."
  IDIOMA_SUSPEITO=1
  sleep 5
done

if [ -z "$VTT_FILE" ]; then
  echo "[sem legenda] $VIDEO_ID ($TITULO)"
  cat > "$DIR/sem-legenda.txt" <<EOF
Vídeo sem legenda disponível em $SUB_LANGS, verificado em $(TZ="$TZ_LOCAL" date +%d/%m/%Y).
Título: $TITULO
URL: $VIDEO_URL
EOF
  exit 0
fi

cp "$TMP/transcricao.txt" "$DIR/transcricao.txt"

python3 - "$DIR/meta.json" "$VIDEO_ID" "$TITULO" "$CANAL_SLUG" "$CANAL_NOME" "$VIDEO_URL" \
  "$(TZ="$TZ_LOCAL" date +%Y-%m-%d)" "$IDIOMA_SUSPEITO" <<'PY'
import json, sys
out, vid, titulo, slug, nome, url, data, suspeito = sys.argv[1:]
json.dump({
    "video_id": vid, "titulo": titulo, "canal_slug": slug, "canal_nome": nome,
    "url": url, "processado_em": data,
    "legenda_possivelmente_traduzida": suspeito == "1",
}, open(out, "w"), ensure_ascii=False, indent=2)
PY

PROMPT="Leia o arquivo $DIR/transcricao.txt — é a transcrição completa (legenda automática, pode ter erros de pontuação/reconhecimento) de um vídeo do YouTube do canal \"$CANAL_NOME\", título \"$TITULO\".

Escreva um resumo em markdown, fiel ao conteúdo (não invente nada que não esteja na transcrição), cobrindo:
- Do que se trata o vídeo (1-2 frases).
- Principais pontos, argumentos ou itens abordados (lista, se fizer sentido pelo formato do conteúdo — ex: um ranking, um passo a passo, uma lista de dicas).
- Qualquer recomendação prática, número ou conclusão explícita dada pelo autor.

Responda SOMENTE com o markdown do resumo (sem cabeçalho de título, sem comentário antes ou depois)."

RESUMO="$("$CLAUDE_BIN" -p "$PROMPT" --permission-mode default --allowedTools "Read" 2>>"$LOG_DIR/monitor.log")"

{
  echo "# $TITULO"
  echo
  echo "**Canal:** $CANAL_NOME"
  echo "**Link:** $VIDEO_URL"
  echo "**Processado em:** $(TZ="$TZ_LOCAL" date +%d/%m/%Y)"
  if [ "$IDIOMA_SUSPEITO" -eq 1 ]; then
    echo
    echo "**Aviso:** só foi possível obter uma legenda traduzida pelo YouTube (após 3 tentativas) — o resumo pode ter perda de fidelidade."
  fi
  echo
  echo "---"
  echo
  echo "$RESUMO"
} > "$DIR/resumo.md"

echo "[ok] $VIDEO_ID ($TITULO)"
