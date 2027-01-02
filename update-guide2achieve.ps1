# Clona (na primeira vez) ou atualiza o Guide2Achieve a partir de origin/main,
# reaplica a branch tmodloader, roda os testes e regera tmodloader.patch.
# Compativel com Windows PowerShell 5.1+ e PowerShell 7+.
param([switch]$Force)

$ErrorActionPreference = 'Stop'
$ScriptDir = $PSScriptRoot
$RepoDir = Join-Path $ScriptDir 'Guide2Achieve'
$PatchFile = Join-Path $ScriptDir 'tmodloader.patch'
$BaseFile = Join-Path $ScriptDir '.guide2achieve-base'
$UpstreamUrl = 'https://github.com/Taresu/Guide2Achieve.git'
$Utf8NoBom = New-Object Text.UTF8Encoding $false

function Fail($msg) {
    Write-Host "`nErro: $msg" -ForegroundColor Red
    exit 1
}

function Require-Command($name, $hint) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
        Fail "Comando '$name' não encontrado. $hint"
    }
}

function Get-RepoVersion {
    $pyproject = Join-Path $RepoDir 'pyproject.toml'
    $line = Get-Content -LiteralPath $pyproject -Encoding UTF8 | Where-Object { $_ -match '^version\s*=\s*"([^"]+)"' } | Select-Object -First 1
    if ($line -match '^version\s*=\s*"([^"]+)"') { return $Matches[1] }
    return 'desconhecida'
}

function Sync-Deps {
    Push-Location $RepoDir
    try {
        & uv lock --check
        if ($LASTEXITCODE -ne 0) {
            Write-Host 'uv.lock desatualizado; executando uv lock...' -ForegroundColor Yellow
            & uv lock
            if ($LASTEXITCODE -ne 0) { Fail 'Falha ao executar uv lock.' }
            Write-Host 'Aviso: uv.lock foi atualizado. Revise e faça commit na branch tmodloader (não foi feito amend automático).' -ForegroundColor Yellow
        }
        Write-Host 'Sincronizando dependências...'
        & uv sync --locked
        if ($LASTEXITCODE -ne 0) { Fail 'Falha ao executar uv sync --locked.' }
    } finally {
        Pop-Location
    }
}

function Run-Tests {
    Write-Host 'Executando testes...'
    Push-Location $RepoDir
    try {
        $prev = $env:QT_QPA_PLATFORM
        $env:QT_QPA_PLATFORM = 'offscreen'
        try {
            & uv run --locked pytest
            if ($LASTEXITCODE -ne 0) { Fail 'Os testes falharam.' }
        } finally {
            if ($null -eq $prev) {
                Remove-Item Env:QT_QPA_PLATFORM -ErrorAction SilentlyContinue
            } else {
                $env:QT_QPA_PLATFORM = $prev
            }
        }
    } finally {
        Pop-Location
    }
}

function Regenerate-Patch {
    Write-Host "Regenerando $PatchFile..."
    $prevOut = [Console]::OutputEncoding
    [Console]::OutputEncoding = $Utf8NoBom
    try {
        $patch = & git -C $RepoDir format-patch origin/main..HEAD --stdout
        if ($LASTEXITCODE -ne 0) { Fail 'Falha ao gerar tmodloader.patch.' }
        $texto = ($patch -join "`n") + "`n"
        [IO.File]::WriteAllText($PatchFile, $texto, $Utf8NoBom)
    } finally {
        [Console]::OutputEncoding = $prevOut
    }
    $baseSha = (& git -C $RepoDir rev-parse origin/main).Trim()
    if ($LASTEXITCODE -ne 0) { Fail 'Falha ao ler origin/main.' }
    [IO.File]::WriteAllText($BaseFile, "$baseSha`n", $Utf8NoBom)
}

Require-Command 'git' 'Instale o Git para Windows: https://git-scm.com/download/win'
Require-Command 'uv' 'Instale o uv: https://docs.astral.sh/uv/getting-started/installation/'

if (-not (Test-Path -LiteralPath $RepoDir)) {
    if (-not (Test-Path -LiteralPath $PatchFile)) {
        Fail "$PatchFile não encontrado para aplicar no clone inicial."
    }
    Write-Host "Clonando Guide2Achieve ($UpstreamUrl) em $RepoDir..."
    & git clone --branch main $UpstreamUrl $RepoDir
    if ($LASTEXITCODE -ne 0) { Fail 'Falha ao clonar Guide2Achieve.' }

    & git -C $RepoDir checkout -b tmodloader
    if ($LASTEXITCODE -ne 0) { Fail 'Falha ao criar a branch tmodloader.' }

    Write-Host "Aplicando $PatchFile..."
    & git -C $RepoDir am -3 $PatchFile
    if ($LASTEXITCODE -ne 0) {
        Write-Host "`nConflito ao aplicar tmodloader.patch sobre a main atual." -ForegroundColor Yellow
        Write-Host 'Resolva os conflitos e execute:'
        Write-Host '  git -C Guide2Achieve am --continue'
        Write-Host 'Ou cancele com:'
        Write-Host '  git -C Guide2Achieve am --abort'
        exit 1
    }

    Sync-Deps
    Run-Tests
    Regenerate-Patch
    $version = Get-RepoVersion
    $headShort = (& git -C $RepoDir rev-parse --short HEAD).Trim()
    $mainShort = (& git -C $RepoDir rev-parse --short origin/main).Trim()
    Write-Host "`nPronto! Guide2Achieve inicializado em v$version (main $mainShort, tmodloader $headShort)." -ForegroundColor Green
    exit 0
}

if (-not (Test-Path -LiteralPath (Join-Path $RepoDir '.git'))) {
    Fail "$RepoDir existe, mas não é um repositório Git."
}

$branch = (& git -C $RepoDir branch --show-current).Trim()
if ($branch -ne 'tmodloader') {
    Fail "A branch atual em $RepoDir é '$branch' (esperado: 'tmodloader')."
}

$dirty = & git -C $RepoDir status --porcelain
if ($dirty) {
    Fail "Há alterações não commitadas em $RepoDir. Faça commit ou stash antes de atualizar."
}

Write-Host 'Buscando atualizações de origin/main...'
& git -C $RepoDir fetch --tags origin main:main
if ($LASTEXITCODE -ne 0) { Fail 'Falha ao buscar atualizações de origin/main.' }

$version = Get-RepoVersion
$headShort = (& git -C $RepoDir rev-parse --short HEAD).Trim()
$mainShort = (& git -C $RepoDir rev-parse --short origin/main).Trim()

& git -C $RepoDir merge-base --is-ancestor origin/main HEAD
$isUpToDate = ($LASTEXITCODE -eq 0)

if ((-not $Force) -and $isUpToDate) {
    Write-Host "Guide2Achieve já está atualizado com origin/main ($mainShort, v$version). Branch tmodloader em $headShort." -ForegroundColor Green
    exit 0
}

Write-Host "Reaplicando branch tmodloader sobre origin/main ($mainShort)..."
& git -C $RepoDir rebase origin/main
if ($LASTEXITCODE -ne 0) {
    Write-Host "`nConflito durante o rebase sobre origin/main." -ForegroundColor Yellow
    Write-Host 'Resolva os conflitos e execute:'
    Write-Host '  git -C Guide2Achieve rebase --continue'
    Write-Host 'Ou cancele o rebase com:'
    Write-Host '  git -C Guide2Achieve rebase --abort'
    exit 1
}

Sync-Deps
Run-Tests
Regenerate-Patch

$newVersion = Get-RepoVersion
$newHead = (& git -C $RepoDir rev-parse --short HEAD).Trim()
Write-Host "`nPronto! Guide2Achieve atualizado para v$newVersion (main $mainShort, tmodloader $newHead) e tmodloader.patch atualizado." -ForegroundColor Green
