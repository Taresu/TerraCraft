<p align="center">
  <img src="../assets/xablaria-logo.png" alt="Xablaria: cinco amigos comemoram numa ilha flutuante de blocos, com fogueiras e floresta à noite" width="360">
</p>

# Como entrar no Xablaria

**Xablau Experience:** Terraria em 3D com seus amigos. Guia rápido (somente PC / Steam — celular e consoles não entram; no Switch, a alternativa é jogar via Moonlight).

> **Dica:** o GitHub bloqueia links `steam://` em arquivos `.md`. Para ter botões **Abrir na Steam** com 1 clique, abra `server/JOIN-GUIDE-PTBR.html` (ou `guide/JOIN-GUIDE-PTBR.html` no pacote Cliente) no seu navegador no Windows — ou copie os comandos `steam://` abaixo em `Win + R`.

## Preparo (só uma vez)

1. Na Steam, instale o **tModLoader** (é gratuito para quem tem o Terraria):
   - Web: https://store.steampowered.com/app/1281930/tModLoader/
   - Steam nativo (`Win + R`): `steam://store/1281930`
2. Inscreva-se no mod **3D Terraria** (por [Jacob1Jacob2](https://steamcommunity.com/profiles/76561198047493431)):
   - Web: https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527
   - Steam nativo (`Win + R`): `steam://url/CommunityFilePage/3856027527`
3. *(Opcional)* **Steam Achievement Fix** (por [K0bus](https://steamcommunity.com/id/ik0bus) e [creosote bush](https://steamcommunity.com/id/oli_h) — para enviar suas conquistas do tModLoader para a Steam e para a Sala de Troféus; se o servidor estiver com ele ativo, todos precisam ativar; comando atual no chat: `/saf push`, além de sincronizar ao fechar o jogo):
   - Web: https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176
   - Steam nativo (`Win + R`): `steam://url/CommunityFilePage/3021379176`
4. **Guide2Achieve** (por [Taresu](https://github.com/Taresu)) e iniciador guiado (troféus, painel in-game e Platina no 3D Terraria — download direto, sem precisar de conta no GitHub):
   - Baixar pacote **Cliente** (`.zip`): https://github.com/Taresu/TerraCraft/releases/latest/download/Xablaria-Client-Windows.zip
   - Página da Release (Cliente e Servidor): https://github.com/Taresu/TerraCraft/releases/latest
   - Extraia o `.zip` inteiro e abra **`play-xablaria.bat`**! Ele verifica automaticamente se a **Steam**, o **tModLoader**, o **3D Terraria**, o **Steam Achievement Fix** e os **controles 3D** estão instalados/configurados, abre o **`Guide2Achieve.exe`** e inicia o jogo. *(Se o Windows mostrar o aviso azul do SmartScreen na 1ª vez, clique em **Mais informações → Executar assim mesmo**.)*
   - O `Guide2Achieve` acompanha o 3D Terraria separadamente (progresso "do zero") e, assim que uma conquista também for liberada na Steam, passa a mostrar a data real da Steam sem repetir o pop-up. **Não precisa configurar chave da API da Steam:** troféus, painel do tModLoader, ícones, raridades e Platina funcionam direto (a chave é opcional e serve apenas para a Sala de Troféus dos jogos da Steam). Este guia offline também vai junto em `guide/JOIN-GUIDE-PTBR.html`.

> Se o servidor usar mods que você ainda não tem, o tModLoader mostra a lista e pede sua confirmação antes de baixar e recarregar. O **Xablaria Achievement Announcer** (anúncios de conquistas no chat) só aparece ali se o host tiver ativado; ele não está na Oficina Steam e você não precisa compilar nada.

## Como entrar

**Não precisa de Hamachi, Tailscale, VPN nem configurar roteador** — basta estar na lista de amigos do host na Steam.

- **Pela Steam (mais fácil, sem senha):** abra a lista de amigos, clique com o botão direito no nome do host → **Entrar no jogo** (ou no tModLoader em **Multiplayer** → **Join via Steam**).
- **Por IP (só se o host mandar IP/porta):** abra o tModLoader → **Multiplayer** → **Join via IP** → informe o IP, a porta e a senha.

## Primeira vez no 3D (controles e multiplayer)

- **Configurar as teclas 3D (só uma vez):** ao entrar pela primeira vez, **Free Cursor** (cursor livre), **Crouch** (agachar), **Third Person Camera** (câmera em 3ª pessoa) e **3D Settings** (configurações 3D) vêm sem tecla definida. Abra **Settings → Controls** e clique em **Default** (ou escolha as teclas que preferir).
- **O que sincroniza no multiplayer 3D:**
  - **Compartilhado (sincronizado pelo servidor):** terreno, blocos/objetos colocados, portas, fios colocados, posição dos jogadores, criaturas/inimigos (movimento, golpes, dano, mortes e projéteis), drops no chão (um drop no mundo — quem pegar primeiro leva), baús (um jogador por vez), NPCs da vila, progresso dos Eventos Lunares e **Magic Storage**.
  - **Experimental:** invocações (*summons*) compartilhadas e invasões.
  - **Apenas local (não sincroniza entre jogadores):** simulação de líquidos (água/lava), sinais de fio (circuitos/armadilhas) e máquinas de outros mods.

## Se der erro de versão do mod

O 3D Terraria recebe atualizações com frequência. Se aparecer erro de versão:

1. Feche o tModLoader.
2. Deixe a Steam atualizar o mod pela Oficina (`Win + R`: `steam://open/downloads`).
3. Abra o jogo e entre novamente (o host também precisa religar o servidor se atualizou do lado dele).

## Créditos

- **3D Terraria (`TerraVoxel`):** [Jacob1Jacob2](https://steamcommunity.com/profiles/76561198047493431) ([Oficina Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527))
- **Steam Achievement Fix:** [K0bus](https://steamcommunity.com/id/ik0bus) e [creosote bush](https://steamcommunity.com/id/oli_h) ([Oficina Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176))
- **Guide2Achieve:** [Taresu](https://github.com/Taresu) ([GitHub](https://github.com/Taresu/Guide2Achieve))
- **tModLoader** (tModLoader Team) e **Terraria** (Re-Logic)
