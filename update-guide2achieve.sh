#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$SCRIPT_DIR/Guide2Achieve"
PATCH_FILE="$SCRIPT_DIR/tmodloader.patch"
BASE_FILE="$SCRIPT_DIR/.guide2achieve-base"
UPSTREAM_URL="https://github.com/Taresu/Guide2Achieve.git"
FORCE=0

for arg in "$@"; do
    case "$arg" in
        --force)
            FORCE=1
            ;;
        -h|--help)
            echo "Uso: $(basename "$0") [--force]"
            echo "Clona (na primeira vez) ou atualiza Guide2Achieve a partir de origin/main,"
            echo "reaplica a branch tmodloader, roda os testes e regera tmodloader.patch."
            exit 0
            ;;
        *)
            echo "Argumento desconhecido: $arg" >&2
            exit 1
            ;;
    esac
done

run_tests() {
    echo "Executando testes..."
    if command -v xvfb-run >/dev/null 2>&1; then
        xvfb-run -a env QT_QPA_PLATFORM=offscreen uv --directory "$REPO_DIR" run --locked pytest
    elif [[ -n "${DISPLAY:-}" ]]; then
        QT_QPA_PLATFORM=offscreen uv --directory "$REPO_DIR" run --locked pytest
    else
        echo "Aviso: DISPLAY não definido e xvfb-run ausente; pulando testes de entrada X11 (test_game_pause.py, test_hotkey.py)."
        QT_QPA_PLATFORM=offscreen uv --directory "$REPO_DIR" run --locked pytest \
            --ignore=tests/ui/test_game_pause.py \
            --ignore=tests/ui/test_hotkey.py
    fi
}

sync_deps() {
    if ! uv --directory "$REPO_DIR" lock --check; then
        echo "uv.lock desatualizado; executando uv lock..."
        uv --directory "$REPO_DIR" lock
        echo "Aviso: uv.lock foi atualizado. Revise e faça commit na branch tmodloader (não foi feito amend automático)."
    fi
    echo "Sincronizando dependências..."
    uv --directory "$REPO_DIR" sync --locked
}

regenerate_patch() {
    echo "Regenerando $PATCH_FILE..."
    git -C "$REPO_DIR" format-patch origin/main..HEAD --stdout > "$PATCH_FILE"
    git -C "$REPO_DIR" rev-parse origin/main > "$BASE_FILE"
}

if [[ ! -e "$REPO_DIR" ]]; then
    if [[ ! -f "$PATCH_FILE" ]]; then
        echo "Erro: $PATCH_FILE não encontrado para aplicar no clone inicial." >&2
        exit 1
    fi
    echo "Clonando Guide2Achieve ($UPSTREAM_URL) em $REPO_DIR..."
    git clone --branch main "$UPSTREAM_URL" "$REPO_DIR"
    git -C "$REPO_DIR" checkout -b tmodloader
    echo "Aplicando $PATCH_FILE..."
    if ! git -C "$REPO_DIR" am -3 "$PATCH_FILE"; then
        echo "" >&2
        echo "Conflito ao aplicar tmodloader.patch sobre a main atual." >&2
        echo "Resolva os conflitos e execute:" >&2
        echo "  git -C Guide2Achieve am --continue" >&2
        echo "Ou cancele com:" >&2
        echo "  git -C Guide2Achieve am --abort" >&2
        exit 1
    fi
    sync_deps
    run_tests
    regenerate_patch
    version="$(grep -m1 '^version = ' "$REPO_DIR/pyproject.toml" | sed -E 's/version = "([^"]+)"/\1/')"
    head_short="$(git -C "$REPO_DIR" rev-parse --short HEAD)"
    main_short="$(git -C "$REPO_DIR" rev-parse --short origin/main)"
    echo "Pronto! Guide2Achieve inicializado em v$version (main $main_short, tmodloader $head_short)."
    exit 0
fi

if [[ ! -d "$REPO_DIR/.git" ]]; then
    echo "Erro: $REPO_DIR existe, mas não é um repositório Git." >&2
    exit 1
fi

branch="$(git -C "$REPO_DIR" branch --show-current)"
if [[ "$branch" != "tmodloader" ]]; then
    echo "Erro: a branch atual em $REPO_DIR é '$branch' (esperado: 'tmodloader')." >&2
    exit 1
fi

if [[ -n "$(git -C "$REPO_DIR" status --porcelain)" ]]; then
    echo "Erro: há alterações não commitadas em $REPO_DIR. Faça commit ou stash antes de atualizar." >&2
    exit 1
fi

echo "Buscando atualizações de origin/main..."
git -C "$REPO_DIR" fetch --tags origin main:main

version="$(grep -m1 '^version = ' "$REPO_DIR/pyproject.toml" | sed -E 's/version = "([^"]+)"/\1/')"
head_short="$(git -C "$REPO_DIR" rev-parse --short HEAD)"
main_short="$(git -C "$REPO_DIR" rev-parse --short origin/main)"

if [[ "$FORCE" -eq 0 ]] && git -C "$REPO_DIR" merge-base --is-ancestor origin/main HEAD; then
    echo "Guide2Achieve já está atualizado com origin/main ($main_short, v$version). Branch tmodloader em $head_short."
    exit 0
fi

echo "Reaplicando branch tmodloader sobre origin/main ($main_short)..."
if ! git -C "$REPO_DIR" rebase origin/main; then
    echo "" >&2
    echo "Conflito durante o rebase sobre origin/main." >&2
    echo "Resolva os conflitos e execute:" >&2
    echo "  git -C Guide2Achieve rebase --continue" >&2
    echo "Ou cancele o rebase com:" >&2
    echo "  git -C Guide2Achieve rebase --abort" >&2
    exit 1
fi

sync_deps
run_tests
regenerate_patch

new_version="$(grep -m1 '^version = ' "$REPO_DIR/pyproject.toml" | sed -E 's/version = "([^"]+)"/\1/')"
new_head="$(git -C "$REPO_DIR" rev-parse --short HEAD)"
echo "Pronto! Guide2Achieve atualizado para v$new_version (main $main_short, tmodloader $new_head) e tmodloader.patch atualizado."
