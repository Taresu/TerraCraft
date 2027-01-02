# Servidor tModLoader com 3D Terraria no Windows. Use o iniciar-3d.bat.
# Os parâmetros são opcionais (úteis para atalhos ou quando a detecção automática falhar).
param(
    [string]$PastaTml,
    [string]$PastaSaves,
    [string]$Mundo,
    [ValidateSet('', 'steam', 'ip')][string]$Modo = '',
    [ValidateSet('friends', 'private')][string]$Lobby = 'friends',
    [switch]$SemBackup,
    [switch]$Direto,
    [switch]$SemChecarMods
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
    $linhas = [IO.File]::ReadAllLines($caminho, [Text.Encoding]::UTF8)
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

function Limpar-ValorConfig($texto) {
    if ($null -eq $texto) { return '' }
    return ([string]$texto -replace '[\r\n]+', '').Trim()
}

function Nova-Senha {
    # Sem caracteres ambíguos (0, O, 1, l, I) para ficar fácil de digitar (10 chars CSPRNG).
    $alfabeto = 'abcdefghjkmnpqrstuvwxyz23456789'
    $chars = New-Object char[] 10
    $bytes = New-Object byte[] 10
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    } finally {
        $rng.Dispose()
    }
    for ($i = 0; $i -lt 10; $i++) {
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

function Eh-Mundo3D($pasta, $item) {
    return (Test-Path -LiteralPath (Join-Path $pasta ($item.BaseName + '.terravoxel')))
}

function Ler-WorkshopInstalados($caminhoAcf) {
    $instalados = @{}
    if (-not (Test-Path -LiteralPath $caminhoAcf)) { return $instalados }
    $linhas = [IO.File]::ReadAllLines($caminhoAcf, [Text.Encoding]::UTF8)
    $noBloco = $false
    $profundidade = 0
    $idAtual = ''
    foreach ($linha in $linhas) {
        $t = $linha.Trim()
        if (-not $noBloco) {
            if ($t -eq '"WorkshopItemsInstalled"') {
                $noBloco = $true
            }
            continue
        }
        if ($t -eq '{') {
            $profundidade++
            continue
        }
        if ($t -eq '}') {
            $profundidade--
            if ($profundidade -eq 1) {
                $idAtual = ''
            } elseif ($profundidade -le 0) {
                break
            }
            continue
        }
        if ($profundidade -eq 1 -and $t -match '^"(\d+)"$') {
            $idAtual = $Matches[1]
        } elseif ($profundidade -eq 2 -and $idAtual -and $t -match '^"timeupdated"\s+"(\d+)"$') {
            $instalados[$idAtual] = [long]$Matches[1]
        }
    }
    return $instalados
}

function Formatar-Epoch($ts) {
    return ([datetime]'1970-01-01Z').AddSeconds([double]$ts).ToLocalTime().ToString('dd/MM/yyyy HH:mm')
}

function Checar-AtualizacoesWorkshop($pastaTmlAlvo, $listaModsAtivos) {
    $pastaCommon = Split-Path -Parent $pastaTmlAlvo
    if (-not $pastaCommon) { return }
    $pastaSteamapps = Split-Path -Parent $pastaCommon
    if (-not $pastaSteamapps) { return }
    $caminhoAcf = Join-Path $pastaSteamapps 'workshop\appworkshop_1281930.acf'
    if (-not (Test-Path -LiteralPath $caminhoAcf)) { return }

    $instalados = Ler-WorkshopInstalados $caminhoAcf
    $idsChecar = @('3856027527') # 3D Terraria
    if (($listaModsAtivos -contains 'SteamAchievementFix') -or $instalados.ContainsKey('3021379176')) {
        $idsChecar += '3021379176' # Steam Achievement Fix
    }

    $body = @{ itemcount = $idsChecar.Count }
    for ($i = 0; $i -lt $idsChecar.Count; $i++) {
        $body["publishedfileids[$i]"] = $idsChecar[$i]
    }

    $detalhes = $null
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $resp = Invoke-RestMethod -Method Post -Uri 'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/' -Body $body -TimeoutSec 5 -ErrorAction Stop
        if ($resp -and $resp.response -and $resp.response.publishedfiledetails) {
            $detalhes = @($resp.response.publishedfiledetails)
        }
    } catch {
        Write-Host 'Aviso: não foi possível verificar atualizações na Oficina Steam agora (continuando).' -ForegroundColor Gray
        return
    }
    if (-not $detalhes) { return }

    $nomesConhecidos = @{
        '3856027527' = '3D Terraria'
        '3021379176' = 'Steam Achievement Fix'
    }
    $desatualizados = @()
    $conferidos = @()
    foreach ($item in $detalhes) {
        if (-not $item -or $item.result -ne 1) { continue }
        $id = [string]$item.publishedfileid
        if (-not $instalados.ContainsKey($id) -or -not $nomesConhecidos.ContainsKey($id)) { continue }
        $titulo = $nomesConhecidos[$id]
        $remoto = [long]$item.time_updated
        $local = [long]$instalados[$id]
        $conferidos += $titulo
        if ($local -lt $remoto) {
            $desatualizados += ("  - {0} (instalado: {1} | Oficina: {2})" -f $titulo, (Formatar-Epoch $local), (Formatar-Epoch $remoto))
            if ($id -eq '3856027527') {
                $desatualizados += '    Changelog: https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527'
            }
        }
    }

    if ($desatualizados.Count -gt 0) {
        Write-Warning "Atualização disponível na Oficina Steam (todos no multiplayer precisam da mesma versão):"
        foreach ($linhaAviso in $desatualizados) {
            Write-Host $linhaAviso -ForegroundColor Yellow
        }
        $escolha = Read-Host 'a = abrir Downloads da Steam e sair | s = iniciar mesmo assim | n = sair'
        $escolha = if ($escolha) { $escolha.Trim().ToLowerInvariant() } else { 'n' }
        if ($escolha -eq 'a') {
            try { Start-Process 'steam://open/downloads' } catch {}
            exit 0
        }
        if ($escolha -ne 's') { exit 1 }
    } elseif ($conferidos.Count -gt 0) {
        Write-Host ("[OK] Mods da Oficina atualizados: {0}" -f ($conferidos -join ', ')) -ForegroundColor Green
    }
}

function Checar-Controles3D($pastaSavesAlvo) {
    $arqPerfis = Join-Path $pastaSavesAlvo 'input profiles.json'
    $controles = @(
        @{ Nome = 'Free Cursor'; Chaves = @('TerraVoxel/ToggleCursor', 'TerraVoxel: ToggleCursor', 'TerraVoxel: Free Cursor') },
        @{ Nome = 'Crouch'; Chaves = @('TerraVoxel/Crouch', 'TerraVoxel: Crouch') },
        @{ Nome = 'Third Person Camera'; Chaves = @('TerraVoxel/ThirdPerson', 'TerraVoxel: ThirdPerson', 'TerraVoxel: Third Person Camera') },
        @{ Nome = '3D Settings'; Chaves = @('TerraVoxel/OpenSettings', 'TerraVoxel: OpenSettings', 'TerraVoxel: 3D Settings') }
    )
    $faltando = @()

    if (-not (Test-Path -LiteralPath $arqPerfis)) {
        $faltando = @($controles | ForEach-Object { $_.Nome })
    } else {
        try {
            $json = Get-Content -LiteralPath $arqPerfis -Raw -Encoding UTF8 | ConvertFrom-Json
            $nomePerfil = 'Custom'
            if ($json -and $json.PSObject.Properties['Selected Profile'] -and $json.PSObject.Properties['Selected Profile'].Value) {
                $nomePerfil = [string]$json.PSObject.Properties['Selected Profile'].Value
            }
            $perfilProp = if ($json) { $json.PSObject.Properties[$nomePerfil] } else { $null }
            if (-not $perfilProp -and $json -and $nomePerfil -ne 'Custom') {
                $perfilProp = $json.PSObject.Properties['Custom']
            }
            $perfil = if ($perfilProp) { $perfilProp.Value } else { $null }
            $secoes = @()
            if ($perfil) {
                foreach ($nomeSecao in @('Mouse And Keyboard', 'Gamepad')) {
                    $secProp = $perfil.PSObject.Properties[$nomeSecao]
                    if ($secProp -and $secProp.Value) { $secoes += $secProp.Value }
                }
            }
            foreach ($ctrl in $controles) {
                $configurado = $false
                foreach ($sec in $secoes) {
                    foreach ($chave in $ctrl.Chaves) {
                        $prop = $sec.PSObject.Properties[$chave]
                        if ($prop -and $prop.Value) {
                            $teclas = @($prop.Value | Where-Object { $_ -and ([string]$_).Trim() -ne '' -and ([string]$_).Trim() -ne 'None' })
                            if ($teclas.Count -gt 0) {
                                $configurado = $true
                                break
                            }
                        }
                    }
                    if ($configurado) { break }
                }
                if (-not $configurado) { $faltando += $ctrl.Nome }
            }
        } catch {
            # Não bloqueia o servidor se input profiles.json estiver corrompido ou ilegível.
            return
        }
    }

    if ($faltando.Count -gt 0) {
        Write-Host ("Aviso: controles do 3D Terraria ainda sem tecla definida: {0}." -f ($faltando -join ', ')) -ForegroundColor Yellow
        Write-Host '  No tModLoader, abra Settings > Controls e clique em Default (ou defina manualmente).' -ForegroundColor Gray
    }
}

function Selecionar-Mundo($listaMundos, $pasta, $nomePreferido) {
    $padraoIdx = 1
    Write-Host "`nMundos:"
    for ($i = 0; $i -lt $listaMundos.Count; $i++) {
        $tipo = if (Eh-Mundo3D $pasta $listaMundos[$i]) { '3D' } else { 'sem dados 3D' }
        if ($nomePreferido -and $listaMundos[$i].BaseName -eq $nomePreferido) { $padraoIdx = $i + 1 }
        $marca = if ($nomePreferido -and $listaMundos[$i].BaseName -eq $nomePreferido) { ' [último]' } else { '' }
        Write-Host ("  {0}. {1} ({2}){3}" -f ($i + 1), $listaMundos[$i].BaseName, $tipo, $marca)
    }
    if ($listaMundos.Count -eq 1) { return $listaMundos[0] }
    $n = $padraoIdx
    $entrada = Read-Host ("Número do mundo [Enter = {0}: {1}]" -f $padraoIdx, $listaMundos[$padraoIdx - 1].BaseName)
    if ($entrada -and $entrada.Trim() -ne '') {
        if (-not [int]::TryParse($entrada.Trim(), [ref]$n) -or $n -lt 1 -or $n -gt $listaMundos.Count) { Parar 'Número inválido.' }
    }
    return $listaMundos[$n - 1]
}

function Selecionar-Modo($modoPadrao) {
    $padraoOp = if ($modoPadrao -eq 'ip') { '2' } else { '1' }
    $rotuloPadrao = if ($padraoOp -eq '1') { 'Steam' } else { 'IP' }
    Write-Host "`nComo seus amigos vão entrar?"
    Write-Host '  1. Pela Steam (recomendado; não precisa abrir porta no roteador)'
    Write-Host '  2. Por IP (mesma rede, Tailscale ou porta aberta)'
    $resp = Read-Host "Escolha 1 ou 2 [Enter = $padraoOp ($rotuloPadrao)]"
    if (-not $resp -or $resp.Trim() -eq '') { $resp = $padraoOp }
    if ($resp.Trim() -eq '1') { return 'steam' }
    if ($resp.Trim() -eq '2') { return 'ip' }
    Parar 'Opção inválida. Escolha 1 ou 2.'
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
} else {
    Checar-Controles3D $PastaSaves
}
if ($modsAtivos -contains 'SteamAchievementFix') {
    Write-Host 'Steam Achievement Fix detectado: todos os jogadores também devem ativá-lo.' -ForegroundColor Gray
}
if (-not $SemChecarMods) {
    Checar-AtualizacoesWorkshop $PastaTml $modsAtivos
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

# Porta e limite de jogadores para validação e resumo
$porta = 7777
if ($cfg.Contains('port')) {
    $portaTmp = 0
    if ([int]::TryParse($cfg['port'], [ref]$portaTmp) -and $portaTmp -ge 1 -and $portaTmp -le 65535) {
        $porta = $portaTmp
    } else {
        Write-Warning "Porta inválida em configuração ('$($cfg['port'])'); usando padrão 7777."
        $cfg['port'] = '7777'
    }
}
if ($cfg.Contains('secure') -and $cfg['secure'] -eq '0') {
    Write-Warning 'Aviso de segurança: secure=0 desativa a proteção anti-cheat do servidor.'
}
$maxPlayers = if ($cfg.Contains('maxplayers') -and $cfg['maxplayers']) { $cfg['maxplayers'] } else { '8' }

if (Testar-PortaOcupada $porta) {
    Write-Warning "A porta TCP $porta já está em uso (talvez outro servidor do Terraria ainda esteja aberto)."
    if ((Read-Host 'Continuar mesmo assim? (s/n)') -ne 's') { exit 1 }
}

# Carrega preferências locais da última execução
$arqPrefs = Join-Path $PSScriptRoot 'preferencias.json'
$temPrefs = $false
$prefMundo = ''
$prefModo = 'steam'
if (Test-Path -LiteralPath $arqPrefs) {
    try {
        $prefs = Get-Content -LiteralPath $arqPrefs -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($prefs.mundo) { $prefMundo = [string]$prefs.mundo; $temPrefs = $true }
        if ($prefs.modo -in @('steam', 'ip')) { $prefModo = [string]$prefs.modo }
    } catch {
        # Preferências inválidas: segue com padrão.
    }
}

# Lista mundos com mundos 3D primeiro, depois mais recentes
$todosMundos = @(Get-ChildItem -LiteralPath $pastaMundos -Filter *.wld -ErrorAction SilentlyContinue)
if (-not $todosMundos) { Parar 'Nenhum mundo encontrado. No tModLoader, crie um mundo com o tamanho "3D World", entre nele uma vez, saia e tente de novo.' }
$mundos = @($todosMundos | Sort-Object @{ Expression = { if (Eh-Mundo3D $pastaMundos $_) { 0 } else { 1 } } }, @{ Expression = { $_.LastWriteTime }; Descending = $true })

# Resolve mundo e modo padrão
$arqMundo = $null
if ($Mundo) {
    $arqMundo = $mundos | Where-Object { $_.BaseName -eq $Mundo } | Select-Object -First 1
    if (-not $arqMundo) { Parar "Mundo '$Mundo' não encontrado em $pastaMundos." }
} elseif ($prefMundo) {
    $arqMundo = $mundos | Where-Object { $_.BaseName -eq $prefMundo } | Select-Object -First 1
}
if (-not $arqMundo) { $arqMundo = $mundos[0] }

$modoEscolhido = if ($Modo) { $Modo } else { $prefModo }

# Fluxo de 1 Enter (ou seleção inicial na primeira vez com vários mundos)
if (-not $Direto -and -not $Mundo -and -not $Modo) {
    if ($temPrefs -or $mundos.Count -eq 1) {
        while ($true) {
            $tipoAtual = if (Eh-Mundo3D $pastaMundos $arqMundo) { '3D' } else { 'sem dados 3D' }
            $rotuloModo = if ($modoEscolhido -eq 'steam') { 'Steam' } else { 'IP' }
            Write-Host ("`nMundo: {0} ({1}) | Modo: {2} | Porta: {3} | Jogadores: {4}" -f $arqMundo.BaseName, $tipoAtual, $rotuloModo, $porta, $maxPlayers) -ForegroundColor Cyan
            $acao = Read-Host 'Pressione Enter para iniciar (m = trocar mundo, c = trocar modo)'
            if (-not $acao -or $acao.Trim() -eq '') { break }
            $cmd = $acao.Trim().ToLowerInvariant()
            if ($cmd -eq 'm') {
                $arqMundo = Selecionar-Mundo $mundos $pastaMundos $arqMundo.BaseName
            } elseif ($cmd -eq 'c') {
                $modoEscolhido = Selecionar-Modo $modoEscolhido
            } else {
                Write-Host 'Opção inválida. Use Enter, m ou c.' -ForegroundColor Yellow
            }
        }
    } else {
        $arqMundo = Selecionar-Mundo $mundos $pastaMundos $prefMundo
        $modoEscolhido = Selecionar-Modo $prefModo
    }
}

$nome = $arqMundo.BaseName
if (-not (Eh-Mundo3D $pastaMundos $arqMundo)) {
    Write-Warning "O mundo '$nome' não tem a pasta $nome.terravoxel e deve abrir em 2D. Mundos 3D são criados no jogo, com o tamanho 3D World."
    if ((Read-Host 'Continuar mesmo assim? (s/n)') -ne 's') { exit 1 }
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

# UPnP automático: desliga no modo Steam (evita atraso/prompt de firewall) e liga no modo IP
if (-not $cfg.Contains('upnp')) {
    $cfg['upnp'] = if ($modoEscolhido -eq 'steam') { '0' } else { '1' }
}

# Resolve senha sem alterar configuracao.txt (automática apenas no modo IP; no modo Steam só se definida localmente)
$arqSenha = Join-Path $PSScriptRoot 'senha.txt'
$senha = ''
if ($cfg.Contains('password') -and $cfg['password']) {
    $senha = Limpar-ValorConfig $cfg['password']
} elseif ($modoEscolhido -eq 'ip') {
    if (Test-Path -LiteralPath $arqSenha) {
        $lida = Limpar-ValorConfig ([IO.File]::ReadAllText($arqSenha, [Text.Encoding]::UTF8))
        if ($lida) { $senha = $lida }
    }
    if (-not $senha) {
        $senha = Nova-Senha
        [IO.File]::WriteAllText($arqSenha, $senha, $Utf8NoBom)
        Write-Host 'Nova senha criada e salva em senha.txt.' -ForegroundColor Gray
    }
}
$cfg['password'] = $senha

# Backup rápido do mundo (Fastest acelera bastante com a pasta .terravoxel)
if (-not $SemBackup) {
    $backups = Join-Path $PSScriptRoot 'backups'
    New-Item -ItemType Directory -Force -Path $backups | Out-Null
    $itens = @(Get-ChildItem -LiteralPath $pastaMundos | Where-Object { $_.Name -in "$nome.wld", "$nome.twld", "$nome.terravoxel" } | ForEach-Object { $_.FullName })
    $destino = Join-Path $backups ("$nome-{0:yyyyMMdd-HHmmss}.zip" -f (Get-Date))
    Compress-Archive -LiteralPath $itens -DestinationPath $destino -CompressionLevel Fastest
    Get-ChildItem -LiteralPath $backups -Filter *.zip | Where-Object { $_.Name.StartsWith("$nome-") } |
        Sort-Object Name -Descending | Select-Object -Skip $Manter | Remove-Item
    Write-Host "`nBackup criado: $destino" -ForegroundColor Gray
}

# Gera serverconfig-3d.txt na pasta do tModLoader (nome sem espaços)
$linhasFinal = @()
foreach ($chave in $cfg.Keys) {
    $chaveLimpa = Limpar-ValorConfig $chave
    if (-not $chaveLimpa -or $chaveLimpa.Contains('=')) { continue }
    $valorLimpo = Limpar-ValorConfig $cfg[$chave]
    $linhasFinal += "$chaveLimpa=$valorLimpo"
}
$linhasFinal += "world=$(Limpar-ValorConfig $arqMundo.FullName)"
$conteudoFinal = ($linhasFinal -join "`r`n") + "`r`n"
[IO.File]::WriteAllText((Join-Path $PastaTml 'serverconfig-3d.txt'), $conteudoFinal, $Utf8NoBom)

# Convite pronto para colar
if ($modoEscolhido -eq 'steam') {
    $opcoes = @('-steam', '-lobby', $Lobby)
    $convite = "$nome (3D Terraria) ON! Entre pela Steam: clique direito no meu nome > Entrar no jogo"
    if ($senha) { $convite += " | Senha: $senha" }
} else {
    $opcoes = @('-nosteam')
    $ipConvite = Obter-IpConvite
    $convite = "$nome (3D Terraria) ON! IP: $ipConvite | Porta: $porta | Senha: $senha"
    Write-Warning "Modo IP expõe a porta TCP $porta. Compartilhe o IP apenas com amigos de confiança (ou prefira o modo Steam / Tailscale)."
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
Push-Location -LiteralPath $PastaTml
try {
    & (Join-Path $PastaTml $iniciar) @opcoes -config serverconfig-3d.txt
} finally {
    Pop-Location
}
