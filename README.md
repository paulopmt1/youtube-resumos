# YouTube Resumos

Monitora canais do YouTube e, para cada vídeo novo, salva a **transcrição completa** e um **resumo em markdown** gerado pelo Claude.

```
videos/
  engenheiro-matheus/
    5Vr0N2r_GYA/
      transcricao.txt   # texto corrido da legenda
      resumo.md         # resumo gerado pelo Claude
      meta.json         # título, link, data de processamento
```

Vídeos sem legenda ganham um `sem-legenda.txt` e não são tentados de novo.

## Requisitos

- Linux ou macOS com `bash` e `python3`
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) (`pip install yt-dlp` ou `brew install yt-dlp`) — mantenha atualizado, o YouTube muda com frequência
- [Claude Code](https://docs.claude.com/en/docs/claude-code) instalado e logado (`claude` no PATH)
- `cron` (ou outro agendador) para rodar sozinho

## Uso

1. Cadastre os canais em `config/canais.json` (`slug` vira o nome da pasta; `url` é a aba de vídeos do canal).
2. Rode manualmente a primeira vez:

   ```bash
   ./scripts/monitor.sh 5      # processa até 5 vídeos pendentes
   ```

   Para baixar o histórico inteiro de um canal novo, use um limite alto (ex: `200`). Vídeos mais recentes vêm primeiro.

3. Agende uma checagem diária (exemplo: todo dia às 08:00):

   ```cron
   0 8 * * * /caminho/para/youtube-resumos/scripts/monitor.sh >> /caminho/para/youtube-resumos/logs/cron.log 2>&1
   ```

   Se o cron não achar o `claude` ou o `yt-dlp`, defina `PATH` no topo do crontab ou use `CLAUDE_BIN=/caminho/completo/claude`.

## Configuração (variáveis de ambiente, todas opcionais)

| Variável | Padrão | Para quê |
|---|---|---|
| `OUTPUT_DIR` | `./videos` | Onde salvar transcrições e resumos |
| `LOG_DIR` | `./logs` | Logs de erro |
| `CANAIS_FILE` | `./config/canais.json` | Lista de canais |
| `YT_LANG` | `pt` | Idioma preferido do YouTube |
| `SUB_LANGS` | `pt,pt-BR,en` | Ordem de preferência das legendas |
| `CLAUDE_BIN` | `claude` | Caminho do Claude CLI |
| `TZ_LOCAL` | `America/Sao_Paulo` | Fuso das datas |

## Detalhes que vieram da prática

- **Legenda traduzida por engano:** o YouTube às vezes entrega a faixa em inglês mesmo pedindo português. Com `YT_LANG=pt`, o script confere o idioma e tenta até 3 vezes; se não conseguir, marca o aviso no `resumo.md` e no `meta.json`.
- **Bloqueio por excesso de requisições:** há uma pausa de 3s entre vídeos e um limite por execução (padrão 10).
- **O Claude só lê:** ele recebe permissão apenas de leitura e devolve o texto; quem grava os arquivos é o script.
- **Custo:** cada vídeo é uma chamada ao Claude. Um backfill de centenas de vídeos consome bastante do seu plano/limite — vá aos poucos.

## Adaptando com o Claude Code

Abra o Claude Code nesta pasta e peça o que quiser (ex: "mude o resumo para focar em dicas práticas", "me avise no Telegram quando tiver vídeo novo"). O `CLAUDE.md` explica a estrutura para ele.
