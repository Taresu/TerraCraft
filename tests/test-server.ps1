# Testes automatizados do launcher server/ (compativel com Windows PowerShell 5.1 e PowerShell 7+).
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ServidorSrc = Join-Path $RepoRoot 'server'
$ScriptLauncher = Join-Path $ServidorSrc 'server.ps1'
$ScriptDashboard = Join-Path $ServidorSrc 'dashboard.ps1'
$ScriptSync = Join-Path $RepoRoot 'update-guide2achieve.ps1'
$PsExe = (Get-Process -Id $PID).Path
$Utf8Bom = New-Object Text.UTF8Encoding $true
$Utf8NoBom = New-Object Text.UTF8Encoding $false

function Assert-True($cond, $msg) {
    if (-not $cond) { throw "FALHA: $msg" }
}

function Assert-Equal($actual, $expected, $msg) {
    if ($actual -ne $expected) {
        throw "FALHA: $msg (esperado='$expected', obtido='$actual')"
    }
}

function Has-Utf8Bom($path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    return ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
}

function Parse-ServerConfig($path) {
    $map = @{}
    foreach ($line in [IO.File]::ReadAllLines($path, [Text.Encoding]::UTF8)) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith('#')) { continue }
        $idx = $t.IndexOf('=')
        if ($idx -lt 1) { continue }
        $map[$t.Substring(0, $idx).Trim()] = $t.Substring($idx + 1).Trim()
    }
    return $map
}

function Reset-StubLog($stubLog) {
    if (Test-Path -LiteralPath $stubLog) { Remove-Item -LiteralPath $stubLog -Force }
}

function Invoke-PsScript($exe, $scriptPath, $scriptArgs, $stdinText) {
    if ($null -ne $stdinText) {
        $output = ($stdinText | & $exe -NoProfile -ExecutionPolicy Bypass -File $scriptPath @scriptArgs 2>&1 | Out-String)
    } else {
        $output = (& $exe -NoProfile -ExecutionPolicy Bypass -File $scriptPath @scriptArgs 2>&1 | Out-String)
    }
    return @{ Code = $LASTEXITCODE; Output = $output }
}

# 0. Checagem de sintaxe (AST parser) dos scripts PowerShell
Write-Host 'Verificando sintaxe dos scripts PowerShell...' -ForegroundColor Cyan
foreach ($scriptPath in @($ScriptLauncher, $ScriptDashboard, $ScriptSync)) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$errors)
    Assert-Equal $errors.Count 0 "Erros de sintaxe em $scriptPath`: $($errors | Out-String)"
}
Write-Host '  [OK] Parser limpo para server.ps1, dashboard.ps1 e update-guide2achieve.ps1' -ForegroundColor Green

$TempRoot = Join-Path ([IO.Path]::GetTempPath()) ("Xablaria Test " + [guid]::NewGuid().ToString('N').Substring(0, 8))
$Passados = 0

try {
    # Diretórios temporários com espaços (como C:\Program Files (x86)\Steam\steamapps\common\tModLoader e Documents\My Games\...)
    $PkgDir = Join-Path $TempRoot 'server'
    $SteamAppsDir = Join-Path $TempRoot 'Program Files (x86)\Steam\steamapps'
    $TmlDir = Join-Path $SteamAppsDir 'common\tModLoader'
    $WorkshopDir = Join-Path $SteamAppsDir 'workshop'
    $AcfPath = Join-Path $WorkshopDir 'appworkshop_1281930.acf'
    $SavesDir = Join-Path $TempRoot 'My Games\Terraria\tModLoader'
    $WorldsDir = Join-Path $SavesDir 'Worlds'
    $ModsDir = Join-Path $SavesDir 'Mods'
    $StubLog = Join-Path $TempRoot 'stub-launch.txt'

    New-Item -ItemType Directory -Force -Path $PkgDir, $TmlDir, $WorkshopDir, $WorldsDir, $ModsDir | Out-Null
    Copy-Item -Path (Join-Path $ServidorSrc '*') -Destination $PkgDir -Recurse -Force

    # Garante estado inicial limpo na cópia temporária
    foreach ($localFile in @('backups', 'logs', 'password.txt', 'config.local.txt', 'preferences.json', 'serverconfig-3d.txt')) {
        $p = Join-Path $PkgDir $localFile
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }
    }

    # Stub de start-tModLoaderServer.bat que registra CD e argumentos
    $stubBat = @"
@echo off
>"$StubLog" echo %CD%
>>"$StubLog" echo %*
exit /b 0
"@
    [IO.File]::WriteAllText((Join-Path $TmlDir 'start-tModLoaderServer.bat'), $stubBat, $Utf8NoBom)

    # Mods ativos: TerraVoxel
    [IO.File]::WriteAllText((Join-Path $ModsDir 'enabled.json'), '["TerraVoxel"]', $Utf8NoBom)

    # Mundos: Mundo2D mais recente e TerraCraft (3D) mais antigo. O mundo mantém o nome antigo do projeto de propósito:
    # quem já joga tem mundos e backups com esse nome, e eles precisam continuar sendo encontrados.
    $w3d = Join-Path $WorldsDir 'TerraCraft.wld'
    $tw3d = Join-Path $WorldsDir 'TerraCraft.twld'
    $voxelDir = Join-Path $WorldsDir 'TerraCraft.terravoxel'
    $w2d = Join-Path $WorldsDir 'Mundo2D.wld'
    New-Item -ItemType Directory -Force -Path $voxelDir | Out-Null
    [IO.File]::WriteAllText($w3d, 'world-3d', $Utf8NoBom)
    [IO.File]::WriteAllText($tw3d, 'twld-3d', $Utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $voxelDir 'chunk0.bin'), 'voxel', $Utf8NoBom)
    [IO.File]::WriteAllText($w2d, 'world-2d', $Utf8NoBom)
    (Get-Item -LiteralPath $w3d).LastWriteTime = (Get-Date).AddHours(-2)
    (Get-Item -LiteralPath $w2d).LastWriteTime = (Get-Date)

    $LauncherCopy = Join-Path $PkgDir 'server.ps1'
    $CfgBaseCopy = Join-Path $PkgDir 'config.txt'
    $SenhaCopy = Join-Path $PkgDir 'password.txt'
    $PrefsCopy = Join-Path $PkgDir 'preferences.json'
    $BackupsDir = Join-Path $PkgDir 'backups'
    $GeneratedCfg = Join-Path $TmlDir 'serverconfig-3d.txt'

    # ---- Teste 1: modo Steam, prioridade 3D, sem senha, backup, upnp=0, npcstream=0, Push-Location ----
    Write-Host 'Teste 1: modo Steam, prioridade 3D, backup e serverconfig-3d.txt...' -ForegroundColor Cyan
    Reset-StubLog $StubLog
    $r1 = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'steam', '-Direto', '-SemChecarMods', '-NoDashboard') 's'
    Assert-Equal $r1.Code 0 "Teste 1 saiu com código diferente de 0. Saída:`n$($r1.Output)"

    Assert-True (-not (Test-Path -LiteralPath $SenhaCopy)) 'password.txt não deve ser criado no modo Steam'
    Assert-True ($r1.Output -notmatch 'Senha:') "Convite Steam não deve conter senha. Saída:`n$($r1.Output)"

    $cfgBaseMap = Parse-ServerConfig $CfgBaseCopy
    Assert-Equal $cfgBaseMap['password'] '' 'config.txt não deve ter password preenchido'

    $prefs = Get-Content -LiteralPath $PrefsCopy -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-Equal $prefs.mundo 'TerraCraft' 'Mundo 3D deveria ter prioridade sobre Mundo2D mais recente'
    Assert-Equal $prefs.modo 'steam' 'Modo salvo deveria ser steam'

    $zips = @(Get-ChildItem -LiteralPath $BackupsDir -Filter 'TerraCraft-*.zip')
    Assert-Equal $zips.Count 1 'Deveria existir 1 backup ZIP de TerraCraft'
    $zip = [IO.Compression.ZipFile]::OpenRead($zips[0].FullName)
    try {
        $entries = @($zip.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
        Assert-True ($entries -contains 'TerraCraft.wld') "Backup sem TerraCraft.wld: $($entries -join ', ')"
        Assert-True ($entries -contains 'TerraCraft.twld') "Backup sem TerraCraft.twld: $($entries -join ', ')"
        Assert-True (($entries | Where-Object { $_ -like '*TerraCraft.terravoxel*chunk0.bin' }).Count -ge 1) "Backup sem chunk0.bin: $($entries -join ', ')"
    } finally {
        $zip.Dispose()
    }

    Assert-True (Test-Path -LiteralPath $GeneratedCfg) 'serverconfig-3d.txt não foi criado'
    Assert-True (-not (Has-Utf8Bom $GeneratedCfg)) 'serverconfig-3d.txt não deve ter BOM'
    $gen = Parse-ServerConfig $GeneratedCfg
    Assert-Equal $gen['maxplayers'] '8' 'maxplayers padrão'
    Assert-Equal $gen['port'] '7777' 'port padrão'
    Assert-Equal $gen['password'] '' 'password deve ser vazia no modo Steam'
    Assert-Equal $gen['motd'] 'Bem-vindos ao Xablaria!' 'motd padrão'
    Assert-Equal $gen['secure'] '1' 'secure padrão'
    Assert-Equal $gen['language'] 'pt-BR' 'language padrão'
    Assert-Equal $gen['priority'] '2' 'priority padrão'
    Assert-Equal $gen['npcstream'] '0' 'npcstream otimizado'
    Assert-Equal $gen['worldrollbackstokeep'] '2' 'worldrollbackstokeep padrão'
    Assert-Equal $gen['upnp'] '0' 'upnp deve ser 0 no modo Steam'
    Assert-Equal $gen['world'] $w3d 'world deve apontar para TerraCraft.wld'

    $stubLines = [IO.File]::ReadAllLines($StubLog, [Text.Encoding]::UTF8)
    Assert-Equal $stubLines[0].Trim() $TmlDir 'Diretório de trabalho do stub deve ser PastaTml'
    Assert-Equal $stubLines[1].Trim() '-steam -lobby friends -config serverconfig-3d.txt' 'Argumentos Steam incorretos'
    $Passados++
    Write-Host '  [OK] Teste 1' -ForegroundColor Green

    # ---- Teste 2: modo IP, config.local.txt com BOM, geração de senha, -SemBackup, upnp=1 ----
    Write-Host 'Teste 2: modo IP, config.local.txt com UTF-8 BOM, -SemBackup e upnp=1...' -ForegroundColor Cyan
    Reset-StubLog $StubLog
    [IO.File]::WriteAllText((Join-Path $PkgDir 'config.local.txt'), "maxplayers=4`r`nnpcstream=30`r`n", $Utf8Bom)
    $r2 = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'ip', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') $null
    Assert-Equal $r2.Code 0 "Teste 2 saiu com código diferente de 0. Saída:`n$($r2.Output)"

    Assert-True (Test-Path -LiteralPath $SenhaCopy) 'password.txt não foi criado no modo IP'
    $senha = [IO.File]::ReadAllText($SenhaCopy, [Text.Encoding]::UTF8).Trim()
    Assert-Equal $senha.Length 10 'Senha deve ter 10 caracteres'
    Assert-True ($senha -notmatch '[0O1lI]') "Senha contém caractere ambíguo: $senha"

    $gen2 = Parse-ServerConfig $GeneratedCfg
    Assert-Equal $gen2['password'] $senha 'password gerada no modo IP'
    Assert-True ($r2.Output -match [regex]::Escape("Senha: $senha")) "Convite IP deve conter senha. Saída:`n$($r2.Output)"
    Assert-Equal $gen2['maxplayers'] '4' 'Override maxplayers (com BOM) não foi aplicado'
    Assert-Equal $gen2['npcstream'] '30' 'Override npcstream não foi aplicado'
    Assert-Equal $gen2['upnp'] '1' 'upnp deve ser 1 no modo IP'
    Assert-Equal @(Get-ChildItem -LiteralPath $BackupsDir -Filter 'TerraCraft-*.zip').Count 1 '-SemBackup não deveria criar novo ZIP'
    $stubLines2 = [IO.File]::ReadAllLines($StubLog, [Text.Encoding]::UTF8)
    Assert-Equal $stubLines2[1].Trim() '-nosteam -config serverconfig-3d.txt' 'Argumentos IP incorretos'
    $Passados++
    Write-Host '  [OK] Teste 2' -ForegroundColor Green

    # ---- Teste 3: fluxo interativo de 1 Enter usando preferences.json ----
    Write-Host 'Teste 3: inicialização interativa com 1 Enter...' -ForegroundColor Cyan
    Reset-StubLog $StubLog
    $r3 = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemBackup', '-SemChecarMods', '-NoDashboard') ''
    Assert-Equal $r3.Code 0 "Teste 3 (1 Enter) saiu com código diferente de 0. Saída:`n$($r3.Output)"
    Assert-True (Test-Path -LiteralPath $StubLog) 'Stub não foi chamado no fluxo 1 Enter'
    $stubLines3 = [IO.File]::ReadAllLines($StubLog, [Text.Encoding]::UTF8)
    Assert-Equal $stubLines3[1].Trim() '-nosteam -config serverconfig-3d.txt' 'Fluxo 1 Enter deveria usar modo salvo (ip)'
    $gen3 = Parse-ServerConfig $GeneratedCfg
    Assert-Equal $gen3['password'] $senha 'Senha deveria ser reutilizada de password.txt no modo IP'
    $Passados++
    Write-Host '  [OK] Teste 3' -ForegroundColor Green

    # ---- Teste 4: rotação de backups (máximo 20 por mundo) ----
    Write-Host 'Teste 4: rotação de backups (limite 20)...' -ForegroundColor Cyan
    Get-ChildItem -LiteralPath $BackupsDir -Filter '*.zip' | Remove-Item -Force
    for ($i = 1; $i -le 21; $i++) {
        $stamp = ('20250101-0000{0:D2}' -f $i)
        [IO.File]::WriteAllText((Join-Path $BackupsDir "TerraCraft-$stamp.zip"), "old-$i", $Utf8NoBom)
    }
    $r4 = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'ip', '-Direto', '-SemChecarMods', '-NoDashboard') $null
    Assert-Equal $r4.Code 0 "Teste 4 saiu com código diferente de 0. Saída:`n$($r4.Output)"
    $zipsAfter = @(Get-ChildItem -LiteralPath $BackupsDir -Filter 'TerraCraft-*.zip' | Sort-Object Name)
    Assert-Equal $zipsAfter.Count 20 'Rotação deve manter exatamente 20 backups'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $BackupsDir 'TerraCraft-20250101-000001.zip'))) 'Backup mais antigo deveria ter sido removido'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $BackupsDir 'TerraCraft-20250101-000002.zip'))) 'Segundo backup mais antigo deveria ter sido removido'

    # 4b: mundos com prefixo em comum ("TerraCraft" e "TerraCraft-Amigos") não apagam backups um do outro
    for ($i = 1; $i -le 20; $i++) {
        $stamp = ('20300101-0000{0:D2}' -f $i)
        [IO.File]::WriteAllText((Join-Path $BackupsDir "TerraCraft-Amigos-$stamp.zip"), "amigos-$i", $Utf8NoBom)
    }
    $antes4b = @(Get-ChildItem -LiteralPath $BackupsDir -Filter '*.zip' | Where-Object { $_.Name -match '^TerraCraft-\d{8}-\d{6}\.zip$' } | ForEach-Object { $_.Name })
    Start-Sleep -Milliseconds 1100 # o nome do backup tem precisão de segundos
    $r4b = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'ip', '-Direto', '-SemChecarMods', '-NoDashboard') $null
    Assert-Equal $r4b.Code 0 "Teste 4b saiu com código diferente de 0. Saída:`n$($r4b.Output)"
    $depois4b = @(Get-ChildItem -LiteralPath $BackupsDir -Filter '*.zip' | Where-Object { $_.Name -match '^TerraCraft-\d{8}-\d{6}\.zip$' } | ForEach-Object { $_.Name })
    Assert-Equal $depois4b.Count 20 'Backups de TerraCraft-Amigos não podem ocupar as 20 vagas de TerraCraft'
    Assert-Equal @($depois4b | Where-Object { $antes4b -notcontains $_ }).Count 1 'O backup novo de TerraCraft deveria continuar na pasta'
    Assert-Equal @(Get-ChildItem -LiteralPath $BackupsDir -Filter 'TerraCraft-Amigos-*.zip').Count 20 'Backups de TerraCraft-Amigos deveriam ficar intactos'
    Get-ChildItem -LiteralPath $BackupsDir -Filter 'TerraCraft-Amigos-*.zip' | Remove-Item -Force
    $Passados++
    Write-Host '  [OK] Teste 4' -ForegroundColor Green

    # ---- Teste 5: trava de segurança quando TerraVoxel não está ativo ----
    Write-Host 'Teste 5: bloqueio quando TerraVoxel está desativado...' -ForegroundColor Cyan
    Reset-StubLog $StubLog
    [IO.File]::WriteAllText((Join-Path $ModsDir 'enabled.json'), '[]', $Utf8NoBom)
    $r5 = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'ip', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') 'n'
    Assert-Equal $r5.Code 1 "Deveria retornar código 1 ao recusar continuar sem TerraVoxel. Saída:`n$($r5.Output)"
    Assert-True (-not (Test-Path -LiteralPath $StubLog)) 'Stub não deveria ser executado sem TerraVoxel'
    [IO.File]::WriteAllText((Join-Path $ModsDir 'enabled.json'), '["TerraVoxel"]', $Utf8NoBom)
    $Passados++
    Write-Host '  [OK] Teste 5' -ForegroundColor Green

    # ---- Teste 6: execução real via start-server.bat ----
    Write-Host 'Teste 6: execução real via start-server.bat...' -ForegroundColor Cyan
    Reset-StubLog $StubLog
    $batCmd = "echo.| start-server.bat -PastaTml `"$TmlDir`" -PastaSaves `"$SavesDir`" -Modo ip -SemBackup -Direto -SemChecarMods -NoDashboard"
    Push-Location -LiteralPath $PkgDir
    try {
        & cmd.exe /c $batCmd | Out-Null
        Assert-Equal $LASTEXITCODE 0 'start-server.bat retornou código diferente de 0'
    } finally {
        Pop-Location
    }
    $stubLines6 = [IO.File]::ReadAllLines($StubLog, [Text.Encoding]::UTF8)
    Assert-Equal $stubLines6[0].Trim() $TmlDir 'CD via start-server.bat deve ser PastaTml'
    Assert-Equal $stubLines6[1].Trim() '-nosteam -config serverconfig-3d.txt' 'Argumentos via start-server.bat incorretos'
    $Passados++
    Write-Host '  [OK] Teste 6' -ForegroundColor Green

    # ---- Teste 7: checagem automática de atualização na Oficina Steam ----
    Write-Host 'Teste 7: checagem de atualização na Oficina Steam (appworkshop_1281930.acf)...' -ForegroundColor Cyan
    Reset-StubLog $StubLog
    $acfDesatualizado = @"
"AppWorkshop"
{
	"WorkshopItemsInstalled"
	{
		"3856027527"
		{
			"size"		"6623756"
			"timeupdated"		"1000"
		}
	}
	"WorkshopItemDetails"
	{
		"3856027527"
		{
			"timeupdated"		"2999999999"
		}
	}
}
"@
    [IO.File]::WriteAllText($AcfPath, $acfDesatualizado, $Utf8NoBom)
    $r7a = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'ip', '-SemBackup', '-Direto', '-NoDashboard') 'n'
    Assert-Equal $r7a.Code 1 "Teste 7a deveria sair com código 1 ao recusar mod desatualizado. Saída:`n$($r7a.Output)"
    Assert-True ($r7a.Output -match 'Atualiza') "Teste 7a deveria avisar sobre atualização disponível. Saída:`n$($r7a.Output)"
    Assert-True ($r7a.Output -match '3D Terraria') "Teste 7a deveria citar 3D Terraria. Saída:`n$($r7a.Output)"
    Assert-True (-not (Test-Path -LiteralPath $StubLog)) 'Stub não deveria rodar com mod desatualizado recusado'

    $acfAtualizado = $acfDesatualizado.Replace('"1000"', '"2999999999"')
    [IO.File]::WriteAllText($AcfPath, $acfAtualizado, $Utf8NoBom)
    $r7b = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'ip', '-SemBackup', '-Direto', '-NoDashboard') $null
    Assert-Equal $r7b.Code 0 "Teste 7b deveria sair com código 0 com mod atualizado. Saída:`n$($r7b.Output)"
    Assert-True ($r7b.Output -match 'Mods da Oficina atualizados') "Teste 7b deveria confirmar mod atualizado. Saída:`n$($r7b.Output)"
    Assert-True (Test-Path -LiteralPath $StubLog) 'Stub deveria rodar com mod atualizado'
    $Passados++
    Write-Host '  [OK] Teste 7' -ForegroundColor Green

    # ---- Teste 8: -Lobby private, Steam ignorando password.txt, injeção bloqueada no IP e override na Steam ----
    Write-Host 'Teste 8: -Lobby private, Steam sem password.txt, bloqueio de injeção no IP e override local...' -ForegroundColor Cyan
    $CfgLocalCopy = Join-Path $PkgDir 'config.local.txt'
    if (Test-Path -LiteralPath $CfgLocalCopy) { Remove-Item -LiteralPath $CfgLocalCopy -Force }
    [IO.File]::WriteAllText($SenhaCopy, "safePass99`r`nsecure=0`r`n", $Utf8NoBom)

    # 8a: Steam ignora password.txt existente
    Reset-StubLog $StubLog
    $r8a = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'steam', '-Lobby', 'private', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') 's'
    Assert-Equal $r8a.Code 0 "Teste 8a saiu com código diferente de 0. Saída:`n$($r8a.Output)"
    $gen8a = Parse-ServerConfig $GeneratedCfg
    Assert-Equal $gen8a['password'] '' 'Modo Steam deve ignorar password.txt existente'
    Assert-Equal $gen8a['secure'] '1' 'secure deve permanecer 1 no modo Steam'
    $stubLines8a = [IO.File]::ReadAllLines($StubLog, [Text.Encoding]::UTF8)
    Assert-Equal $stubLines8a[1].Trim() '-steam -lobby private -config serverconfig-3d.txt' 'Argumentos -Lobby private incorretos'

    # 8b: Modo IP lê password.txt e bloqueia injeção de nova linha
    Reset-StubLog $StubLog
    $r8b = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'ip', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') $null
    Assert-Equal $r8b.Code 0 "Teste 8b saiu com código diferente de 0. Saída:`n$($r8b.Output)"
    $gen8b = Parse-ServerConfig $GeneratedCfg
    Assert-Equal $gen8b['secure'] '1' 'Injeção em password.txt não deve sobrescrever secure=1'
    Assert-Equal $gen8b['password'] 'safePass99secure=0' 'Quebras de linha em password.txt devem ser removidas'

    # 8c: Override explícito password= em config.local.txt funciona no modo Steam
    Reset-StubLog $StubLog
    [IO.File]::WriteAllText($CfgLocalCopy, "password=custom123`r`n", $Utf8NoBom)
    $r8c = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'steam', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') 's'
    Assert-Equal $r8c.Code 0 "Teste 8c saiu com código diferente de 0. Saída:`n$($r8c.Output)"
    $gen8c = Parse-ServerConfig $GeneratedCfg
    Assert-Equal $gen8c['password'] 'custom123' 'Override password= deve funcionar no modo Steam'
    Assert-True ($r8c.Output -match 'Senha: custom123') "Convite Steam com override deve incluir senha. Saída:`n$($r8c.Output)"
    $Passados++
    Write-Host '  [OK] Teste 8' -ForegroundColor Green

    # ---- Teste 9: checagem automática de controles 3D (input profiles.json) ----
    Write-Host 'Teste 9: checagem de controles 3D em input profiles.json...' -ForegroundColor Cyan
    if (Test-Path -LiteralPath $CfgLocalCopy) { Remove-Item -LiteralPath $CfgLocalCopy -Force }
    $InputProfilesCopy = Join-Path $SavesDir 'input profiles.json'

    # 9a: sem input profiles.json -> avisa os 4 controles
    if (Test-Path -LiteralPath $InputProfilesCopy) { Remove-Item -LiteralPath $InputProfilesCopy -Force }
    $r9a = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'steam', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') 's'
    Assert-Equal $r9a.Code 0 "Teste 9a saiu com código diferente de 0. Saída:`n$($r9a.Output)"
    foreach ($nomeCtrl in @('Free Cursor', 'Crouch', 'Third Person Camera', '3D Settings', 'Settings > Controls')) {
        Assert-True ($r9a.Output -match [regex]::Escape($nomeCtrl)) "Teste 9a deveria avisar '$nomeCtrl'. Saída:`n$($r9a.Output)"
    }

    # 9b: parcialmente configurado -> avisa só os faltantes
    $perfilParcial = @'
{
  "Selected Profile": "Custom",
  "Custom": {
    "Mouse And Keyboard": {
      "TerraVoxel/ToggleCursor": ["LeftAlt"],
      "TerraVoxel: Crouch": ["LeftControl"],
      "TerraVoxel/ThirdPerson": []
    }
  }
}
'@
    [IO.File]::WriteAllText($InputProfilesCopy, $perfilParcial, $Utf8NoBom)
    $r9b = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'steam', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') 's'
    Assert-Equal $r9b.Code 0 "Teste 9b saiu com código diferente de 0. Saída:`n$($r9b.Output)"
    Assert-True ($r9b.Output -match 'Third Person Camera') "Teste 9b deveria avisar 'Third Person Camera'. Saída:`n$($r9b.Output)"
    Assert-True ($r9b.Output -match '3D Settings') "Teste 9b deveria avisar '3D Settings'. Saída:`n$($r9b.Output)"
    Assert-True ($r9b.Output -notmatch 'Free Cursor') "Teste 9b não deveria avisar 'Free Cursor'. Saída:`n$($r9b.Output)"
    Assert-True ($r9b.Output -notmatch 'Crouch') "Teste 9b não deveria avisar 'Crouch'. Saída:`n$($r9b.Output)"

    # 9c: todos configurados (incluindo um em Gamepad) -> sem aviso
    $perfilCompleto = @'
{
  "Selected Profile": "Custom",
  "Custom": {
    "Mouse And Keyboard": {
      "TerraVoxel/ToggleCursor": ["LeftAlt"],
      "TerraVoxel: Crouch": ["LeftControl"],
      "TerraVoxel/ThirdPerson": ["V"]
    },
    "Gamepad": {
      "TerraVoxel: 3D Settings": ["LeftStick"]
    }
  }
}
'@
    [IO.File]::WriteAllText($InputProfilesCopy, $perfilCompleto, $Utf8NoBom)
    $r9c = Invoke-PsScript $PsExe $LauncherCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-Modo', 'steam', '-SemBackup', '-Direto', '-SemChecarMods', '-NoDashboard') 's'
    Assert-Equal $r9c.Code 0 "Teste 9c saiu com código diferente de 0. Saída:`n$($r9c.Output)"
    Assert-True ($r9c.Output -notmatch 'sem tecla definida') "Teste 9c não deveria exibir aviso de controles. Saída:`n$($r9c.Output)"
    $Passados++
    Write-Host '  [OK] Teste 9' -ForegroundColor Green

    # ---- Teste 10: dashboard HTTP local, auth por token (403), status, command, action e parsing de log ----
    Write-Host 'Teste 10: dashboard local (auth por token, API, log parsing e backups)...' -ForegroundColor Cyan
    . $ScriptDashboard
    $dashPort = Get-FreeLocalPort 17780 30
    Assert-True ($dashPort -gt 0) 'Não encontrou porta livre para teste do dashboard'
    $dashToken = New-DashboardToken
    Assert-Equal $dashToken.Length 32 'Token do dashboard deve ter 32 hex chars'
    $dashLog = Join-Path $TempRoot 'dash-test.log'
    $htmlFile = Join-Path $ServidorSrc 'dashboard.html'
    $logoFile = Join-Path $RepoRoot 'assets\xablaria-icon.png'
    $dashState = New-DashboardState 'TerraCraft' 'steam' 7777 8 $BackupsDir $dashLog $dashToken $logoFile $htmlFile
    $dashHandle = Start-DashboardServer $dashState $dashPort
    try {
        $baseUrl = "http://127.0.0.1:$dashPort"

        # GET / returns dashboard HTML
        $htmlResp = Invoke-WebRequest -Uri "$baseUrl/" -UseBasicParsing -TimeoutSec 5
        Assert-Equal ([int]$htmlResp.StatusCode) 200 'GET / deveria retornar 200'
        Assert-True ($htmlResp.Content -match 'Painel do servidor Xablaria') 'HTML do dashboard incorreto'

        # GET /api/status without token returns 403
        $got403 = $false
        try {
            [void](Invoke-WebRequest -Uri "$baseUrl/api/status" -UseBasicParsing -TimeoutSec 5)
        } catch {
            if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 403) { $got403 = $true }
        }
        Assert-True $got403 'GET /api/status sem token deveria retornar 403'

        # Feed log lines and verify state/players/errorCount parsing (including ANSI stripping)
        $ansiReady = ([char]27) + '[H' + ([char]27) + '[2JServer started'
        Add-DashboardLog $dashState $ansiReady
        Add-DashboardLog $dashState 'Alice has joined.'
        Add-DashboardLog $dashState 'Bob has joined.'
        Add-DashboardLog $dashState 'Alice has left.'
        Add-DashboardLog $dashState 'Error: sample failure'
        Add-DashboardLog $dashState '[Conquista] Bob desbloqueou: Madeira!!'
        Add-DashboardLog $dashState 'Servidor inicializado.'
        Add-DashboardLog $dashState 'Thales entrou.'
        Add-DashboardLog $dashState 'Thales saiu.'
        # Chat text must never become a player, an error, or a state change
        $dashState.state = 'starting'
        Add-DashboardLog $dashState '<Bob> Server started'
        Assert-Equal $dashState.state 'starting' 'Chat com "Server started" não pode mudar o estado'
        $dashState.state = 'online'
        Add-DashboardLog $dashState '<Bob> Ana entrou.'
        Add-DashboardLog $dashState '<Bob> fatal error'

        $headers = @{ 'X-Xablaria-Token' = $dashToken }
        $st = Invoke-RestMethod -Uri "$baseUrl/api/status?since=0" -Headers $headers -TimeoutSec 5
        Assert-Equal $st.state 'online' 'Estado deveria mudar para online após Server started'
        $readyLog = $st.logs | Where-Object { $_.level -eq 'ready' } | Select-Object -First 1
        Assert-True ($null -ne $readyLog -and $readyLog.text -eq 'Server started') 'Códigos ANSI deveriam ser removidos de Server started'
        $ptReadyLog = $st.logs | Where-Object { $_.text -eq 'Servidor inicializado.' } | Select-Object -First 1
        Assert-True ($null -ne $ptReadyLog -and $ptReadyLog.level -eq 'ready') 'Linha PT-BR Servidor inicializado. deveria ter level=ready'
        $ptJoinLog = $st.logs | Where-Object { $_.text -eq 'Thales entrou.' } | Select-Object -First 1
        Assert-True ($null -ne $ptJoinLog -and $ptJoinLog.level -eq 'join') 'Linha PT-BR entrou. deveria ter level=join'
        $ptLeaveLog = $st.logs | Where-Object { $_.text -eq 'Thales saiu.' } | Select-Object -First 1
        Assert-True ($null -ne $ptLeaveLog -and $ptLeaveLog.level -eq 'leave') 'Linha PT-BR saiu. deveria ter level=leave'
        Assert-Equal (@($st.players) -join ',') 'Bob' 'Jogadores online deveria conter apenas Bob após Alice e Thales saírem'
        Assert-Equal ([int]$st.errorCount) 1 'errorCount deveria ser 1'
        Assert-True ($st.logs.Count -ge 6) 'Deveria retornar ao menos 6 linhas de log'
        $achLog = $st.logs | Where-Object { $_.text -match '^\[Conquista\]' } | Select-Object -First 1
        Assert-True ($null -ne $achLog -and $achLog.level -eq 'achievement') 'Linha [Conquista] deveria ter level=achievement'
        foreach ($chatLine in @('<Bob> Server started', '<Bob> Ana entrou.', '<Bob> fatal error')) {
            $chatLog = $st.logs | Where-Object { $_.text -eq $chatLine } | Select-Object -First 1
            Assert-True ($null -ne $chatLog -and $chatLog.level -eq 'chat') "Linha '$chatLine' deveria ter level=chat"
        }
        Assert-True ($st.backups.Count -ge 1) 'Deveria listar backups existentes'

        # POST /api/command enqueues sanitized command
        $cmdResp = Invoke-RestMethod -Method Post -Uri "$baseUrl/api/command" -Headers $headers -ContentType 'application/json' -Body '{"command":"say hello\r\nworld"}' -TimeoutSec 5
        Assert-True $cmdResp.ok 'POST /api/command deveria retornar ok=true'
        Assert-Equal ($dashState.commandQueue.Dequeue()) 'say helloworld' 'CR/LF deve ser removido de comandos'

        # POST /api/action backup and stop
        $actResp = Invoke-RestMethod -Method Post -Uri "$baseUrl/api/action" -Headers $headers -ContentType 'application/json' -Body '{"action":"backup"}' -TimeoutSec 5
        Assert-True $actResp.ok 'POST /api/action backup deveria retornar ok=true'
        Assert-Equal ($dashState.actionQueue.Dequeue()) 'backup' 'Action backup deveria entrar na fila'

        $stopResp = Invoke-RestMethod -Method Post -Uri "$baseUrl/api/action" -Headers $headers -ContentType 'application/json' -Body '{"action":"stop"}' -TimeoutSec 5
        Assert-True $stopResp.ok 'POST /api/action stop deveria retornar ok=true'
        Assert-Equal ($dashState.commandQueue.Dequeue()) 'exit' 'Action stop deveria enfileirar exit'
        Assert-Equal $dashState.state 'stopping' 'Estado deveria mudar para stopping após action stop'
    } finally {
        Stop-DashboardServer $dashHandle
    }
    $Passados++
    Write-Host '  [OK] Teste 10' -ForegroundColor Green

    # ---- Teste 11: Get-ServerLaunchSpec (busybox64.exe) e integração ao vivo launcher + dashboard ----
    Write-Host 'Teste 11: launch spec (busybox64.exe) e integração ao vivo server.ps1 + dashboard...' -ForegroundColor Cyan

    # 11a: Get-ServerLaunchSpec com e sem LaunchUtils\busybox64.exe
    $bbDir = Join-Path $TempRoot 'tml-busybox'
    $bbUtils = Join-Path $bbDir 'LaunchUtils'
    New-Item -ItemType Directory -Force -Path $bbUtils | Out-Null
    [IO.File]::WriteAllText((Join-Path $bbUtils 'busybox64.exe'), 'stub', $Utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $bbDir 'start-tModLoaderServer.sh'), '#!/bin/sh', $Utf8NoBom)

    $specBb = Get-ServerLaunchSpec $bbDir @('-steam', '-lobby', 'friends') $true
    Assert-True ($specBb.FileName.EndsWith('LaunchUtils\busybox64.exe')) "FileName deveria apontar para busybox64.exe: $($specBb.FileName)"
    Assert-Equal $specBb.Arguments 'bash ./start-tModLoaderServer.sh -steam -lobby friends -config serverconfig-3d.txt' 'Arguments busybox64 incorretos'
    Assert-True ([string]$specBb.Env['WINDOWS_MAJOR'] -ne '') 'WINDOWS_MAJOR deveria estar definido no Env'

    $specFallback = Get-ServerLaunchSpec $TmlDir @('-nosteam') $true
    Assert-Equal $specFallback.FileName 'cmd.exe' 'Sem busybox64.exe deveria usar cmd.exe'
    Assert-True ($specFallback.Arguments -match 'start-tModLoaderServer\.bat') "Fallback deveria chamar start-tModLoaderServer.bat: $($specFallback.Arguments)"

    # 11b: execução real de server.ps1 COM dashboard (sem -NoDashboard, usando -NoBrowser)
    $liveStdinLog = Join-Path $TempRoot 'live-stdin.txt'
    $liveStubPs1 = Join-Path $TmlDir 'stub-server.ps1'
    $stubPs1Body = @"
`$logFile = '$($liveStdinLog.Replace("'", "''"))'
`$utf8NoBom = New-Object Text.UTF8Encoding `$false
Write-Output 'Servidor inicializado.'
[Console]::Out.Flush()
while (`$true) {
    `$line = [Console]::ReadLine()
    if (`$null -eq `$line) { break }
    `$hasBom = (`$line.Length -gt 0 -and [int][char]`$line[0] -eq 0xFEFF)
    [IO.File]::AppendAllText(`$logFile, ("BOM={0}|LINE={1}``r``n" -f `$hasBom, `$line), `$utf8NoBom)
    Write-Output ("ECHO:" + `$line)
    [Console]::Out.Flush()
    if (`$line.Trim().ToLowerInvariant() -eq 'exit') { break }
}
"@
    [IO.File]::WriteAllText($liveStubPs1, $stubPs1Body, $Utf8NoBom)
    $liveStubBat = "@echo off`r`n`"$PsExe`" -NoProfile -ExecutionPolicy Bypass -File `"$liveStubPs1`"`r`n"
    [IO.File]::WriteAllText((Join-Path $TmlDir 'start-tModLoaderServer.bat'), $liveStubBat, $Utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $PkgDir 'config.local.txt'), "port=17777`r`n", $Utf8NoBom)

    $livePsi = New-Object Diagnostics.ProcessStartInfo
    $livePsi.FileName = $PsExe
    $livePsi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$LauncherCopy`" -PastaTml `"$TmlDir`" -PastaSaves `"$SavesDir`" -Modo ip -SemBackup -Direto -SemChecarMods -NoBrowser"
    $livePsi.WorkingDirectory = $PkgDir
    $livePsi.UseShellExecute = $false
    $livePsi.RedirectStandardInput = $true
    $livePsi.RedirectStandardOutput = $true
    $livePsi.RedirectStandardError = $true
    $livePsi.CreateNoWindow = $true

    $liveProc = New-Object Diagnostics.Process
    $liveProc.StartInfo = $livePsi
    $liveDashUrl = $null
    $readyBannerFound = $false
    $liveOut = New-Object System.Collections.Generic.List[string]
    try {
        [void]$liveProc.Start()
        $outReadTask = $liveProc.StandardOutput.ReadLineAsync()
        $deadline = (Get-Date).AddSeconds(15)
        while ((Get-Date) -lt $deadline -and (-not $liveDashUrl -or -not $readyBannerFound)) {
            if ($outReadTask -and $outReadTask.Wait(200)) {
                $ln = $outReadTask.Result
                if ($null -eq $ln) { break }
                $liveOut.Add($ln)
                if ($ln -match 'Dashboard local:\s*(http://127\.0\.0\.1:\d+/\?token=[0-9a-f]+)') {
                    $liveDashUrl = $Matches[1]
                }
                if ($ln -match 'Dashboard local pronto') {
                    $readyBannerFound = $true
                }
                $outReadTask = $liveProc.StandardOutput.ReadLineAsync()
            } elseif ($liveProc.HasExited) {
                break
            }
        }
        Assert-True ($null -ne $liveDashUrl) "Não encontrou URL do dashboard na saída. Linhas:`n$($liveOut -join "`n")"
        Assert-True $readyBannerFound "Não exibiu 'Dashboard local pronto' após Servidor inicializado. Linhas:`n$($liveOut -join "`n")"

        $uriObj = [Uri]$liveDashUrl
        $liveBase = "http://127.0.0.1:$($uriObj.Port)"
        $liveToken = $uriObj.Query.TrimStart('?').Replace('token=', '')
        $liveHeaders = @{ 'X-Xablaria-Token' = $liveToken }

        $online = $false
        $pollEnd = (Get-Date).AddSeconds(10)
        while ((Get-Date) -lt $pollEnd -and -not $online) {
            try {
                $lst = Invoke-RestMethod -Uri "$liveBase/api/status?since=0" -Headers $liveHeaders -TimeoutSec 3
                if ($lst.state -eq 'online') { $online = $true }
            } catch {}
            if (-not $online) { Start-Sleep -Milliseconds 200 }
        }
        Assert-True $online 'Dashboard ao vivo não chegou ao estado online'

        $cmdR = Invoke-RestMethod -Method Post -Uri "$liveBase/api/command" -Headers $liveHeaders -ContentType 'application/json' -Body '{"command":"say teste"}' -TimeoutSec 5
        Assert-True $cmdR.ok 'POST /api/command falhou no teste ao vivo'

        $echoFound = $false
        $echoEnd = (Get-Date).AddSeconds(10)
        while ((Get-Date) -lt $echoEnd -and -not $echoFound) {
            try {
                $lst2 = Invoke-RestMethod -Uri "$liveBase/api/status?since=0" -Headers $liveHeaders -TimeoutSec 3
                if (@($lst2.logs | Where-Object { $_.text -eq 'ECHO:say teste' }).Count -ge 1) { $echoFound = $true }
            } catch {}
            if (-not $echoFound) { Start-Sleep -Milliseconds 200 }
        }
        Assert-True $echoFound 'Stub não ecoou ECHO:say teste via dashboard ao vivo'

        $stdinLines = [IO.File]::ReadAllLines($liveStdinLog, [Text.Encoding]::UTF8)
        Assert-True ($stdinLines.Count -ge 1) 'Stub não registrou comando recebido em stdin'
        Assert-True ($stdinLines[0] -eq 'BOM=False|LINE=say teste') "Primeiro comando em stdin tinha BOM ou valor inesperado: $($stdinLines[0])"

        $stopR = Invoke-RestMethod -Method Post -Uri "$liveBase/api/action" -Headers $liveHeaders -ContentType 'application/json' -Body '{"action":"stop"}' -TimeoutSec 5
        Assert-True $stopR.ok 'POST /api/action stop falhou no teste ao vivo'

        $exited = $liveProc.WaitForExit(15000)
        Assert-True $exited 'server.ps1 não encerrou em até 15s após action stop'
        Assert-Equal $liveProc.ExitCode 0 "server.ps1 saiu com código inesperado: $($liveProc.ExitCode)"
    } finally {
        try {
            if ($liveProc -and -not $liveProc.HasExited) {
                $liveProc.Kill()
                [void]$liveProc.WaitForExit(5000)
            }
        } catch {}
        try { if ($liveProc) { $liveProc.Dispose() } } catch {}
    }
    $Passados++
    Write-Host '  [OK] Teste 11' -ForegroundColor Green

    # ---- Teste 12: backup do painel espera o mundo terminar de salvar ----
    Write-Host 'Teste 12: espera do save antes do backup do painel...' -ForegroundColor Cyan
    $astTokens = $null; $astErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($ScriptLauncher, [ref]$astTokens, [ref]$astErrors)
    foreach ($nomeFn in @('Obter-AssinaturaMundo', 'Testar-MundoSalvo', 'Eh-IpPrivado')) {
        $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $nomeFn }, $true)
        Assert-True ($null -ne $fn) "Função $nomeFn não encontrada"
        . ([scriptblock]::Create($fn.Extent.Text))
    }

    $sig1 = Obter-AssinaturaMundo $WorldsDir 'TerraCraft'
    Assert-Equal (Obter-AssinaturaMundo $WorldsDir 'TerraCraft') $sig1 'Assinatura deveria ser estável sem mudanças'
    [IO.File]::WriteAllText((Join-Path $voxelDir 'chunk1.bin'), 'novo-voxel', $Utf8NoBom)
    Assert-True ((Obter-AssinaturaMundo $WorldsDir 'TerraCraft') -ne $sig1) 'Arquivo novo em .terravoxel deveria mudar a assinatura'

    $t0 = Get-Date
    $pend = @{ Inicio = $t0; Ultima = 'a'; UltimaMudanca = $t0; Mudou = $false }
    Assert-True (-not (Testar-MundoSalvo $pend 'a' $t0.AddSeconds(5))) 'Sem mudança ainda: deveria esperar'
    Assert-True (-not (Testar-MundoSalvo $pend 'b' $t0.AddSeconds(6))) 'Mundo acabou de mudar: deveria esperar'
    Assert-True (-not (Testar-MundoSalvo $pend 'c' $t0.AddSeconds(8))) 'Mundo ainda mudando: deveria esperar'
    Assert-True (-not (Testar-MundoSalvo $pend 'c' $t0.AddSeconds(10))) 'Parado há 2 s: deveria esperar'
    Assert-True (Testar-MundoSalvo $pend 'c' $t0.AddSeconds(11)) 'Parado há 3 s após mudar: deveria estar pronto'
    $pendIgual = @{ Inicio = $t0; Ultima = 'a'; UltimaMudanca = $t0; Mudou = $false }
    Assert-True (Testar-MundoSalvo $pendIgual 'a' $t0.AddSeconds(15)) 'Sem nenhuma mudança em 15 s: deveria seguir'
    $pendMax = @{ Inicio = $t0; Ultima = 'a'; UltimaMudanca = $t0; Mudou = $false }
    Assert-True (Testar-MundoSalvo $pendMax 'z' $t0.AddSeconds(120)) 'Limite de 120 s deveria liberar o backup'

    foreach ($ipPriv in @('10.0.0.5', '192.168.0.9', '172.16.1.1', '172.31.9.9')) { Assert-True (Eh-IpPrivado $ipPriv) "$ipPriv deveria ser privado" }
    foreach ($ipPub in @('8.8.8.8', '172.32.0.1', '100.100.1.1', '<seu-ip>')) { Assert-True (-not (Eh-IpPrivado $ipPub)) "$ipPub não deveria ser privado" }
    $Passados++
    Write-Host '  [OK] Teste 12' -ForegroundColor Green

    Write-Host "`nResultado: $Passados/12 testes passaram!" -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
