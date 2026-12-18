Este projeto monitora canais do YouTube e salva transcrição + resumo de cada vídeo. Veja o README.md para uso.

## Estrutura

- `scripts/monitor.sh` — lê `config/canais.json`, lista os vídeos de cada canal com `yt-dlp --flat-playlist` e chama `processar_video.sh` para os que ainda não têm `resumo.md` nem `sem-legenda.txt`. A fila é implícita: o que não tem pasta processada.
- `scripts/processar_video.sh` — um vídeo: baixa a legenda automática (VTT), limpa com `clean_vtt.py`, valida o idioma, grava `transcricao.txt` e `meta.json`, e chama `claude -p` só com a ferramenta `Read` para gerar o resumo, que o script grava em `resumo.md`.
- `scripts/clean_vtt.py` — converte o VTT "rolante" do YouTube em texto corrido, removendo duplicações.

## Regras ao modificar

- O modelo chamado em `processar_video.sh` nunca deve receber permissão de escrita; o script grava os arquivos.
- Mantenha a pausa entre vídeos e o limite por execução, para não ser bloqueado pelo YouTube.
- Para instalar para o usuário: confira se `yt-dlp`, `python3` e `claude` estão instalados, ajude a preencher `config/canais.json`, rode `./scripts/monitor.sh 2` como teste e só então proponha o agendamento no cron.
