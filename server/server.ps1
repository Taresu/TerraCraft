# Servidor tModLoader com 3D Terraria no Windows. Use o start-server.bat.
# Os parâmetros são opcionais (úteis para atalhos ou quando a detecção automática falhar).
param(
    [string]$PastaTml,
    [string]$PastaSaves,
    [string]$Mundo,
    [ValidateSet('', 'steam', 'ip')][string]$Modo = '',
    [ValidateSet('friends', 'private')][string]$Lobby = 'friends',
    [switch]$SemBackup,
    [switch]$Direto,
    [switch]$SemChecarMods,
    [switch]$NoDashboard,
    [switch]$NoBrowser,
    [switch]$AbrirNavegador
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
        # Tailscale usa 100.64.0.0/10 (100.64.x.x a 100.127.x.x).
        $tailscale = $ips | Where-Object { $_.IPAddress -match '^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.' } | Select-Object -First 1
        if ($tailscale) { return $tailscale.IPAddress }
        # Prefere a placa que tem rota para a internet (evita Hyper-V, WSL e VirtualBox).
        $rotas = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric)
        foreach ($rota in $rotas) {
            $comRota = $ips | Where-Object { $_.InterfaceIndex -eq $rota.InterfaceIndex } | Select-Object -First 1
            if ($comRota) { return $comRota.IPAddress }
        }
        $lan = $ips | Select-Object -First 1
        if ($lan) { return $lan.IPAddress }
    } catch {
        # Ignora se Get-NetIPAddress não estiver disponível.
    }
    return '<seu-ip>'
}

function Eh-IpPrivado($ip) {
    return ([string]$ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)')
}

function Eh-Mundo3D($pasta, $item) {
    return (Test-Path -LiteralPath (Join-Path $pasta ($item.BaseName + '.terravoxel')))
}

function Invoke-WorldBackup($pastaMundosAlvo, $nomeMundo, $pastaBackups, $manterCopias) {
    New-Item -ItemType Directory -Force -Path $pastaBackups | Out-Null
    $itens = @(Get-ChildItem -LiteralPath $pastaMundosAlvo | Where-Object { $_.Name -in "$nomeMundo.wld", "$nomeMundo.twld", "$nomeMundo.terravoxel" } | ForEach-Object { $_.FullName })
    # Compress-Archive não aceita arquivos de 2 GB ou mais.
    $grande = Get-ChildItem -LiteralPath $itens -Recurse -File | Where-Object { $_.Length -ge 2GB } | Select-Object -First 1
    if ($grande) { throw "O arquivo $($grande.Name) passa de 2 GB e não cabe no backup automático. Copie a pasta Worlds manualmente." }
    $destino = Join-Path $pastaBackups ("{0}-{1:yyyyMMdd-HHmmss}.zip" -f $nomeMundo, (Get-Date))
    Compress-Archive -LiteralPath $itens -DestinationPath $destino -CompressionLevel Fastest
    # Exige a data logo após o nome: o mundo "Terra" não pode apagar backups de "Terra-Amigos" (nem o contrário).
    $padrao = '^' + [regex]::Escape($nomeMundo) + '-\d{8}-\d{6}\.zip$'
    Get-ChildItem -LiteralPath $pastaBackups -Filter *.zip | Where-Object { $_.Name -match $padrao } |
        Sort-Object Name -Descending | Select-Object -Skip $manterCopias | Remove-Item
    return $destino
}

function Obter-AssinaturaMundo($pastaMundosAlvo, $nomeMundo) {
    # Muda sempre que algum arquivo do mundo é criado, regravado ou apagado.
    $total = [long]0; $quantidade = 0; $maisNovo = [long]0
    $itens = @(Get-ChildItem -LiteralPath $pastaMundosAlvo -ErrorAction SilentlyContinue | Where-Object { $_.Name -in "$nomeMundo.wld", "$nomeMundo.twld", "$nomeMundo.terravoxel" })
    foreach ($item in $itens) {
        $arquivos = if ($item.PSIsContainer) { @(Get-ChildItem -LiteralPath $item.FullName -Recurse -File -ErrorAction SilentlyContinue) } else { @($item) }
        foreach ($arq in $arquivos) {
            $quantidade++
            $total += [long]$arq.Length
            if ($arq.LastWriteTimeUtc.Ticks -gt $maisNovo) { $maisNovo = $arq.LastWriteTimeUtc.Ticks }
        }
    }
    return "$quantidade|$total|$maisNovo"
}

function Testar-MundoSalvo($pendente, $assinatura, $agora) {
    # Pronto quando o mundo mudou depois do comando save e ficou 3 s sem mudar.
    # Sem nenhuma mudança, espera 15 s (mundo já salvo). Limite total: 120 s.
    if ($assinatura -ne $pendente.Ultima) {
        $pendente.Ultima = $assinatura
        $pendente.UltimaMudanca = $agora
        $pendente.Mudou = $true
    }
    $espera = ($agora - $pendente.Inicio).TotalSeconds
    if ($espera -ge 120) { return $true }
    $parado = ($agora - $pendente.UltimaMudanca).TotalSeconds
    return (($pendente.Mudou -and $parado -ge 3) -or ((-not $pendente.Mudou) -and $espera -ge 15))
}

function Ler-WorkshopInstalados($caminhoAcf) {
    $instalados = @{}
    if (-not (Test-Path -LiteralPath $caminhoAcf)) { return $instalados }
    $linhas = [IO.File]::ReadAllLines($caminhoAcf, [Text.Encoding]::UTF8)
    $needsUpdate = '0'
    $needsDownload = '0'
    $lastFullCheck = [long]0
    $detalhes = @{}
    $secao = ''
    $profundidade = 0
    $idAtual = ''
    foreach ($linha in $linhas) {
        $t = $linha.Trim()
        if ($t -eq '{') {
            $profundidade++
            continue
        }
        if ($t -eq '}') {
            $profundidade--
            if ($profundidade -le 2) {
                $idAtual = ''
            }
            if ($profundidade -le 1) {
                $secao = ''
            }
            continue
        }
        if ($profundidade -eq 1) {
            if ($t -eq '"WorkshopItemsInstalled"') {
                $secao = 'installed'
            } elseif ($t -eq '"WorkshopItemDetails"') {
                $secao = 'details'
            } elseif ($t -match '^"NeedsUpdate"\s+"(\d+)"$') {
                $needsUpdate = $Matches[1]
            } elseif ($t -match '^"NeedsDownload"\s+"(\d+)"$') {
                $needsDownload = $Matches[1]
            } elseif ($t -match '^"TimeLastFullCheck"\s+"(\d+)"$') {
                $lastFullCheck = [long]$Matches[1]
            }
        } elseif ($profundidade -eq 2 -and $secao -and $t -match '^"(\d+)"$') {
            $idAtual = $Matches[1]
            if ($secao -eq 'installed' -and -not $instalados.ContainsKey($idAtual)) {
                $instalados[$idAtual] = @{
                    TimeUpdated       = [long]0
                    Manifest          = ''
                    LatestTimeUpdated = [long]0
                    LatestManifest    = ''
                    NeedsUpdate       = '0'
                    NeedsDownload     = '0'
                    TimeLastFullCheck = [long]0
                }
            } elseif ($secao -eq 'details' -and -not $detalhes.ContainsKey($idAtual)) {
                $detalhes[$idAtual] = @{
                    LatestTimeUpdated = [long]0
                    LatestManifest    = ''
                }
            }
        } elseif ($profundidade -eq 3 -and $idAtual) {
            if ($secao -eq 'installed') {
                if ($t -match '^"timeupdated"\s+"(\d+)"$') {
                    $instalados[$idAtual].TimeUpdated = [long]$Matches[1]
                } elseif ($t -match '^"manifest"\s+"(\d+)"$') {
                    $instalados[$idAtual].Manifest = $Matches[1]
                }
            } elseif ($secao -eq 'details') {
                if ($t -match '^"latest_timeupdated"\s+"(\d+)"$') {
                    $detalhes[$idAtual].LatestTimeUpdated = [long]$Matches[1]
                } elseif ($t -match '^"latest_manifest"\s+"(\d+)"$') {
                    $detalhes[$idAtual].LatestManifest = $Matches[1]
                }
            }
        }
    }
    foreach ($id in @($instalados.Keys)) {
        $instalados[$id].NeedsUpdate = $needsUpdate
        $instalados[$id].NeedsDownload = $needsDownload
        $instalados[$id].TimeLastFullCheck = $lastFullCheck
        if ($detalhes.ContainsKey($id)) {
            $instalados[$id].LatestTimeUpdated = [long]$detalhes[$id].LatestTimeUpdated
            $instalados[$id].LatestManifest = [string]$detalhes[$id].LatestManifest
        }
    }
    return $instalados
}

function Formatar-Epoch($ts) {
    return (New-Object DateTime 1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc)).AddSeconds([double]$ts).ToLocalTime().ToString('dd/MM/yyyy HH:mm')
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
    if (($listaModsAtivos -contains 'FixedAchievements') -or ($listaModsAtivos -contains 'SteamAchievementFix') -or $instalados.ContainsKey('3021379176')) {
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
        $remotoManifest = if ($item.hcontent_file) { [string]$item.hcontent_file } else { '' }
        $localInfo = $instalados[$id]
        $local = [long]$localInfo.TimeUpdated
        $localManifest = [string]$localInfo.Manifest
        $conferidos += $titulo
        $latestLocalTs = [long]$localInfo.LatestTimeUpdated
        $latestLocalManifest = [string]$localInfo.LatestManifest
        $lastFullCheck = [long]$localInfo.TimeLastFullCheck
        $steamNeedsUpdate = ($localInfo.NeedsUpdate -eq '1') -or ($localInfo.NeedsDownload -eq '1')
        $steamDizDesatualizado = ($latestLocalManifest -and $localManifest -and ($latestLocalManifest -ne $localManifest)) -or ($latestLocalTs -gt $local)
        $steamConfirmouAtualizado = (-not $steamNeedsUpdate) -and (-not $steamDizDesatualizado) -and ($lastFullCheck -ge $remoto) -and $latestLocalManifest -and ($latestLocalManifest -eq $localManifest)
        if ($steamDizDesatualizado) {
            $estaDesatualizado = $true
        } elseif ($steamConfirmouAtualizado) {
            $estaDesatualizado = $false
        } elseif ($localManifest -and $remotoManifest) {
            $estaDesatualizado = ($localManifest -ne $remotoManifest) -and ($local -lt $remoto)
        } else {
            $estaDesatualizado = ($local -lt $remoto)
        }
        if ($estaDesatualizado) {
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
        Write-Host '  Dica: se não aparecer nada em Downloads da Steam, feche o tModLoader/servidor (ou reinicie a Steam) para forçar a checagem da Oficina.' -ForegroundColor Gray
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
if (($modsAtivos -contains 'FixedAchievements') -or ($modsAtivos -contains 'SteamAchievementFix')) {
    Write-Host 'Steam Achievement Fix (FixedAchievements) detectado: todos os jogadores também devem ativá-lo.' -ForegroundColor Gray
}
if (-not $SemChecarMods) {
    Checar-AtualizacoesWorkshop $PastaTml $modsAtivos
}

# Mescla config.txt (Git) + config.local.txt (local, opcional)
$cfgBase = Join-Path $PSScriptRoot 'config.txt'
$cfgLocal = Join-Path $PSScriptRoot 'config.local.txt'
$cfg = Ler-Config $cfgBase
if (Test-Path -LiteralPath $cfgLocal) {
    Write-Host 'Aplicando ajustes locais de config.local.txt.' -ForegroundColor Gray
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
$arqPrefs = Join-Path $PSScriptRoot 'preferences.json'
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

# Resolve senha sem alterar config.txt (automática apenas no modo IP; no modo Steam só se definida localmente)
$arqSenha = Join-Path $PSScriptRoot 'password.txt'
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
        Write-Host 'Nova senha criada e salva em password.txt.' -ForegroundColor Gray
    }
}
$cfg['password'] = $senha

# Backup rápido do mundo (Fastest acelera bastante com a pasta .terravoxel)
$backups = Join-Path $PSScriptRoot 'backups'
if (-not $SemBackup) {
    try {
        $destino = Invoke-WorldBackup $pastaMundos $nome $backups $Manter
    } catch {
        Parar "Não foi possível fazer o backup: $($_.Exception.Message)`nPara ligar mesmo assim, sem backup, use: start-server.bat -SemBackup"
    }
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
    if (Eh-IpPrivado $ipConvite) {
        Write-Warning "O IP $ipConvite só funciona para quem está na mesma rede. Para amigos de fora, use o modo Steam, o Tailscale ou o seu IP público com a porta aberta no roteador."
    }
    Write-Warning "Modo IP expõe a porta TCP $porta. Compartilhe o IP apenas com amigos de confiança (ou prefira o modo Steam / Tailscale)."
}

Write-Host "`n$convite" -ForegroundColor Green
try {
    Set-Clipboard -Value $convite -ErrorAction Stop
    Write-Host 'Convite copiado para a área de transferência (Ctrl+V no Discord/WhatsApp).' -ForegroundColor Cyan
} catch {
    # Sem clipboard disponível no ambiente.
}

$iniciar = if ($env:OS -eq 'Windows_NT') { 'start-tModLoaderServer.bat' } else { 'start-tModLoaderServer.sh' }
$dashScript = Join-Path $PSScriptRoot 'dashboard.ps1'

if ($NoDashboard -or -not (Test-Path -LiteralPath $dashScript)) {
    Write-Host 'Para desligar salvando o mundo, digite: exit (sem o painel, Ctrl+C e o X podem fechar sem salvar)' -ForegroundColor Yellow
    Push-Location -LiteralPath $PastaTml
    try {
        & (Join-Path $PastaTml $iniciar) @opcoes -config serverconfig-3d.txt
    } finally {
        Pop-Location
    }
} else {
    Write-Host 'Para desligar salvando o mundo, digite: exit (ou aperte Ctrl+C)' -ForegroundColor Yellow
    . $dashScript
    if ($env:OS -eq 'Windows_NT' -and -not ('TerraCraftCloseGuard' -as [type])) {
        try {
            Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class TerraCraftCloseGuard
{
    private delegate bool HandlerRoutine(uint ctrlType);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool SetConsoleCtrlHandler(HandlerRoutine handler, bool add);

    private static HandlerRoutine _handler;
    private static Process _proc;
    private static int _triggered;

    public static void Arm(Process proc)
    {
        _proc = proc;
        Interlocked.Exchange(ref _triggered, 0);
        if (_handler == null)
        {
            _handler = new HandlerRoutine(OnCtrl);
            SetConsoleCtrlHandler(_handler, true);
        }
    }

    public static void Disarm()
    {
        _proc = null;
        if (_handler != null)
        {
            SetConsoleCtrlHandler(_handler, false);
            _handler = null;
        }
    }

    private static bool OnCtrl(uint ctrlType)
    {
        // 2 = CTRL_CLOSE_EVENT, 5 = CTRL_LOGOFF_EVENT, 6 = CTRL_SHUTDOWN_EVENT
        if (ctrlType != 2 && ctrlType != 5 && ctrlType != 6)
        {
            return false;
        }
        if (Interlocked.Exchange(ref _triggered, 1) != 0)
        {
            return true;
        }
        Process p = _proc;
        if (p == null)
        {
            return false;
        }
        try
        {
            if (!p.HasExited)
            {
                byte[] bytes = new UTF8Encoding(false).GetBytes("exit\r\n");
                p.StandardInput.BaseStream.Write(bytes, 0, bytes.Length);
                p.StandardInput.BaseStream.Flush();
                p.WaitForExit(4500);
            }
        }
        catch
        {
        }
        return true;
    }
}
'@
        } catch {
            # Continue without native close handler if Add-Type is blocked.
        }
    }

    function Send-ServerStdin($Process, [string]$Text) {
        if ($null -eq $Process) { return }
        try {
            if ($Process.HasExited) { return }
            $bytes = $Utf8NoBom.GetBytes($Text + "`r`n")
            $Process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
            $Process.StandardInput.BaseStream.Flush()
        } catch {
            # Process may have closed stdin between the HasExited check and Write.
        }
    }

    function Fazer-BackupPainel($handle) {
        try {
            $bkpZip = Invoke-WorldBackup $pastaMundos $nome $backups $Manter
            $msgBkp = "[Painel] Backup criado: $(Split-Path -Leaf $bkpZip)"
            Write-Host $msgBkp -ForegroundColor Green
            Add-DashboardLog $handle.State $msgBkp 'ready'
        } catch {
            $msgErr = "[Painel] Backup falhou: $($_.Exception.Message)"
            Write-Host $msgErr -ForegroundColor Red
            Add-DashboardLog $handle.State $msgErr 'error'
        }
    }

    $logsDir = Join-Path $PSScriptRoot 'logs'
    New-Item -ItemType Directory -Force -Path $logsDir | Out-Null
    $logPath = Join-Path $logsDir ("server-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
    Get-ChildItem -LiteralPath $logsDir -Filter 'server-*.log' -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -Skip $Manter | Remove-Item -Force -ErrorAction SilentlyContinue

    $dashPort = Get-FreeLocalPort 7778 20
    $dashHandle = $null
    if ($dashPort -gt 0) {
        $dashToken = New-DashboardToken
        $logoPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'assets\terracraft-logo.png'
        $htmlPath = Join-Path $PSScriptRoot 'dashboard.html'
        $dashState = New-DashboardState $nome $modoEscolhido $porta $maxPlayers $backups $logPath $dashToken $logoPath $htmlPath
        try {
            $dashHandle = Start-DashboardServer $dashState $dashPort
            Write-Host ("Dashboard local: {0}" -f $dashHandle.Url) -ForegroundColor Cyan
            Add-DashboardLog $dashState "Painel iniciado em http://127.0.0.1:$dashPort/" 'ready'
        } catch {
            Write-Warning ("Não foi possível iniciar o dashboard local: {0}" -f $_.Exception.Message)
            $dashHandle = $null
        }
    } else {
        Write-Warning 'Nenhuma porta livre encontrada entre 7778 e 7797 para o dashboard local.'
    }

    $launchSpec = Get-ServerLaunchSpec $PastaTml $opcoes ($env:OS -eq 'Windows_NT')
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $launchSpec.FileName
    $psi.Arguments = $launchSpec.Arguments
    $psi.WorkingDirectory = $PastaTml
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    $psi.CreateNoWindow = $true
    foreach ($envKey in $launchSpec.Env.Keys) {
        $psi.EnvironmentVariables[$envKey] = [string]$launchSpec.Env[$envKey]
    }

    $proc = New-Object Diagnostics.Process
    $proc.StartInfo = $psi
    $consoleBuf = ''
    $pendingBackup = $null
    $serverExitCode = 0
    $dashReadyShown = $false
    $stoppingSent = $false
    $prevTreatCtrlC = $null
    $outTask = $null
    $errTask = $null

    Push-Location -LiteralPath $PastaTml
    try {
        [void]$proc.Start()
        if ($env:OS -eq 'Windows_NT' -and ('TerraCraftCloseGuard' -as [type])) {
            [TerraCraftCloseGuard]::Arm($proc)
        }
        try {
            $prevTreatCtrlC = [Console]::TreatControlCAsInput
            [Console]::TreatControlCAsInput = $true
        } catch {}
        $outTask = $proc.StandardOutput.ReadLineAsync()
        $errTask = $proc.StandardError.ReadLineAsync()

        while (-not $proc.HasExited) {
            $didWork = $false

            if ($outTask -and $outTask.IsCompleted) {
                $line = $outTask.Result
                if ($null -ne $line) {
                    Write-Host $line
                    if ($dashHandle) {
                        Add-DashboardLog $dashHandle.State $line
                        if (-not $dashReadyShown -and (Get-LogLevel $line) -eq 'ready') {
                            $dashReadyShown = $true
                            Write-Host ''
                            Write-Host 'Dashboard local pronto (Ctrl+clique para abrir):' -ForegroundColor Green
                            Write-Host ("  {0}" -f $dashHandle.Url) -ForegroundColor Cyan
                            Write-Host ''
                            if ($AbrirNavegador -and -not $NoBrowser) {
                                try { Start-Process $dashHandle.Url | Out-Null } catch {}
                            }
                        }
                    }
                    $outTask = $proc.StandardOutput.ReadLineAsync()
                } else {
                    $outTask = $null
                }
                $didWork = $true
            }

            if ($errTask -and $errTask.IsCompleted) {
                $eline = $errTask.Result
                if ($null -ne $eline) {
                    Write-Host $eline -ForegroundColor Red
                    if ($dashHandle) { Add-DashboardLog $dashHandle.State $eline 'error' }
                    $errTask = $proc.StandardError.ReadLineAsync()
                } else {
                    $errTask = $null
                }
                $didWork = $true
            }

            if ($dashHandle) {
                while ($dashHandle.State.commandQueue.Count -gt 0) {
                    $cmd = [string]$dashHandle.State.commandQueue.Dequeue()
                    if ($cmd.Trim().ToLowerInvariant() -eq 'exit') {
                        $stoppingSent = $true
                    }
                    Send-ServerStdin $proc $cmd
                    $didWork = $true
                }

                while ($dashHandle.State.actionQueue.Count -gt 0) {
                    $act = [string]$dashHandle.State.actionQueue.Dequeue()
                    if ($act -eq 'backup') {
                        if (-not $pendingBackup) {
                            $agora = Get-Date
                            $pendingBackup = @{
                                Inicio        = $agora
                                Ultima        = (Obter-AssinaturaMundo $pastaMundos $nome)
                                UltimaMudanca = $agora
                                Mudou         = $false
                                Proxima       = $agora.AddSeconds(1)
                            }
                            Send-ServerStdin $proc 'save'
                        }
                    }
                    $didWork = $true
                }

                $mundoPronto = $false
                if ($pendingBackup -and (Get-Date) -ge $pendingBackup.Proxima) {
                    $mundoPronto = Testar-MundoSalvo $pendingBackup (Obter-AssinaturaMundo $pastaMundos $nome) (Get-Date)
                    $pendingBackup.Proxima = (Get-Date).AddSeconds(1)
                }
                if ($mundoPronto) {
                    $pendingBackup = $null
                    Fazer-BackupPainel $dashHandle
                    $didWork = $true
                }
            }

            try {
                if ([Console]::KeyAvailable) {
                    $key = [Console]::ReadKey($true)
                    if (($key.Key -eq 'C' -and (($key.Modifiers -band [ConsoleModifiers]::Control) -ne 0)) -or $key.KeyChar -eq [char]3) {
                        if (-not $stoppingSent) {
                            $stoppingSent = $true
                            $consoleBuf = ''
                            Write-Host "`n[TerraCraft] Ctrl+C detectado: salvando o mundo e desligando com segurança (aguarde)..." -ForegroundColor Yellow
                            Send-ServerStdin $proc 'exit'
                            if ($dashHandle) {
                                $dashHandle.State.state = 'stopping'
                                Add-DashboardLog $dashHandle.State '> exit (Ctrl+C)' 'cmd'
                            }
                        }
                    } elseif ($key.Key -eq 'Enter') {
                        Write-Host ''
                        Send-ServerStdin $proc $consoleBuf
                        if ($consoleBuf.Trim().ToLowerInvariant() -eq 'exit') {
                            $stoppingSent = $true
                        }
                        if ($dashHandle -and $consoleBuf) {
                            Add-DashboardLog $dashHandle.State ("> $consoleBuf") 'cmd'
                            if ($consoleBuf.Trim().ToLowerInvariant() -eq 'exit') {
                                $dashHandle.State.state = 'stopping'
                            }
                        }
                        $consoleBuf = ''
                    } elseif ($key.Key -eq 'Backspace') {
                        if ($consoleBuf.Length -gt 0) {
                            $consoleBuf = $consoleBuf.Substring(0, $consoleBuf.Length - 1)
                            Write-Host "`b `b" -NoNewline
                        }
                    } elseif ([int]$key.KeyChar -ge 32) {
                        $consoleBuf += $key.KeyChar
                        Write-Host $key.KeyChar -NoNewline
                    }
                    $didWork = $true
                }
            } catch {
                # Non-interactive console (redirected stdin): ignore KeyAvailable errors.
            }

            if (-not $didWork) {
                Start-Sleep -Milliseconds 50
            }
        }

        # Drain remaining output without colliding with pending ReadLineAsync tasks
        if ($outTask) {
            try {
                [void]$outTask.Wait(2000)
                if ($outTask.IsCompleted -and -not $outTask.IsFaulted) {
                    $firstRem = $outTask.Result
                    if ($null -ne $firstRem) {
                        Write-Host $firstRem
                        if ($dashHandle) { Add-DashboardLog $dashHandle.State $firstRem }
                        while (-not $proc.StandardOutput.EndOfStream) {
                            $rem = $proc.StandardOutput.ReadLine()
                            if ($null -ne $rem) {
                                Write-Host $rem
                                if ($dashHandle) { Add-DashboardLog $dashHandle.State $rem }
                            }
                        }
                    }
                }
            } catch {}
        }
        if ($errTask) {
            try {
                [void]$errTask.Wait(2000)
                if ($errTask.IsCompleted -and -not $errTask.IsFaulted) {
                    $firstErem = $errTask.Result
                    if ($null -ne $firstErem) {
                        Write-Host $firstErem -ForegroundColor Red
                        if ($dashHandle) { Add-DashboardLog $dashHandle.State $firstErem 'error' }
                        while (-not $proc.StandardError.EndOfStream) {
                            $erem = $proc.StandardError.ReadLine()
                            if ($null -ne $erem) {
                                Write-Host $erem -ForegroundColor Red
                                if ($dashHandle) { Add-DashboardLog $dashHandle.State $erem 'error' }
                            }
                        }
                    }
                }
            } catch {}
        }
        try { $serverExitCode = $proc.ExitCode } catch {}
        # Servidor desligado com um backup pedido: o mundo já foi salvo, então conclui agora.
        if ($pendingBackup -and $dashHandle) {
            $pendingBackup = $null
            Fazer-BackupPainel $dashHandle
        }
    } finally {
        if ($env:OS -eq 'Windows_NT' -and ('TerraCraftCloseGuard' -as [type])) {
            [TerraCraftCloseGuard]::Disarm()
        }
        if ($null -ne $prevTreatCtrlC) {
            try { [Console]::TreatControlCAsInput = $prevTreatCtrlC } catch {}
        }
        if ($dashHandle) {
            $dashHandle.State.state = 'stopped'
            Add-DashboardLog $dashHandle.State '[Painel] O servidor foi encerrado.' 'warn'
        }
        try {
            if ($proc -and -not $proc.HasExited) {
                Send-ServerStdin $proc 'exit'
                [void]$proc.WaitForExit(30000)
            }
        } catch {}
        try { if ($proc) { $proc.Dispose() } } catch {}
        if ($dashHandle) {
            Start-Sleep -Milliseconds 1200
        }
        Stop-DashboardServer $dashHandle
        Pop-Location
    }
    if ($serverExitCode -ne 0) {
        Write-Host "Servidor encerrou com código de saída $serverExitCode." -ForegroundColor Red
        exit $serverExitCode
    }
}
