<p align="center">
  <img src="assets/terracraft-logo.png" alt="TerraCraft" width="420">
</p>

# TerraCraft (Terraria 3D)

Pacote pessoal para hospedar um servidor de **TerraCraft (Terraria 3D)** no Windows (otimizável e versionado no Git) e manter o suporte ao **tModLoader** no [Guide2Achieve](https://github.com/Taresu/Guide2Achieve) sempre atualizado com a branch `main` oficial.

> **É amigo e só quer jogar?** Veja o passo a passo rápido em [servidor-terraria-3d/COMO-ENTRAR.md](servidor-terraria-3d/COMO-ENTRAR.md) (ou, ao baixar o repo no Windows, abra `servidor-terraria-3d/COMO-ENTRAR.html` no navegador).

## Estrutura

- `servidor-terraria-3d/` — scripts e configurações do servidor no Windows (`iniciar-3d.bat`, `servidor3d.ps1`, `configuracao.txt`, `LEIA-ME.txt`, `COMO-ENTRAR.md` para a web e `COMO-ENTRAR.html` para abrir bonito offline no navegador do Windows).
- `tmodloader.patch` — patch com o suporte a conquistas do tModLoader no Guide2Achieve (atualizado sobre a `v0.5.0`).
- `atualizar-guide2achieve.ps1` — clona (na 1ª vez) ou atualiza o `Guide2Achieve/` no Windows a partir de `origin/main`.
- `atualizar-guide2achieve.sh` — equivalente para Linux.

## Servidor no Windows

1. Abra `servidor-terraria-3d/iniciar-3d.bat`.
   - Ele lembra o último mundo e modo (`preferencias.json`, ignorado pelo Git): basta apertar **Enter** para iniciar.
   - **Sem Hamachi, Tailscale ou abrir porta no roteador:** no modo **Steam** (padrão), basta você manter o **Windows ligado, a Steam aberta e a janela do servidor rodando** — seus amigos entram direto pela lista de amigos da Steam. Você não precisa deixar o jogo aberto para eles jogarem (e, para entrar junto no mesmo PC, use `127.0.0.1`, porta `7777`).
   - Faz pré-checagem de mods ativos, **atualizações na Oficina Steam** (3D Terraria e, se instalado/ativo, Steam Achievement Fix — pule com `-SemChecarMods`), porta TCP em uso e Steam aberta (no modo Steam).
   - Faz backup automático do mundo (`.wld`, `.twld` e `.terravoxel`) em `backups/`.
   - Copia o convite pronto com senha para a área de transferência (`Ctrl+V` no Discord/WhatsApp).
2. Envie o link de `servidor-terraria-3d/COMO-ENTRAR.md` (ou o arquivo `servidor-terraria-3d/COMO-ENTRAR.html` para abrir offline no navegador) aos seus amigos.
3. Para ajustar o servidor:
   - Ajustes gerais versionados: edite `servidor-terraria-3d/configuracao.txt` (mantenha `password=` vazio).
   - Ajustes só de um PC (sem sujar o Git): crie `servidor-terraria-3d/configuracao.local.txt` com apenas as linhas `chave=valor` desejadas.
   - A senha automática é salva em `servidor-terraria-3d/senha.txt` (ignorada pelo Git).

## Manter o Guide2Achieve atualizado com a `main`

A pasta `Guide2Achieve/` é ignorada pelo Git deste repositório e gerenciada como um clone próprio de `https://github.com/Taresu/Guide2Achieve.git` com a branch local `tmodloader`.

- **Windows (PowerShell):**
  ```powershell
  .\atualizar-guide2achieve.ps1
  ```
- **Linux:**
  ```bash
  ./atualizar-guide2achieve.sh
  ```

O script:
1. Na primeira execução, clona `Taresu/Guide2Achieve` (`main`), cria a branch `tmodloader` e aplica `tmodloader.patch`.
2. Nas próximas execuções, busca `origin/main` + tags, faz rebase da branch `tmodloader` sobre a `main` nova, valida `uv.lock`, sincroniza dependências, roda os testes e regera `tmodloader.patch`.

> **Sobre distribuir o Guide2Achieve para amigos:** o instalador e o auto-updater oficiais apontam para `Taresu/Guide2Achieve`. Para testar o suporte ao tModLoader com amigos no Windows, baixe o artefato portátil gerado automaticamente pelo GitHub Actions (veja abaixo) ou use a branch `experimental` / `uv tool install` local a partir da pasta `Guide2Achieve/`.

## Sincronização automática (GitHub Actions)

O workflow [`.github/workflows/sync-guide2achieve.yml`](.github/workflows/sync-guide2achieve.yml) roda automaticamente a cada **6 horas** (ou manualmente na aba **Actions → Sync Guide2Achieve**):

1. Compara a branch `main` de `Taresu/Guide2Achieve` com o commit registrado em `.guide2achieve-base`.
2. Se houver atualização, reaplica `tmodloader.patch` (com 3-way merge e manutenção automática do bloco `## Unreleased` no `CHANGELOG.md`), atualiza `uv.lock`, roda a suíte completa de testes no Linux (`xvfb`) e envia o patch atualizado + novo `.guide2achieve-base` para a `main` deste repositório.
3. Em seguida, roda os testes no Windows, gera o pacote portátil **`Guide2Achieve-tModLoader-Windows-portable`** (PyInstaller + smoke test) e publica como artefato por **30 dias** na aba **Actions**.
4. Se ocorrer algum conflito real ou falha de teste, abre automaticamente uma **Issue** neste repositório com o link do commit e do log.

Para compartilhar com amigos no Windows, basta abrir a execução mais recente com ✅ em **Actions → Sync Guide2Achieve**, baixar `Guide2Achieve-tModLoader-Windows-portable`, extrair o ZIP e executar `Guide2Achieve.exe`.

## Conquistas e limites conhecidos

- **Guide2Achieve + tModLoader:** lê direto o arquivo `achievements.dat` do tModLoader e mostra troféus, painel e Platina **sem precisar do Steam Achievement Fix**. Limites: a Platina do tModLoader conta **~115 conquistas** (contra 137 na lista da Steam), o jogo fica fora da Sala de Troféus, conquistas criadas por mods não aparecem, só têm data as desbloqueadas com o app aberto, e o suporte ainda precisa de teste em partida real no Windows com o 3D Terraria.
- **Steam Achievement Fix (opcional, ID `3021379176`):** serve apenas para tentar enviar conquistas ao Terraria vanilla na Steam (sincroniza ao fechar o jogo; comando atual no chat é `/saf push`, não `/pushallachievements`). É mod dos dois lados (todos no servidor precisam ativar) e tem relatos mistos de funcionamento. O autor do 3D Terraria recomenda jogar o mod em modo *standalone*, listando compatibilidade oficial apenas com **Magic Storage**, **Quality of Terraria**, **Pixelated Backgrounds**, **Munchies Consumables Checklist**, **Begone, Evil!** e **Friendly NPCs Don't Die**.
- **Plataformas e multiplayer:** o multiplayer do 3D Terraria é experimental. O tModLoader só existe para PC (celular e consoles não entram — no Switch, a alternativa é jogar via Moonlight).

## Segurança

- Nenhuma senha, IP, backup ou dado pessoal entra no Git (`password=` vazio validado no CI; `senha.txt`, `configuracao.local.txt`, `preferencias.json` e `backups/` no `.gitignore`).
- No modo Steam (padrão), o servidor usa `-lobby friends` (apenas amigos da Steam), senha aleatória local de 8 caracteres (CSPRNG), `upnp=0` (nenhuma porta aberta no roteador) e `secure=1`.
- Os workflows do Actions usam permissões mínimas (`test-servidor.yml` é somente leitura `contents: read`; `sync-guide2achieve.yml` não roda em `pull_request`).
