# Testes automatizados do iniciador client/ (compativel com Windows PowerShell 5.1 e PowerShell 7+).
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ClienteSrc = Join-Path $RepoRoot 'client'
$ScriptCliente = Join-Path $ClienteSrc 'client.ps1'
$PsExe = (Get-Process -Id $PID).Path
$Utf8NoBom = New-Object Text.UTF8Encoding $false

function Assert-True($cond, $msg) {
    if (-not $cond) { throw "FALHA: $msg" }
}

function Assert-Equal($actual, $expected, $msg) {
    if ($actual -ne $expected) {
        throw "FALHA: $msg (esperado='$expected', obtido='$actual')"
    }
}

function Invoke-PsScript($exe, $scriptPath, $scriptArgs, $stdinText) {
    if ($null -ne $stdinText) {
        $output = ($stdinText | & $exe -NoProfile -ExecutionPolicy Bypass -File $scriptPath @scriptArgs 2>&1 | Out-String)
    } else {
        $output = (& $exe -NoProfile -ExecutionPolicy Bypass -File $scriptPath @scriptArgs 2>&1 | Out-String)
    }
    return @{ Code = $LASTEXITCODE; Output = $output }
}

# 0. Checagem de sintaxe (AST parser)
Write-Host 'Verificando sintaxe de client.ps1...' -ForegroundColor Cyan
$tokens = $null
$errors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($ScriptCliente, [ref]$tokens, [ref]$errors)
Assert-Equal $errors.Count 0 "Erros de sintaxe em $ScriptCliente`: $($errors | Out-String)"
Write-Host '  [OK] Parser limpo para client.ps1' -ForegroundColor Green

$TempRoot = Join-Path ([IO.Path]::GetTempPath()) ("Xablaria Cliente Test " + [guid]::NewGuid().ToString('N').Substring(0, 8))
$Passados = 0

try {
    $PkgDir = Join-Path $TempRoot 'client'
    $SteamAppsDir = Join-Path $TempRoot 'Program Files (x86)\Steam\steamapps'
    $TmlDir = Join-Path $SteamAppsDir 'common\tModLoader'
    $WorkshopDir = Join-Path $SteamAppsDir 'workshop'
    $AcfPath = Join-Path $WorkshopDir 'appworkshop_1281930.acf'
    $SavesDir = Join-Path $TempRoot 'My Games\Terraria\tModLoader'
    $G2aDir = Join-Path $PkgDir 'Guide2Achieve'
    $G2aExe = Join-Path $G2aDir 'Guide2Achieve.exe'
    $InputProfiles = Join-Path $SavesDir 'input profiles.json'
    $ClienteCopy = Join-Path $PkgDir 'client.ps1'

    New-Item -ItemType Directory -Force -Path $PkgDir, $TmlDir, $WorkshopDir, $SavesDir, $G2aDir | Out-Null
    Copy-Item -Path (Join-Path $ClienteSrc '*') -Destination $PkgDir -Recurse -Force
    [IO.File]::WriteAllText((Join-Path $TmlDir 'tModLoader.dll'), 'stub', $Utf8NoBom)
    [IO.File]::WriteAllText($G2aExe, 'stub-exe', $Utf8NoBom)

    $acfCompleto = @"
"AppWorkshop"
{
	"WorkshopItemsInstalled"
	{
		"3856027527"
		{
			"size"		"6623756"
			"timeupdated"		"2000"
		}
		"3021379176"
		{
			"size"		"123456"
			"timeupdated"		"2000"
		}
	}
}
"@
    [IO.File]::WriteAllText($AcfPath, $acfCompleto, $Utf8NoBom)

    $perfilCompleto = @'
{
  "Selected Profile": "Custom",
  "Custom": {
    "Mouse And Keyboard": {
      "TerraVoxel/ToggleCursor": ["LeftAlt"],
      "TerraVoxel: Crouch": ["LeftControl"],
      "TerraVoxel/ThirdPerson": ["V"],
      "TerraVoxel/OpenSettings": ["O"]
    }
  }
}
'@
    [IO.File]::WriteAllText($InputProfiles, $perfilCompleto, $Utf8NoBom)

    # ---- Teste 1: tudo OK ----
    Write-Host 'Teste 1: tudo instalado e configurado...' -ForegroundColor Cyan
    $r1 = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo', '-Direto') $null
    Assert-Equal $r1.Code 0 "Teste 1 falhou. Saída:`n$($r1.Output)"
    Assert-True ($r1.Output -match '\[OK\] tModLoader encontrado') "Faltou OK do tModLoader. Saída:`n$($r1.Output)"
    Assert-True ($r1.Output -match '\[OK\] Mods instalados: 3D Terraria, Steam Achievement Fix') "Faltou OK dos mods. Saída:`n$($r1.Output)"
    Assert-True ($r1.Output -match '\[OK\] Guide2Achieve pronto') "Faltou OK do Guide2Achieve. Saída:`n$($r1.Output)"
    Assert-True ($r1.Output -match '\[OK\] Controles 3D configurados') "Faltou OK dos controles. Saída:`n$($r1.Output)"
    $Passados++
    Write-Host '  [OK] Teste 1' -ForegroundColor Green

    # ---- Teste 2: tModLoader ausente ----
    Write-Host 'Teste 2: tModLoader ausente...' -ForegroundColor Cyan
    $TmlInexistente = Join-Path $TempRoot 'nao-existe\tModLoader'
    $r2 = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlInexistente, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo', '-Direto') $null
    Assert-Equal $r2.Code 1 "Teste 2 deveria sair com código 1. Saída:`n$($r2.Output)"
    Assert-True ($r2.Output -match 'tModLoader') "Teste 2 deveria citar tModLoader. Saída:`n$($r2.Output)"
    $Passados++
    Write-Host '  [OK] Teste 2' -ForegroundColor Green

    # ---- Teste 3: mod opcional ausente só avisa; mod obrigatório faltando bloqueia (3a) ou permite pular (3b) ----
    Write-Host 'Teste 3: mod opcional ausente e mod obrigatório faltando...' -ForegroundColor Cyan
    $acfSemSaf = @"
"AppWorkshop"
{
	"WorkshopItemsInstalled"
	{
		"3856027527"
		{
			"size"		"6623756"
			"timeupdated"		"2000"
		}
	}
}
"@
    [IO.File]::WriteAllText($AcfPath, $acfSemSaf, $Utf8NoBom)
    $r3 = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo', '-Direto') $null
    Assert-Equal $r3.Code 0 "Teste 3: Steam Achievement Fix é opcional e não deveria bloquear. Saída:`n$($r3.Output)"
    Assert-True ($r3.Output -match '\[OPCIONAL\] Steam Achievement Fix') "Teste 3 deveria avisar do mod opcional. Saída:`n$($r3.Output)"
    Assert-True ($r3.Output -match '\[OK\] Mods instalados: 3D Terraria\s') "Teste 3 deveria confirmar 3D Terraria. Saída:`n$($r3.Output)"

    [IO.File]::WriteAllText($AcfPath, $acfSemSaf.Replace('3856027527', '3021379176'), $Utf8NoBom)
    $r3a = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo', '-Direto') $null
    Assert-Equal $r3a.Code 1 "Teste 3a deveria sair com código 1. Saída:`n$($r3a.Output)"
    Assert-True ($r3a.Output -match '3D Terraria: https') "Teste 3a deveria citar 3D Terraria. Saída:`n$($r3a.Output)"

    $r3b = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo') 'p'
    Assert-Equal $r3b.Code 0 "Teste 3b deveria permitir pular com 'p'. Saída:`n$($r3b.Output)"
    Assert-True ($r3b.Output -match 'Pulando verifica') "Teste 3b deveria avisar que pulou mods. Saída:`n$($r3b.Output)"
    [IO.File]::WriteAllText($AcfPath, $acfCompleto, $Utf8NoBom)
    $Passados++
    Write-Host '  [OK] Teste 3' -ForegroundColor Green

    # ---- Teste 4: Guide2Achieve.exe ausente (4a bloqueia em -Direto, 4b permite pular com 'p') ----
    Write-Host 'Teste 4: Guide2Achieve.exe ausente...' -ForegroundColor Cyan
    Remove-Item -LiteralPath $G2aExe -Force
    $r4a = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo', '-Direto') $null
    Assert-Equal $r4a.Code 1 "Teste 4a deveria sair com código 1. Saída:`n$($r4a.Output)"
    Assert-True ($r4a.Output -match 'Guide2Achieve\.exe') "Teste 4a deveria citar Guide2Achieve.exe. Saída:`n$($r4a.Output)"
    Assert-True ($r4a.Output -match 'releases/latest') "Teste 4a deveria incluir link da Release. Saída:`n$($r4a.Output)"

    $r4b = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo') 'p'
    Assert-Equal $r4b.Code 0 "Teste 4b deveria permitir continuar com 'p'. Saída:`n$($r4b.Output)"
    $r4c = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo') 's'
    Assert-Equal $r4c.Code 0 "Teste 4c deveria permitir continuar com 's'. Saída:`n$($r4c.Output)"
    [IO.File]::WriteAllText($G2aExe, 'stub-exe', $Utf8NoBom)
    $Passados++
    Write-Host '  [OK] Teste 4' -ForegroundColor Green

    # ---- Teste 5: controles 3D parcialmente configurados ----
    Write-Host 'Teste 5: controles 3D parcialmente configurados...' -ForegroundColor Cyan
    $perfilParcial = @'
{
  "Selected Profile": "Custom",
  "Custom": {
    "Mouse And Keyboard": {
      "TerraVoxel/ToggleCursor": ["LeftAlt"],
      "TerraVoxel: Crouch": ["LeftControl"]
    }
  }
}
'@
    [IO.File]::WriteAllText($InputProfiles, $perfilParcial, $Utf8NoBom)
    $r5 = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo', '-Direto') $null
    Assert-Equal $r5.Code 0 "Teste 5 falhou. Saída:`n$($r5.Output)"
    Assert-True ($r5.Output -match 'Third Person Camera') "Teste 5 deveria avisar Third Person Camera. Saída:`n$($r5.Output)"
    Assert-True ($r5.Output -match '3D Settings') "Teste 5 deveria avisar 3D Settings. Saída:`n$($r5.Output)"
    Assert-True ($r5.Output -match 'Settings > Controls') "Teste 5 deveria citar Settings > Controls. Saída:`n$($r5.Output)"
    Assert-True ($r5.Output -notmatch 'Free Cursor') "Teste 5 não deveria avisar Free Cursor. Saída:`n$($r5.Output)"
    Assert-True ($r5.Output -notmatch 'Crouch') "Teste 5 não deveria avisar Crouch. Saída:`n$($r5.Output)"
    [IO.File]::WriteAllText($InputProfiles, $perfilCompleto, $Utf8NoBom)
    $Passados++
    Write-Host '  [OK] Teste 5' -ForegroundColor Green

    # ---- Teste 6: execução real via play-xablaria.bat ----
    Write-Host 'Teste 6: execução real via play-xablaria.bat...' -ForegroundColor Cyan
    $batCmd = "play-xablaria.bat -PastaTml `"$TmlDir`" -PastaSaves `"$SavesDir`" -SemChecarMods -SemIniciarJogo -Direto"
    Push-Location -LiteralPath $PkgDir
    try {
        & cmd.exe /c $batCmd | Out-Null
        Assert-Equal $LASTEXITCODE 0 'play-xablaria.bat retornou código diferente de 0'
    } finally {
        Pop-Location
    }
    $Passados++
    Write-Host '  [OK] Teste 6' -ForegroundColor Green

    # ---- Teste 7: ACF com manifest + parsing de timeupdated ----
    Write-Host 'Teste 7: ACF com manifest e timeupdated...' -ForegroundColor Cyan
    $acfManifest = @"
"AppWorkshop"
{
	"NeedsUpdate"		"0"
	"NeedsDownload"		"0"
	"TimeLastFullCheck"		"2999999999"
	"WorkshopItemsInstalled"
	{
		"3856027527"
		{
			"size"		"4445136"
			"timeupdated"		"1798820340"
			"manifest"		"1026509344991006696"
		}
		"3021379176"
		{
			"size"		"72235"
			"timeupdated"		"1764533141"
			"manifest"		"5346868694095760981"
		}
	}
	"WorkshopItemDetails"
	{
		"3856027527"
		{
			"manifest"		"1026509344991006696"
			"timeupdated"		"1798820340"
			"latest_timeupdated"		"1798820340"
			"latest_manifest"		"1026509344991006696"
		}
		"3021379176"
		{
			"manifest"		"5346868694095760981"
			"timeupdated"		"1764533141"
			"latest_timeupdated"		"1764533141"
			"latest_manifest"		"5346868694095760981"
		}
	}
}
"@
    [IO.File]::WriteAllText($AcfPath, $acfManifest, $Utf8NoBom)
    $r7 = Invoke-PsScript $PsExe $ClienteCopy @('-PastaTml', $TmlDir, '-PastaSaves', $SavesDir, '-SemChecarMods', '-SemIniciarJogo', '-Direto') $null
    Assert-Equal $r7.Code 0 "Teste 7 falhou. Saída:`n$($r7.Output)"
    Assert-True ($r7.Output -match '\[OK\] Mods instalados: 3D Terraria, Steam Achievement Fix') "Teste 7 falhou ao ler ACF com manifest. Saída:`n$($r7.Output)"

    # Extrai Ler-WorkshopInstalados e Formatar-Epoch via AST para validar campos e fuso UTC
    $astTokens = $null; $astErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($ScriptCliente, [ref]$astTokens, [ref]$astErrors)
    $fnLer = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Ler-WorkshopInstalados' }, $true)
    $fnFmt = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Formatar-Epoch' }, $true)
    Assert-True ($null -ne $fnLer -and $null -ne $fnFmt) 'Funções Ler-WorkshopInstalados/Formatar-Epoch não encontradas'
    . ([scriptblock]::Create($fnLer.Extent.Text))
    . ([scriptblock]::Create($fnFmt.Extent.Text))
    $fnPacote = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Obter-PacoteRelease' }, $true)
    Assert-True ($null -ne $fnPacote) 'Função Obter-PacoteRelease não encontrada'
    . ([scriptblock]::Create($fnPacote.Extent.Text))
    $hashExemplo = ('AB' * 32)
    $baseExemplo = 'https://github.com/Taresu/TerraCraft/releases/download/v1/'
    $relExemplo = ('{"assets":[{"name":"c.zip","digest":"sha256:' + $hashExemplo + '","browser_download_url":"' + $baseExemplo + 'c.zip"},{"name":"sem.zip","digest":null,"browser_download_url":"' + $baseExemplo + 'sem.zip"},{"name":"fora.zip","digest":"sha256:' + $hashExemplo + '","browser_download_url":"https://example.com/fora.zip"}]}') | ConvertFrom-Json
    $pacoteOk = Obter-PacoteRelease $relExemplo 'c.zip'
    Assert-Equal $pacoteOk.Hash $hashExemplo.ToLowerInvariant() 'Hash da Release incorreto'
    Assert-Equal $pacoteOk.Url ($baseExemplo + 'c.zip') 'Link da Release incorreto'
    $relRenomeado = ($relExemplo | ConvertTo-Json -Depth 5).Replace('/Taresu/TerraCraft/', '/Taresu/Xablaria/') | ConvertFrom-Json
    Assert-Equal (Obter-PacoteRelease $relRenomeado 'c.zip').Url ($baseExemplo.Replace('/TerraCraft/', '/Xablaria/') + 'c.zip') 'Link da Release com o repositório renomeado deveria valer'
    $relOutroDono = ($relExemplo | ConvertTo-Json -Depth 5).Replace('/Taresu/TerraCraft/', '/Taresu-x/Xablaria/') | ConvertFrom-Json
    Assert-True ($null -eq (Obter-PacoteRelease $relOutroDono 'c.zip')) 'Obter-PacoteRelease deveria recusar outro dono'
    foreach ($ruim in @('sem.zip', 'fora.zip', 'nao-existe.zip')) {
        Assert-True ($null -eq (Obter-PacoteRelease $relExemplo $ruim)) "Obter-PacoteRelease deveria recusar $ruim"
    }
    $parsedAcf = Ler-WorkshopInstalados $AcfPath
    Assert-Equal $parsedAcf['3856027527'].NeedsUpdate '0' 'NeedsUpdate deveria ser 0'
    Assert-Equal $parsedAcf['3856027527'].NeedsDownload '0' 'NeedsDownload deveria ser 0'
    Assert-Equal $parsedAcf['3856027527'].TimeLastFullCheck ([long]2999999999) 'TimeLastFullCheck incorreto'
    Assert-Equal $parsedAcf['3856027527'].LatestManifest '1026509344991006696' 'LatestManifest incorreto'
    Assert-Equal $parsedAcf['3856027527'].LatestTimeUpdated ([long]1798820340) 'LatestTimeUpdated incorreto'
    $utcExpected = (New-Object DateTime 1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc)).AddSeconds(1798820340).ToLocalTime().ToString('dd/MM/yyyy HH:mm')
    Assert-Equal (Formatar-Epoch 1798820340) $utcExpected 'Formatar-Epoch não deveria deslocar fuso em +1h'

    $Passados++
    Write-Host '  [OK] Teste 7' -ForegroundColor Green

    Write-Host "`nResultado: $Passados/7 testes passaram!" -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
