# Local HTTP control dashboard for TerraCraft dedicated server (loopback 127.0.0.1 only).
# Compatible with Windows PowerShell 5.1+ and PowerShell 7+.

function New-DashboardToken {
    $bytes = New-Object byte[] 16
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    } finally {
        $rng.Dispose()
    }
    return (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Get-FreeLocalPort([int]$StartPort = 7778, [int]$Count = 20) {
    for ($p = $StartPort; $p -lt ($StartPort + $Count); $p++) {
        $listener = $null
        try {
            $listener = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback, $p)
            $listener.Start()
            $listener.Stop()
            return $p
        } catch {
            if ($listener) {
                try { $listener.Stop() } catch {}
            }
        }
    }
    return 0
}

function Test-DashboardToken([string]$Expected, [string]$Actual) {
    if (-not $Expected -or -not $Actual) { return $false }
    if ($Expected.Length -ne $Actual.Length) { return $false }
    $diff = 0
    for ($i = 0; $i -lt $Expected.Length; $i++) {
        $diff = $diff -bor ([int][char]$Expected[$i] -bxor [int][char]$Actual[$i])
    }
    return ($diff -eq 0)
}

function Get-LogLevel([string]$Line) {
    if (-not $Line) { return 'info' }
    # Chat first: a player could otherwise fake joins, errors, or the ready state by typing them.
    if ($Line -match '^<.+?>\s') { return 'chat' }
    if ($Line -match '(?i)\b(error|exception|fatal|crash|failed)\b') { return 'error' }
    if ($Line -match '(?i)\b(warn|warning|aviso)\b') { return 'warn' }
    if ($Line -match '(has joined|entrou)\.$') { return 'join' }
    if ($Line -match '(has left|saiu)\.$') { return 'leave' }
    if ($Line -match 'Server started|Servidor inicializado\.?') { return 'ready' }
    if ($Line -match '^\[(Conquista|Achievement)\]') { return 'achievement' }
    return 'info'
}

function New-DashboardState($World, $Mode, $Port, $MaxPlayers, $BackupsDir, $LogPath, $Token, $LogoPath, $HtmlPath) {
    return [hashtable]::Synchronized(@{
        state          = 'starting'
        world          = [string]$World
        mode           = [string]$Mode
        port           = [int]$Port
        maxPlayers     = [int]$MaxPlayers
        startedAt      = (Get-Date).ToUniversalTime().ToString('o')
        startedEpochMs = [long]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
        players        = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
        logs           = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
        nextSeq        = 1
        errorCount     = 0
        commandQueue   = [System.Collections.Queue]::Synchronized((New-Object System.Collections.Queue))
        actionQueue    = [System.Collections.Queue]::Synchronized((New-Object System.Collections.Queue))
        backupsDir     = [string]$BackupsDir
        logPath        = [string]$LogPath
        token          = [string]$Token
        logoPath       = [string]$LogoPath
        htmlPath       = [string]$HtmlPath
        running        = $true
        lockObj        = (New-Object object)
    })
}

function Add-DashboardLog($State, [string]$Line, [string]$ForcedLevel = '') {
    if ($null -eq $State -or $null -eq $Line) { return }
    $clean = ($Line -replace '\x1b\[[0-9;?]*[ -/]*[@-~]', '') -replace '\r', ''
    if ($clean -eq '') { return }

    $level = if ($ForcedLevel) { $ForcedLevel } else { Get-LogLevel $clean }
    $ts = (Get-Date).ToString('HH:mm:ss')

    [System.Threading.Monitor]::Enter($State.lockObj)
    try {
        $entry = @{
            seq   = [int]$State.nextSeq
            ts    = $ts
            level = $level
            text  = $clean
        }
        $State.nextSeq = [int]$State.nextSeq + 1
        [void]$State.logs.Add($entry)
        while ($State.logs.Count -gt 500) {
            $State.logs.RemoveAt(0)
        }

        if ($level -eq 'error') {
            $State.errorCount = [int]$State.errorCount + 1
        }
        if ($level -eq 'chat') {
            # Player text never changes the server state or the player list.
        } elseif ($clean -match 'Server started|Servidor inicializado\.?') {
            $State.state = 'online'
        } elseif ($clean -match '^(.+?)\s+(has joined|entrou)\.$') {
            $player = $Matches[1].Trim()
            if ($player -and -not $State.players.Contains($player)) {
                [void]$State.players.Add($player)
            }
        } elseif ($clean -match '^(.+?)\s+(has left|saiu)\.$') {
            $player = $Matches[1].Trim()
            if ($player -and $State.players.Contains($player)) {
                $State.players.Remove($player)
            }
        }

        if ($State.logPath) {
            try {
                $utf8NoBom = New-Object Text.UTF8Encoding $false
                [IO.File]::AppendAllText($State.logPath, "[$ts] $clean`r`n", $utf8NoBom)
            } catch {
                # Do not interrupt server execution if log append fails transiently.
            }
        }
    } finally {
        [System.Threading.Monitor]::Exit($State.lockObj)
    }
}

function Start-DashboardServer($State, [int]$Port) {
    $listener = New-Object Net.HttpListener
    $prefix = "http://127.0.0.1:$Port/"
    $listener.Prefixes.Add($prefix)
    $listener.Start()

    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs

    [void]$ps.AddScript({
        param($Listener, $State)

        $utf8NoBom = New-Object Text.UTF8Encoding $false

        function Send-Bytes($Resp, [int]$Code, [string]$ContentType, [byte[]]$Bytes, [hashtable]$Headers) {
            $Resp.StatusCode = $Code
            $Resp.ContentType = $ContentType
            $Resp.Headers['Cache-Control'] = 'no-store'
            $Resp.Headers['X-Content-Type-Options'] = 'nosniff'
            if ($Headers) {
                foreach ($k in $Headers.Keys) {
                    $Resp.Headers[$k] = $Headers[$k]
                }
            }
            $Resp.ContentLength64 = $Bytes.Length
            $Resp.OutputStream.Write($Bytes, 0, $Bytes.Length)
            $Resp.OutputStream.Close()
        }

        function Send-Json($Resp, [int]$Code, $Obj) {
            $json = $Obj | ConvertTo-Json -Depth 5 -Compress
            $bytes = $utf8NoBom.GetBytes($json)
            Send-Bytes $Resp $Code 'application/json; charset=utf-8' $bytes $null
        }

        function Check-Token($Expected, $Actual) {
            if (-not $Expected -or -not $Actual) { return $false }
            if ($Expected.Length -ne $Actual.Length) { return $false }
            $diff = 0
            for ($i = 0; $i -lt $Expected.Length; $i++) {
                $diff = $diff -bor ([int][char]$Expected[$i] -bxor [int][char]$Actual[$i])
            }
            return ($diff -eq 0)
        }

        function Read-Body($Req) {
            $sr = New-Object IO.StreamReader ($Req.InputStream, [Text.Encoding]::UTF8)
            try { return $sr.ReadToEnd() } finally { $sr.Dispose() }
        }

        function Get-Backups($BackupsDir, $WorldName) {
            $items = @()
            if ($BackupsDir -and (Test-Path -LiteralPath $BackupsDir)) {
                $pattern = if ($WorldName) { '^' + [regex]::Escape($WorldName) + '-\d{8}-\d{6}\.zip$' } else { '\.zip$' }
                $files = @(Get-ChildItem -LiteralPath $BackupsDir -Filter '*.zip' -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -match $pattern } |
                    Sort-Object LastWriteTime -Descending | Select-Object -First 20)
                foreach ($f in $files) {
                    $items += @{
                        name      = $f.Name
                        sizeBytes = [long]$f.Length
                        updatedAt = $f.LastWriteTime.ToString('dd/MM/yyyy HH:mm:ss')
                    }
                }
            }
            return $items
        }

        function Append-Log($St, [string]$Text, [string]$Level) {
            $ts = (Get-Date).ToString('HH:mm:ss')
            [System.Threading.Monitor]::Enter($St.lockObj)
            try {
                [void]$St.logs.Add(@{
                    seq   = [int]$St.nextSeq
                    ts    = $ts
                    level = $Level
                    text  = $Text
                })
                $St.nextSeq = [int]$St.nextSeq + 1
                while ($St.logs.Count -gt 500) { $St.logs.RemoveAt(0) }
                if ($St.logPath) {
                    try { [IO.File]::AppendAllText($St.logPath, "[$ts] $Text`r`n", $utf8NoBom) } catch {}
                }
            } finally {
                [System.Threading.Monitor]::Exit($St.lockObj)
            }
        }

        $actionMap = @{
            'save'     = 'save'
            'dawn'     = 'dawn'
            'noon'     = 'noon'
            'dusk'     = 'dusk'
            'midnight' = 'midnight'
            'playing'  = 'playing'
            'stop'     = 'exit'
        }

        while ($State.running -and $Listener.IsListening) {
            $ctx = $null
            try {
                $ctx = $Listener.GetContext()
            } catch {
                if (-not $State.running) { break }
                continue
            }

            try {
                $req = $ctx.Request
                $resp = $ctx.Response
                $path = $req.Url.AbsolutePath

                if ($req.HttpMethod -eq 'GET' -and ($path -eq '/' -or $path -eq '/index.html')) {
                    if ($State.htmlPath -and (Test-Path -LiteralPath $State.htmlPath)) {
                        $htmlBytes = [IO.File]::ReadAllBytes($State.htmlPath)
                        $csp = "default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self'; connect-src 'self'; base-uri 'none'; form-action 'none';"
                        Send-Bytes $resp 200 'text/html; charset=utf-8' $htmlBytes @{ 'Content-Security-Policy' = $csp }
                    } else {
                        Send-Bytes $resp 404 'text/plain; charset=utf-8' ($utf8NoBom.GetBytes('dashboard.html not found')) $null
                    }
                    continue
                }

                if ($req.HttpMethod -eq 'GET' -and $path -eq '/logo.png') {
                    if ($State.logoPath -and (Test-Path -LiteralPath $State.logoPath)) {
                        $pngBytes = [IO.File]::ReadAllBytes($State.logoPath)
                        Send-Bytes $resp 200 'image/png' $pngBytes $null
                    } else {
                        Send-Bytes $resp 404 'text/plain; charset=utf-8' ($utf8NoBom.GetBytes('Not found')) $null
                    }
                    continue
                }

                if ($path -like '/api/*') {
                    $hdrToken = $req.Headers['X-TerraCraft-Token']
                    $qryToken = $req.QueryString['token']
                    $givenToken = if ($hdrToken) { $hdrToken } else { $qryToken }
                    if (-not (Check-Token $State.token $givenToken)) {
                        Send-Json $resp 403 @{ ok = $false; error = 'Invalid or missing token.' }
                        continue
                    }

                    if ($req.HttpMethod -eq 'GET' -and $path -eq '/api/status') {
                        $since = 0
                        if ($req.QueryString['since']) { [void][int]::TryParse($req.QueryString['since'], [ref]$since) }

                        $logSlice = @()
                        $playersCopy = @()
                        $nextSeqVal = 1
                        $errCountVal = 0
                        $stateVal = 'starting'
                        [System.Threading.Monitor]::Enter($State.lockObj)
                        try {
                            foreach ($entry in $State.logs) {
                                if ([int]$entry.seq -gt $since) { $logSlice += $entry }
                            }
                            $playersCopy = @($State.players)
                            $nextSeqVal = [int]$State.nextSeq
                            $errCountVal = [int]$State.errorCount
                            $stateVal = [string]$State.state
                        } finally {
                            [System.Threading.Monitor]::Exit($State.lockObj)
                        }

                        $nowMs = [long]([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
                        $uptimeSec = [math]::Max(0, [int](($nowMs - [long]$State.startedEpochMs) / 1000))
                        $payload = @{
                            ok            = $true
                            state         = $stateVal
                            world         = $State.world
                            mode          = $State.mode
                            port          = $State.port
                            maxPlayers    = $State.maxPlayers
                            startedAt     = $State.startedAt
                            uptimeSeconds = $uptimeSec
                            players       = $playersCopy
                            backups       = @(Get-Backups $State.backupsDir $State.world)
                            logs          = $logSlice
                            nextSeq       = $nextSeqVal
                            errorCount    = $errCountVal
                        }
                        Send-Json $resp 200 $payload
                        continue
                    }

                    if ($req.HttpMethod -eq 'POST' -and $path -eq '/api/command') {
                        $raw = Read-Body $req
                        $body = $null
                        try { $body = $raw | ConvertFrom-Json } catch {}
                        $cmd = if ($body -and $body.command) { ([string]$body.command -replace '[\r\n]+', '').Trim() } else { '' }
                        if (-not $cmd -or $cmd.Length -gt 256) {
                            Send-Json $resp 400 @{ ok = $false; error = 'Command must be 1 to 256 characters.' }
                            continue
                        }
                        $State.commandQueue.Enqueue($cmd)
                        if ($cmd -eq 'exit') { $State.state = 'stopping' }
                        Append-Log $State ("> $cmd") 'cmd'
                        Send-Json $resp 200 @{ ok = $true; queued = $cmd }
                        continue
                    }

                    if ($req.HttpMethod -eq 'POST' -and $path -eq '/api/action') {
                        $raw = Read-Body $req
                        $body = $null
                        try { $body = $raw | ConvertFrom-Json } catch {}
                        $act = if ($body -and $body.action) { ([string]$body.action).Trim().ToLowerInvariant() } else { '' }
                        if ($act -eq 'backup') {
                            $State.actionQueue.Enqueue('backup')
                            Append-Log $State '[Painel] Backup do mundo solicitado.' 'ready'
                            Send-Json $resp 200 @{ ok = $true; action = 'backup' }
                            continue
                        }
                        if ($actionMap.ContainsKey($act)) {
                            $mapped = $actionMap[$act]
                            $State.commandQueue.Enqueue($mapped)
                            if ($act -eq 'stop') { $State.state = 'stopping' }
                            Append-Log $State ("> $mapped") 'cmd'
                            Send-Json $resp 200 @{ ok = $true; action = $act; queued = $mapped }
                            continue
                        }
                        Send-Json $resp 400 @{ ok = $false; error = 'Unknown action.' }
                        continue
                    }

                    Send-Json $resp 404 @{ ok = $false; error = 'API endpoint not found.' }
                    continue
                }

                Send-Bytes $resp 404 'text/plain; charset=utf-8' ($utf8NoBom.GetBytes('Not found')) $null
            } catch {
                try {
                    if ($ctx -and $ctx.Response) {
                        $ctx.Response.StatusCode = 500
                        $ctx.Response.Close()
                    }
                } catch {}
            }
        }
    }).AddArgument($listener).AddArgument($State)

    $ar = $ps.BeginInvoke()
    return @{
        Port        = $Port
        Url         = "http://127.0.0.1:$Port/?token=$($State.token)"
        Listener    = $listener
        Runspace    = $rs
        PowerShell  = $ps
        AsyncResult = $ar
        State       = $State
    }
}

function Get-ServerLaunchSpec([string]$DirTml, [string[]]$Opcoes, [bool]$IsWin) {
    $argsStr = ($Opcoes -join ' ')
    if ($IsWin) {
        $busybox = Join-Path $DirTml 'LaunchUtils\busybox64.exe'
        $shScript = Join-Path $DirTml 'start-tModLoaderServer.sh'
        if ((Test-Path -LiteralPath $busybox) -and (Test-Path -LiteralPath $shScript)) {
            $ver = [Environment]::OSVersion.Version
            return @{
                FileName  = $busybox
                Arguments = "bash ./start-tModLoaderServer.sh $argsStr -config serverconfig-3d.txt"
                Env       = @{
                    'WINDOWS_MAJOR' = [string]$ver.Major
                    'WINDOWS_MINOR' = [string]$ver.Minor
                }
            }
        }
        return @{
            FileName  = 'cmd.exe'
            Arguments = "/c `"`"start-tModLoaderServer.bat`" $argsStr -config serverconfig-3d.txt`""
            Env       = @{}
        }
    }
    return @{
        FileName  = '/usr/bin/env'
        Arguments = "bash ./start-tModLoaderServer.sh $argsStr -config serverconfig-3d.txt"
        Env       = @{}
    }
}

function Stop-DashboardServer($Handle) {
    if ($null -eq $Handle) { return }
    try { $Handle.State.running = $false } catch {}
    try {
        if ($Handle.Listener -and $Handle.Listener.IsListening) {
            $Handle.Listener.Stop()
        }
        if ($Handle.Listener) { $Handle.Listener.Close() }
    } catch {}
    try {
        if ($Handle.PowerShell -and $Handle.AsyncResult) {
            [void]$Handle.AsyncResult.AsyncWaitHandle.WaitOne(2000)
            $Handle.PowerShell.Dispose()
        }
    } catch {}
    try {
        if ($Handle.Runspace) { $Handle.Runspace.Dispose() }
    } catch {}
}
