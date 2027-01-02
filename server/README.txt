XABLARIA: TERRARIA EM 3D COM SEUS AMIGOS — SERVIDOR NO WINDOWS

Este pacote liga o servidor do tModLoader que a Steam já instalou no seu PC,
com os mesmos mods e mundos do seu jogo. Não precisa copiar nada.
Para enviar instruções rápidas aos seus amigos, use o arquivo JOIN-GUIDE-PTBR.md.

PREPARAR (UMA VEZ)
1. Feche o servidor antigo (1.4.6.2), porque ele usa a mesma porta 7777.
2. Copie, por segurança, a pasta Documentos\My Games\Terraria.
3. Na Steam, instale o tModLoader e inscreva-se no 3D Terraria:
   https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527
4. No tModLoader: Workshop > Manage Mods > ative o 3D Terraria > Reload Mods.
5. Crie um mundo com o tamanho "3D World". Pode ter o nome que você quiser.
   Entre nele uma vez, saia e volte ao menu. O servidor não cria mundo 3D sozinho.

SE VOCÊ JÁ USAVA O PACOTE COM O NOME TERRACRAFT
O Xablaria é o mesmo projeto com outro nome. Seus mundos e personagens ficam
na pasta do Terraria e não mudam. Como o zip tem outro nome, o Windows extrai
em uma pasta nova. Com o servidor desligado, copie da pasta server antiga para
a nova o que existir destes: backups, config.local.txt, password.txt e
preferences.json. Só apague a pasta antiga depois de conferir os backups.

LIGAR (1 ENTER)
1. Abra start-server.bat.
   - Mundos 3D aparecem primeiro na lista.
   - Na próxima vez, ele lembra o último mundo e modo em preferences.json
     (ignorado pelo Git) e mostra um resumo em 1 linha:
       Enter = iniciar | m = trocar mundo | c = trocar modo
   - Para pular até esse resumo (ex.: atalho), use: start-server.bat -Direto
   - Um painel local com log ao vivo, jogadores online, backups e botões de
     controle (salvar, hora do dia, backup, parar) inicia no mesmo terminal e exibe um
     link clicável em http://127.0.0.1:<porta>/ quando o servidor fica pronto
     (não abre aba automaticamente; use -AbrirNavegador para abrir ou -NoDashboard para desativar).
   - Modo Steam (recomendado): desliga UPnP automaticamente e não exige abrir porta.
   - Modo IP: ativa UPnP automaticamente (mesma rede, Tailscale ou porta TCP 7777).
   - O padrão usa npcstream=0 (mais suave para inimigos/chefes com poucos amigos);
     se a internet for limitada, defina npcstream=30 ou 60 em config.local.txt.
   - Ao ligar, ele verifica mods ativos, controles 3D ainda sem tecla definida
     (input profiles.json), atualizações na Oficina Steam (3D Terraria e, se
     instalado/ativo, Steam Achievement Fix), porta TCP em uso e Steam aberta
     (no modo Steam). Use -SemChecarMods para pular a checagem da Oficina.
   - O convite pronto (sem senha no modo Steam; com senha no modo IP) é copiado para a área de transferência (Ctrl+V).
2. Para desligar salvando o mundo, clique em "Parar e salvar" no painel, digite: exit ou aperte Ctrl+C (interceptado com segurança para salvar antes de fechar). Fechar no X tenta enviar exit automaticamente, mas o Windows só espera ~5s antes de encerrar — para mundos grandes, prefira exit, Ctrl+C ou Parar e salvar. Com -NoDashboard, use sempre exit: Ctrl+C e o X não são interceptados.

CONFIGURAÇÃO E GIT
- config.txt: ajustes padrão versionados no Git (não altere a senha ali).
- config.local.txt: opcional, só para ajustes locais deste PC (ignorado
  pelo Git). Coloque apenas as linhas chave=valor que quiser sobrescrever.
- password.txt: senha gerada automaticamente apenas no modo IP (ignorada pelo Git).
  No modo Steam não há senha por padrão; para trocar (ou ativar na Steam), apague password.txt ou defina password= em config.local.txt.
- preferences.json: guarda o último mundo e modo escolhidos (ignorado pelo Git).
- logs/: logs salvos automaticamente pelo dashboard (20 cópias, ignorado pelo Git).

ENTRAR
- Você, no mesmo PC: Multiplayer > Join via IP > 127.0.0.1, porta 7777.
- Amigos pela Steam: clique direito no seu nome na lista de amigos > Entrar no jogo.
- Todos precisam de PC, tModLoader e da MESMA versão do 3D Terraria. O mod muda
  com frequência: se der erro de versão, todos fecham o jogo, atualizam pela Steam
  e você religa o servidor.

BACKUP
Cada vez que liga, o mundo vai para a pasta backups (20 cópias por mundo): os
arquivos .wld e .twld e a pasta .terravoxel. Os três andam sempre juntos; sem a
.terravoxel, as construções se perdem. Para restaurar, desligue o servidor e
extraia o zip em Documentos\My Games\Terraria\tModLoader\Worlds.
Se algum arquivo do mundo tiver 2 GB ou mais, o backup automático não funciona:
copie a pasta Worlds manualmente.
Para pular o backup numa execução, rode: start-server.bat -SemBackup

LIMITES
- O multiplayer do 3D Terraria é experimental, segundo o autor.
- Controles 3D (primeira vez): Free Cursor, Crouch, Third Person Camera e
  3D Settings começam sem tecla definida. No tModLoader, abra
  Settings > Controls e clique em Default (ou defina manualmente).
- Sincronização no multiplayer 3D:
  * Compartilhado: terreno, blocos/objetos colocados, portas, fios colocados,
    posição dos jogadores, criaturas (movimento, golpes, dano, mortes e
    projéteis), drops (um no mundo; quem pegar primeiro leva), baús (um jogador
    por vez), NPCs da vila, Eventos Lunares e Magic Storage.
  * Experimental: invocações (summons) compartilhadas e invasões.
  * Apenas local (não sincroniza): simulação de líquidos (água/lava), sinais
    de fio (circuitos/armadilhas) e máquinas de outros mods.
- O autor recomenda jogar o 3D Terraria isolado (standalone), listando
  compatibilidade oficial apenas com: Magic Storage, Quality of Terraria,
  Pixelated Backgrounds, Munchies Consumables Checklist, Begone, Evil! e
  Friendly NPCs Don't Die.
- Celular, Switch e consoles não entram: o tModLoader só existe para computador
  (no Switch, a alternativa é jogar via Moonlight).
- Mundos do Terraria vanilla 1.4.6.2 não abrem no tModLoader (testado).

CONQUISTAS (GUIDE2ACHIEVE / STEAM ACHIEVEMENT FIX)
- Guide2Achieve (com tmodloader.patch): lê direto o achievements.dat do
  tModLoader e mostra troféus/painel/Platina sem precisar do Steam Achievement
  Fix. Trata o tModLoader separadamente (progresso "do zero" no 3D) e preenche
  a data real da Steam automaticamente quando a conquista também está liberada
  lá. Limites: ~115 conquistas na Platina (contra 137 na Steam), fora da Sala
  de Troféus e sem conquistas de mods.
  Download direto — Cliente (play-xablaria.bat + Guide2Achieve + guia offline):
  https://github.com/Taresu/TerraCraft/releases/latest/download/Xablaria-Client-Windows.zip
  Download direto — Servidor (este launcher + dashboard):
  https://github.com/Taresu/TerraCraft/releases/latest/download/Xablaria-Server-Windows.zip
  Página da Release:
  https://github.com/Taresu/TerraCraft/releases/latest
  * Dica: o play-xablaria.bat no pacote Cliente checa tModLoader, os mods
    da Oficina e os controles 3D, e já abre o Guide2Achieve + jogo.
- Steam Achievement Fix: https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176
  Sincroniza conquistas do tModLoader com o Terraria na Steam (comando atual
  no chat: /saf push, e ao fechar o jogo), fazendo-as aparecer na Steam e na
  Sala de Troféus. Há relatos mistos de funcionamento. Como é um mod dos dois
  lados, todos os jogadores devem ativá-lo também se estiver ativo no servidor.

FONTES
- Mod: https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527
- Servidor do tModLoader: https://github.com/tModLoader/tModLoader/wiki/Starting-a-modded-server
- Mundo 3D em servidor (site de fãs): https://3dterraria.wiki/multiplayer/
