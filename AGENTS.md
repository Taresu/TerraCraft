# Diretrizes do Repositório (AGENTS.md)

Guia compartilhado entre agentes de IA (Antigravity, Codex, Claude Code) para trabalhar no **TerraCraft**.

## Estrutura do repositório

- `servidor-terraria-3d/` — launcher e configuração do servidor tModLoader + 3D Terraria para Windows (`iniciar-3d.bat`, `servidor3d.ps1`, `configuracao.txt`, `LEIA-ME.txt`, `COMO-ENTRAR.md` e `COMO-ENTRAR.html`).
- `tmodloader.patch` — patch com o suporte a conquistas do tModLoader aplicado sobre o `Guide2Achieve`.
- `.guide2achieve-base` — SHA completo do último commit da branch `main` de `Taresu/Guide2Achieve` sincronizado com `tmodloader.patch`.
- `atualizar-guide2achieve.sh` e `atualizar-guide2achieve.ps1` — clonam (na primeira vez) e atualizam o clone local `Guide2Achieve/` (ignorado pelo Git) a partir de `Taresu/Guide2Achieve` `main`.
- `.github/workflows/sync-guide2achieve.yml` — sincronização automática (cron a cada 6h, `workflow_dispatch` e `repository_dispatch`), testes Linux + Windows e build portátil `Guide2Achieve-tModLoader-Windows-portable`.
- `.github/workflows/test-servidor.yml` e `tests/test-servidor3d.ps1` — testes automatizados do launcher Windows em PowerShell 5.1 e PowerShell 7+.
- `assets/terracraft-logo.png` — logo do projeto exibida no `README.md`, `COMO-ENTRAR.md` e `COMO-ENTRAR.html`.
- `AGENTS.md` e `CLAUDE.md` — diretrizes compartilhadas entre agentes de IA (`CLAUDE.md` importa `@AGENTS.md`).

## Começando no Windows

Depois de `git clone https://github.com/Taresu/TerraCraft.git`:

```powershell
.\atualizar-guide2achieve.ps1                                            # clona Guide2Achieve + aplica tmodloader.patch
powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-servidor3d.ps1  # testa o launcher localmente
.\servidor-terraria-3d\iniciar-3d.bat                                    # sobe o servidor
```

## Contexto técnico essencial

- **3D Terraria (`TerraVoxel`, Workshop `3856027527`):**
  - Multiplayer é experimental; o autor recomenda modo *standalone* (compatibilidade oficial listada apenas com Magic Storage, Quality of Terraria, Pixelated Backgrounds, Munchies Consumables Checklist, Begone, Evil! e Friendly NPCs Don't Die).
  - Um mundo 3D exige sempre o trio junto: `.wld`, `.twld` e a pasta `.terravoxel`.
  - Mundos do Terraria vanilla `1.4.6.2` não abrem no tModLoader.
  - Todos precisam da mesma versão do mod (atualiza com frequência).
  - Somente PC (celular/consoles não entram; no Switch, a alternativa é Moonlight).
  - `servidor3d.ps1` verifica atualizações na Oficina Steam (`appworkshop_1281930.acf` vs API pública `GetPublishedFileDetails`) para `3856027527` e `3021379176` (se instalado/ativo), com fallback offline e flag `-SemChecarMods`.
  - No modo Steam (`-steam -lobby friends`), amigos **não** precisam de Hamachi, Tailscale, VPN nem abrir porta no roteador — basta Windows ligado, Steam aberta e `iniciar-3d.bat` rodando.
- **Guide2Achieve + tModLoader (`tmodloader.patch`):**
  - Lê `achievements.dat` (BSON criptografado com AES-CBC) diretamente, sem precisar do Steam Achievement Fix.
  - Limites conhecidos: Platina conta ~115 conquistas do tModLoader (contra 137 na Steam), fica fora da Sala de Troféus, conquistas de mods são ignoradas, só têm data as desbloqueadas com o app aberto, e ainda falta teste em partida real no Windows com o 3D Terraria.
  - O arquivo de teste `tests/steam/test_tmodloader_file.py` não pode ter o mesmo basename de `tests/core/test_tmodloader.py` (evita colisão de import do `pytest`).
- **Steam Achievement Fix (`3021379176`):** opcional, mod dos dois lados, comando atual `/saf push`, sincroniza ao fechar o jogo, relatos mistos.
- **Armadilhas de PowerShell 5.1 já resolvidas (não reintroduza):**
  - Variáveis são *case-insensitive*: nunca reutilize o nome de um parâmetro tipado (ex.: `[string]$Mundo`) para guardar um `FileInfo` — use `$arqMundo`.
  - Ler arquivos UTF-8 com `[Text.Encoding]::UTF8` (tolera BOM do Bloco de Notas) e gravar configs/patches gerados sem BOM via `New-Object Text.UTF8Encoding $false`.
  - Definir `[Console]::OutputEncoding = $Utf8NoBom` antes de capturar stdout de `git format-patch` em PowerShell 5.1.
  - Sempre usar `Push-Location -LiteralPath $PastaTml` (com `try/finally Pop-Location`) ao iniciar `start-tModLoaderServer.bat`.
  - `upnp` é automático (`0` no modo Steam, `1` no modo IP), salvo override em `configuracao.local.txt`.
- **Guias para amigos:** mantenha `servidor-terraria-3d/COMO-ENTRAR.md` (web do GitHub) e `servidor-terraria-3d/COMO-ENTRAR.html` (visualização offline no navegador do Windows) sincronizados.

## Regras para scripts Windows (PowerShell 5.1+)

- Mantenha `servidor-terraria-3d/servidor3d.ps1` e `atualizar-guide2achieve.ps1` compatíveis com **Windows PowerShell 5.1** e **PowerShell 7+**: não use operadores exclusivos do PS7 (`??`, `?:`, `&&`, `||`).
- Preserve UTF-8: arquivos de configuração/patch gerados pelos scripts devem usar UTF-8 sem BOM (`New-Object Text.UTF8Encoding $false`); mantenha `chcp 65001 >nul` em `iniciar-3d.bat`.

## Sincronização com o `Guide2Achieve`

- **Nunca commite** a pasta `Guide2Achieve/` dentro de `TerraCraft` (ela está no `.gitignore`).
- Dentro do clone `Guide2Achieve/`:
  - Mantenha a branch `main` limpa acompanhando `origin/main`.
  - Isole as alterações de suporte ao tModLoader na branch `tmodloader`.
  - Ao alterar o patch, regenere `tmodloader.patch` e atualize `.guide2achieve-base` com `git -C Guide2Achieve rev-parse origin/main`.
  - Siga também `Guide2Achieve/AGENTS.md` ao editar código dentro daquele repositório.
- Não modifique `updater.py`, `install.ps1`, `LICENSE` (`GPL-3.0-only`) nem `TRADEMARK.md` no `tmodloader.patch`.

## Segurança, segredos e privacidade

- Nunca commite senhas, backups de mundos, preferências locais ou caminhos de máquina local (`/home/...`, `C:\Users\...`).
- Mantenha `password=` vazio em `servidor-terraria-3d/configuracao.txt`; a senha gerada fica em `senha.txt` e ajustes por PC ficam em `configuracao.local.txt` (ambos ignorados pelo Git).
- Nunca commite arquivos de planejamento interno (`docs/plans/`, `docs/superpowers/` ou similares).

## Verificação antes de commitar

- **Bash:** `bash -n atualizar-guide2achieve.sh`
- **Workflow YAML:** validar com `python3 -c "import yaml, pathlib; yaml.safe_load(pathlib.Path('.github/workflows/sync-guide2achieve.yml').read_text(encoding='utf-8'))"`
- **PowerShell:** conferir ausência de operadores exclusivos do PS7 (ou validar sintaxe com `pwsh`, quando disponível) e rodar `tests/test-servidor3d.ps1` no Windows.
- **Testes do `Guide2Achieve`:**
  - Linux (com `xvfb-run`): `xvfb-run -a env QT_QPA_PLATFORM=offscreen uv --directory Guide2Achieve run --locked pytest`
  - Linux headless (sem `DISPLAY` nem `xvfb-run`): `QT_QPA_PLATFORM=offscreen uv --directory Guide2Achieve run --locked pytest --ignore=tests/ui/test_game_pause.py --ignore=tests/ui/test_hotkey.py`
  - Windows (PowerShell): `$env:QT_QPA_PLATFORM = 'offscreen'; uv --directory Guide2Achieve run --locked pytest`

## Commits e coautoria de IA

- Use **Conventional Commits** (`feat:`, `fix:`, `docs:`, `chore:`) e commits atômicos (não misture refatoração com nova funcionalidade).
- Valide os testes/checks aplicáveis antes de commitar e confira `git status`.
- Evite `git commit --amend` e `git push --force` por padrão.
- Todo commit criado por agente de IA deve terminar com uma linha em branco e o trailer correspondente:
  - Claude Code: `Co-Authored-By: Claude <model name> <noreply@anthropic.com>`
  - Codex: `Co-authored-by: Codex <noreply@openai.com>`
  - Google Antigravity: `Co-authored-by: Antigravity <antigravity@google.com>`
