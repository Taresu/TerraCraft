# Servidor tModLoader com 3D Terraria no Windows. Use o iniciar-3d.bat.
# Os parâmetros são opcionais (úteis para atalhos ou quando a detecção automática falhar).
param(
    [string]$PastaTml,
    [string]$PastaSaves,
    [string]$Mundo,
    [ValidateSet('', 'steam', 'ip')][string]$Modo = '',
    [switch]$SemBackup
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Manter = 20
$Utf8NoBom = New-Object Text.UTF8Encoding $false

function Parar($msg) {
    Write-Host "`n$msg" -ForegroundColor Yellow
    exit 1
}

function Ler-Config($caminho) {
    $mapa = [ordered]@{}
    if (-not (Test-Path -LiteralPath $caminho)) { return $mapa }
    $linhas = [IO.File]::ReadAllLines($caminho, $Utf8NoBom)
    foreach ($linha in $linhas) {
        $limpa = $linha.Trim()
        if (-not $limpa -or $limpa.StartsWith('#')) { continue }
        $idx = $limpa.IndexOf('=')
        if ($idx -lt 1) { continue }
        $chave = $limpa.Substring(0, $idx).Trim()
        $valor = $limpa.Substring($idx + 1).Trim()
        $mapa[$chave] = $valor
    }
    return $mapa
}

function Nova-Senha {
    # Sem caracteres ambíguos (0, O, 1, l, I) para ficar fácil de digitar.
    $alfabeto = 'abcdefghjkmnpqrstuvwxyz23456789'
    $chars = New-Object char[] 8
    $bytes = New-Object byte[] 8
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    } finally {
        $rng.Dispose()
    }
    for ($i = 0; $i -lt 8; $i++) {
        $chars[$i] = $alfabeto[$bytes[$i] % $alfabeto.Length]
    }
    return (-join $chars)
}

function Achar-Tml {
    if ($env:OS -ne 'Windows_NT') { return }
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { return }
    $libs = @($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        $libs += Select-String -Path $vdf -Pattern '"path"\s+"([^"]+)"' -Encoding UTF8 |
            ForEach-Object { $_.Matches[0].Groups[1].Value.Replace('\\', '\') }
    }
    foreach ($l in $libs) {
        $p = Join-Path $l 'steamapps\common\tModLoader'
        if (Test-Path -LiteralPath (Join-Path $p 'start-tModLoaderServer.bat')) { return $p }
    }
}

function Testar-PortaOcupada($porta) {
    try {
        $conexoes = Get-NetTCPConnection -LocalPort $porta -State Listen -ErrorAction Stop
        if ($conexoes) { return $true }
    } catch {
        # Sem Get-NetTCPConnection (ex.: sistemas antigos ou não-Windows): ignora silenciosamente.
    }
    return $false
}

function Obter-IpConvite {
    try {
        $ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop |
            Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' })
        $tailscale = $ips | Where-Object { $_.IPAddress -like '100.*' } | Select-Object -First 1
        if ($tailscale) { return $tailscale.IPAddress }
        $lan = $ips | Select-Object -First 1
        if ($lan) { return $lan.IPAddress }
    } catch {
        # Ignora se Get-NetIPAddress não estiver disponível.
    }
    return '<seu-ip>'
}

if (-not $PastaTml) { $PastaTml = Achar-Tml }
if (-not $PastaTml) { Parar 'Não encontrei o tModLoader. Instale-o pela Steam (é gratuito para quem tem o Terraria) e abra-o uma vez.' }

if (-not $PastaSaves) {
    if ($env:OS -eq 'Windows_NT') {
        $PastaSaves = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\Terraria\tModLoader'
    } else {
        $PastaSaves = Join-Path $HOME '.local/share/Terraria/tModLoader'
    }
}
$pastaMundos = Join-Path $PastaSaves 'Worlds'
$arqMods = Join-Path (Join-Path $PastaSaves 'Mods') 'enabled.json'

# Pré-checagem de mods ativos
$modsAtivos = @()
if (Test-Path -LiteralPath $arqMods) {
    try {
        $rawMods = Get-Content -LiteralPath $arqMods -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($rawMods) { $modsAtivos = @($rawMods) }
    } catch {
        Write-Warning "Não foi possível ler $arqMods."
    }
}
if ($modsAtivos.Count -gt 0) {
    Write-Host ("Mods ativos ({0}): {1}" -f $modsAtivos.Count, ($modsAtivos -join ', ')) -ForegroundColor Cyan
}
if ($modsAtivos -notcontains 'TerraVoxel') {
    Write-Warning 'O 3D Terraria (TerraVoxel) não parece ativado. No tModLoader: Workshop > Manage Mods > ative 3D Terraria > Reload.'
    if ((Read-Host 'Continuar mesmo assim? (s/n)') -ne 's') { exit 1 }
}
if ($modsAtivos -contains 'SteamAchievementFix') {
    Write-Host 'Steam Achievement Fix detectado: todos os jogadores também devem ativá-lo.' -ForegroundColor Gray
}

# Mescla configuracao.txt (Git) + configuracao.local.txt (local, opcional)
$cfgBase = Join-Path $PSScriptRoot 'configuracao.txt'
$cfgLocal = Join-Path $PSScriptRoot 'configuracao.local.txt'
$cfg = Ler-Config $cfgBase
if (Test-Path -LiteralPath $cfgLocal) {
    Write-Host 'Aplicando ajustes locais de configuracao.local.txt.' -ForegroundColor Gray
    $local = Ler-Config $cfgLocal
    foreach ($chave in $local.Keys) {
        $cfg[$chave] = $local[$chave]
    }
}

# Resolve senha sem alterar configuracao.txt
$arqSenha = Join-Path $PSScriptRoot 'senha.txt'
$senha = ''
if ($cfg.Contains('password') -and $cfg['password']) {
    $senha = $cfg['password']
} elseif (Test-Path -LiteralPath $arqSenha) {
    $lida = [IO.File]::ReadAllText($arqSenha, $Utf8NoBom).Trim()
    if ($lida) { $senha = $lida }
}
if (-not $senha) {
    $senha = Nova-Senha
    [IO.File]::WriteAllText($arqSenha, $senha, $Utf8NoBom)
    Write-Host "Nova senha criada e salva em senha.txt." -ForegroundColor Gray
}
$cfg['password'] = $senha

# Verifica porta TCP antes de abrir
$porta = 7777
if ($cfg.Contains('port')) {
    $portaTmp = 0
    if ([int]::TryParse($cfg['port'], [ref]$portaTmp) -and $portaTmp -gt 0) {
        $porta = $portaTmp
    }
}
if (Testar-PortaOcupada $porta) {
    Write-Warning "A porta TCP $porta já está em uso (talvez outro servidor do Terraria ainda esteja aberto)."
    if ((Read-Host 'Continuar mesmo assim? (s/n)') -ne 's') { exit 1 }
}

# Preferências locais da última execução (1 Enter para ligar)
$arqPrefs = Join-Path $PSScriptRoot 'preferencias.json'
$prefMundo = ''
$prefModo = 'steam'
if (Test-Path -LiteralPath $arqPrefs) {
    try {
        $prefs = Get-Content -LiteralPath $arqPrefs -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($prefs.mundo) { $prefMundo = [string]$prefs.mundo }
        if ($prefs.modo -in @('steam', 'ip')) { $prefModo = [string]$prefs.modo }
    } catch {
        # Preferências inválidas: segue com padrão.
    }
}

# Escolha do mundo
$mundos = @(Get-ChildItem -LiteralPath $pastaMundos -Filter *.wld -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
if (-not $mundos) { Parar 'Nenhum mundo encontrado. No tModLoader, crie um mundo com o tamanho "3D World", entre nele uma vez, saia e tente de novo.' }

$mundo = $null
if ($Mundo) {
    $mundo = $mundos | Where-Object { $_.BaseName -eq $Mundo } | Select-Object -First 1
    if (-not $mundo) { Parar "Mundo '$Mundo' não encontrado em $pastaMundos." }
} else {
    $padraoIdx = 1
    Write-Host "`nMundos:"
    for ($i = 0; $i -lt $mundos.Count; $i++) {
        $tipo = if (Test-Path -LiteralPath (Join-Path $pastaMundos ($mundos[$i].BaseName + '.terravoxel'))) { '3D' } else { 'sem dados 3D' }
        if ($prefMundo -and $mundos[$i].BaseName -eq $prefMundo) { $padraoIdx = $i + 1 }
        $marca = if ($mundos[$i].BaseName -eq $prefMundo) { ' [último]' } else { '' }
        Write-Host ("  {0}. {1} ({2}){3}" -f ($i + 1), $mundos[$i].BaseName, $tipo, $marca)
    }
    $n = $padraoIdx
    if ($mundos.Count -gt 1) {
        $entrada = Read-Host ("Número do mundo [Enter = {0}: {1}]" -f $padraoIdx, $mundos[$padraoIdx - 1].BaseName)
        if ($entrada -and $entrada.Trim() -ne '') {
            if (-not [int]::TryParse($entrada.Trim(), [ref]$n) -or $n -lt 1 -or $n -gt $mundos.Count) { Parar 'Número inválido.' }
        }
    }
    $mundo = $mundos[$n - 1]
}
$nome = $mundo.BaseName
if (-not (Test-Path -LiteralPath (Join-Path $pastaMundos "$nome.terravoxel"))) {
    Write-Warning "O mundo '$nome' não tem a pasta $nome.terravoxel e deve abrir em 2D. Mundos 3D são criados no jogo, com o tamanho 3D World."
    if ((Read-Host 'Continuar mesmo assim? (s/n)') -ne 's') { exit 1 }
}

# Escolha do modo de conexão
$modoEscolhido = $Modo
if (-not $modoEscolhido) {
    $padraoOp = if ($prefModo -eq 'ip') { '2' } else { '1' }
    $rotuloPadrao = if ($padraoOp -eq '1') { 'Steam' } else { 'IP' }
    Write-Host "`nComo seus amigos vão entrar?"
    Write-Host '  1. Pela Steam (recomendado; não precisa abrir porta no roteador)'
    Write-Host '  2. Por IP (mesma rede, Tailscale ou porta aberta)'
    $resp = Read-Host "Escolha 1 ou 2 [Enter = $padraoOp ($rotuloPadrao)]"
    if (-not $resp -or $resp.Trim() -eq '') { $resp = $padraoOp }
    if ($resp.Trim() -eq '1') {
        $modoEscolhido = 'steam'
    } elseif ($resp.Trim() -eq '2') {
        $modoEscolhido = 'ip'
    } else {
        Parar 'Opção inválida. Escolha 1 ou 2.'
    }
}

# Salva preferências locais
$novasPrefs = @{ mundo = $nome; modo = $modoEscolhido } | ConvertTo-Json
[IO.File]::WriteAllText($arqPrefs, $novasPrefs, $Utf8NoBom)

# Alerta se Steam estiver fechada no modo Steam
if ($modoEscolhido -eq 'steam' -and $env:OS -eq 'Windows_NT') {
    if (-not (Get-Process -Name 'steam' -ErrorAction SilentlyContinue)) {
        Write-Warning 'A Steam não parece estar aberta. Abra a Steam antes de continuar para usar o lobby de amigos.'
        if ((Read-Host 'Continuar mesmo assim? (s/n)') -ne 's') { exit 1 }
    }
}

# Backup do mundo
if (-not $SemBackup) {
    $backups = Join-Path $PSScriptRoot 'backups'
    New-Item -ItemType Directory -Force -Path $backups | Out-Null
    $itens = @(Get-ChildItem -LiteralPath $pastaMundos | Where-Object { $_.Name -in "$nome.wld", "$nome.twld", "$nome.terravoxel" } | ForEach-Object { $_.FullName })
    $destino = Join-Path $backups ("$nome-{0:yyyyMMdd-HHmmss}.zip" -f (Get-Date))
    Compress-Archive -LiteralPath $itens -DestinationPath $destino
    Get-ChildItem -LiteralPath $backups -Filter *.zip | Where-Object { $_.Name.StartsWith("$nome-") } |
        Sort-Object Name -Descending | Select-Object -Skip $Manter | Remove-Item
    Write-Host "`nBackup criado: $destino" -ForegroundColor Gray
}

# Gera serverconfig-3d.txt na pasta do tModLoader (nome sem espaços)
$linhasFinal = @()
foreach ($chave in $cfg.Keys) {
    $linhasFinal += "$chave=$($cfg[$chave])"
}
$linhasFinal += "world=$($mundo.FullName)"
$conteudoFinal = ($linhasFinal -join "`r`n") + "`r`n"
[IO.File]::WriteAllText((Join-Path $PastaTml 'serverconfig-3d.txt'), $conteudoFinal, $Utf8NoBom)

# Convite pronto para colar
if ($modoEscolhido -eq 'steam') {
    $opcoes = @('-steam', '-lobby', 'friends')
    $convite = "$nome (3D Terraria) ON! Entre pela Steam: clique direito no meu nome > Entrar no jogo | Senha: $senha"
} else {
    $opcoes = @('-nosteam')
    $ipConvite = Obter-IpConvite
    $convite = "$nome (3D Terraria) ON! IP: $ipConvite | Porta: $porta | Senha: $senha"
}

Write-Host "`n$convite" -ForegroundColor Green
try {
    Set-Clipboard -Value $convite -ErrorAction Stop
    Write-Host 'Convite copiado para a área de transferência (Ctrl+V no Discord/WhatsApp).' -ForegroundColor Cyan
} catch {
    # Sem clipboard disponível no ambiente.
}

Write-Host 'Para desligar salvando o mundo, digite: exit' -ForegroundColor Yellow
$iniciar = if ($env:OS -eq 'Windows_NT') { 'start-tModLoaderServer.bat' } else { 'start-tModLoaderServer.sh' }
& (Join-Path $PastaTml $iniciar) @opcoes -config serverconfig-3d.txt
