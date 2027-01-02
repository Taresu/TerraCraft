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

$TempRoot = Join-Path ([IO.Path]::GetTempPath()) ("TerraCraft Test " + [guid]::NewGuid().ToString('N').Substring(0, 8))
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

    # Mundos: Mundo2D mais recente e TerraCraft (3D) mais antigo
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
    Assert-Equal $gen['motd'] 'Bem-vindos ao TerraCraft!' 'motd padrão'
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
    $logoFile = Join-Path $RepoRoot 'assets\terracraft-logo.png'
    $dashState = New-DashboardState 'TerraCraft' 'steam' 7777 8 $BackupsDir $dashLog $dashToken $logoFile $htmlFile
    $dashHandle = Start-DashboardServer $dashState $dashPort
    try {
        $baseUrl = "http://127.0.0.1:$dashPort"

        # GET / returns dashboard HTML
        $htmlResp = Invoke-WebRequest -Uri "$baseUrl/" -UseBasicParsing -TimeoutSec 5
        Assert-Equal ([int]$htmlResp.StatusCode) 200 'GET / deveria retornar 200'
        Assert-True ($htmlResp.Content -match 'TerraCraft Server Dashboard') 'HTML do dashboard incorreto'

        # GET /api/status without token returns 403
        $got403 = $false
        try {
            [void](Invoke-WebRequest -Uri "$baseUrl/api/status" -UseBasicParsing -TimeoutSec 5)
        } catch {
            if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 403) { $got403 = $true }
        }
        Assert-True $got403 'GET /api/status sem token deveria retornar 403'

        # Feed log lines and verify state/players/errorCount parsing
        Add-DashboardLog $dashState 'Server started'
        Add-DashboardLog $dashState 'Alice has joined.'
        Add-DashboardLog $dashState 'Bob has joined.'
        Add-DashboardLog $dashState 'Alice has left.'
        Add-DashboardLog $dashState 'Error: sample failure'
        Add-DashboardLog $dashState '[Conquista] Bob desbloqueou: Madeira!!'

        $headers = @{ 'X-TerraCraft-Token' = $dashToken }
        $st = Invoke-RestMethod -Uri "$baseUrl/api/status?since=0" -Headers $headers -TimeoutSec 5
        Assert-Equal $st.state 'online' 'Estado deveria mudar para online após Server started'
        Assert-Equal (@($st.players) -join ',') 'Bob' 'Jogadores online deveria conter apenas Bob'
        Assert-Equal ([int]$st.errorCount) 1 'errorCount deveria ser 1'
        Assert-True ($st.logs.Count -ge 6) 'Deveria retornar ao menos 6 linhas de log'
        $achLog = $st.logs | Where-Object { $_.text -match '^\[Conquista\]' } | Select-Object -First 1
        Assert-True ($null -ne $achLog -and $achLog.level -eq 'achievement') 'Linha [Conquista] deveria ter level=achievement'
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

    Write-Host "`nResultado: $Passados/10 testes passaram!" -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
