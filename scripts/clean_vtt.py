#!/usr/bin/env python3
"""Converte uma legenda .vtt (auto-gerada do YouTube, baixada via yt-dlp) em
texto corrido limpo. Legendas automáticas do YouTube são "rolantes": cada
bloco repete o texto anterior acrescentando só palavras novas — por isso é
preciso desduplicar, não só remover timestamps.

Uso: clean_vtt.py <arquivo.vtt> > transcricao.txt
"""
import re
import sys


def main():
    if len(sys.argv) != 2:
        print("uso: clean_vtt.py <arquivo.vtt>", file=sys.stderr)
        sys.exit(1)

    with open(sys.argv[1], encoding="utf-8") as f:
        content = f.read()

    content = re.sub(r"<[^>]+>", "", content)  # tags inline <00:00:01.234><c>...</c>

    text_lines = []
    for line in content.split("\n"):
        line = line.strip()
        if not line:
            continue
        if line.startswith(("WEBVTT", "Kind:", "Language:")):
            continue
        if "-->" in line:
            continue
        text_lines.append(line)

    # Dedup: cada linha nova costuma conter a anterior como prefixo (rolagem).
    # Mantemos só a versão mais longa de cada "janela" antes de mudar de bloco.
    deduped = []
    prev = ""
    for line in text_lines:
        if line in prev or prev in line:
            if len(line) > len(prev):
                if deduped and prev:
                    deduped[-1] = line
                else:
                    deduped.append(line)
                prev = line
            continue
        deduped.append(line)
        prev = line

    full_text = re.sub(r"\s+", " ", " ".join(deduped)).strip()
    print(full_text)


if __name__ == "__main__":
    main()
