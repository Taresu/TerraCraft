# Iniciador guiado do cliente Xablaria (Terraria 3D) no Windows.
# Verifica Steam, tModLoader, mods obrigatórios, Guide2Achieve e controles 3D antes de abrir o jogo.
# Compativel com Windows PowerShell 5.1+ e PowerShell 7+.
param(
    [string]$PastaTml,
    [string]$PastaSaves,
    [string]$PastaGuide2Achieve,
    [switch]$SemChecarMods,
    [switch]$SemGuide2Achieve,
    [switch]$SemIniciarJogo,
    [switch]$Direto
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$UrlTmlWeb = 'https://store.steampowered.com/app/1281930/tModLoader/'
$UriTmlSteam = 'steam://store/1281930'
$UriJogarTml = 'steam://rungameid/1281930'
$UrlRelease = 'https://github.com/Taresu/TerraCraft/releases/latest'
$UrlReleaseApi = 'https://api.github.com/repos/Taresu/TerraCraft/releases/latest'

$ModsConhecidos = @(
    @{ Id = '3856027527'; Nome = '3D Terraria'; Url = 'https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527'; Obrigatorio = $true },
    @{ Id = '3021379176'; Nome = 'Steam Achievement Fix'; Url = 'https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176'; Obrigatorio = $false }
)

function Parar($msg) {
    Write-Host "`n$msg" -ForegroundColor Yellow
    exit 1
}

function Abrir-Uri($uri) {
    if ($SemIniciarJogo) { return }
    try {
        Start-Process $uri | Out-Null
    } catch {
        Write-Host "Aviso: não foi possível abrir '$uri' automaticamente." -ForegroundColor Gray
    }
}

function Achar-Tml {
    if ($env:OS -ne 'Windows_NT') { return $null }
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { return $null }
    $libs = @($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        $libs += Select-String -Path $vdf -Pattern '"path"\s+"([^"]+)"' -Encoding UTF8 |
            ForEach-Object { $_.Matches[0].Groups[1].Value.Replace('\\', '\') }
    }
    foreach ($l in $libs) {
        $p = Join-Path $l 'steamapps\common\tModLoader'
        if ((Test-Path -LiteralPath (Join-Path $p 'tModLoader.dll')) -or (Test-Path -LiteralPath (Join-Path $p 'start-tModLoaderServer.bat'))) {
            return $p
        }
    }
    return $null
}

function Testar-TmlClienteAberto {
    if ($env:OS -ne 'Windows_NT') { return $false }
    try {
        $procs = @(Get-CimInstance Win32_Process -Filter "Name = 'dotnet.exe'" -ErrorAction Stop)
        foreach ($proc in $procs) {
            $cmdLine = [string]$proc.CommandLine
            if ($cmdLine -like '*tModLoader.dll*' -and $cmdLine -notlike '*-server*') {
                return $true
            }
        }
    } catch {
        # Sem acesso a Get-CimInstance: ignora silenciosamente.
    }
    return $false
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

function Obter-Controles3DFaltando($pastaSavesAlvo) {
    $arqPerfis = Join-Path $pastaSavesAlvo 'input profiles.json'
    $controles = @(
        @{ Nome = 'Free Cursor'; Chaves = @('TerraVoxel/ToggleCursor', 'TerraVoxel: ToggleCursor', 'TerraVoxel: Free Cursor') },
        @{ Nome = 'Crouch'; Chaves = @('TerraVoxel/Crouch', 'TerraVoxel: Crouch') },
        @{ Nome = 'Third Person Camera'; Chaves = @('TerraVoxel/ThirdPerson', 'TerraVoxel: ThirdPerson', 'TerraVoxel: Third Person Camera') },
        @{ Nome = '3D Settings'; Chaves = @('TerraVoxel/OpenSettings', 'TerraVoxel: OpenSettings', 'TerraVoxel: 3D Settings') }
    )
    $faltando = @()

    if (-not (Test-Path -LiteralPath $arqPerfis)) {
        return @($controles | ForEach-Object { $_.Nome })
    }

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
        return @()
    }

    return $faltando
}

function Obter-CaminhoAcf($pastaTmlAlvo) {
    $pastaCommon = Split-Path -Parent $pastaTmlAlvo
    if (-not $pastaCommon) { return $null }
    $pastaSteamapps = Split-Path -Parent $pastaCommon
    if (-not $pastaSteamapps) { return $null }
    return (Join-Path $pastaSteamapps 'workshop\appworkshop_1281930.acf')
}

function Obter-PacoteRelease($infoRelease, $nomeArquivo) {
    # O GitHub publica o SHA-256 de cada arquivo da Release no campo "digest" (sha256:<hex>).
    $ativo = @($infoRelease.assets | Where-Object { $_.name -eq $nomeArquivo }) | Select-Object -First 1
    # Link e hash vêm da mesma resposta: uma release nova no meio do download não mistura versões.
    if (-not $ativo -or [string]$ativo.digest -notmatch '^sha256:([0-9a-fA-F]{64})$') { return $null }
    $hash = $Matches[1].ToLowerInvariant()
    # A API responde com o nome atual do repositório: os dois valem, para o download continuar funcionando se ele for renomeado.
    if ([string]$ativo.browser_download_url -cnotmatch '^https://github\.com/Taresu/(TerraCraft|Xablaria)/releases/download/') { return $null }
    return @{ Url = [string]$ativo.browser_download_url; Hash = $hash }
}

function Instalar-Guide2Achieve($pastaDestino) {
    $tmpZip = Join-Path ([IO.Path]::GetTempPath()) ("xablaria-g2a-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.zip')
    $tmpDir = Join-Path ([IO.Path]::GetTempPath()) ("xablaria-g2a-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Write-Host 'Baixando Guide2Achieve da Release oficial (pode levar alguns segundos)...' -ForegroundColor Cyan
        $pacote = Obter-PacoteRelease (Invoke-RestMethod -Uri $UrlReleaseApi -TimeoutSec 15 -ErrorAction Stop) 'Xablaria-Client-Windows.zip'
        if (-not $pacote) {
            Write-Warning 'A Release não informou o link e o SHA-256 do pacote, então nada foi instalado. Baixe pelo navegador.'
            return $false
        }
        Invoke-WebRequest -Uri $pacote.Url -OutFile $tmpZip -UseBasicParsing -TimeoutSec 120 -ErrorAction Stop
        $obtido = (Get-FileHash -LiteralPath $tmpZip -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($obtido -ne $pacote.Hash) {
            Write-Warning 'O arquivo baixado não confere com o SHA-256 publicado na Release e não foi instalado. Tente de novo ou baixe pelo navegador.'
            return $false
        }
        Write-Host 'Extraindo Guide2Achieve...' -ForegroundColor Cyan
        Expand-Archive -LiteralPath $tmpZip -DestinationPath $tmpDir -Force -ErrorAction Stop
        $origem = Join-Path $tmpDir 'Guide2Achieve'
        if (-not (Test-Path -LiteralPath (Join-Path $origem 'Guide2Achieve.exe'))) {
            Write-Warning 'O pacote baixado não contém Guide2Achieve\Guide2Achieve.exe.'
            return $false
        }
        New-Item -ItemType Directory -Force -Path $pastaDestino | Out-Null
        Copy-Item -Path (Join-Path $origem '*') -Destination $pastaDestino -Recurse -Force -ErrorAction Stop
        return (Test-Path -LiteralPath (Join-Path $pastaDestino 'Guide2Achieve.exe'))
    } catch {
        Write-Warning ("Falha ao baixar/instalar Guide2Achieve: {0}" -f $_.Exception.Message)
        return $false
    } finally {
        if (Test-Path -LiteralPath $tmpZip) { Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $tmpDir) { Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

Write-Host '=== Xablaria - Xablau Experience ===' -ForegroundColor Cyan
Write-Host 'Check-up do cliente (Terraria em 3D)' -ForegroundColor Cyan

# 1. Steam aberta
if ((-not $Direto) -and (-not $SemIniciarJogo) -and $env:OS -eq 'Windows_NT') {
    while (-not (Get-Process -Name 'steam' -ErrorAction SilentlyContinue)) {
        Write-Warning 'A Steam não parece estar aberta.'
        $respSteam = Read-Host 'a = abrir Steam | Enter = continuar | n = sair'
        $cmdSteam = if ($respSteam) { $respSteam.Trim().ToLowerInvariant() } else { '' }
        if ($cmdSteam -eq 'a') {
            Abrir-Uri 'steam://open/main'
            Start-Sleep -Seconds 2
        } elseif ($cmdSteam -eq 'n') {
            exit 1
        } else {
            break
        }
    }
}

# 2. tModLoader instalado (falha explicitamente se -PastaTml foi informado e não existe)
$tmlExplicito = -not [string]::IsNullOrWhiteSpace($PastaTml)
$tmlEncontrado = $null
while ($true) {
    if ($tmlExplicito) {
        if (Test-Path -LiteralPath $PastaTml) { $tmlEncontrado = $PastaTml }
    } else {
        $tmlEncontrado = Achar-Tml
    }

    if ($tmlEncontrado) {
        Write-Host ("[OK] tModLoader encontrado: {0}" -f $tmlEncontrado) -ForegroundColor Green
        break
    }

    Write-Host '[FALTANDO] tModLoader não encontrado.' -ForegroundColor Red
    Write-Host ("  Instale pela Steam (grátis para quem tem Terraria): {0}" -f $UrlTmlWeb) -ForegroundColor Yellow
    if ($Direto) { exit 1 }

    $respTml = Read-Host 'a = abrir na Steam | r = verificar novamente | n = sair [Enter = r]'
    $cmdTml = if ($respTml) { $respTml.Trim().ToLowerInvariant() } else { 'r' }
    if ($cmdTml -eq 'a') {
        Abrir-Uri $UriTmlSteam
    } elseif ($cmdTml -eq 'n') {
        exit 1
    }
}

if (-not $PastaSaves) {
    if ($env:OS -eq 'Windows_NT') {
        $PastaSaves = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\Terraria\tModLoader'
    } else {
        $PastaSaves = Join-Path $HOME '.local/share/Terraria/tModLoader'
    }
}

# 3. Mods obrigatórios instalados e atualizados
$caminhoAcf = Obter-CaminhoAcf $tmlEncontrado
$instalados = @{}
$pularMods = $false
while ($true) {
    $instalados = if ($caminhoAcf) { Ler-WorkshopInstalados $caminhoAcf } else { @{} }
    $faltandoMods = @()
    foreach ($mod in $ModsConhecidos) {
        if ($mod.Obrigatorio -and -not $instalados.ContainsKey($mod.Id)) {
            $faltandoMods += $mod
        }
    }

    if ($faltandoMods.Count -eq 0) {
        break
    }

    Write-Host '[FALTANDO] Mods obrigatórios não encontrados na Oficina Steam:' -ForegroundColor Red
    foreach ($m in $faltandoMods) {
        Write-Host ("  - {0}: {1}" -f $m.Nome, $m.Url) -ForegroundColor Yellow
    }
    if ($Direto) { exit 1 }

    $respMod = Read-Host 'a = abrir mod(s) na Steam | r = verificar novamente | p/s = pular mesmo assim | n = sair [Enter = r]'
    $cmdMod = if ($respMod) { $respMod.Trim().ToLowerInvariant() } else { 'r' }
    if ($cmdMod -eq 'a') {
        foreach ($m in $faltandoMods) {
            Abrir-Uri ("steam://url/CommunityFilePage/{0}" -f $m.Id)
        }
    } elseif ($cmdMod -in @('p', 's')) {
        Write-Warning 'Pulando verificação de mods faltantes (você poderá ter problemas ou conquistas desativadas ao entrar).'
        $pularMods = $true
        break
    } elseif ($cmdMod -eq 'n') {
        exit 1
    }
}

foreach ($mod in @($ModsConhecidos | Where-Object { -not $_.Obrigatorio -and -not $instalados.ContainsKey($_.Id) })) {
    Write-Host ("[OPCIONAL] {0} não instalado: só é preciso se o host usar esse mod no servidor. {1}" -f $mod.Nome, $mod.Url) -ForegroundColor Gray
}

if (-not $pularMods) {
    $presentes = @($ModsConhecidos | Where-Object { $instalados.ContainsKey($_.Id) })
    if ((-not $SemChecarMods) -and $presentes.Count -gt 0) {
        while ($true) {
            $instalados = if ($caminhoAcf) { Ler-WorkshopInstalados $caminhoAcf } else { @{} }
            $presentes = @($ModsConhecidos | Where-Object { $instalados.ContainsKey($_.Id) })
            $body = @{ itemcount = $presentes.Count }
            for ($i = 0; $i -lt $presentes.Count; $i++) {
                $body["publishedfileids[$i]"] = $presentes[$i].Id
            }

            $detalhes = $null
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
                $respApi = Invoke-RestMethod -Method Post -Uri 'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/' -Body $body -TimeoutSec 5 -ErrorAction Stop
                if ($respApi -and $respApi.response -and $respApi.response.publishedfiledetails) {
                    $detalhes = @($respApi.response.publishedfiledetails)
                }
            } catch {
                Write-Host 'Aviso: não foi possível verificar atualizações na Oficina Steam agora (continuando).' -ForegroundColor Gray
                break
            }

            if (-not $detalhes) { break }

            $desatualizados = @()
            $conferidos = @()
            foreach ($item in $detalhes) {
                if (-not $item -or $item.result -ne 1) { continue }
                $id = [string]$item.publishedfileid
                $modInfo = $ModsConhecidos | Where-Object { $_.Id -eq $id } | Select-Object -First 1
                if (-not $modInfo -or -not $instalados.ContainsKey($id)) { continue }
                $remoto = [long]$item.time_updated
                $remotoManifest = if ($item.hcontent_file) { [string]$item.hcontent_file } else { '' }
                $localInfo = $instalados[$id]
                $local = [long]$localInfo.TimeUpdated
                $localManifest = [string]$localInfo.Manifest
                $conferidos += $modInfo.Nome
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
                    $desatualizados += ("  - {0} (instalado: {1} | Oficina: {2})" -f $modInfo.Nome, (Formatar-Epoch $local), (Formatar-Epoch $remoto))
                    if ($id -eq '3856027527') {
                        $desatualizados += '    Changelog: https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527'
                    }
                }
            }

            if ($desatualizados.Count -eq 0) {
                if ($conferidos.Count -gt 0) {
                    Write-Host ("[OK] Mods da Oficina atualizados: {0}" -f ($conferidos -join ', ')) -ForegroundColor Green
                }
                break
            }

            Write-Warning 'Atualização disponível na Oficina Steam (todos precisam da mesma versão):'
            foreach ($linhaAviso in $desatualizados) {
                Write-Host $linhaAviso -ForegroundColor Yellow
            }
            if ((-not $SemIniciarJogo) -and (Testar-TmlClienteAberto)) {
                Write-Host '  Feche o tModLoader antes para a Steam conseguir baixar a atualização.' -ForegroundColor Yellow
            }
            Write-Host '  Dica: se não aparecer nada em Downloads da Steam, feche o tModLoader/servidor (ou reinicie a Steam) para forçar a checagem da Oficina.' -ForegroundColor Gray
            if ($Direto) { exit 1 }

            $respUpd = Read-Host 'a = abrir Downloads da Steam | r = verificar novamente | p/s = iniciar mesmo assim | n = sair [Enter = r]'
            $cmdUpd = if ($respUpd) { $respUpd.Trim().ToLowerInvariant() } else { 'r' }
            if ($cmdUpd -eq 'a') {
                Abrir-Uri 'steam://open/downloads'
            } elseif ($cmdUpd -in @('p', 's')) {
                Write-Host 'Continuando sem atualizar agora...' -ForegroundColor Gray
                break
            } elseif ($cmdUpd -eq 'n') {
                exit 1
            }
        }
    } elseif ($presentes.Count -gt 0) {
        Write-Host ("[OK] Mods instalados: {0}" -f (($presentes | ForEach-Object { $_.Nome }) -join ', ')) -ForegroundColor Green
    }
}

# 4. Guide2Achieve
if (-not $SemGuide2Achieve) {
    $dirG2a = if ($PastaGuide2Achieve) { $PastaGuide2Achieve } else { Join-Path $PSScriptRoot 'Guide2Achieve' }
    $exeG2a = Join-Path $dirG2a 'Guide2Achieve.exe'
    $pularG2a = $false

    while (-not (Test-Path -LiteralPath $exeG2a)) {
        Write-Host '[FALTANDO] Guide2Achieve.exe não encontrado.' -ForegroundColor Red
        Write-Host '  Extraia o pacote completo Xablaria-Client-Windows.zip (com a pasta Guide2Achieve).' -ForegroundColor Yellow
        Write-Host ("  Download: {0}" -f $UrlRelease) -ForegroundColor Yellow
        if ($Direto) { exit 1 }

        $respG2a = Read-Host 'b = baixar e instalar Guide2Achieve agora | a = abrir no navegador | p/s = continuar sem | n = sair [Enter = b]'
        $cmdG2a = if ($respG2a) { $respG2a.Trim().ToLowerInvariant() } else { 'b' }
        if ($cmdG2a -eq 'b') {
            if ($SemIniciarJogo) {
                Write-Warning 'Modo de teste (-SemIniciarJogo): download automático pulado.'
                $pularG2a = $true
                break
            }
            if (Instalar-Guide2Achieve $dirG2a) {
                Write-Host '[OK] Guide2Achieve instalado com sucesso!' -ForegroundColor Green
                break
            }
        } elseif ($cmdG2a -eq 'a') {
            Abrir-Uri $UrlRelease
            exit 1
        } elseif ($cmdG2a -in @('p', 's')) {
            Write-Warning 'Continuando sem Guide2Achieve (troféus e painel in-game ficarão desativados).'
            $pularG2a = $true
            break
        } elseif ($cmdG2a -eq 'n') {
            exit 1
        }
    }

    if ((-not $pularG2a) -and (Test-Path -LiteralPath $exeG2a)) {
        if ($SemIniciarJogo) {
            Write-Host ("[OK] Guide2Achieve pronto: {0}" -f $exeG2a) -ForegroundColor Green
        } elseif (Get-Process -Name 'Guide2Achieve' -ErrorAction SilentlyContinue) {
            Write-Host '[OK] Guide2Achieve já está aberto.' -ForegroundColor Green
        } else {
            try {
                Start-Process -FilePath $exeG2a -WorkingDirectory $dirG2a | Out-Null
                Write-Host '[OK] Guide2Achieve iniciado (troféus, painel in-game e Platina ativos)!' -ForegroundColor Green
            } catch {
                Write-Warning ("Não foi possível iniciar {0}: {1}" -f $exeG2a, $_.Exception.Message)
            }
        }
    }
}

# 5. Controles 3D
$faltandoControles = @(Obter-Controles3DFaltando $PastaSaves)
if ($faltandoControles.Count -eq 0) {
    Write-Host '[OK] Controles 3D configurados.' -ForegroundColor Green
} else {
    Write-Host ("Aviso: controles do 3D Terraria ainda sem tecla definida: {0}." -f ($faltandoControles -join ', ')) -ForegroundColor Yellow
    Write-Host '  No tModLoader, abra Settings > Controls e clique em Default (ou defina manualmente).' -ForegroundColor Gray
    if ((-not $Direto) -and (-not $SemIniciarJogo)) {
        [void](Read-Host 'Pressione Enter após ler para continuar')
    }
}

# 6. Iniciar tModLoader
if ((-not $SemIniciarJogo) -and (Testar-TmlClienteAberto)) {
    Write-Host "`n[OK] tModLoader já está aberto (não é preciso abrir de novo)." -ForegroundColor Green
    Write-Host 'Para entrar: lista de amigos da Steam > clique direito no host > Entrar no jogo (sem senha).' -ForegroundColor Cyan
    if (-not $Direto) {
        [void](Read-Host 'Pressione Enter para fechar esta janela')
    }
} else {
    Write-Host "`n[TUDO PRONTO!] Iniciando tModLoader pela Steam..." -ForegroundColor Green
    Write-Host 'Para entrar: lista de amigos da Steam > clique direito no host > Entrar no jogo (sem senha).' -ForegroundColor Cyan
    if (-not $SemIniciarJogo) {
        Abrir-Uri $UriJogarTml
        if (-not $Direto) {
            Start-Sleep -Seconds 3
        }
    }
}
