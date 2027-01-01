# Diretrizes do Repositório (AGENTS.md)

Guia compartilhado entre agentes de IA (Antigravity, Codex, Claude Code) para trabalhar no **TerraCraft**.

## Estrutura do repositório

- `servidor-terraria-3d/` — launcher e configuração do servidor tModLoader + 3D Terraria para Windows (`iniciar-3d.bat`, `servidor3d.ps1`, `configuracao.txt`, `LEIA-ME.txt`, `COMO-ENTRAR.md`).
- `tmodloader.patch` — patch com o suporte a conquistas do tModLoader aplicado sobre o `Guide2Achieve`.
- `.guide2achieve-base` — SHA completo do último commit da branch `main` de `Taresu/Guide2Achieve` sincronizado com `tmodloader.patch`.
- `atualizar-guide2achieve.sh` e `atualizar-guide2achieve.ps1` — clonam (na primeira vez) e atualizam o clone local `Guide2Achieve/` (ignorado pelo Git) a partir de `Taresu/Guide2Achieve` `main`.
- `.github/workflows/sync-guide2achieve.yml` — sincronização automática (cron a cada 6h, `workflow_dispatch` e `repository_dispatch`), testes Linux + Windows e build portátil `Guide2Achieve-tModLoader-Windows-portable`.
- `.github/workflows/test-servidor.yml` e `tests/test-servidor3d.ps1` — testes automatizados do launcher Windows em PowerShell 5.1 e PowerShell 7+.
- `assets/terracraft-logo.png` — logo do projeto exibida no `README.md` e em `servidor-terraria-3d/COMO-ENTRAR.md`.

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
