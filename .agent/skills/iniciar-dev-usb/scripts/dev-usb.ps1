[CmdletBinding()]
param(
    [int]$BackendPort = 3000,
    [int]$MetroPort = 8081,
    [string]$WslDistro = "",
    [switch]$ReverseOnly,
    [switch]$SkipDocker,
    [switch]$UseWindowsTerminal,
    [switch]$Wait
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Write-Step([string]$Message) {
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Write-Ok([string]$Message) {
    Write-Host "  [OK] $Message" -ForegroundColor Green
}

function Write-Warn([string]$Message) {
    Write-Host "  [AVISO] $Message" -ForegroundColor Yellow
}

function Write-Fail([string]$Message) {
    Write-Host "  [ERRO] $Message" -ForegroundColor Red
}

function Test-LocalPortOpen([int]$Port) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $asyncResult = $client.BeginConnect("127.0.0.1", $Port, $null, $null)
        $connected = $asyncResult.AsyncWaitHandle.WaitOne(300, $false)
        if ($connected -and $client.Connected) {
            $client.EndConnect($asyncResult)
            return $true
        }
        return $false
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Resolve-AdbPath {
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) {
        return $cmd.Source
    }

    # Check updated User/Machine PATH from registry (handles tools installed after IDE launch)
    $regPaths = @(
        [Environment]::GetEnvironmentVariable("Path", "User"),
        [Environment]::GetEnvironmentVariable("Path", "Machine")
    ) | Where-Object { $_ }

    foreach ($pathList in $regPaths) {
        foreach ($dir in ($pathList -split ';')) {
            $trimmed = $dir.Trim()
            if (-not $trimmed) { continue }
            $candidate = Join-Path $trimmed "adb.exe"
            if (Test-Path $candidate) {
                return $candidate
            }
        }
    }

    $wingetMatch = Get-ChildItem (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages\Google.PlatformTools*\platform-tools\adb.exe") -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
    if ($wingetMatch) {
        return $wingetMatch
    }

    $candidates = @(
        (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\adb.exe"),
        (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"),
        "C:\platform-tools\adb.exe"
    )

    foreach ($path in $candidates) {
        if ($path -and (Test-Path $path)) {
            return $path
        }
    }

    return $null
}

function Invoke-NativeCapture([string]$FilePath, [string[]]$Arguments) {
    $previousPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = @(& $FilePath @Arguments 2>&1 | ForEach-Object { $_.ToString() })
        return @{
            ExitCode = $LASTEXITCODE
            Output   = $output
        }
    } finally {
        $ErrorActionPreference = $previousPref
    }
}

function Resolve-WslProjectPath([string]$WindowsPath) {
    $expandedPath = $WindowsPath

    if ($WindowsPath -match '^[A-Za-z]:\\') {
        $driveName = $WindowsPath.Substring(0, 1)
        $psDrive = Get-PSDrive -Name $driveName -ErrorAction SilentlyContinue
        if ($psDrive -and $psDrive.PSObject.Properties["DisplayRoot"] -and $psDrive.DisplayRoot) {
            $expandedPath = $psDrive.DisplayRoot.TrimEnd('\') + $WindowsPath.Substring(2)
        }
    }

    if ($expandedPath -match '^\\\\wsl(?:\.localhost|\$)\\[^\\]+(\\.+)$') {
        return ($Matches[1] -replace '\\', '/')
    }

    $wslArgs = @()
    if ($WslDistro) {
        $wslArgs += @("-d", $WslDistro)
    }
    $wslArgs += @("wslpath", "-a", "-u", $expandedPath)

    $wslResult = Invoke-NativeCapture -FilePath "wsl.exe" -Arguments $wslArgs
    if ($wslResult.ExitCode -eq 0 -and $wslResult.Output.Count -gt 0) {
        return ($wslResult.Output | Select-Object -First 1).Trim()
    }

    throw "Nao foi possivel converter '$WindowsPath' para um caminho valido no WSL."
}

$RepoRootWin = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..\..")).Path

Write-Host "Herbar.ia - Inicializacao do Ambiente Dev (Android USB + WSL2)" -ForegroundColor Magenta
Write-Host "Repositorio: $RepoRootWin"

# 1. Verificar ADB e dispositivo Android conectado
Write-Step "Verificando ADB e dispositivo Android"
$adbPath = Resolve-AdbPath
if (-not $adbPath) {
    Write-Fail "Comando 'adb' nao encontrado no Windows."
    Write-Host "Instale com: winget install Google.PlatformTools (e abra um novo PowerShell)."
    exit 1
}
Write-Ok "ADB encontrado em: $adbPath"

$adbDevicesRes = Invoke-NativeCapture -FilePath $adbPath -Arguments @("devices")
$adbOutput = $adbDevicesRes.Output
$deviceLines = @($adbOutput | Where-Object { $_ -match '^\S+\s+(device|unauthorized|offline)$' })
$authorizedDevices = @($deviceLines | Where-Object { $_ -match '\s+device$' })
$unauthorizedDevices = @($deviceLines | Where-Object { $_ -match '\s+unauthorized$' })

if ($authorizedDevices.Count -eq 0) {
    if ($unauthorizedDevices.Count -gt 0) {
        Write-Fail "Celular detectado, mas ainda esta 'unauthorized':"
        $unauthorizedDevices | ForEach-Object { Write-Host "    $_" }
        Write-Host ""
        Write-Host "Como liberar:" -ForegroundColor Yellow
        Write-Host "  1. Desbloqueie o celular e mude o modo USB para 'Transferring files / Android Auto'."
        Write-Host "  2. Aceite o pop-up 'Allow USB debugging?' (marque 'Always allow')."
        Write-Host "  3. Em Samsung recente, confira se o 'Auto Blocker' esta desativado."
        exit 1
    }

    Write-Fail "Nenhum celular Android encontrado via USB."
    Write-Host "Verifique:" -ForegroundColor Yellow
    Write-Host "  1. Cabo USB de dados conectado e modo USB em 'Transferring files / Android Auto'."
    Write-Host "  2. 'USB debugging' ativado em Developer options."
    Write-Host "  3. Em Samsung recente, confira se o 'Auto Blocker' nao reativou."
    exit 1
}

Write-Ok "Dispositivo autorizado: $($authorizedDevices[0])"

# 2. Configurar tuneis adb reverse
Write-Step "Configurando tuneis USB (adb reverse)"
foreach ($port in @($BackendPort, $MetroPort)) {
    $revRes = Invoke-NativeCapture -FilePath $adbPath -Arguments @("reverse", "tcp:$port", "tcp:$port")
    if ($revRes.ExitCode -ne 0) {
        Write-Fail "Falha ao executar 'adb reverse tcp:$port tcp:$port'."
        $revRes.Output | ForEach-Object { Write-Host "    $_" }
        exit 1
    }
    Write-Ok "Tunel ativo: celular 127.0.0.1:$port -> PC localhost:$port"
}

if ($ReverseOnly) {
    Write-Host "`nTuneis USB atualizados (-ReverseOnly). Tudo pronto!" -ForegroundColor Green
    exit 0
}

# 3. Verificar / subir Docker Compose (PostgreSQL e Redis)
if (-not $SkipDocker) {
    Write-Step "Verificando infraestrutura Docker (PostgreSQL e Redis)"
    $dockerCmd = Get-Command docker -ErrorAction SilentlyContinue
    if (-not $dockerCmd) {
        Write-Warn "CLI 'docker' nao encontrado no PATH. Pulando verificacao de containers."
    } else {
        $dockerInfo = Invoke-NativeCapture -FilePath $dockerCmd.Source -Arguments @("info")
        if ($dockerInfo.ExitCode -ne 0) {
            Write-Warn "Docker Desktop nao esta respondendo. Abra o Docker Desktop para usar PostgreSQL e Redis."
        } else {
            $dockerPs = Invoke-NativeCapture -FilePath $dockerCmd.Source -Arguments @("ps", "--filter", "name=herbaria-", "--format", "{{.Names}}")
            $runningContainers = @($dockerPs.Output)
            $hasPostgres = $runningContainers -contains "herbaria-postgres"
            $hasRedis = $runningContainers -contains "herbaria-redis"

            if ($hasPostgres -and $hasRedis) {
                Write-Ok "Containers ja ativos: herbaria-postgres, herbaria-redis"
            } else {
                Write-Host "  Subindo containers via docker compose up -d..."
                $composeFile = Join-Path $RepoRootWin "docker-compose.yml"
                $composeRes = Invoke-NativeCapture -FilePath $dockerCmd.Source -Arguments @("compose", "-f", $composeFile, "up", "-d")
                if ($composeRes.ExitCode -eq 0) {
                    Write-Ok "Containers Docker iniciados com sucesso."
                } else {
                    Write-Warn "Nao foi possivel subir o docker compose automaticamente. Verifique o Docker Desktop."
                }
            }
        }
    }
}

# 4. Abrir Backend (NestJS) e Mobile (Expo --localhost) no WSL
Write-Step "Iniciando servidores no WSL"
$wslProjectPath = Resolve-WslProjectPath -WindowsPath $RepoRootWin
Write-Ok "Caminho WSL resolvido: $wslProjectPath"

$backendRunning = Test-LocalPortOpen -Port $BackendPort
$metroRunning = Test-LocalPortOpen -Port $MetroPort

if ($backendRunning) {
    Write-Ok "Backend ja esta escutando na porta $BackendPort (pulando abertura duplicada)."
}
if ($metroRunning) {
    Write-Ok "Expo/Metro ja esta escutando na porta $MetroPort (pulando abertura duplicada)."
}

if ($backendRunning -and $metroRunning) {
    Write-Host "`nAmbiente completo ja esta rodando e conectado via USB!" -ForegroundColor Green
    Write-Host "  - Healthcheck no celular: http://127.0.0.1:$BackendPort/health"
    Write-Host "  - Expo Go no celular:     exp://127.0.0.1:$MetroPort"
    exit 0
}

$wslRunnerScript = "$wslProjectPath/.agent/skills/iniciar-dev-usb/scripts/run-service.sh"
$wslDistroArg = if ($WslDistro) { "-d $WslDistro " } else { "" }
$backendWslCmd = "wsl.exe ${wslDistroArg}-e bash $wslRunnerScript backend $wslProjectPath"
$mobileWslCmd = "wsl.exe ${wslDistroArg}-e bash $wslRunnerScript mobile $wslProjectPath"

$startedProcs = @()
$wtCmd = if ($UseWindowsTerminal) { Get-Command wt.exe -ErrorAction SilentlyContinue } else { $null }
if ($wtCmd) {
    $panes = @()
    if (-not $backendRunning) {
        $panes += "new-tab --title `"Herbar.ia Backend`" -- $backendWslCmd"
    }
    if (-not $metroRunning) {
        if ($panes.Count -gt 0) {
            $panes += "split-pane -V --title `"Herbar.ia Mobile (USB)`" -- $mobileWslCmd"
        } else {
            $panes += "new-tab --title `"Herbar.ia Mobile (USB)`" -- $mobileWslCmd"
        }
    }

    $wtArguments = $panes -join " ; "
    $proc = Start-Process -FilePath $wtCmd.Source -WorkingDirectory $env:USERPROFILE -ArgumentList $wtArguments -PassThru
    if ($proc) { $startedProcs += $proc }
    Write-Ok "Windows Terminal aberto com os servidores do Herbar.ia."
} else {
    $wslArgsBase = if ($WslDistro) { @("-d", $WslDistro, "-e", "bash", $wslRunnerScript) } else { @("-e", "bash", $wslRunnerScript) }
    if (-not $backendRunning) {
        $proc = Start-Process -FilePath "wsl.exe" -WorkingDirectory $env:USERPROFILE -ArgumentList ($wslArgsBase + @("backend", $wslProjectPath)) -PassThru
        if ($proc) { $startedProcs += $proc }
        Write-Ok "Terminal WSL aberto para o Backend (NestJS)."
    }
    if (-not $metroRunning) {
        $proc = Start-Process -FilePath "wsl.exe" -WorkingDirectory $env:USERPROFILE -ArgumentList ($wslArgsBase + @("mobile", $wslProjectPath)) -PassThru
        if ($proc) { $startedProcs += $proc }
        Write-Ok "Terminal WSL aberto para o Mobile (Expo --localhost)."
    }
}

Write-Host "`nPronto! Proximos passos no celular:" -ForegroundColor Green
Write-Host "  1. Aguarde o QR Code aparecer no terminal do Expo."
Write-Host "  2. Abra o Expo Go e escaneie o QR Code (ou digite exp://127.0.0.1:$MetroPort)."
Write-Host "  3. Teste rapido da API no Chrome do celular: http://127.0.0.1:$BackendPort/health"

if ($Wait -and $startedProcs.Count -gt 0) {
    Write-Host "`nMantendo sessao ativa enquanto os terminais estiverem abertos (-Wait)..." -ForegroundColor DarkGray
    Wait-Process -Id ($startedProcs | Select-Object -ExpandProperty Id) -ErrorAction SilentlyContinue
}
