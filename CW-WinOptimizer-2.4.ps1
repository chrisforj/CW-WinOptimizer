# =============================================================================
#  CW-WINOPTIMIZER - Optimizador para Windows 11
#  Version 9.11 | Control de altura de sensores
#
#  EJECUCION LOCAL (PowerShell normal - se auto-eleva a Admin):
#     powershell -ExecutionPolicy Bypass -File .\CW-WinOptimizer-2.4.ps1
#
#  PARA EJECUTARLO CON UNA LINEA (estilo Chris Titus WinUtil):
#     1) Sube este .ps1 a GitHub (raw) o a tu servidor web.
#     2) En PowerShell:   irm https://raw.githubusercontent.com/chrisforj/CW-WinOptimizer/main/CW-WinOptimizer-2.4.ps1 | iex
# =============================================================================

# -----------------------------------------------------------------------------
# 0. AUTO-ELEVACION
# -----------------------------------------------------------------------------
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    # Soporta ejecucion local y tambien irm | iex desde GitHub.
    if ($PSCommandPath) {
        $adminArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    } else {
        $rawScript = 'https://raw.githubusercontent.com/chrisforj/CW-WinOptimizer/main/CW-WinOptimizer-2.4.ps1?nocache=' + [guid]::NewGuid().ToString()
        $elevatedCommand = '$scriptText = (Invoke-WebRequest -UseBasicParsing -Uri "' + $rawScript + '" -Headers @{"Cache-Control"="no-cache"}).Content; $scriptText = $scriptText.TrimStart([char]0xFEFF); Invoke-Expression $scriptText'
        $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($elevatedCommand))
        $adminArgs = "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encodedCommand"
    }
    Start-Process powershell.exe -ArgumentList $adminArgs -Verb RunAs
    exit
}

# -----------------------------------------------------------------------------
# 1. SETUP
# -----------------------------------------------------------------------------
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$ErrorActionPreference = 'Continue'
$script:Version     = '9.13.10'
$script:LogBox      = $null
$script:ConfigDir   = "$env:ProgramData\CW-WinOptimizer"
$script:UndoLogPath = Join-Path $script:ConfigDir 'undo-log.json'
$script:RestorePointCreated = $false
$script:CheckBoxes  = @{}
$script:Catalog     = $null
$script:SensorComputer = $null
$script:SensorAssemblyLoaded = $false
$script:SensorWarningShown = $false
$script:DashboardTimer = $null
$script:CpuLoadTimer = $null
$script:CpuPerformanceCounter = $null
$script:CpuLoadPercent = $null
$script:DashboardControls = @{}
$script:TemperatureHistory = [ordered]@{ CPU = @(); GPU = @() }
$script:IsDarkTheme = $true

# Banner ASCII CWTECH: seis letras en bloque, con W claramente diferenciada.
function Show-CWTechBanner {
    $glyphs = @{
        C = @(' ### ','#   #','#    ','#    ','#    ','#   #',' ### ')
        W = @('#   #','#   #','#   #','# # #','# # #','## ##','#   #')
        T = @('#####','  #  ','  #  ','  #  ','  #  ','  #  ','  #  ')
        E = @('#####','#    ','#    ','#### ','#    ','#    ','#####')
        H = @('#   #','#   #','#   #','#####','#   #','#   #','#   #')
    }
    $letters = @('C','W','T','E','C','H')
    Write-Host ''
    for ($row = 0; $row -lt 7; $row++) {
        $parts = foreach ($letter in $letters) { $glyphs[$letter][$row] }
        Write-Host ($parts -join '  ') -ForegroundColor Cyan
    }
    Write-Host ''
    Write-Host 'CW-WinOptimizer' -ForegroundColor White
    Write-Host ("Version {0}  |  {1}" -f $script:Version, (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')) -ForegroundColor Yellow
    Write-Host 'Optimizador para Windows' -ForegroundColor Gray
    Write-Host ''
}
Show-CWTechBanner

if (-not (Test-Path $script:ConfigDir)) {
    New-Item $script:ConfigDir -ItemType Directory -Force | Out-Null
}

# -----------------------------------------------------------------------------
# 2. HELPERS
# -----------------------------------------------------------------------------
function Write-Log {
    param([string]$Message, [string]$Color = 'White')
    if ($Color -eq 'Red' -or ($Color -eq 'Yellow' -and $Message -match '^(?:No se pudo|No se pudieron|Aviso leyendo sensores|Aviso al consultar hardware|Error actualizando dashboard|History initialization:|History:|Inventory:|WARN: no se pudo)')) {
        $script:ActivityLastError = $Message
        $component = if ($Message -match 'sensor|temperatur|hardware|dashboard') { 'Hardware / Sensors' } elseif ($Message -match 'winget|uninstall|desinstal|History|Inventory') { 'Programs / Programas' } else { 'General' }
        $script:ActivityErrors = @(@($script:ActivityErrors | Where-Object { $_ }) + [PSCustomObject]@{ Date = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Severity = $Color; Component = $component; Message = $Message } | Select-Object -Last 100)
    }
    $line = "[$((Get-Date).ToString('HH:mm:ss'))] $Message"
    if ($script:LogBox) {
        $script:LogBox.AppendText("$line`r`n")
        $script:LogBox.ScrollToEnd()
    }
    Write-Host $line -ForegroundColor $Color
}

function Save-UndoEntry {
    param([string]$Id, [string]$Name)
    try {
        $log = @()
        if ((Test-Path $script:UndoLogPath) -and ((Get-Item $script:UndoLogPath).Length -gt 0)) {
            $log = @(Get-Content $script:UndoLogPath -Raw | ConvertFrom-Json)
        }
        $log += [PSCustomObject]@{ Date = (Get-Date).ToString('s'); Id = $Id; Name = $Name }
        ($log | ConvertTo-Json -Depth 3) | Set-Content $script:UndoLogPath -Encoding UTF8
    } catch {
        Write-Log "WARN: no se pudo registrar undo para '$Name'" 'Yellow'
    }
}

function New-RestorePointIfNeeded {
    if ($script:RestorePointCreated) { return }
    Write-Log 'Creando punto de restauracion del sistema antes de modificar Windows...' 'Cyan'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        Checkpoint-Computer -Description 'CW-WinOptimizer - antes de cambios' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        $script:RestorePointCreated = $true
        Write-Log 'OK: punto de restauracion creado.' 'Green'
    } catch {
        Write-Log "ERROR: no se pudo crear el punto de restauracion ($($_.Exception.Message)). No se aplicaran cambios." 'Red'
        throw 'Operacion cancelada: no se pudo crear un punto de restauracion.'
    }
}

function Get-UndoLogEntries {
    if ((Test-Path $script:UndoLogPath) -and ((Get-Item $script:UndoLogPath).Length -gt 0)) {
        return @(Get-Content $script:UndoLogPath -Raw | ConvertFrom-Json)
    }
    return @()
}

# -----------------------------------------------------------------------------
# 3. CATALOGO DE TWEAKS / APPS
# -----------------------------------------------------------------------------
function Get-Catalog {
    $cat = @()

    # ================= TAB: PRIVACIDAD =================
    $cat += @{
        Id='TelemetryOff'; Tab='Privacidad'; Name='Desactivar telemetria'
        Desc='AllowTelemetry=0 + servicios DiagTrack/dmwappush deshabilitados'
        Apply={
            foreach ($k in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection',
                           'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection') {
                New-Item $k -Force | Out-Null
                Set-ItemProperty $k -Name AllowTelemetry -Type DWord -Value 0
            }
            foreach ($s in 'DiagTrack','dmwappushservice') {
                Stop-Service $s -Force -ErrorAction SilentlyContinue
                Set-Service $s -StartupType Disabled -ErrorAction SilentlyContinue
            }
        }.GetNewClosure()
        Undo={
            foreach ($k in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection',
                           'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection') {
                Remove-ItemProperty $k -Name AllowTelemetry -ErrorAction SilentlyContinue
            }
            foreach ($s in 'DiagTrack','dmwappushservice') {
                Set-Service $s -StartupType Automatic -ErrorAction SilentlyContinue
            }
        }.GetNewClosure()
    }
    $cat += @{
        Id='ConsumerFeatures'; Tab='Privacidad'; Name='Bloquear apps sugeridas / publicidad'
        Desc='DisableWindowsConsumerFeatures=1 + sin contenido sugerido en Inicio'
        Apply={
            New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Force | Out-Null
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name DisableWindowsConsumerFeatures -Type DWord -Value 1
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name DisableConsumerAccountStateContent -Type DWord -Value 1
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' -Name SilentInstalledAppsEnabled -Type DWord -Value 0
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' -Name SystemPaneSuggestionsEnabled -Type DWord -Value 0
            foreach ($n in 'SubscribedContent-310093Enabled','SubscribedContent-338387Enabled',
                           'SubscribedContent-338388Enabled','SubscribedContent-338393Enabled',
                           'SubscribedContent-353698Enabled') {
                Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' -Name $n -Type DWord -Value 0
            }
        }.GetNewClosure()
        Undo={
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name DisableWindowsConsumerFeatures -Type DWord -Value 0 -ErrorAction SilentlyContinue
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' -Name SilentInstalledAppsEnabled -Type DWord -Value 1 -ErrorAction SilentlyContinue
        }.GetNewClosure()
    }
    $cat += @{
        Id='CopilotOff'; Tab='Privacidad'; Name='Desactivar Copilot / Recall'
        Desc='TurnOffWindowsCopilot=1, Recall (WindowsAI) deshabilitado'
        Apply={
            New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilotPolicy' -Force | Out-Null
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilotPolicy' -Name TurnOffWindowsCopilot -Type DWord -Value 1
            New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Force | Out-Null
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name DisableAIDataAnalysis -Type DWord -Value 1
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name AllowRecallEnablement -Type DWord -Value 0
            Get-AppxPackage -AllUsers 'Microsoft.Copilot' -ErrorAction SilentlyContinue | Remove-AppxPackage -ErrorAction SilentlyContinue
        }.GetNewClosure()
        Undo={
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilotPolicy' -Name TurnOffWindowsCopilot -Type DWord -Value 0 -ErrorAction SilentlyContinue
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name AllowRecallEnablement -Type DWord -Value 1 -ErrorAction SilentlyContinue
        }.GetNewClosure()
    }
    $cat += @{
        Id='HostsTelemetry'; Tab='Privacidad'; Name='Bloquear dominios de telemetria (hosts)'
        Desc='Anade entradas 0.0.0.0 a servidores de telemetria de Microsoft'
        Apply={
            $hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
            foreach ($d in 'settings-win.data.microsoft.com','telemetry.microsoft.com',
                           'watson.telemetry.microsoft.com','vortex.data.microsoft.com',
                           'telemetry.appex.bing.net','sqm.telemetry.microsoft.com',
                           'settings-sandbox.data.microsoft.com') {
                if (-not (Select-String -Path $hosts -Pattern $d -SimpleMatch -Quiet -ErrorAction SilentlyContinue)) {
                    Add-Content -Path $hosts -Value "0.0.0.0 $d"
                }
            }
            ipconfig /flushdns | Out-Null
        }.GetNewClosure()
        Undo={
            $hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
            $domains = @('settings-win.data.microsoft.com','telemetry.microsoft.com',
                         'watson.telemetry.microsoft.com','vortex.data.microsoft.com',
                         'telemetry.appex.bing.net','sqm.telemetry.microsoft.com',
                         'settings-sandbox.data.microsoft.com')
            $lines = Get-Content $hosts | Where-Object {
                $l = $_
                -not ($domains | Where-Object { $l -match $_ })
            }
            Set-Content -Path $hosts -Value $lines
            ipconfig /flushdns | Out-Null
        }.GetNewClosure()
    }

    # ================= TAB: DESBLOAT (APPS UWP) =================
    $appxMap = [ordered]@{
        'MicrosoftWindows.CrossDevice' = 'Mobile Devices'
        'Microsoft.Copilot' = 'Copilot'
        'Microsoft.Windows.DevHome' = 'Dev Home'
        'Microsoft.WindowsCalculator' = 'Calculadora'
        'Microsoft.WindowsAlarms' = 'Reloj'
        'Microsoft.WindowsNotepad' = 'Bloc de notas'
        'Microsoft.Paint' = 'Paint'
        'Microsoft.Windows.Photos' = 'Fotos'
        'MicrosoftCorporationII.QuickAssist' = 'Asistencia rapida'
        'Microsoft.ScreenSketch' = 'Recortes'
        'Microsoft.WindowsSoundRecorder' = 'Grabadora de sonido'
        'Microsoft.GamingApp' = 'Xbox App'
        'Microsoft.XboxGamingOverlay' = 'Xbox Game Bar'
        'Microsoft.XboxIdentityProvider' = 'Xbox Identity Provider'
        'Microsoft.XboxSpeechToTextOverlay' = 'Xbox Speech To Text Overlay'
        'Microsoft.Xbox.TCUI' = 'Xbox TCUI'
        'MSTeams' = 'Microsoft Teams (nuevo)'
        'Microsoft.549981C3F5F10'             = 'Cortana'
        'Microsoft.BingNews'                   = 'Bing News (noticias)'
        'Microsoft.BingWeather'                = 'Bing Weather (clima)'
        'Microsoft.GetHelp'                    = 'Get Help (soporte MS)'
        'Microsoft.Getstarted'                 = 'Get Started (consejos)'
        'Microsoft.MicrosoftOfficeHub'         = 'Office Hub'
        'Microsoft.MicrosoftSolitaireCollection' = 'Coleccion Solitario'
        'Microsoft.MixedReality.Portal'       = 'Mixed Reality Portal'
        'Microsoft.People'                     = 'Contactos (People)'
        'Microsoft.SkypeApp'                   = 'Skype'
        'Microsoft.Todos'                      = 'Microsoft To Do'
        'Microsoft.WindowsFeedbackHub'         = 'Feedback Hub'
        'Microsoft.WindowsMaps'                = 'Mapas'
        'Microsoft.YourPhone'                  = 'Vincular al telefono'
        'Microsoft.ZuneMusic'                 = 'Media Player (musica)'
        'Microsoft.ZuneVideo'                 = 'Peliculas y TV'
        'Microsoft.PowerAutomateDesktop'       = 'Power Automate Desktop'
        'MicrosoftTeams'                       = 'Microsoft Teams (personal)'
        'Clipchamp.Clipchamp'                  = 'Clipchamp (editor video)'
        'Microsoft.OutlookForWindows'          = 'Outlook (nuevo)'
        'Microsoft.MicrosoftStickyNotes'       = 'Notas rapidas'
        'microsoft.windowscommunicationsapps' = 'Correo y Calendario'
        'Microsoft.WindowsCamera'              = 'Camara'
    }
    foreach ($entry in $appxMap.GetEnumerator()) {
        $pattern = $entry.Key
        $label   = $entry.Value
        $cat += @{
            Id="Appx:$pattern"; Tab='Desbloat'; Name=$label
            Desc="Desinstala $pattern (todos los usuarios + provisioned)"
            Appx=$pattern
            Apply={
                Get-AppxPackage -AllUsers $pattern -ErrorAction SilentlyContinue | Remove-AppxPackage -ErrorAction SilentlyContinue
                Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue |
                    Where-Object DisplayName -like "*$pattern*" |
                    Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
            }.GetNewClosure()
            Undo={
                Write-Log "  Nota: '$label' puede reinstalarse desde Microsoft Store o con:" 'DarkYellow'
                Write-Log "  Add-AppxPackage -Register -DisableDevelopmentMode `$env:windir\SystemApps\$pattern\AppxManifest.xml" 'DarkYellow'
            }.GetNewClosure()
        }
    }

    # ================= TAB: GAMING =================
    $cat += @{
        Id='GameDVROff'; Tab='Gaming'; Name='Desactivar Game DVR / capturas de fondo'
        Desc='Elimina la grabacion en segundo plano (libera GPU, mas FPS)'
        Apply={
            New-Item 'HKCU:\System\GameConfigStore' -Force | Out-Null
            Set-ItemProperty 'HKCU:\System\GameConfigStore' -Name GameDVR_Enabled -Type DWord -Value 0
            New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Force | Out-Null
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Name AllowGameDVR -Type DWord -Value 0
            New-Item 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR' -Force | Out-Null
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR' -Name AppCaptureEnabled -Type DWord -Value 0
        }.GetNewClosure()
        Undo={
            Set-ItemProperty 'HKCU:\System\GameConfigStore' -Name GameDVR_Enabled -Type DWord -Value 1 -ErrorAction SilentlyContinue
            Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Name AllowGameDVR -Type DWord -Value 1 -ErrorAction SilentlyContinue
        }.GetNewClosure()
    }
    $cat += @{
        Id='MMCSSGames'; Tab='Gaming'; Name='Prioridad CPU/GPU para juegos (MMCSS)'
        Desc='Tarea Games: Priority 6, GPU 8, SFIO High, SystemResponsiveness 0'
        Apply={
            $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
            New-Item $k -Force | Out-Null
            Set-ItemProperty $k -Name 'GPU Priority' -Type DWord -Value 8
            Set-ItemProperty $k -Name 'Priority' -Type DWord -Value 6
            Set-ItemProperty $k -Name 'Scheduling Category' -Type String -Value 'High'
            Set-ItemProperty $k -Name 'SFIO Priority' -Type String -Value 'High'
            Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' -Name SystemResponsiveness -Type DWord -Value 0
            Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' -Name NetworkThrottlingIndex -Type DWord -Value 4294967295
        }.GetNewClosure()
        Undo={
            Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' -Name SystemResponsiveness -Type DWord -Value 20 -ErrorAction SilentlyContinue
            Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' -Name NetworkThrottlingIndex -Type DWord -Value 10 -ErrorAction SilentlyContinue
        }.GetNewClosure()
    }
    $cat += @{
        Id='PowerHighPerf'; Tab='Gaming'; Name='Plan de energia: Alto rendimiento'
        Desc='Activa SCHEME_MIN, sin suspension en AC, hibernacion off'
        Apply={
            powercfg /setactive SCHEME_MIN
            powercfg -change -monitor-timeout-ac 15
            powercfg -change -standby-timeout-ac 0
            powercfg /hibernate off
        }.GetNewClosure()
        Undo={
            powercfg /setactive SCHEME_BALANCED
            powercfg /hibernate on
        }.GetNewClosure()
    }
    $cat += @{
        Id='NagleOff'; Tab='Gaming'; Name='Red de baja latencia (Nagle off)'
        Desc='TcpAckFrequency=1 y TCPNoDelay=1 en adaptadores activos'
        Apply={
            Get-NetAdapter | Where-Object Status -eq 'Up' | ForEach-Object {
                $ifKey = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($_.InterfaceGuid)"
                if (Test-Path $ifKey) {
                    Set-ItemProperty $ifKey -Name TcpAckFrequency -Type DWord -Value 1
                    Set-ItemProperty $ifKey -Name TCPNoDelay -Type DWord -Value 1
                }
            }
        }.GetNewClosure()
        Undo={
            Get-NetAdapter | Where-Object Status -eq 'Up' | ForEach-Object {
                $ifKey = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($_.InterfaceGuid)"
                if (Test-Path $ifKey) {
                    Remove-ItemProperty $ifKey -Name TcpAckFrequency -ErrorAction SilentlyContinue
                    Remove-ItemProperty $ifKey -Name TCPNoDelay -ErrorAction SilentlyContinue
                }
            }
        }.GetNewClosure()
    }
    $cat += @{
        Id='VisualFxPerf'; Tab='Gaming'; Name='Efectos visuales: rendimiento'
        Desc='Transparencias y animaciones pesadas desactivadas'
        Apply={
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name EnableTransparency -Type DWord -Value 0 -ErrorAction SilentlyContinue
            New-Item 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Force | Out-Null
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Name VisualFXSetting -Type DWord -Value 3
            Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name DragFullWindows -Type String -Value 0 -ErrorAction SilentlyContinue
        }.GetNewClosure()
        Undo={
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name EnableTransparency -Type DWord -Value 1 -ErrorAction SilentlyContinue
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Name VisualFXSetting -Type DWord -Value 0 -ErrorAction SilentlyContinue
        }.GetNewClosure()
    }
    $cat += @{
        Id='TaskbarClean'; Tab='Gaming'; Name='Barra de tareas limpia'
        Desc='Quita widgets (TaskbarDa) y chat (TaskbarMn) de la barra'
        Apply={
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarDa -Type DWord -Value 0
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarMn -Type DWord -Value 0
        }.GetNewClosure()
        Undo={
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarDa -Type DWord -Value 1
            Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name TaskbarMn -Type DWord -Value 1
        }.GetNewClosure()
    }

    # ================= TAB: SERVICIOS =================
    $svcMap = [ordered]@{
        'Fax'           = 'Fax (colas de fax)'
        'RemoteRegistry'= 'Registro remoto (riesgo de seguridad)'
        'MapsBroker'    = 'Descargador de mapas en segundo plano'
        'RetailDemo'    = 'Modo demo de tienda'
        'lfsvc'         = 'Ubicacion geografica'
        'Wecsvc'        = 'Collector de eventos remoto'
        'WMPNetworkSvc' = 'Uso compartido de red WMP'
        'WerSvc'        = 'Informe de errores de Windows'
        'PhoneSvc'      = 'Servicio de telefono'
        'SEMgrSvc'      = 'NFC / pagos'
        'Spooler'       = 'Cola de impresion (NO marcar si imprimes)'
        'SysMain'       = 'SysMain/Superfetch (off = menos I/O en juegos)'
        'WSearch'       = 'Busqueda e indexacion (off = disco mas rapido)'
        'WbioSrvc'      = 'Biometria (NO marcar si usas huella/rostro)'
    }
    foreach ($entry in $svcMap.GetEnumerator()) {
        $svc = $entry.Key
        $cat += @{
            Id="Svc:$svc"; Tab='Servicios'; Name=$svc
            Desc=$entry.Value
            Apply={
                Stop-Service $svc -Force -ErrorAction SilentlyContinue
                Set-Service $svc -StartupType Disabled -ErrorAction SilentlyContinue
            }.GetNewClosure()
            Undo={
                Set-Service $svc -StartupType Automatic -ErrorAction SilentlyContinue
                Start-Service $svc -ErrorAction SilentlyContinue
            }.GetNewClosure()
        }
    }

    return $cat
}

# -----------------------------------------------------------------------------
# LIMPIEZA DE ARCHIVOS TEMPORALES
# -----------------------------------------------------------------------------
function Invoke-CleanTemporaryFiles {
    $targets = @($env:TEMP, (Join-Path $env:WINDIR 'Temp')) |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique
    $removedFiles = 0
    $freedBytes = [int64]0
    $skippedFiles = 0

    Write-Log 'Iniciando limpieza segura de archivos temporales...' 'Cyan'
    foreach ($folder in $targets) {
        Write-Log "Revisando: $folder" 'Gray'
        try {
            $files = Get-ChildItem -LiteralPath $folder -File -Force -Recurse -ErrorAction SilentlyContinue
            foreach ($file in $files) {
                try {
                    $length = [int64]$file.Length
                    Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
                    $removedFiles++
                    $freedBytes += $length
                } catch {
                    # Archivos en uso o sin permisos: se omiten.
                    $skippedFiles++
                }
            }
            Get-ChildItem -LiteralPath $folder -Directory -Force -Recurse -ErrorAction SilentlyContinue |
                Sort-Object FullName -Descending |
                ForEach-Object {
                    try {
                        if (-not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                            Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop
                        }
                    } catch { }
                }
        } catch {
            Write-Log "No se pudo revisar $folder : $($_.Exception.Message)" 'Yellow'
        }
    }

    $mb = [math]::Round($freedBytes / 1MB, 2)
    Write-Log "Limpieza terminada: $removedFiles archivos eliminados; $mb MB liberados; $skippedFiles omitidos." 'Green'
    [System.Windows.MessageBox]::Show(
        "Limpieza finalizada.`n`nArchivos eliminados: $removedFiles`nEspacio liberado: $mb MB`nArchivos omitidos: $skippedFiles`n`nDescargas, Documentos y Papelera no se modificaron.",
        'CW-WinOptimizer - Limpieza', 'OK', 'Information'
    ) | Out-Null
}

# -----------------------------------------------------------------------------
# 4. ACCIONES
# -----------------------------------------------------------------------------
function Invoke-Apply {
    param([string]$Section)
    $selected = @($script:CheckBoxes.GetEnumerator() | Where-Object { $_.Value.IsChecked -and (-not $Section -or $_.Key -in @($script:Catalog | Where-Object Tab -eq $Section | ForEach-Object Id)) })
    if ($selected.Count -eq 0) {
        Write-Log 'No hay elementos seleccionados.' 'Yellow'
        return
    }
    if (@($selected | Where-Object Key -like 'Appx:*').Count -gt 0) {
        if ([System.Windows.MessageBox]::Show('La seleccion incluye aplicaciones que se desinstalaran. Continuar?', 'CW-WinOptimizer', 'YesNo', 'Warning') -ne 'Yes') { return }
    }
    try { New-RestorePointIfNeeded } catch {
        Write-Log 'Aplicacion cancelada: no se pudo crear el punto de restauracion.' 'Red'
        return
    }
    $ok = 0; $fail = 0
    foreach ($kv in $selected) {
        $item = $script:Catalog | Where-Object Id -eq $kv.Key
        if (-not $item) { continue }
        if ($script:CWVerifiedPlan -ne 'PRO' -and $item.Tab -in @('Desbloat','Gaming','Servicios')) { continue }
        Write-Log "APLICANDO: $($item.Name)..." 'Cyan'
        try {
            & $item.Apply
            Save-UndoEntry -Id $item.Id -Name $item.Name
            $ok++
        } catch {
            Write-Log "  ERROR en $($item.Name): $($_.Exception.Message)" 'Red'
            $fail++
        }
    }
    $finalColor = 'Green'
    if ($fail -gt 0) { $finalColor = 'Yellow' }
    Write-Log "=== Listo: $ok aplicados, $fail con error. Reinicia para ver todos los cambios. ===" $finalColor
}

function Invoke-UndoSelected {
    param([string]$Section)
    $selected = @($script:CheckBoxes.GetEnumerator() | Where-Object { $_.Value.IsChecked -and (-not $Section -or $_.Key -in @($script:Catalog | Where-Object Tab -eq $Section | ForEach-Object Id)) })
    if ($selected.Count -eq 0) {
        Write-Log 'No hay elementos seleccionados para deshacer.' 'Yellow'
        return
    }
    foreach ($kv in $selected) {
        $item = $script:Catalog | Where-Object Id -eq $kv.Key
        if (-not $item) { continue }
        Write-Log "DESHACIENDO: $($item.Name)..." 'Cyan'
        try { & $item.Undo } catch {
            Write-Log "  ERROR deshaciendo $($item.Name): $($_.Exception.Message)" 'Red'
        }
    }
    Write-Log '=== Deshacer completado. ===' 'Green'
}

function Invoke-UndoAllFromLog {
    $entries = Get-UndoLogEntries
    if ($entries.Count -eq 0) {
        Write-Log 'No hay cambios previos registrados (undo-log.json vacio).' 'Yellow'
        return
    }
    $done = @{}
    foreach ($e in $entries) {
        if ($done[$e.Id]) { continue }
        $item = $script:Catalog | Where-Object Id -eq $e.Id
        if ($item) {
            Write-Log "DESHACIENDO (registro): $($item.Name)..." 'Cyan'
            try { & $item.Undo; $done[$e.Id] = $true } catch {
                Write-Log "  ERROR: $($_.Exception.Message)" 'Red'
            }
        }
    }
    Write-Log '=== Restauracion desde registro completada. ===' 'Green'
}

function Invoke-UninstallAllBloat {
    if ($script:CWVerifiedPlan -ne 'PRO') { return }
    try { New-RestorePointIfNeeded } catch {
        Write-Log 'Desinstalacion cancelada porque no se pudo crear el punto de restauracion.' 'Red'
        return
    }
    Write-Log 'Desinstalando TODO el bloatware de la pestana Desbloat...' 'Cyan'
    $appxItems = $script:Catalog | Where-Object { $_.Tab -eq 'Desbloat' -and $script:CheckBoxes[$_.Id].IsChecked }
    foreach ($item in $appxItems) {
        Write-Log "  - $($item.Name)..." 'Gray'
        try {
            & $item.Apply
            Save-UndoEntry -Id $item.Id -Name $item.Name
        } catch {
            Write-Log "    ERROR: $($_.Exception.Message)" 'Red'
        }
    }
    Write-Log '=== Bloatware desinstalado. ===' 'Green'
}

# Icono CW original embebido desde el logo proporcionado por el usuario.
$script:IconPath = Join-Path $script:ConfigDir 'CW-WinOptimizer.ico'
$script:LogoPath = Join-Path $script:ConfigDir 'CW-WinOptimizer-logo.png'
try {
    if (-not (Test-Path -LiteralPath $script:IconPath)) {
        $iconBase64 = @'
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
'@
        [IO.File]::WriteAllBytes($script:IconPath, [Convert]::FromBase64String(($iconBase64 -replace '\s','')))
    }
    if (-not (Test-Path -LiteralPath $script:LogoPath)) {
        $logoBase64 = @'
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
'@
        [IO.File]::WriteAllBytes($script:LogoPath, [Convert]::FromBase64String(($logoBase64 -replace '\s','')))
    }
} catch {
    Write-Log "No se pudieron preparar los recursos visuales: $($_.Exception.Message)" 'Yellow'
}

# -----------------------------------------------------------------------------
# MONITOREO DE HARDWARE (sensores opcionales LibreHardwareMonitor)
# -----------------------------------------------------------------------------
function Install-CWHardwareSensorLibrary {
    # Descarga automatica desde el release oficial y valida SHA-256 antes de extraer.
    $sensorDir = Join-Path $script:ConfigDir 'HardwareMonitor'
    $dllPath = Join-Path $sensorDir 'LibreHardwareMonitorLib.dll'
    if (Test-Path -LiteralPath $dllPath) { return $dllPath }
    if (Test-Path -LiteralPath $sensorDir) {
        $cached = Get-ChildItem -LiteralPath $sensorDir -Filter 'LibreHardwareMonitorLib.dll' -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cached) { return $cached.FullName }
    }

    $zipPath = Join-Path $env:TEMP 'CW-LibreHardwareMonitor-0.9.6.zip'
    $downloadUrl = 'https://github.com/LibreHardwareMonitor/LibreHardwareMonitor/releases/download/v0.9.6/LibreHardwareMonitor.zip'
    $expectedHash = '086d9f1b5a99e643edc2cfaaac16051685b551e4c5ac0b32a57c58c0e529c001'
    try {
        Write-Log 'Preparando sensores: descargando la biblioteca oficial (solo la primera vez)...' 'Cyan'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $downloadUrl -OutFile $zipPath -UseBasicParsing -ErrorAction Stop
        $actualHash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
        if ($actualHash.ToUpperInvariant() -ne $expectedHash.ToUpperInvariant()) {
            Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
            throw "La verificacion SHA-256 no coincide. Esperado: $expectedHash | Recibido: $actualHash. Se cancelo la instalacion por seguridad."
        }
        if (Test-Path -LiteralPath $sensorDir) { Remove-Item -LiteralPath $sensorDir -Recurse -Force }
        New-Item -ItemType Directory -Path $sensorDir -Force | Out-Null
        Expand-Archive -LiteralPath $zipPath -DestinationPath $sensorDir -Force
        Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
        $found = Get-ChildItem -LiteralPath $sensorDir -Filter 'LibreHardwareMonitorLib.dll' -File -Recurse | Select-Object -First 1
        if (-not $found) { throw 'El paquete oficial no contiene LibreHardwareMonitorLib.dll.' }
        Write-Log 'Biblioteca de sensores descargada y verificada correctamente.' 'Green'
        return $found.FullName
    } catch {
        Write-Log "No se pudieron preparar automaticamente los sensores: $($_.Exception.Message)" 'Yellow'
        return $null
    }
}

function Initialize-HardwareSensors {
    if ($script:SensorComputer) { return $true }
    $dllCandidates = @()
    $managedDll = Install-CWHardwareSensorLibrary
    if ($managedDll) { $dllCandidates += $managedDll }
    $dllCandidates += (Join-Path $script:ConfigDir 'LibreHardwareMonitorLib.dll')
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $dllCandidates += (Join-Path $PSScriptRoot 'LibreHardwareMonitorLib.dll')
    }
    $dllCandidates = @($dllCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -Unique)
    if (-not $dllCandidates) { return $false }
    try {
        $assembly = [Reflection.Assembly]::LoadFrom($dllCandidates[0])
        $computerType = $assembly.GetType('LibreHardwareMonitor.Hardware.Computer', $true)
        $computer = [Activator]::CreateInstance($computerType)
        $computer.IsCpuEnabled = $true
        $computer.IsGpuEnabled = $true
        $computer.IsMemoryEnabled = $true
        foreach ($propertyName in @('IsMotherboardEnabled','IsStorageEnabled','IsControllerEnabled')) {
            $property = $computerType.GetProperty($propertyName)
            if ($property -and $property.CanWrite) { try { $property.SetValue($computer, $true, $null) } catch { } }
        }
        $computer.Open()
        $script:SensorComputer = $computer
        $script:SensorAssemblyLoaded = $true
        Write-Log 'Sensores de hardware inicializados mediante LibreHardwareMonitor.' 'Green'
        return $true
    } catch {
        Write-Log "No se pudieron inicializar sensores: $($_.Exception.Message)" 'Yellow'
        return $false
    }
}

function Add-TemperatureSensorsFromHardware {
    param(
        [Parameter(Mandatory=$true)]$Hardware,
        [string]$ParentName = ''
    )
    # La lista se mantiene en el ambito del script para evitar el enlace de colecciones vacias.
    if ($null -eq $script:CurrentSensorRows) {
        $script:CurrentSensorRows = New-Object 'System.Collections.Generic.List[object]'
    }
    try { $Hardware.Update() } catch { return }
    $hardwareName = [string]$Hardware.Name
    if ([string]::IsNullOrWhiteSpace($hardwareName)) { $hardwareName = [string]$Hardware.HardwareType }
    if ($ParentName) { $hardwareName = "$ParentName / $hardwareName" }
    foreach ($sensor in @($Hardware.Sensors)) {
        if ($null -eq $sensor.Value) { continue }
        if ([string]$sensor.SensorType -notin @('Temperature','Load','Clock','Fan','Power','Voltage','Data')) { continue }
        $value = [math]::Round([double]$sensor.Value, 1)
        $sensorType = [string]$sensor.SensorType
        $unit = switch ($sensorType) { 'Temperature' { '°C' } 'Load' { '%' } 'Clock' { 'MHz' } 'Fan' { 'RPM' } 'Power' { 'W' } 'Voltage' { 'V' } 'Data' { 'GB' } default { '' } }
        $script:CurrentSensorRows.Add([PSCustomObject]@{
            Hardware = $hardwareName
            Sensor = [string]$sensor.Name
            Temperature = $value
            Value = ("$value $unit").Trim()
            SensorType = $sensorType
            Type = [string]$Hardware.HardwareType
        })
    }
    foreach ($sub in @($Hardware.SubHardware)) {
        Add-TemperatureSensorsFromHardware -Hardware $sub -ParentName $hardwareName
    }
}

function Get-HardwareTemperatures {
    $script:CurrentSensorRows = New-Object 'System.Collections.Generic.List[object]'
    $result = [ordered]@{ CPU = $null; GPU = $null; Sensors = @() }
    if (-not $script:SensorComputer) { [void](Initialize-HardwareSensors) }
    try {
        foreach ($hardware in @($script:SensorComputer.Hardware)) {
            try { Add-TemperatureSensorsFromHardware -Hardware $hardware } catch { }
        }
        $result.Sensors = @($script:CurrentSensorRows | Sort-Object Hardware, Sensor -Unique)
        $cpuRows = @($result.Sensors | Where-Object { $_.Type -match 'Cpu' -and $_.SensorType -eq 'Temperature' -and $_.Temperature -gt 0 -and $_.Temperature -lt 130 })
        $gpuRows = @($result.Sensors | Where-Object { $_.Type -match '^Gpu' -and $_.SensorType -eq 'Temperature' -and $_.Temperature -gt 0 -and $_.Temperature -lt 130 })
        $preferredCpu = $cpuRows | Where-Object { $_.Sensor -match 'Package|Tctl|Tdie' } | Select-Object -First 1
        if (-not $preferredCpu) { $preferredCpu = $cpuRows | Where-Object { $_.Sensor -match 'CPU|Core' } | Select-Object -First 1 }
        $preferredGpu = $gpuRows | Where-Object { $_.Sensor -match '^(GPU Core|Core|GPU Temperature|GPU)$' } | Select-Object -First 1
        if (-not $preferredGpu) { $preferredGpu = $gpuRows | Where-Object { $_.Sensor -match 'Core' -and $_.Sensor -notmatch 'Hot.?Spot|Junction|Memory|VRM' } | Select-Object -First 1 }
        if (-not $preferredCpu) { $preferredCpu = $cpuRows | Sort-Object Temperature -Descending | Select-Object -First 1 }
        if ($preferredCpu) { $result.CPU = $preferredCpu.Temperature }
        if (-not $preferredGpu) { $preferredGpu = $gpuRows | Where-Object { $_.Sensor -match 'Edge|Graphics|GT Temperature' -and $_.Sensor -notmatch 'Hot.?Spot|Junction|Memory|VRM' } | Select-Object -First 1 }
        if ($preferredGpu) { $result.GPU = $preferredGpu.Temperature }
    } catch {
        Write-Log "Aviso leyendo sensores: $($_.Exception.Message)" 'Yellow'
    } finally {
        $script:CurrentSensorRows = $null
    }
    # Read-only external providers for CPU and all GPU vendors.
    if ($null -eq $result.CPU -or $null -eq $result.GPU) {
        if (-not $script:CWExternalProbeAt -or [datetime]::UtcNow -ge $script:CWExternalProbeAt) {
            $script:CWExternalProbeAt = [datetime]::UtcNow.AddSeconds(15)
            $script:CWExternalRows = @()
            foreach ($ns in @('root\LibreHardwareMonitor','root\OpenHardwareMonitor')) {
                try {
                    $rows = @(Get-CimInstance -Namespace $ns -ClassName Sensor -Filter "SensorType = 'Temperature'" -OperationTimeoutSec 2 -ErrorAction Stop)
                    foreach ($row in $rows) {
                        if ($row.Value -le 0 -or $row.Value -ge 130) { continue }
                        $type = switch -Regex ([string]$row.Identifier) {
                            '^/(amdcpu|intelcpu|cpu)/' {'Cpu'; break}
                            '^/(gpu-amd|gpu-ati|atigpu|amdgpu)/' {'GpuAmd'; break}
                            '^/(gpu-nvidia|nvidiagpu)/' {'GpuNvidia'; break}
                            '^/(gpu-intel|intelgpu)/' {'GpuIntel'; break}
                            default {''}
                        }
                        if ($type) { $script:CWExternalRows += [pscustomobject]@{Hardware=[string]$row.Parent;Sensor=[string]$row.Name;Temperature=[math]::Round([double]$row.Value,1);Value=("$($row.Value) C");SensorType='Temperature';Type=$type} }
                    }
                } catch {}
            }
        }
        if ($null -eq $result.CPU) {
            $cpu = $script:CWExternalRows | Where-Object {$_.Type -eq 'Cpu' -and $_.Sensor -match 'Package|Tctl|Tdie|Core'} | Sort-Object @{Expression={if ($_.Sensor -match 'Package|Tctl|Tdie') {0} else {1}}}, @{Expression='Temperature';Descending=$true} | Select-Object -First 1
            if ($cpu) { $result.CPU = $cpu.Temperature; $result.Sensors += $cpu }
        }
        if ($null -eq $result.GPU) {
            $gpu = $script:CWExternalRows | Where-Object {$_.Type -match '^Gpu' -and $_.Sensor -match 'Core|GPU Temperature|^GPU$|Edge' -and $_.Sensor -notmatch 'Hot.?Spot|Junction|Memory|VRM'} | Select-Object -First 1
            if ($gpu) { $result.GPU = $gpu.Temperature; $result.Sensors += $gpu }
        }
    }
    if ($null -eq $result.GPU) {
        try {
            if (-not $script:CWNvidiaProbeAt -or [datetime]::UtcNow -ge $script:CWNvidiaProbeAt) {
                $script:CWNvidiaProbeAt = [datetime]::UtcNow.AddSeconds(5)
                $script:CWNvidiaTemp = $null
                $cmd = Get-Command nvidia-smi.exe -CommandType Application -ErrorAction SilentlyContinue
                $exe = if ($cmd) { $cmd.Source } else { Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe' }
                if (Test-Path -LiteralPath $exe) {
                    $psi = New-Object Diagnostics.ProcessStartInfo
                    $psi.FileName = $exe
                    $psi.Arguments = '--query-gpu=temperature.gpu --format=csv,noheader,nounits'
                    $psi.UseShellExecute = $false
                    $psi.CreateNoWindow = $true
                    $psi.RedirectStandardOutput = $true
                    $proc = [Diagnostics.Process]::Start($psi)
                    try {
                        if ($proc.WaitForExit(700)) {
                            $raw = $proc.StandardOutput.ReadToEnd()
                            if ($proc.ExitCode -eq 0) {
                                foreach ($line in ($raw -split '\r?\n')) {
                                    $v = 0
                                    if ([int]::TryParse($line.Trim(),[ref]$v) -and $v -gt 0 -and $v -lt 130) { $script:CWNvidiaTemp = $v; break }
                                }
                            }
                        } else { try { $proc.Kill() } catch {} }
                    } finally { $proc.Dispose() }
                }
            }
            if ($null -ne $script:CWNvidiaTemp) {
                $result.GPU = $script:CWNvidiaTemp
                $result.Sensors += [pscustomobject]@{Hardware='NVIDIA (nvidia-smi)';Sensor='GPU Core';Temperature=$result.GPU;Value=("$($result.GPU) C");SensorType='Temperature';Type='GpuNvidia'}
            }
        } catch {}
    }
    return [PSCustomObject]$result
}

function Update-CpuLoad {
    try {
        if (-not $script:CpuPerformanceCounter) {
            $script:CpuPerformanceCounter = New-Object System.Diagnostics.PerformanceCounter('Processor', '% Processor Time', '_Total')
            # La primera lectura inicializa el contador; la siguiente ya permite calcular el porcentaje.
            $null = $script:CpuPerformanceCounter.NextValue()
            return
        }
        $value = [math]::Round([double]$script:CpuPerformanceCounter.NextValue())
        $script:CpuLoadPercent = [int][math]::Min(100, [math]::Max(0, $value))
        Set-DashboardValue -Name 'CpuLoad' -Value "$($script:CpuLoadPercent)%" -Percent $script:CpuLoadPercent
    } catch {
        if (-not $script:CpuCounterWarningShown) {
            Write-Log "No se pudo leer el contador de CPU en tiempo real: $($_.Exception.Message)" 'Yellow'
            $script:CpuCounterWarningShown = $true
        }
    }
}

function Get-SystemSnapshot {
    $snapshot = [ordered]@{
        CpuName = 'No disponible'; CpuLoad = $script:CpuLoadPercent; GpuName = 'No detectada'; RamTotalGB = 0; RamUsedGB = 0; RamPercent = 0
        Motherboard = 'No disponible'; Windows = 'Windows'; CpuTemp = $null; GpuTemp = $null; TemperatureSensors = @()
    }
    try {
        if (-not $script:CWDashIdentity -or [datetime]::UtcNow -ge $script:CWDashIdentityExpires) {
            $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
            $gpu = Get-CimInstance Win32_VideoController -ErrorAction Stop | Where-Object { $_.Name } | Select-Object -First 1
            $board = Get-CimInstance Win32_BaseBoard -ErrorAction Stop | Select-Object -First 1
            $script:CWDashIdentity = @{
                CpuName = if ($cpu.Name) { ($cpu.Name -replace '\s+', ' ').Trim() } else { 'No disponible' }
                GpuName = if ($gpu.Name) { $gpu.Name } else { 'No detectada' }
                Motherboard = if ($board.Product) { ($board.Manufacturer + ' ' + $board.Product).Trim() } else { 'No disponible' }
            }
            $script:CWDashIdentityExpires = [datetime]::UtcNow.AddMinutes(5)
        }
        foreach ($key in $script:CWDashIdentity.Keys) { $snapshot[$key] = $script:CWDashIdentity[$key] }
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $snapshot.Windows = "$($os.Caption) (build $($os.BuildNumber))"
        $totalKB = [double]$os.TotalVisibleMemorySize
        $freeKB = [double]$os.FreePhysicalMemory
        if ($totalKB -gt 0) {
            $snapshot.RamTotalGB = [math]::Round($totalKB / 1MB, 1)
            $snapshot.RamUsedGB = [math]::Round(($totalKB - $freeKB) / 1MB, 1)
            $snapshot.RamPercent = [math]::Min(100, [math]::Max(0, [math]::Round((($totalKB - $freeKB) / $totalKB) * 100)))
        }
    } catch { Write-Log "Aviso al consultar hardware: $($_.Exception.Message)" 'Yellow' }
    $temps = Get-HardwareTemperatures
    $snapshot.CpuTemp = $temps.CPU
    $snapshot.GpuTemp = $temps.GPU
    $snapshot.TemperatureSensors = @($temps.Sensors)
    return [PSCustomObject]$snapshot
}

function Set-DashboardValue {
    param([string]$Name, [string]$Value, [int]$Percent = -1)
    if (-not $script:DashboardControls) { return }
    $control = $script:DashboardControls[$Name]
    if ($control -and $control -is [System.Windows.Controls.TextBlock] -and $control.Text -ne $Value) { $control.Text = $Value }
    if ($Percent -ge 0 -and $script:DashboardControls["$Name`Bar"]) {
        $script:DashboardControls["$Name`Bar"].Value = [math]::Min(100,[math]::Max(0,$Percent))
    }
}

function Update-TemperatureChart {
    param($CpuTemp, $GpuTemp)
    $canvas = $script:DashboardControls['TempChart']
    if (-not $canvas) { return }
    if ($null -ne $CpuTemp) { $script:TemperatureHistory.CPU += [double]$CpuTemp }
    if ($null -ne $GpuTemp) { $script:TemperatureHistory.GPU += [double]$GpuTemp }
    foreach ($key in @('CPU','GPU')) {
        if ($script:TemperatureHistory[$key].Count -gt 30) {
            $script:TemperatureHistory[$key] = @($script:TemperatureHistory[$key] | Select-Object -Last 30)
        }
    }
    $canvas.Children.Clear()
    $width = [math]::Max(100, $canvas.ActualWidth)
    $height = [math]::Max(70, $canvas.ActualHeight)
    $series = @(
        @{ Key='CPU'; Color='#D4AF37' },
        @{ Key='GPU'; Color='#F28C28' }
    )
    foreach ($item in $series) {
        $values = @($script:TemperatureHistory[$item.Key])
        if ($values.Count -lt 2) { continue }
        $points = New-Object System.Windows.Media.PointCollection
        for ($i = 0; $i -lt $values.Count; $i++) {
            $x = 8 + (($width - 16) * $i / [math]::Max(1, ($values.Count - 1)))
            $y = ($height - 8) - ([math]::Min(100, [math]::Max(0, $values[$i])) / 100 * ($height - 16))
            $points.Add(([System.Windows.Point]::new([double]$x, [double]$y)))
        }
        $line = New-Object System.Windows.Shapes.Polyline
        $line.Points = $points
        $line.Stroke = (New-Object System.Windows.Media.BrushConverter).ConvertFromString($item.Color)
        $line.StrokeThickness = 2.5
        $canvas.Children.Add($line) | Out-Null
    }
}

function Update-SystemDashboard {
    try {
        $data = Get-SystemSnapshot
        Set-DashboardValue -Name 'CpuName' -Value $data.CpuName
        Set-DashboardValue -Name 'GpuName' -Value $data.GpuName
        Set-DashboardValue -Name 'RamInfo' -Value ("$($data.RamUsedGB) / $($data.RamTotalGB) GB ($($data.RamPercent)%)") -Percent $data.RamPercent
        Set-DashboardValue -Name 'CpuLoad' -Value $(if ($null -ne $data.CpuLoad) { "$($data.CpuLoad)%" } else { 'No disponible' }) -Percent $(if ($null -ne $data.CpuLoad) { $data.CpuLoad } else { 0 })
        Set-DashboardValue -Name 'Motherboard' -Value $data.Motherboard
        Set-DashboardValue -Name 'WindowsInfo' -Value $data.Windows
        Set-DashboardValue -Name 'CpuTemp' -Value $(if ($null -ne $data.CpuTemp) { "$($data.CpuTemp) °C" } else { 'Sensor no disponible' })
        Set-DashboardValue -Name 'GpuTemp' -Value $(if ($null -ne $data.GpuTemp) { "$($data.GpuTemp) °C" } else { 'Sensor no disponible' })
        Set-DashboardValue -Name 'CpuSensorStatus' -Value $(if ($null -ne $data.CpuTemp) { if ($script:Language -eq 'en') { 'Sensor detected' } else { 'Sensor detectado' } } else { if ($script:Language -eq 'en') { 'Compatible sensor required' } else { 'Requiere sensor compatible' } })
        $temperatureList = $script:DashboardControls['TemperatureList']
        if ($temperatureList) {
            $temperatureList.Items.Clear()
            foreach ($sensorRow in @($data.TemperatureSensors)) {
                $temperatureList.Items.Add([PSCustomObject]@{ Hardware = $sensorRow.Hardware; Sensor = $sensorRow.Sensor; Temperature = $sensorRow.Value }) | Out-Null
            }
        }
        Update-TemperatureChart -CpuTemp $data.CpuTemp -GpuTemp $data.GpuTemp
        if (-not $script:SensorComputer -and -not $script:SensorWarningShown) {
            Write-Log 'No se pudieron iniciar los sensores termicos. Comprueba conexion a Internet en el primer inicio y revisa el registro. CPU/RAM siguen actualizandose.' 'Yellow'
            $script:SensorWarningShown = $true
        }
    } catch { Write-Log "Error actualizando dashboard: $($_.Exception.Message)" 'Yellow' }
}

function New-CWFlagPolygon {
    param([System.Windows.Controls.Canvas]$Canvas, [string]$Fill, [double[]]$Coordinates)
    $polygon = New-Object System.Windows.Shapes.Polygon
    $polygon.Fill = [System.Windows.Media.Brushes]::Transparent
    $polygon.Fill = (New-Object System.Windows.Media.BrushConverter).ConvertFromString($Fill)
    $points = New-Object System.Windows.Media.PointCollection
    for ($i = 0; $i -lt $Coordinates.Count; $i += 2) {
        [void]$points.Add((New-Object System.Windows.Point($Coordinates[$i], $Coordinates[$i + 1])))
    }
    $polygon.Points = $points
    [void]$Canvas.Children.Add($polygon)
}


function script:Get-CWWindowsLanguage {
    $candidates = @()
    try { $v=Get-WinUILanguageOverride -ErrorAction Stop; if ($v) { $candidates += @{Name=$v.Name; Source='Windows display language'} } } catch {}
    try { $v=(Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name PreferredUILanguages -ErrorAction Stop).PreferredUILanguages; foreach ($tag in @($v)) { $candidates += @{Name=[string]$tag; Source='Windows display preference'} } } catch {}
    try { foreach ($v in @(Get-WinUserLanguageList -ErrorAction Stop)) { $candidates += @{Name=$v.LanguageTag; Source='User language preference'} } } catch {}
    $candidates += @{Name=[Globalization.CultureInfo]::CurrentUICulture.Name; Source='Interface culture'}
    $candidates += @{Name=[Globalization.CultureInfo]::CurrentCulture.Name; Source='Regional format'}
    foreach ($candidate in $candidates) {
        if ($candidate.Name -match '^(es|en)(-|$)') {
            $lang=$Matches[1].ToLowerInvariant()
            $region=[Globalization.CultureInfo]::CurrentCulture.Name
            try { $region=(Get-Culture).Name } catch {}
            $displayName=if ($region -match ('^'+$lang+'-')) {$region} else {$lang}
            return [pscustomobject]@{Language=$lang; Name=$displayName; Source=$candidate.Source}
        }
    }
    return [pscustomobject]@{Language='en'; Name='en'; Source='Default'}
}
function script:Resolve-CWLanguage {
    if ($script:CWLanguageMode -in @('es','en')) { return $script:CWLanguageMode }
    return (Get-CWWindowsLanguage).Language
}
function script:Save-CWLanguageMode([string]$mode) {
    $script:CWLanguageMode = $mode
    try {
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:CWLanguagePath))
        [IO.File]::WriteAllText($script:CWLanguagePath,$mode)
    } catch { Write-Warning 'Language preference could not be saved.' }
}
function script:Show-CWLanguageMenu($button,[bool]$loginScreen) {
    [xml]$markup = @'
<Popup xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" AllowsTransparency="True" PopupAnimation="Fade" StaysOpen="False" Placement="Bottom">
<Border Background="#141414" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="10" Padding="12" Margin="5" Width="260">
<Border.Effect><DropShadowEffect Color="#D4AF37" BlurRadius="12" ShadowDepth="0" Opacity="0.35"/></Border.Effect>
<StackPanel>
<TextBlock Text="LANGUAGE / IDIOMA" Foreground="#D4AF37" FontWeight="Bold" Margin="4,2,4,10"/>
<StackPanel x:Name="Options"/>
<TextBlock Text="Auto save / Guardado automatico" Foreground="#AAAAAA" FontSize="11" HorizontalAlignment="Center" Margin="0,10,0,2"/>
</StackPanel></Border></Popup>
'@
    $popup = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($markup))
    $popup.PlacementTarget = $button
    $popup.Tag = $loginScreen
    $options = $popup.FindName('Options')
    [xml]$styleXml = @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button">
<Setter Property="Foreground" Value="#EEEEEE"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,3"/><Setter Property="Padding" Value="12,9"/><Setter Property="HorizontalContentAlignment" Value="Left"/>
<Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="Frame" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Left"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Frame" Property="BorderBrush" Value="#FFD700"/><Setter TargetName="Frame" Property="Effect"><Setter.Value><DropShadowEffect Color="#D4AF37" BlurRadius="12" ShadowDepth="0" Opacity="0.8"/></Setter.Value></Setter></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
</Style>
'@
    $style = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($styleXml))
    $brush = [Windows.Media.BrushConverter]::new()
    foreach ($mode in @('auto','es','en')) {
        $item = New-Object Windows.Controls.Button
        $item.Style = $style
        $item.Tag = $mode
        $item.Background = $brush.ConvertFromString($(if ($script:CWLanguageMode -eq $mode) {'#30291A'} else {'#1C1C1C'}))
        $item.BorderBrush = $brush.ConvertFromString($(if ($script:CWLanguageMode -eq $mode) {'#D4AF37'} else {'#333333'}))
        $panel = New-Object Windows.Controls.StackPanel
        $heading = New-Object Windows.Controls.TextBlock
        $heading.FontSize = 15
        $heading.FontWeight = [Windows.FontWeights]::SemiBold
        $heading.Text = switch ($mode) { 'auto' { ([char]0x25CE).ToString() + '  Automatico' } 'es' { 'ES  Español' } 'en' { 'EN  English' } }
        if ($script:CWLanguageMode -eq $mode) { $heading.Text += '  ' + [char]0x2713; $heading.Foreground = $brush.ConvertFromString('#D4AF37') }
        $detail = New-Object Windows.Controls.TextBlock
        $detail.FontSize = 11
        $detail.Foreground = $brush.ConvertFromString('#AAAAAA')
        $detail.Text = switch ($mode) { 'auto' { 'Detectar idioma de Windows' } 'es' { 'Spanish' } 'en' { 'Ingles' } }
        if ($mode -eq 'auto') {
            $detected=Get-CWWindowsLanguage
            $isEnglish=$script:Language -eq 'en'
            $languageName=if ($detected.Language -eq 'es') {'Español'} else {'English'}
            $sources=@{'Windows display language'='Idioma de visualizacion de Windows';'Windows display preference'='Preferencia de visualizacion';'User language preference'='Idioma preferido del usuario';'Interface culture'='Idioma de interfaz';'Regional format'='Formato regional';'Default'='Predeterminado'}
            $source=if ($isEnglish) {$detected.Source} else {$sources[$detected.Source]}
            $detail.Text=('{0}: {1} ({2})' -f $(if ($isEnglish) {'Detected'} else {'Detectado'}),$languageName,$detected.Name)
            $detail.Foreground=$brush.ConvertFromString('#22C55E')
            $detail.ToolTip=$source
            $sourceLabel=New-Object Windows.Controls.TextBlock
            $sourceLabel.FontSize=10
            $sourceLabel.Foreground=$brush.ConvertFromString('#AAAAAA')
            $sourceLabel.Text=$source
            $sourceLabel.TextWrapping='Wrap'
        }
        [void]$panel.Children.Add($heading)
        [void]$panel.Children.Add($detail)
        if ($mode -eq 'auto') { [void]$panel.Children.Add($sourceLabel) }
        $item.Content = $panel
        $item.Add_Click({
            param($sender,$e)
            $p = $script:CWLanguagePopup
            $isLogin = $p.Tag -eq $true
            $p.IsOpen = $false
            Save-CWLanguageMode ([string]$sender.Tag)
            $script:Language = Resolve-CWLanguage
            if ($isLogin) {
                Update-CWLoginLanguage
                if ($script:CWCaptchaButton -and $global:CWWinOptimizerCaptchaState.Phase -eq 'idle') { Reset-CWCaptcha 'language change' }
            } else { Set-CWLanguage -Language $script:Language }
        })
        [void]$options.Children.Add($item)
    }
    if ($script:CWLanguagePopup) { $script:CWLanguagePopup.IsOpen = $false }
    $script:CWLanguagePopup = $popup
    $popup.IsOpen = $true
}
function script:Switch-CWLanguageQuick([bool]$loginScreen) {
    $next = if ($script:Language -eq 'en') { 'es' } else { 'en' }
    Save-CWLanguageMode $next
    $script:Language = Resolve-CWLanguage
    if ($loginScreen) {
        Update-CWLoginLanguage
        if ($script:CWCaptchaButton -and $global:CWWinOptimizerCaptchaState.Phase -eq 'idle') { Reset-CWCaptcha 'language change' }
    } else { Set-CWLanguage -Language $script:Language }
}
function script:Register-CWLanguageGesture($button,[bool]$loginScreen) {
    $state = @{ Button=$button; Login=$loginScreen; Held=$false; Down=$false }
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(500)
    $state.Timer = $timer
    $timer.Add_Tick({
        $state.Timer.Stop()
        if ($state.Down -and [Windows.Input.Mouse]::LeftButton -eq 'Pressed') {
            $state.Held = $true
            Show-CWLanguageMenu $state.Button $state.Login
        }
    }.GetNewClosure())
    $button.Add_PreviewMouseLeftButtonDown({
        $state.Held = $false
        $state.Down = $true
        $state.Timer.Start()
    }.GetNewClosure())
    $button.Add_PreviewMouseLeftButtonUp({
        param($sender,$e)
        $state.Down = $false
        $state.Timer.Stop()
        if ($state.Held) { $e.Handled = $true; $sender.ReleaseMouseCapture() }
    }.GetNewClosure())
    $button.Add_LostMouseCapture({
        $state.Down = $false
        $state.Timer.Stop()
    }.GetNewClosure())
    $button.Add_Click({
        if ($state.Held) { $state.Held = $false; return }
        Switch-CWLanguageQuick $state.Login
    }.GetNewClosure())
}
$script:CWLanguagePath = Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\language.txt'
$script:CWLanguageMode = 'auto'
try {
    if (Test-Path -LiteralPath $script:CWLanguagePath) {
        $savedMode = [IO.File]::ReadAllText($script:CWLanguagePath).Trim()
        if ($savedMode -in @('auto','es','en')) { $script:CWLanguageMode = $savedMode }
    }
} catch {}
$script:Language = Resolve-CWLanguage

function Set-CWLanguageFlag {
    param(
        [ValidateSet('es','en')][string]$Language,
        [System.Windows.Controls.Button]$TargetButton
    )
    if (-not $TargetButton) { $TargetButton = $script:LanguageToggle }
    if (-not $TargetButton) { return }

    # Iconos vectoriales WPF: no dependen de emojis ni de fuentes instaladas.
    $canvas = New-Object System.Windows.Controls.Canvas
    $canvas.Width = 38
    $canvas.Height = 25
    $canvas.ClipToBounds = $true

    if ($Language -eq 'es') {
        $canvas.Background = (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#74ACDF')
        $white = New-Object System.Windows.Shapes.Rectangle
        $white.Width = 38; $white.Height = 8.34
        $white.Fill = [System.Windows.Media.Brushes]::White
        [System.Windows.Controls.Canvas]::SetTop($white, 8.33)
        [void]$canvas.Children.Add($white)
        $sunPoints = @()
        for ($i = 0; $i -lt 32; $i++) {
            $angle = $i * [Math]::PI / 16
            $radius = if ($i % 2 -eq 0) { 3.8 } else { 2.4 }
            $sunPoints += (19 + $radius * [Math]::Cos($angle))
            $sunPoints += (12.5 + $radius * [Math]::Sin($angle))
        }
        New-CWFlagPolygon $canvas '#F6B40E' $sunPoints
        $sun = New-Object System.Windows.Shapes.Ellipse
        $sun.Width = 4.5; $sun.Height = 4.5
        $sun.Fill = (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#F6B40E')
        [System.Windows.Controls.Canvas]::SetLeft($sun, 16.75)
        [System.Windows.Controls.Canvas]::SetTop($sun, 10.25)
        [void]$canvas.Children.Add($sun)
    } else {
        $canvas.Background = (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#012169')
        # Diagonales blancas de la Union Jack.
        New-CWFlagPolygon $canvas '#FFFFFF' @(0,0,4,0,38,21,38,25,34,25,0,4)
        New-CWFlagPolygon $canvas '#FFFFFF' @(34,0,38,0,4,25,0,25,0,21)
        # Diagonales rojas interiores.
        New-CWFlagPolygon $canvas '#C8102E' @(0,0,2,0,38,23,38,25,36,25,0,2)
        New-CWFlagPolygon $canvas '#C8102E' @(36,0,38,0,2,25,0,25)
        # Cruz blanca central y cruz roja.
        $whiteV = New-Object System.Windows.Shapes.Rectangle
        $whiteV.Width = 8; $whiteV.Height = 25; $whiteV.Fill = [System.Windows.Media.Brushes]::White
        [System.Windows.Controls.Canvas]::SetLeft($whiteV, 15)
        [void]$canvas.Children.Add($whiteV)
        $whiteH = New-Object System.Windows.Shapes.Rectangle
        $whiteH.Width = 38; $whiteH.Height = 8; $whiteH.Fill = [System.Windows.Media.Brushes]::White
        [System.Windows.Controls.Canvas]::SetTop($whiteH, 8.5)
        [void]$canvas.Children.Add($whiteH)
        $redV = New-Object System.Windows.Shapes.Rectangle
        $redV.Width = 4; $redV.Height = 25; $redV.Fill = (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#C8102E')
        [System.Windows.Controls.Canvas]::SetLeft($redV, 17)
        [void]$canvas.Children.Add($redV)
        $redH = New-Object System.Windows.Shapes.Rectangle
        $redH.Width = 38; $redH.Height = 4; $redH.Fill = (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#C8102E')
        [System.Windows.Controls.Canvas]::SetTop($redH, 10.5)
        [void]$canvas.Children.Add($redH)
    }

    $TargetButton.Content = $canvas
    $TargetButton.ToolTip = if ($Language -eq 'es') {
        'Idioma actual: Español. Click para cambiar a English.'
    } else {
        'Current language: English. Click to switch to Español.'
    }
    $TargetButton.UpdateLayout()
}

function Update-CWClock {
    if (-not $script:ClockText -or -not $script:DateText) { return }
    $now = Get-Date
    $script:ClockText.Text = $now.ToString('HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
    $cultureName = if ($script:Language -eq 'en') { 'en-GB' } else { 'es-AR' }
    $culture = [System.Globalization.CultureInfo]::GetCultureInfo($cultureName)
    $script:DateText.Text = $now.ToString('dddd, dd MMMM yyyy', $culture)
}

function Get-CWLogicalLanguageChildren {
    param($Parent)
    if ($Parent -isnot [System.Windows.DependencyObject]) { return }
    foreach ($child in [System.Windows.LogicalTreeHelper]::GetChildren($Parent)) {
        if ($child -is [System.Windows.DependencyObject]) {
            $child
            Get-CWLogicalLanguageChildren $child
        }
    }
}
function Set-CWLanguage {
    param([ValidateSet('es','en')][string]$Language)
    $script:Language = $Language
    # Update disk controls directly, before generic translation or other refreshes.
    if ($script:CWDisksTab) {
        $script:CWDisksTab.Header = if ($Language -eq 'en') {'Drives'} else {'Discos'}
        if ($script:CWRefreshLabel) { Set-CWRefreshVisual $script:CWRefreshState }
        $script:CWDisksLiveTitle.Text = if ($Language -eq 'en') {'REAL-TIME MONITORING'} else {'MONITOREO EN TIEMPO REAL'}
        try { Render-CWDisks -DiskLanguage $Language } catch { Write-Warning ('SMART language: ' + $_.Exception.Message) }
    }
    if (-not $script:LanguageOriginals) { $script:LanguageOriginals = @{} }
    $translations = @{
        'Discos'='Drives'; 'MONITOREO EN TIEMPO REAL'='REAL-TIME MONITORING'; 'Temperatura'='Temperature'; 'Estado'='Health'; 'Horas de funcionamiento'='Power-on hours'; 'Desgaste informado'='Reported wear'; 'Correcto'='Healthy'; 'Analizando...'='Scanning...'
        'Historial de desinstalaciones'='Uninstall history'

        '● Muy liviano (16,9 MB)'='● Very light (16.9 MB)'; '● Liviano (250,3 MB)'='● Light (250.3 MB)'; '● Mediano (780,5 MB)'='● Medium (780.5 MB)'; '● Pesado (2,45 GB)'='● Heavy (2.45 GB)'; '● Sin datos (N/D)'='● Unknown (N/A)'

        'Gestor de Apps'='App Manager'; 'Programas instalados'='Installed programs'; 'Revisa los programas registrados en Windows.'='Review programs registered in Windows.'; 'Analizar programas'='Scan programs'; 'Buscar programa'='Search programs'; 'Buscar Programa...'='Search Program...'; 'Desinstalar seleccionados'='Uninstall selected'
        'Instalar'='Install'; 'Debloat de Windows'='Windows Debloat'; 'Selecciona las aplicaciones que deseas gestionar.'='Select the apps you want to manage.'; 'Predeterminado'='Default'; 'Seleccionar instaladas'='Select installed'; 'Seleccionar todo'='Select all apps'; 'Limpiar seleccion'='Clear selection'
        'Aplicaciones Microsoft'='Microsoft Apps'; 'Bing y servicios web'='Bing & Web Services'; 'Ecosistema Microsoft'='Microsoft Ecosystem'; 'Herramientas de desarrollo'='Developer Tools'; 'Utilidades y productividad'='Utilities & Productivity'; 'Xbox y Gaming'='Xbox & Gaming'; 'Calculadora'='Calculator'; 'Reloj'='Clock'; 'Bloc de notas'='Notepad'; 'Fotos'='Photos'; 'Asistencia rapida'='Quick Assist'; 'Recortes'='Snipping Tool'; 'Grabadora de sonido'='Sound Recorder'
        'ACTUALIZAR'='REFRESH'; 'COPIAR INFO'='COPY INFO'; 'INICIO'='HOME'; 'Diagnostico'='Diagnostics'; 'DIAGNOSTICO DEL SISTEMA'='SYSTEM DIAGNOSTICS'; 'BIOS Y HARDWARE'='BIOS AND HARDWARE'; 'RENDIMIENTO'='PERFORMANCE'; 'SEGURIDAD DE WINDOWS'='WINDOWS SECURITY'; 'COPIAR INFORMACION DEL SISTEMA'='COPY SYSTEM INFO'; 'PANEL DEL SISTEMA'='SYSTEM DASHBOARD'; 'Privacidad'='Privacy'; 'Desbloat'='Debloat'; 'Servicios'='Services'; 'Informes'='Reports'; 'Info'='Help'
        'PROCESADOR'='PROCESSOR'; 'MEMORIA RAM'='RAM'; 'TARJETA GRAFICA'='GRAPHICS CARD'; 'TEMPERATURA CPU'='CPU TEMPERATURE'; 'PLACA MADRE'='MOTHERBOARD'; 'SISTEMA OPERATIVO'='OPERATING SYSTEM'; 'ESTADO DE WINDOWS'='WINDOWS STATUS'
        'Leyendo...'='Loading...'; 'Uso de CPU'='CPU usage'; 'Uso de memoria fisica'='Physical memory usage'; 'Temperatura GPU'='GPU temperature'; 'Sensor no disponible'='Sensor unavailable'; 'Requiere sensor compatible'='Compatible sensor required'; 'Sensor detectado'='Sensor detected'
        'HISTORIAL DE TEMPERATURAS (ULTIMAS 30 LECTURAS)'='TEMPERATURE HISTORY (LAST 30 READINGS)'; 'CPU: dorado   |   GPU: naranja'='CPU: gold   |   GPU: orange'
        'TODAS LAS TEMPERATURAS DETECTADAS'='ALL DETECTED TEMPERATURES'; 'TODOS LOS SENSORES DETECTADOS'='ALL DETECTED SENSORS'; 'Componente'='Component'; 'Sensor'='Sensor'; 'Lectura'='Reading'
        'Se muestran las lecturas que exponga el hardware y LibreHardwareMonitor: temperaturas, carga, frecuencia, ventiladores, potencia y voltaje, si están disponibles.'='Hardware and LibreHardwareMonitor readings are shown when available: temperatures, load, clocks, fans, power and voltage.'
        'Las lecturas se actualizan automaticamente cada 1 segundo. Las temperaturas requieren LibreHardwareMonitorLib.dll compatible.'='Readings update every second. Temperatures require a compatible LibreHardwareMonitorLib.dll.'
        'Configuracion'='Settings'; 'EXPORTAR CONFIGURACION JSON'='EXPORT SETTINGS JSON'; 'IMPORTAR CONFIGURACION JSON'='IMPORT SETTINGS JSON'; 'Guarda o recupera tus preferencias de la aplicacion en un archivo JSON. La importacion no ejecuta ni aplica cambios de Windows.'='Save or restore app preferences in a JSON file. Import does not execute or apply Windows tweaks.'; 'Configuracion exportada correctamente.'='Settings exported successfully.'; 'Configuracion importada. Revisa las casillas antes de aplicar cambios.'='Settings imported. Review the checkboxes before applying changes.'; 'El archivo JSON no es valido o no corresponde a CW-WinOptimizer.'='The JSON file is invalid or does not belong to CW-WinOptimizer.';
        'INFORME DEL SISTEMA'='SYSTEM REPORT'; 'Genera un reporte HTML con el hardware detectado, uso de CPU/RAM y lecturas de sensores disponibles.'='Generate an HTML report with detected hardware, CPU/RAM usage and available sensor readings.'
        'EXPORTAR INFORME HTML'='EXPORT HTML REPORT'; 'Marcar todo'='Select all'; 'Desmarcar todo'='Deselect all'; 'APLICAR SELECCION'='APPLY SELECTION'; 'DESHACER SELECCION'='UNDO SELECTION'
        'Deshacer todo (registro)'='Undo all (registry)'; 'Desinstalar TODO bloat'='REMOVE ALL BLOATWARE'; 'LIMPIAR TEMPORALES'='CLEAN TEMP FILES'
        'CENTRO DE RENDIMIENTO GAMING'='GAMING PERFORMANCE CENTER'; 'Activa un perfil reversible, revisa aplicaciones abiertas y cierra solo las que selecciones.'='Enable a reversible profile, review open apps, and close only the ones you select.'
        'ACTIVAR PERFIL DE RENDIMIENTO'='ENABLE PERFORMANCE PROFILE'; 'RESTAURAR AJUSTES ANTERIORES'='RESTORE PREVIOUS SETTINGS'; 'APLICACIONES EN SEGUNDO PLANO'='BACKGROUND APPLICATIONS'
        'Lista aplicaciones abiertas de tu sesion, ordenadas por RAM. CPU muestra tiempo acumulado desde que se inicio cada proceso.'='Lists open apps in your session, sorted by RAM. CPU shows accumulated time since each process started.'
        'ACTUALIZAR APLICACIONES'='REFRESH APPLICATIONS'; 'CERRAR SELECCIONADAS'='CLOSE SELECTED'; 'No se detectaron aplicaciones con ventana en esta sesion.'='No background applications detected in this session.'
        'Desactivar telemetria'='Disable telemetry'; 'Bloquear apps sugeridas / publicidad'='Block suggested apps / ads'; 'Desactivar Copilot / Recall'='Disable Copilot / Recall'
        'Bloquear dominios de telemetria (hosts)'='Block telemetry domains (hosts)'; 'Desactivar Game DVR / capturas de fondo'='Disable Game DVR / background captures'
        'Prioridad CPU/GPU para juegos (MMCSS)'='CPU/GPU priority for games (MMCSS)'; 'Plan de energia: Alto rendimiento'='Power plan: High performance'
        'Red de baja latencia (Nagle off)'='Low-latency networking (Nagle off)'; 'Efectos visuales: rendimiento'='Visual effects: performance'; 'Barra de tareas limpia'='Clean taskbar'
        'USO:&#10;1. Marca las casillas que quieras (pestanas Privacidad / Desbloat / Gaming / Servicios).&#10;2. Pulsa APLICAR SELECCION.&#10;3. Para revertir: marca las mismas casillas y pulsa DESHACER SELECCION.&#10;&#10;Antes de aplicar cambios se exige crear un punto de restauracion. Si falla, la operacion se cancela.&#10;Las apps UWP desinstaladas pueden reinstalarse desde Microsoft Store.&#10;&#10;Marcar todo / Desmarcar todo afecta a las cuatro pestanas a la vez.'='USAGE:&#10;1. Select the options you want (Privacy / Debloat / Gaming / Services tabs).&#10;2. Click APPLY SELECTION.&#10;3. To revert: select the same options and click UNDO SELECTION.&#10;&#10;A restore point is required before applying changes. If it cannot be created, the operation is cancelled.&#10;Uninstalled UWP apps can be reinstalled from Microsoft Store.&#10;&#10;Select all / Deselect all applies to all four tabs.'
    }
    $reverseTranslations = @{}
    foreach ($translationKey in $translations.Keys) { $reverseTranslations[$translations[$translationKey]] = $translationKey }
    $languageControls=@(Get-CWVisualChildren -Parent $script:MainWindow) + @(Get-CWLogicalLanguageChildren $script:MainWindow)
    foreach ($control in $languageControls) {
        if ($null -eq $control) { continue }
        # El boton de idioma se gestiona aparte: nunca traducir ni sobrescribir su Content.
        if ($script:LanguageToggle -and [object]::ReferenceEquals($control, $script:LanguageToggle)) { continue }
        if ($control -eq $script:CWDisksTab) { continue }
        if ($control -is [Windows.Controls.CheckBox] -and $script:CheckBoxes -and $script:CheckBoxes['PowerHighPerf'] -eq $control) { continue }
        if ($control -is [Windows.FrameworkElement] -and ($control.Tag -eq 'CWDebloatDynamic' -or ($control.Tag -and $control.Tag.PSObject.Properties['Package'] -and $control.Tag.PSObject.Properties['Button']))) { continue }
        $controlId = [System.Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($control)
        foreach ($property in @('Text','Content','Header','ToolTip')) {
            if ($property -eq 'Text' -and $control -is [Windows.Controls.TextBox]) { continue }
            if ($control.TemplatedParent) { continue }
            try {
                $value = $control.$property
                if ($value -isnot [string]) { continue }
                $key = "$controlId|$property"
                if (-not $script:LanguageOriginals.ContainsKey($key)) { $script:LanguageOriginals[$key] = $value }
                $original = [string]$script:LanguageOriginals[$key]
                if ($Language -eq 'en') {
                    if ($translations.ContainsKey([string]$value)) { $control.$property = $translations[[string]$value] }
                    elseif ($translations.ContainsKey($original)) { $control.$property = $translations[$original] }
                    elseif ($reverseTranslations.ContainsKey([string]$value)) { $control.$property = [string]$value }
                    else { }
                } else {
                    if ($reverseTranslations.ContainsKey([string]$value)) { $control.$property = $reverseTranslations[[string]$value] }
                    elseif ($reverseTranslations.ContainsKey($original)) { $control.$property = $reverseTranslations[$original] }
                }
            } catch { }
        }
    }
    if ($script:CheckBoxes -and $script:Catalog) {
        foreach ($item in $script:Catalog) {
            $cb = $script:CheckBoxes[$item.Id]
            if (-not $cb) { continue }
            $name = [string]$item.Name
            $desc = [string]$item.Desc
            if ($Language -eq 'en') {
                if ($translations.ContainsKey($name)) { $name = $translations[$name] }
                if ($translations.ContainsKey($desc)) { $desc = $translations[$desc] }
                elseif ($item.Id -like 'Appx:*') { $desc = $desc -replace '^Desinstala ', 'Uninstalls ' -replace '\(todos los usuarios \+ provisioned\)', '(all users + provisioned)' }
            }
            if ($item.Id -eq 'PowerHighPerf') {
                $name = if ($Language -eq 'en') { 'Power plan: High performance' } else { 'Plan de energía: Alto rendimiento' }
                $desc = if ($Language -eq 'en') { 'Enables high performance, disables AC sleep and hibernation' } else { 'Activa alto rendimiento, sin suspensión en CA ni hibernación' }
            }
            if ($item.Tab -eq 'Desbloat') { $cb.Content = $name } else { $cb.Content = "$name  -  $desc" }
            $cb.ToolTip = $desc
        }
    }
    if ($script:GamingControls -and $script:GamingControls['AppsList']) { Refresh-CWBackgroundApps }

    # Actualiza el icono vectorial de la bandera segun el idioma activo.
    if ($script:DiagAutoCombo) {
        $script:DiagAutoCombo.Items[0].Content = if ($Language -eq 'en') { 'Disabled' } else { 'Desactivado' }
    }
    if ($script:CWOptimizedButton) { Update-CWOptimizedButton }
    if (Get-Command Update-CWDebloatRows -ErrorAction SilentlyContinue) { Update-CWDebloatRows -UseCache }
    if ($script:CWDisksTab -and (Get-Command Render-CWDisks -ErrorAction SilentlyContinue)) {
        try { Render-CWDisks -DiskLanguage $Language } catch { Write-Log ('SMART language: ' + $_.Exception.Message) 'Yellow' }
    }
    if (Get-Command Update-CWPerfLanguage -ErrorAction SilentlyContinue) { Update-CWPerfLanguage }
    Set-CWLanguageFlag -Language $Language
    if ($script:CWDiagCachedGroups -and (Get-Command Render-CWDiagnostics -ErrorAction SilentlyContinue)) {
        Render-CWDiagnostics $script:CWDiagCachedGroups
    }
    Update-CWProgramsLanguage
    Update-CWClock
}

function Set-CWGameMode {
    param([bool]$Enabled)
    $path = 'HKCU:\Software\Microsoft\GameBar'
    New-Item $path -Force | Out-Null
    Set-ItemProperty $path -Name AutoGameModeEnabled -Type DWord -Value ([int]$Enabled)
    Set-ItemProperty $path -Name AllowAutoGameMode -Type DWord -Value ([int]$Enabled)
    Write-Log ("Windows Game Mode " + $(if ($Enabled) { 'activado.' } else { 'desactivado.' })) 'Green'
}

function Get-CWGamingStatePath {
    return (Join-Path $script:ConfigDir 'gaming-profile-backup.json')
}

function Start-CWGamingProfile {
    if ($script:CWVerifiedPlan -ne 'PRO') { return }
    $backupPath = Get-CWGamingStatePath
    if (Test-Path -LiteralPath $backupPath) {
        $existing = Get-Content -LiteralPath $backupPath -Raw | ConvertFrom-Json
        if ($existing.ProfileActive) {
            Write-Log 'El perfil Gaming ya esta activo. Restaura primero para volver a guardar el estado original.' 'Yellow'
            return
        }
    }
    $registryValues = @(
        @{ Path='HKCU:\Software\Microsoft\GameBar'; Name='AutoGameModeEnabled' },
        @{ Path='HKCU:\Software\Microsoft\GameBar'; Name='AllowAutoGameMode' },
        @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_Enabled' },
        @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name='AppCaptureEnabled' }
    )
    $savedValues = @()
    foreach ($entry in $registryValues) {
        $exists = $false; $value = $null; $kind = 'DWord'
        try {
            $key = Get-Item -LiteralPath $entry.Path -ErrorAction SilentlyContinue
            if ($key -and @($key.GetValueNames()) -contains $entry.Name) {
                $exists = $true
                $value = $key.GetValue($entry.Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                $kind = [string]$key.GetValueKind($entry.Name)
            }
        } catch { }
        $savedValues += [PSCustomObject]@{ Path=$entry.Path; Name=$entry.Name; Exists=$exists; Value=$value; Kind=$kind }
    }
    $powerScheme = $null
    try {
        $powerOutput = (& powercfg.exe /getactivescheme 2>$null | Out-String)
        if ($powerOutput -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') { $powerScheme = $Matches[1] }
    } catch { }
    [PSCustomObject]@{ ProfileActive=$true; SavedAt=(Get-Date).ToString('s'); PowerScheme=$powerScheme; Registry=@($savedValues) } |
        ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $backupPath -Encoding UTF8
    try {
        New-Item 'HKCU:\Software\Microsoft\GameBar' -Force | Out-Null
        Set-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -Name AutoGameModeEnabled -Type DWord -Value 1
        Set-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -Name AllowAutoGameMode -Type DWord -Value 1
        New-Item 'HKCU:\System\GameConfigStore' -Force | Out-Null
        Set-ItemProperty 'HKCU:\System\GameConfigStore' -Name GameDVR_Enabled -Type DWord -Value 0
        New-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Force | Out-Null
        Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name AppCaptureEnabled -Type DWord -Value 0
        $powerChanged = $false
        try { & powercfg.exe /setactive SCHEME_MIN 2>$null; if ($LASTEXITCODE -eq 0) { $powerChanged = $true } } catch { }
        Write-Log 'Perfil Gaming activado: Game Mode ON, capturas en segundo plano OFF.' 'Green'
        if ($powerChanged) { Write-Log 'Plan de energia configurado en Alto rendimiento.' 'Green' }
        else { Write-Log 'No se pudo cambiar el plan de energia; se mantienen los ajustes Gaming restantes.' 'Yellow' }
        Write-Log "Copia de seguridad guardada en: $backupPath" 'Gray'
    } catch { Write-Log "Error aplicando perfil Gaming: $($_.Exception.Message). Usa Restaurar ajustes si hubo cambios." 'Red' }
}

function Restore-CWGamingProfile {
    $backupPath = Get-CWGamingStatePath
    if (-not (Test-Path -LiteralPath $backupPath)) {
        Write-Log 'No hay copia de seguridad del perfil Gaming para restaurar.' 'Yellow'
        return
    }
    try {
        $backup = Get-Content -LiteralPath $backupPath -Raw | ConvertFrom-Json
        foreach ($entry in @($backup.Registry)) {
            New-Item -Path $entry.Path -Force | Out-Null
            if ($entry.Exists) {
                $kind = [Microsoft.Win32.RegistryValueKind]$entry.Kind
                New-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -Value $entry.Value -PropertyType $kind -Force | Out-Null
            } else {
                Remove-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -ErrorAction SilentlyContinue
            }
        }
        if ($backup.PowerScheme -match '^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$') {
            & powercfg.exe /setactive $backup.PowerScheme 2>$null
            if ($LASTEXITCODE -ne 0) { Write-Log 'No se pudo recuperar el plan de energia anterior.' 'Yellow' }
        }
        Remove-Item -LiteralPath $backupPath -Force
        Write-Log 'Ajustes Gaming anteriores restaurados.' 'Green'
    } catch {
        Write-Log "No se pudo restaurar el perfil Gaming: $($_.Exception.Message)" 'Red'
    }
}

function Export-CWSystemReport {
    try {
        $snapshot = Get-SystemSnapshot
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $destination = Join-Path ([Environment]::GetFolderPath('Desktop')) "CW-System-Report-$stamp.html"
        $rows = @($snapshot.TemperatureSensors | ForEach-Object {
            '<tr><td>' + [System.Net.WebUtility]::HtmlEncode([string]$_.Hardware) + '</td><td>' +
            [System.Net.WebUtility]::HtmlEncode([string]$_.Sensor) + '</td><td>' +
            [System.Net.WebUtility]::HtmlEncode([string]$_.Value) + '</td></tr>'
        }) -join [Environment]::NewLine
        $html = @"
<!doctype html><html><head><meta charset="utf-8"><title>CW-WinOptimizer System Report</title>
<style>body{font-family:Segoe UI,Arial;background:#111;color:#eee;margin:32px}h1,h2{color:#d4af37}table{border-collapse:collapse;width:100%}td,th{padding:9px;border:1px solid #555;text-align:left}th{background:#292929}</style></head><body>
<h1>CW-WinOptimizer - System Report</h1><p>Generated: $(Get-Date)</p>
<h2>System</h2><table><tr><th>Item</th><th>Value</th></tr>
<tr><td>CPU</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.CpuName))</td></tr>
<tr><td>CPU usage</td><td>$($snapshot.CpuLoad)%</td></tr><tr><td>CPU temperature</td><td>$($snapshot.CpuTemp) °C</td></tr>
<tr><td>GPU</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.GpuName))</td></tr><tr><td>GPU temperature</td><td>$($snapshot.GpuTemp) °C</td></tr>
<tr><td>RAM</td><td>$($snapshot.RamUsedGB) / $($snapshot.RamTotalGB) GB ($($snapshot.RamPercent)%)</td></tr>
<tr><td>Motherboard</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.Motherboard))</td></tr><tr><td>Windows</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.Windows))</td></tr></table>
<h2>Hardware sensors</h2><table><tr><th>Hardware</th><th>Sensor</th><th>Reading</th></tr>$rows</table></body></html>
"@
        Set-Content -LiteralPath $destination -Value $html -Encoding UTF8
        Write-Log "Informe exportado: $destination" 'Green'
        Start-Process $destination
    } catch {
        Write-Log "No se pudo exportar el informe: $($_.Exception.Message)" 'Red'
    }
}

function Refresh-CWBackgroundApps {
    $list = $script:GamingControls['AppsList']
    if (-not $list) { return }
    $list.Children.Clear()
    $protected = @('system','idle','registry','smss','csrss','wininit','services','lsass','svchost','winlogon','explorer','dwm','fontdrvhost','audiodg','spoolsv','sihost','taskhostw','ctfmon','conhost','powershell','pwsh','runtimebroker','searchhost','startmenuexperiencehost','shellexperiencehost','applicationframehost','textinputhost','securityhealthsystray','lockapp','taskmgr')
    $session = (Get-Process -Id $PID).SessionId
    $apps = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.SessionId -eq $session -and $_.Id -ne $PID -and
        $protected -notcontains $_.ProcessName.ToLowerInvariant()
    } | Sort-Object WorkingSet64 -Descending | Select-Object -First 30)
    foreach ($proc in $apps) {
        try {
            $memoryMB = [math]::Round($proc.WorkingSet64 / 1MB)
            $cpuSeconds = if ($null -ne $proc.CPU) { [math]::Round($proc.CPU,1) } else { 0 }
            $cb = New-Object System.Windows.Controls.CheckBox
            if ($script:Language -eq 'en') { $cb.Content = ('{0}  |  Memory: {1} MB  |  CPU time: {2} s' -f $proc.ProcessName,$memoryMB,$cpuSeconds) }
            else { $cb.Content = ('{0}  |  RAM: {1} MB  |  CPU acumulada: {2} s' -f $proc.ProcessName,$memoryMB,$cpuSeconds) }
            $cb.Tag = [PSCustomObject]@{ Id=$proc.Id; Name=$proc.ProcessName }
            $cb.Margin = New-Object System.Windows.Thickness 3,2,3,2
            $cb.Foreground = [System.Windows.Media.Brushes]::LightGray
            [void]$list.Children.Add($cb)
        } catch { }
    }
    if ($list.Children.Count -eq 0) {
        $placeholder = New-Object System.Windows.Controls.TextBlock
        $placeholder.Text = if ($script:Language -eq 'en') { 'No background applications detected in this session.' } else { 'No se detectaron aplicaciones con ventana en esta sesion.' }
        $placeholder.Margin = New-Object System.Windows.Thickness 4
        [void]$list.Children.Add($placeholder)
    }
    Write-Log ("Aplicaciones detectadas: " + $apps.Count + ". CPU se muestra como tiempo acumulado, no porcentaje instantaneo.") 'Gray'
}

function Stop-CWSelectedBackgroundApps {
    if ($script:CWVerifiedPlan -ne 'PRO') { return }
    $list = $script:GamingControls['AppsList']
    if (-not $list) { return }
    $selected = @($list.Children | Where-Object { $_ -is [System.Windows.Controls.CheckBox] -and $_.IsChecked -and $_.Tag })
    if ($selected.Count -eq 0) { Write-Log 'Selecciona las aplicaciones que quieres cerrar.' 'Yellow'; return }
    $names = ($selected | ForEach-Object { $_.Tag.Name }) -join ', '
    $answer = [System.Windows.MessageBox]::Show(
        ("Se intentara cerrar normalmente:" + [Environment]::NewLine + $names + [Environment]::NewLine + [Environment]::NewLine + 'Guarda tu trabajo. No se forzara el cierre de procesos.'),
        'CW-WinOptimizer - Gaming', 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    foreach ($item in $selected) {
        try {
            $proc = Get-Process -Id ([int]$item.Tag.Id) -ErrorAction Stop
            if ($proc.ProcessName -ne $item.Tag.Name) { continue }
            if ($proc.CloseMainWindow()) { Write-Log ("Solicitud de cierre enviada: " + $proc.ProcessName) 'Green' }
            else { Write-Log ("No se pudo cerrar normalmente: " + $proc.ProcessName + ". No se forzo.") 'Yellow' }
        } catch { Write-Log ("No se pudo cerrar " + $item.Tag.Name + ": " + $_.Exception.Message) 'Yellow' }
    }
    Refresh-CWBackgroundApps
}

function Export-CWSystemReport {
    try {
        $snapshot = Get-SystemSnapshot
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $destination = Join-Path ([Environment]::GetFolderPath('Desktop')) "CW-System-Report-$stamp.html"
        $rows = @($snapshot.TemperatureSensors | ForEach-Object {
            '<tr><td>' + [System.Net.WebUtility]::HtmlEncode([string]$_.Hardware) + '</td><td>' +
            [System.Net.WebUtility]::HtmlEncode([string]$_.Sensor) + '</td><td>' +
            [System.Net.WebUtility]::HtmlEncode([string]$_.Value) + '</td></tr>'
        }) -join "`n"
        $html = @"
<!doctype html><html><head><meta charset="utf-8"><title>CW-WinOptimizer System Report</title>
<style>body{font-family:Segoe UI,Arial;background:#111;color:#eee;margin:32px}h1,h2{color:#d4af37}table{border-collapse:collapse;width:100%}td,th{padding:9px;border:1px solid #555;text-align:left}th{background:#292929}</style></head><body>
<h1>CW-WinOptimizer - System Report</h1><p>Generated: $(Get-Date)</p>
<h2>System</h2><table><tr><th>Item</th><th>Value</th></tr>
<tr><td>CPU</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.CpuName))</td></tr>
<tr><td>CPU usage</td><td>$($snapshot.CpuLoad)%</td></tr><tr><td>CPU temperature</td><td>$($snapshot.CpuTemp) °C</td></tr>
<tr><td>GPU</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.GpuName))</td></tr><tr><td>GPU temperature</td><td>$($snapshot.GpuTemp) °C</td></tr>
<tr><td>RAM</td><td>$($snapshot.RamUsedGB) / $($snapshot.RamTotalGB) GB ($($snapshot.RamPercent)%)</td></tr>
<tr><td>Motherboard</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.Motherboard))</td></tr><tr><td>Windows</td><td>$([System.Net.WebUtility]::HtmlEncode([string]$snapshot.Windows))</td></tr></table>
<h2>Hardware sensors</h2><table><tr><th>Hardware</th><th>Sensor</th><th>Reading</th></tr>$rows</table></body></html>
"@
        Set-Content -LiteralPath $destination -Value $html -Encoding UTF8
        Write-Log "Informe exportado: $destination" 'Green'
        Start-Process $destination
    } catch { Write-Log "No se pudo exportar el informe: $($_.Exception.Message)" 'Red' }
}

function Get-CWVisualChildren {
    param([System.Windows.DependencyObject]$Parent)
    if ($null -eq $Parent) { return }
    try { $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($Parent) } catch { return }
    for ($i = 0; $i -lt $count; $i++) {
        $child = [System.Windows.Media.VisualTreeHelper]::GetChild($Parent, $i)
        $child
        Get-CWVisualChildren -Parent $child
    }
}

$script:CWSizeWorker=$null
function Format-CWProgramSize {
    param([double]$MB)
    $bytes=$MB*1MB
    if ($bytes -ge 1TB) { return ('{0:N2} TB' -f ($bytes/1TB)) }
    if ($bytes -ge 1GB) { return ('{0:N2} GB' -f ($bytes/1GB)) }
    if ($bytes -ge 1MB) { return ('{0:N2} MB' -f ($bytes/1MB)) }
    if ($bytes -ge 1KB) { return ('{0:N2} KB' -f ($bytes/1KB)) }
    return ('{0:N0} B' -f $bytes)
}
function Update-CWProgramsLanguage {
    if (-not $script:MainWindow) { return }
    $en=$script:Language -eq 'en'
    $search=$script:MainWindow.FindName('ProgramSearch')
    if (-not $search) { return }
    $search.ToolTip=if ($en) {'Search Program...'} else {'Buscar Programa...'}
    Update-CWPathPanel
    $sizeTitle=$script:MainWindow.FindName('CWSizeTitle')
    if ($sizeTitle) { $sizeTitle.Text=if ($en) {'SMART UNIVERSAL DETECTION ENGINE 1.0'} else {'MOTOR DE DETECCIÓN UNIVERSAL 1.0'} }
    $grid=$script:MainWindow.FindName('ProgramsGrid')
    $headers=if ($en) {@('Program','Version','Description','Publisher','Size','Origin','Date')} else {@('Programa','Version','Descripcion','Fabricante','Peso','Origen','Fecha')}
    for ($i=0; $i -lt $grid.Columns.Count -and $i -lt $headers.Count; $i++) { $grid.Columns[$i].Header=$headers[$i] }
    foreach ($row in @($script:InstalledPrograms)) {
        if (-not $row) { continue }
        $row.SizeOrigin=switch ($row.SizeOrigin) {
            {$_ -in @('Registro','Registry')} { if ($en) {'Registry'} else {'Registro'}; break }
            {$_ -in @('Estimado / Estimated','Estimado','Estimated')} { if ($en) {'Estimated'} else {'Estimado'}; break }
            default { if ($en) {'N/A'} else {'N/D'} }
        }
        if ($null -eq $row.SizeMB) { $row.SizeText=if ($en) {'N/A'} else {'N/D'} }
        $row.DateOrigin=switch ($row.DateOrigin) {
            {$_ -in @('Registro','Registry')} { if ($en) {'Registry'} else {'Registro'}; break }
            {$_ -in @('Estimada','Estimated')} { if ($en) {'Estimated'} else {'Estimada'}; break }
            default { if ($en) {'Unavailable'} else {'No disponible'} }
        }
        if ($row.DateSort -eq [datetime]::MinValue) { $row.Date=if ($en) {'N/A'} else {'N/D'} }
    }
    $grid.Items.Refresh()
    $script:MainWindow.FindName('CWSizeStatus').Text=if ($script:CWSizeWorker) {if ($en) {'Scanning...'} else {'Calculando...'}} else {if ($en) {'● READY'} else {'● LISTO'}}
    Update-CWSizeSummary
}
function Update-CWSizeSummary {
    $rows=@($script:InstalledPrograms)
    $known=@($rows | Where-Object { $null -ne $_.SizeMB })
    $sum=($known | Measure-Object -Property SizeMB -Sum).Sum
    $script:MainWindow.FindName('CWSizeSummary').Text=( $(if ($script:Language -eq 'en') {'Programs: {0}   |   Detected space: {1}   |   Unknown: {2}'} else {'Programas: {0}   |   Espacio detectado: {1}   |   Sin datos: {2}'}) -f $rows.Count,(Format-CWProgramSize $sum),($rows.Count-$known.Count))
}
function Update-CWPathPanel {
    if ($script:ProgramsGrid) { $script:ProgramsGrid.Tag=$script:Language }
    if (-not $script:MainWindow -or -not $script:ProgramsGrid) { return }
    $w=$script:MainWindow
    $panel=$w.FindName('CWPathPanel')
    if (-not $panel) { return }
    $row=$script:ProgramsGrid.SelectedItem
    $panel.Visibility='Collapsed'
    $en=$script:Language -eq 'en'
    $w.FindName('CWPathPick').Content=if ($en) {'Locate folder'} else {'Localizar carpeta'}
    $w.FindName('CWPathOpen').Content=if ($en) {'Open location'} else {'Abrir carpeta'}
    $w.FindName('CWPathCalc').Content=if ($en) {'Calculate size'} else {'Calcular tamaño'}
    $w.FindName('CWPathSave').Content=if ($en) {'Save location'} else {'Guardar ubicación'}
    $w.FindName('CWPathCopy').Content=if ($en) {'Copy path'} else {'Copiar ubicación'}
    if (-not $row -or $script:ProgramsGrid.SelectedItems.Count -ne 1) {
        $w.FindName('CWPathTitle').Text=if ($en) {'APPLICATION LOCATOR'} else {'LOCALIZADOR DE APLICACIONES'}
        $w.FindName('CWPathValue').Text=if ($en) {'Select one application to view its location.'} else {'Selecciona un programa para ver su ubicación.'}
        foreach ($name in @('CWPathPick','CWPathOpen','CWPathCalc','CWPathSave','CWPathCopy')) { $w.FindName($name).IsEnabled=$false }
        return
    }
    $w.FindName('CWPathPick').IsEnabled=$true
    $w.FindName('CWPathCopy').IsEnabled=[bool]$row.InstallLocation
    $w.FindName('CWPathTitle').Text=($(if ($en) {'APPLICATION LOCATOR'} else {'LOCALIZADOR DE APLICACIONES'})+' - '+$row.Name)
    $w.FindName('CWPathValue').Text=if ($row.InstallLocation) {$row.InstallLocation} elseif ($en) {'Unknown location'} else {'Ubicacion sin confirmar'}
    $w.FindName('CWPathPick').Content=if ($en) {'Locate folder'} else {'Localizar carpeta'}
    $w.FindName('CWPathOpen').Content=if ($en) {'Open location'} else {'Abrir ubicacion'}
    $w.FindName('CWPathCalc').Content=if ($en) {'Calculate size'} else {'Calcular tamaño'}
    $w.FindName('CWPathSave').Content=if ($en) {'Save location'} else {'Guardar ubicacion'}
    $valid=$row.InstallLocation -and (Test-Path -LiteralPath $row.InstallLocation -PathType Container)
    $w.FindName('CWPathOpen').IsEnabled=[bool]$valid
    $w.FindName('CWPathCalc').IsEnabled=[bool]($valid -and -not $script:CWSizeWorker)
    $w.FindName('CWPathSave').IsEnabled=[bool]$valid
}
function Show-CWApplicationLocator {
    $row=$script:ProgramsGrid.SelectedItem
    if (-not $row) { return }
    $en=$script:Language -eq 'en'
    $dlg=New-Object System.Windows.Window
    $dlg.Owner=$script:MainWindow
    $dlg.Title=if ($en) {'CW TECH | Application locator'} else {'CW TECH | Localizador de aplicaciones'}
    $dlg.Width=560; $dlg.SizeToContent='Height'; $dlg.MaxHeight=[System.Windows.SystemParameters]::WorkArea.Height
    $dlg.WindowStartupLocation='CenterOwner'; $dlg.ResizeMode='NoResize'
    $dlg.Background='#141414'; $dlg.Foreground='#EEEEEE'
    $stack=New-Object System.Windows.Controls.StackPanel
    $stack.Margin='20'
    $heading=New-Object System.Windows.Controls.TextBlock
    $heading.Text=$row.Name; $heading.FontSize=22; $heading.FontWeight='Bold'; $heading.Foreground='#D4AF37'; $heading.TextWrapping='Wrap'
    [void]$stack.Children.Add($heading)
    $info=New-Object System.Windows.Controls.TextBlock
    $info.Text=("{0}  |  {1}" -f $row.Publisher,$row.Version); $info.Margin='0,8,0,12'; $info.TextWrapping='Wrap'
    [void]$stack.Children.Add($info)
    $location=New-Object System.Windows.Controls.TextBlock
    $location.TextWrapping='Wrap'; $location.Margin='0,0,0,12'
    [void]$stack.Children.Add($location)
    $refresh={
        $location.Text=if ($row.InstallLocation) {$row.InstallLocation} elseif ($en) {'Unknown installation location'} else {'Ubicación de instalación sin confirmar'}
    }.GetNewClosure()
    & $refresh
    $actions=@(
        @{Label=if ($en) {'Open installation folder'} else {'Abrir carpeta de instalación'}; Name='CWPathOpen'},
        @{Label=if ($en) {'Locate folder manually'} else {'Localizar carpeta manualmente'}; Name='CWPathPick'},
        @{Label=if ($en) {'Copy location'} else {'Copiar ubicación'}; Name='CWPathCopy'},
        @{Label=if ($en) {'Calculate size'} else {'Calcular tamaño real'}; Name='CWPathCalc'},
        @{Label=if ($en) {'Save location'} else {'Guardar ubicación'}; Name='CWPathSave'}
    )
    foreach ($action in $actions) {
        $btn=New-Object System.Windows.Controls.Button
        $btn.Content=$action.Label; $btn.Tag=$action.Name; $btn.Margin='0,0,0,7'; $btn.Padding='10,8'; $btn.Background='#222222'; $btn.Foreground='#D4AF37'; $btn.BorderBrush='#80651D'
        $btn.Add_Click({
            param($b,$eventArgs)
            Update-CWPathPanel
            $target=$script:MainWindow.FindName([string]$b.Tag)
            if ($target -and $target.IsEnabled) { $target.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $refresh }
            else { [void][System.Windows.MessageBox]::Show($(if ($en) {'Location unavailable or scan in progress.'} else {'Ubicación no disponible o análisis en curso.'})) }
        }.GetNewClosure())
        [void]$stack.Children.Add($btn)
    }
    $scroll=New-Object System.Windows.Controls.ScrollViewer
    $scroll.VerticalScrollBarVisibility='Auto'; $scroll.Content=$stack; $dlg.Content=$scroll
    [void]$dlg.ShowDialog()
}
function Start-CWSizeScan {
    param($OnlyRow)

    if ($script:CWSizeWorker) { return }
    $pending=if ($OnlyRow) {@($OnlyRow)} else {@($script:InstalledPrograms | Where-Object { $null -eq $_.SizeMB -or $_.DateSort -eq [datetime]::MinValue -or -not $_.InstallLocation -or -not (Test-Path -LiteralPath $_.InstallLocation -PathType Container -ErrorAction SilentlyContinue) })}
    if (-not $pending.Count) { return }
    $script:MainWindow.FindName('BtnScanPrograms').IsEnabled=$false
    $script:MainWindow.FindName('CWSizeStatus').Text=if ($script:Language -eq 'en') {'Scanning...'} else {'Calculando...'}
    $script:CWSizeWorker=[powershell]::Create()
    [void]$script:CWSizeWorker.AddScript({
        param($rows)
        $seen=@{}
        foreach($row in $rows) {
            try {
                $candidates=@()
                if ($row.InstallLocation) { $candidates += $row.InstallLocation }
                foreach ($raw in @($row.DisplayIcon,$row.Uninstall)) {
                    if (-not $raw) { continue }
                    $raw=[Environment]::ExpandEnvironmentVariables($raw)
                    if ($raw -match '^\s*"([^"]+\.exe)"' -or $raw -match '^\s*([A-Za-z]:\\.*?\.exe)(?:\s|,|$)') {
                        $exe=$Matches[1]
                        if ((Test-Path -LiteralPath $exe -PathType Leaf) -and $exe -notmatch '(?i)\\(msiexec|rundll32|cmd|powershell|Update)\.exe$') {
                            $candidates += [IO.Path]::GetDirectoryName($exe)
                        }
                    }
                }
                if ($row.Name -eq 'Steam') {
                    foreach ($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam')) {
                        $steam=Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
                        if ($steam.SteamPath) { $candidates += $steam.SteamPath.Replace('/','\') }
                        if ($steam.InstallPath) { $candidates += $steam.InstallPath }
                    }
                }
                if ($row.Name -match '^Spotify') { $candidates += (Join-Path $env:APPDATA 'Spotify') }
                if ($row.Name -match '^CapCut') { $candidates += (Join-Path $env:LOCALAPPDATA 'CapCut\Apps') }
                # Universal exact-name fallback.
                $safeName=([string]$row.Name).Trim()
                if ($safeName -and $safeName.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -lt 0 -and $safeName -notin @('.','..')) {
                    $roots=@($env:ProgramFiles,[Environment]::GetEnvironmentVariable('ProgramFiles(x86)'),$env:ProgramW6432,$env:LOCALAPPDATA,$env:APPDATA)
                    if ($env:LOCALAPPDATA) { $roots += (Join-Path $env:LOCALAPPDATA 'Programs') }
                    foreach ($drive in @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
                        if ($drive.Root.Length -eq 3 -and $drive.Root[1] -eq ':') {
                            foreach ($folder in @('Program Files','Program Files (x86)','Programs','Apps')) { $roots += (Join-Path $drive.Root $folder) }
                        }
                    }
                    foreach ($root in @($roots | Where-Object { $_ } | Select-Object -Unique)) {
                        $candidate=Join-Path $root $safeName
                        if (Test-Path -LiteralPath $candidate -PathType Container -ErrorAction SilentlyContinue) { $candidates += $candidate }
                    }
                }
                $p=$null
                foreach ($candidate in $candidates) {
                    try {
                        $q=[IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($candidate.Trim('"'))).TrimEnd('\')
                        if ($q -notmatch '^[A-Za-z]:\\.+') { continue }
                        if ($q -match '(?i)\\Windows(\\|$)|\\(Users|ProgramData|Program Files( \(x86\))?|Common Files|AppData|Local|Roaming|LocalLow|Programs|Packages|Temp|Downloads|Desktop|Documents|System32|Installer)$') { continue }
                        $parent=[IO.Directory]::GetParent($q)
                        if (-not $parent -or -not $parent.Parent) { continue }
                        if ($q -match '(?i)\\Users\\[^\\]+$') { continue }
                        $dir=Get-Item -LiteralPath $q -ErrorAction Stop
                        if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
                        $overlap=$false
                        foreach ($prior in $seen.Keys) { if ($q -eq $prior -or $q.StartsWith($prior+'\',[StringComparison]::OrdinalIgnoreCase) -or $prior.StartsWith($q+'\',[StringComparison]::OrdinalIgnoreCase)) { $overlap=$true; break } }
                        if ($row.Name -eq 'Steam' -and -not (Test-Path -LiteralPath (Join-Path $q 'steam.exe') -PathType Leaf)) { continue }
                        $p=$q; break
                    } catch {}
                }
                if (-not $p) { continue }
                [pscustomobject]@{Key=$row.RegistryPath; DetectedPath=$p; MB=$null}
                if ($row.DateSort -eq [datetime]::MinValue) {
                    $created=(Get-Item -LiteralPath $p -ErrorAction Stop).CreationTime
                    if ($created.Year -ge 1995 -and $created -le [datetime]::Now) { [pscustomobject]@{Key=$row.RegistryPath; DateEstimate=$created; MB=$null} }
                }
                if ($null -ne $row.SizeMB -or $overlap) { continue }
                $stack=[Collections.Generic.Stack[string]]::new(); $stack.Push($p)
                $bytes=0L; $count=0; $deadline=[datetime]::UtcNow.AddSeconds(12)
                while($stack.Count) {
                    $folder=$stack.Pop()
                    foreach($item in Get-ChildItem -LiteralPath $folder -Force -ErrorAction Stop) {
                        $count++
                        if ([datetime]::UtcNow -gt $deadline -or $count -gt 500000) { throw 'Scan limit' }
                        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                        if ($row.Name -eq 'Steam' -and $item.PSIsContainer -and $item.Name -in @('steamapps','userdata')) { continue }
                        if ($item.PSIsContainer) { $stack.Push($item.FullName) } else { $bytes += $item.Length }
                    }
                }
                $seen[$p]=$true
                [pscustomobject]@{Key=$row.RegistryPath; MB=($bytes/1MB)}
            } catch {}
        }
    }).AddArgument($pending)
    $script:CWSizeAsync=$script:CWSizeWorker.BeginInvoke()
    $script:CWSizeTimer=[Windows.Threading.DispatcherTimer]::new()
    $script:CWSizeTimer.Interval=[timespan]::FromMilliseconds(500)
    $script:CWSizeTimer.Add_Tick({
        if (-not $script:CWSizeAsync.IsCompleted) { return }
        $script:CWSizeTimer.Stop()
        try {
            foreach($result in $script:CWSizeWorker.EndInvoke($script:CWSizeAsync)) {
                $row=$script:InstalledPrograms | Where-Object RegistryPath -eq $result.Key | Select-Object -First 1
                if ($row) {
                    if ($result.DetectedPath -and (-not $row.InstallLocation -or -not (Test-Path -LiteralPath $row.InstallLocation -PathType Container -ErrorAction SilentlyContinue))) { $row.InstallLocation=$result.DetectedPath }
                    if ($result.DateEstimate -and $row.DateSort -eq [datetime]::MinValue) {
                        $row.DateSort=$result.DateEstimate
                        $row.Date=$result.DateEstimate.ToString('dd/MM/yyyy',[Globalization.CultureInfo]::InvariantCulture)
                        $row.DateOrigin='Estimada'
                    }
                    if ($null -eq $result.MB) { continue }
                    $row.SizeMB=$result.MB
                    $row.SizeText=Format-CWProgramSize $result.MB
                    $row.SizeOrigin='Estimado / Estimated'
                    $row.SizeColor=if($result.MB -lt 100){'#22C55E'}elseif($result.MB -lt 500){'#84CC16'}elseif($result.MB -lt 1000){'#EAB308'}else{'#EF4444'}
                }
            }
            $script:ProgramsGrid.Items.Refresh()
            Update-CWSizeSummary
        } finally {
            $script:CWSizeWorker.Dispose(); $script:CWSizeWorker=$null
            $script:MainWindow.FindName('BtnScanPrograms').IsEnabled=$true
            Update-CWProgramsLanguage
        }
    })
    $script:CWSizeTimer.Start()
}

function Set-CWProgramsPalette {
    param($Window,[bool]$Dark)
    $grid = $Window.FindName('ProgramsGrid')
    if (-not $grid) { return }
    $bc = [Windows.Media.BrushConverter]::new()
    $bg = $bc.ConvertFromString($(if ($Dark) {'#191919'} else {'#FFFFFF'}))
    $alt = $bc.ConvertFromString($(if ($Dark) {'#222222'} else {'#F1F1F1'}))
    $fg = $bc.ConvertFromString($(if ($Dark) {'#EEEEEE'} else {'#222222'}))
    $head = $bc.ConvertFromString($(if ($Dark) {'#292929'} else {'#E9E9E9'}))
    $gold = $bc.ConvertFromString($(if ($Dark) {'#D4AF37'} else {'#705600'}))
    $line = $bc.ConvertFromString($(if ($Dark) {'#393939'} else {'#CCCCCC'}))
    $grid.Background=$bg; $grid.RowBackground=$bg; $grid.AlternatingRowBackground=$alt
    $grid.Foreground=$fg; $grid.BorderBrush=$line; $grid.HorizontalGridLinesBrush=$line
    $grid.Resources[[System.Windows.SystemColors]::ControlBrushKey]=$head
    $grid.Resources[[System.Windows.SystemColors]::WindowBrushKey]=$bg
    $grid.Resources[[System.Windows.SystemColors]::ControlTextBrushKey]=$fg
    $grid.Resources[[System.Windows.SystemColors]::HighlightBrushKey]=$bc.ConvertFromString($(if ($Dark) {'#594723'} else {'#E5D5A0'}))
    $grid.Resources[[System.Windows.SystemColors]::HighlightTextBrushKey]=$fg
    $header = [System.Windows.Style]::new([System.Windows.Controls.Primitives.DataGridColumnHeader])
    $header.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::BackgroundProperty,$head))
    $header.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::ForegroundProperty,$gold))
    $header.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::PaddingProperty,[Windows.Thickness]::new(8,6,8,6)))
    $grid.ColumnHeaderStyle=$header
    foreach ($name in @('ProgramSearch','BtnScanPrograms','BtnOpenInstalledApps','BtnProgramHistory')) {
        $c=$Window.FindName($name)
        if ($c) { $c.Background=$alt; $c.Foreground=if ($name -eq 'ProgramSearch') {$fg} else {$gold}; $c.BorderBrush=$line }
    }
}

function Set-CWTheme {
    param([System.Windows.Window]$Window, [bool]$Dark)
    if ($null -eq $Window) { return }

    $script:IsDarkTheme = $Dark
    # Restore original local brush values, including unset values inherited from styles.
    if ($Dark) {
        foreach ($entry in @($script:CWThemeOriginals)) {
            if ($null -eq $entry) { continue }
            if ($entry.Value -eq [System.Windows.DependencyProperty]::UnsetValue) {
                $entry.Control.ClearValue($entry.Property)
            } else {
                $entry.Control.SetValue($entry.Property, $entry.Value)
            }
        }
        $script:CWThemeOriginals = @()
        $themeButton = $Window.FindName('BtnThemeToggle')
        if ($themeButton) { $themeButton.Content = [string][char]0x263E }
        Set-CWProgramsPalette $Window $Dark
        return
    }
    if (@($script:CWThemeOriginals).Count -gt 0) { return }
    $script:CWThemeOriginals = @()
    foreach ($element in @($Window) + @(Get-CWVisualChildren -Parent $Window)) {
        if ($element -isnot [System.Windows.FrameworkElement] -or $element.TemplatedParent) { continue }
        foreach ($property in @(
            $(if ($element -is [System.Windows.Controls.Control]) { [System.Windows.Controls.Control]::ForegroundProperty; [System.Windows.Controls.Control]::BackgroundProperty; [System.Windows.Controls.Control]::BorderBrushProperty })
            $(if ($element -is [System.Windows.Controls.TextBlock]) { [System.Windows.Controls.TextBlock]::ForegroundProperty })
            $(if ($element -is [System.Windows.Controls.Border]) { [System.Windows.Controls.Border]::BackgroundProperty; [System.Windows.Controls.Border]::BorderBrushProperty })
            $(if ($element -is [System.Windows.Controls.Panel]) { [System.Windows.Controls.Panel]::BackgroundProperty })
        )) {
            if ($null -eq $property) { continue }
            $script:CWThemeOriginals += [PSCustomObject]@{ Control = $element; Property = $property; Value = $element.ReadLocalValue($property) }
        }
    }
    $brushConverter = New-Object System.Windows.Media.BrushConverter
    $bg         = if ($Dark) { '#101010' } else { '#F1F1F1' }
    $surface    = if ($Dark) { '#202020' } else { '#FFFFFF' }
    $surfaceAlt = if ($Dark) { '#181818' } else { '#E7E7E7' }
    $fg         = if ($Dark) { '#F2F2F2' } else { '#171717' }
    $muted      = if ($Dark) { '#BDBDBD' } else { '#555555' }
    $gold       = if ($Dark) { '#D4AF37' } else { '#795B0B' }
    $goldBorder = if ($Dark) { '#80651D' } else { '#A8872B' }
    $inputBg    = if ($Dark) { '#121212' } else { '#FFFFFF' }
    $itemBg     = if ($Dark) { '#242424' } else { '#E5E5E5' }

    $Window.Background = $brushConverter.ConvertFromString($bg)

    # Las banderas son imagenes vectoriales con colores propios: excluir
    # tanto sus botones como los Canvas internos para que el tema no los pinte.
    $flagButtons = @($Window.FindName('BtnLanguageToggle')) | Where-Object { $null -ne $_ }
    $flagCanvases = @($flagButtons | ForEach-Object {
        if ($_.Content -is [System.Windows.Controls.Canvas]) { $_.Content }
    })
    # Excluir el Canvas Y todos sus elementos internos (rectangulos/poligonos).
    # Si solo se excluye el Canvas, el tema claro puede reemplazar su fondo azul/rojo.
    $flagVisuals = @()
    foreach ($flagCanvas in $flagCanvases) {
        $flagVisuals += $flagCanvas
        $flagVisuals += @(Get-CWVisualChildren -Parent $flagCanvas)
    }

    # Reaplica los colores desde una paleta fija. No consulta el color anterior:
    # así los cambios repetidos entre temas no acumulan colores incorrectos.
    foreach ($control in @(Get-CWVisualChildren -Parent $Window)) {
        if ($null -eq $control -or $control.TemplatedParent) { continue }
        if (@($flagButtons | Where-Object { [object]::ReferenceEquals($_, $control) }).Count -gt 0) { continue }
        if (@($flagVisuals | Where-Object { [object]::ReferenceEquals($_, $control) }).Count -gt 0) { continue }

        if ($control.Name -eq 'ProgramsGrid') {
            $control.Background = $brushConverter.ConvertFromString($(if ($Dark) {'#191919'} else {'#FFFFFF'}))
            $control.RowBackground = $control.Background
            $control.AlternatingRowBackground = $brushConverter.ConvertFromString($(if ($Dark) {'#222222'} else {'#F1F1F1'}))
            $control.Foreground = $brushConverter.ConvertFromString($fg)
            $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#393939'} else {'#CCCCCC'}))
            $control.HorizontalGridLinesBrush = $control.BorderBrush
            $headerStyle = New-Object System.Windows.Style ([System.Windows.Controls.Primitives.DataGridColumnHeader])
            $headerStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::BackgroundProperty,$brushConverter.ConvertFromString($(if ($Dark) {'#292929'} else {'#E9E9E9'}))))
            $headerStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::ForegroundProperty,$brushConverter.ConvertFromString($(if ($Dark) {'#D4AF37'} else {'#705600'}))))
            $headerStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::PaddingProperty,[Windows.Thickness]::new(8,6,8,6)))
            $control.ColumnHeaderStyle = $headerStyle
            continue
        }
        if ($control.Name -in @('ProgramSearch','BtnScanPrograms','BtnOpenInstalledApps','BtnProgramHistory')) {
            $control.Background = $brushConverter.ConvertFromString($(if ($Dark) {'#222222'} else {'#FFFFFF'}))
            $control.Foreground = $brushConverter.ConvertFromString($(if ($Dark -and $control.Name -ne 'ProgramSearch') {'#D4AF37'} else {$fg}))
            $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#80651D'} else {'#AAAAAA'}))
            continue
        }
        if ($control -is [System.Windows.Controls.TextBlock]) {
            $control.Foreground = $brushConverter.ConvertFromString($fg)
        }
        elseif ($control -is [System.Windows.Controls.Control]) {
            $control.Foreground = $brushConverter.ConvertFromString($fg)

            if ($control -is [System.Windows.Controls.TextBox] -or
                $control -is [System.Windows.Controls.ComboBox] -or
                $control -is [System.Windows.Controls.ListBox] -or
                $control -is [System.Windows.Controls.ListView] -or
                $control -is [System.Windows.Controls.DataGrid]) {
                $control.Background = $brushConverter.ConvertFromString($inputBg)
                $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
            }
            elseif ($control -is [System.Windows.Controls.TabControl]) {
                $control.Background = $brushConverter.ConvertFromString($surfaceAlt)
                $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
            }
            elseif ($control -is [System.Windows.Controls.TabItem] -or
                    $control -is [System.Windows.Controls.ListBoxItem] -or
                    $control -is [System.Windows.Controls.ComboBoxItem] -or
                    $control -is [System.Windows.Controls.DataGridRow]) {
                $control.Background = $brushConverter.ConvertFromString($itemBg)
            }
            elseif ($control -is [System.Windows.Controls.Button]) {
                if ($control.Name -eq 'BtnThemeToggle') {
                    $control.Content = if ($Dark) { '☾' } else { '☀' }
                    $control.Background = $brushConverter.ConvertFromString($itemBg)
                    $control.Foreground = $brushConverter.ConvertFromString($gold)
                }
                else {
                    $control.Background = $brushConverter.ConvertFromString($surface)
                }
                $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
            }
            elseif ($control -is [System.Windows.Controls.CheckBox] -or
                    $control -is [System.Windows.Controls.RadioButton] -or
                    $control -is [System.Windows.Controls.GroupBox] -or
                    $control -is [System.Windows.Controls.Expander] -or
                    $control -is [System.Windows.Controls.Label]) {
                $control.Foreground = $brushConverter.ConvertFromString($fg)
            }
            elseif ($control -is [System.Windows.Controls.ProgressBar]) {
                $control.Background = $brushConverter.ConvertFromString($(if ($Dark) { '#444444' } else { '#D0D0D0' }))
            }
        }
        elseif ($control -is [System.Windows.Controls.Border]) {
            if ($control.Tag -eq 'CWDebloatRow') {
                $control.Background = [Windows.Media.Brushes]::Transparent
                $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#383838'} else {'#DDDDDD'}))
                continue
            }
            if ($control.Tag -eq 'CWDebloatCard') {
                $control.Background = $brushConverter.ConvertFromString($(if ($Dark) { '#1C1C1C' } else { '#FFFFFF' }))
                $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#383838'} else {'#DDDDDD'}))
                continue
            }
            $control.Background = $brushConverter.ConvertFromString($surface)
            $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
        }
        elseif ($control -is [System.Windows.Controls.Panel]) {
            $control.Background = $brushConverter.ConvertFromString($surfaceAlt)
        }
    }

    # La caja de registro mantiene contraste propio en ambos temas.
    $logBox = $Window.FindName('LogBox')
    if ($logBox -is [System.Windows.Controls.TextBox]) {
        $logBox.Background = $brushConverter.ConvertFromString($inputBg)
        $logBox.Foreground = $brushConverter.ConvertFromString($(if ($Dark) { '#9FE8FF' } else { '#174A5B' }))
        $logBox.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
    }

    $themeButton = $Window.FindName('BtnThemeToggle')
    if ($themeButton) {
        $themeButton.Content = if ($Dark) { '☾' } else { '☀' }
        $themeButton.Background = $brushConverter.ConvertFromString($itemBg)
        $themeButton.Foreground = $brushConverter.ConvertFromString($gold)
        $themeButton.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
    }
}

# -----------------------------------------------------------------------------
# 5. GUI (WPF)
# -----------------------------------------------------------------------------

function Export-CWAppSettings {
    try {
        $dialog = New-Object Microsoft.Win32.SaveFileDialog
        $dialog.Title = 'Exportar configuracion CW-WinOptimizer'
        $dialog.Filter = 'Archivo JSON (*.json)|*.json'
        $dialog.FileName = 'CW-WinOptimizer-config.json'
        if ($dialog.ShowDialog() -ne $true) { return }
        $selected = @()
        foreach ($entry in $script:CheckBoxes.GetEnumerator()) {
            if ($entry.Value.IsChecked -eq $true) { $selected += [string]$entry.Key }
        }
        $payload = [ordered]@{
            App = 'CW-WinOptimizer'
            SchemaVersion = 1
            ExportedAt = (Get-Date).ToString('o')
            Settings = [ordered]@{
                Language = [string]$script:Language
                DarkTheme = [bool]$script:IsDarkTheme
                SelectedTweaks = @($selected)
            }
        }
        $json = $payload | ConvertTo-Json -Depth 6
        Set-Content -LiteralPath $dialog.FileName -Value $json -Encoding UTF8
        [System.Windows.MessageBox]::Show('Configuracion exportada correctamente.','CW-WinOptimizer','OK','Information') | Out-Null
        Write-Log "Configuracion exportada: $($dialog.FileName)" 'Green'
    } catch {
        Write-Log "Error exportando configuracion: $($_.Exception.Message)" 'Red'
        [System.Windows.MessageBox]::Show($_.Exception.Message,'Error de exportacion','OK','Error') | Out-Null
    }
}

function Import-CWAppSettings {
    try {
        $dialog = New-Object Microsoft.Win32.OpenFileDialog
        $dialog.Title = 'Importar configuracion CW-WinOptimizer'
        $dialog.Filter = 'Archivo JSON (*.json)|*.json'
        $dialog.Multiselect = $false
        if ($dialog.ShowDialog() -ne $true) { return }
        $raw = Get-Content -LiteralPath $dialog.FileName -Raw -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($raw) -or $raw.Length -gt 1MB) { throw 'Archivo vacio o demasiado grande.' }
        $data = $raw | ConvertFrom-Json -ErrorAction Stop
        if ($data.App -ne 'CW-WinOptimizer' -or [int]$data.SchemaVersion -ne 1 -or
            $null -eq $data.Settings -or $null -eq $data.Settings.SelectedTweaks -or
            $data.Settings.Language -notin @('es','en') -or
            $data.Settings.DarkTheme -isnot [bool]) {
            throw 'El archivo JSON no es valido o no corresponde a CW-WinOptimizer.'
        }
        # Solo restaura preferencias visuales y casillas. No ejecuta acciones Apply.
        foreach ($cb in $script:CheckBoxes.Values) { $cb.IsChecked = $false }
        foreach ($id in @($data.Settings.SelectedTweaks)) {
            $key = [string]$id
            if ($script:CheckBoxes.ContainsKey($key)) { $script:CheckBoxes[$key].IsChecked = $true }
        }
        Set-CWTheme -Window $script:MainWindow -Dark ([bool]$data.Settings.DarkTheme)
        Set-CWLanguage -Language ([string]$data.Settings.Language)
        Update-CWClock
        [System.Windows.MessageBox]::Show('Configuracion importada. Revisa las casillas antes de aplicar cambios.','CW-WinOptimizer','OK','Information') | Out-Null
        Write-Log "Configuracion importada: $($dialog.FileName). No se aplicaron tweaks automaticamente." 'Green'
    } catch {
        Write-Log "Error importando configuracion: $($_.Exception.Message)" 'Red'
        [System.Windows.MessageBox]::Show($_.Exception.Message,'Error de importacion','OK','Error') | Out-Null
    }
}

function Build-GUI {
    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="CW WinUtil-Optimizer v$($script:Version) - Windows 11"
        Height="850" Width="1180" MinHeight="540" MinWidth="1000" WindowState="Maximized" WindowStartupLocation="CenterScreen"
        Background="#101010">
  <Grid Margin="10">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="120"/>
    </Grid.RowDefinitions>

    <Grid Grid.Row="0" Margin="0,0,0,8">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <StackPanel Grid.Column="0" Orientation="Horizontal">
        <Image x:Name="LogoImage" Width="46" Height="46" Margin="0,0,12,0" Stretch="Uniform">
          <Image.Clip><EllipseGeometry Center="23,23" RadiusX="22" RadiusY="22"/></Image.Clip>
        </Image>
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="CW WinUtil-Optimizer" FontSize="22" FontWeight="Bold" Foreground="#D4AF37"/>
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="v$($script:Version)  |  Gaming + Windows" FontSize="12" Foreground="#C8C8C8"/>
            <Button x:Name="CWAccountButton" Content="Mi cuenta / Account" Margin="6,0,0,0" Padding="5,1" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
            <Border x:Name="CWLicenseBadge" Background="#D4AF37" BorderBrush="#F4D77A" BorderThickness="1" CornerRadius="4" Padding="8,1" Margin="8,0,0,0" VerticalAlignment="Center">
              <TextBlock x:Name="CWLicenseBadgeText" Text="$($script:CWVerifiedPlan)" Foreground="#151515" FontSize="11" FontWeight="Bold"/>
            </Border>
          </StackPanel>
          <StackPanel Orientation="Horizontal" Margin="0,4,0,0">
            <Ellipse x:Name="ActivityLed" Width="11" Height="11" Fill="#22C55E" VerticalAlignment="Center" Margin="0,0,0,0" ToolTip="Todo funciona correctamente / Everything is working correctly">
              <Ellipse.Effect><DropShadowEffect Color="#22C55E" BlurRadius="10" ShadowDepth="0" Opacity="0.8"/></Ellipse.Effect>
            </Ellipse>
            <TextBlock x:Name="ActivityStatus" Text="Todo funciona correctamente" Foreground="#22C55E" FontSize="12" FontWeight="SemiBold" VerticalAlignment="Center" Margin="6,0,0,0"/> 

          </StackPanel>

        </StackPanel>
      </StackPanel>
                <Border x:Name="CWMusicPanel" Visibility="Collapsed" Grid.Column="1" VerticalAlignment="Center" Background="#151515" BorderBrush="#80651D" BorderThickness="1" CornerRadius="6" Padding="4" Margin="6,0" HorizontalAlignment="Center">
            <Border.Resources>
              <Style x:Key="MusicControlStyle" TargetType="Button">
                <Setter Property="Foreground" Value="#D4AF37"/>
                <Setter Property="Background" Value="#252525"/>
                <Setter Property="BorderBrush" Value="#80651D"/>
                <Setter Property="BorderThickness" Value="1"/>
                <Setter Property="FontSize" Value="11"/>
                <Setter Property="Height" Value="26"/>
                <Setter Property="Template">
                  <Setter.Value><ControlTemplate TargetType="Button">
                    <Border x:Name="MusicButtonBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="5,2">
                      <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="MusicButtonBorder" Property="Background" Value="#40351C"/></Trigger>
                      <Trigger Property="IsPressed" Value="True"><Setter TargetName="MusicButtonBorder" Property="Background" Value="#594723"/></Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate></Setter.Value>
                </Setter>
              </Style>
            </Border.Resources>
            <StackPanel Orientation="Horizontal">
              <TextBlock x:Name="MusicTitle" Visibility="Collapsed" Text="Music"/>
              <Button x:Name="MusicPrev" Style="{StaticResource MusicControlStyle}" Content="&#x23EE;" Width="32" ToolTip="Anterior / Previous"/>
              <Button x:Name="MusicPlay" Style="{StaticResource MusicControlStyle}" Content="Play" Width="44" Margin="3,0" ToolTip="Play / Pause"/>
              <Button x:Name="MusicNext" Style="{StaticResource MusicControlStyle}" Content="&#x23ED;" Width="32" ToolTip="Siguiente / Next"/>
              <Button x:Name="MusicMute" Style="{StaticResource MusicControlStyle}" Content="Mute" Width="48" Margin="3,0"/>
              <Button x:Name="MusicOpen" Style="{StaticResource MusicControlStyle}" Content="&#9835;" Width="32" ToolTip="Pistas y volumen / Tracks and volume"/>
              <Popup x:Name="MusicPopup" Placement="Bottom" PlacementTarget="{Binding ElementName=MusicOpen}" StaysOpen="False" AllowsTransparency="True">
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" Padding="10" CornerRadius="6">
                  <StackPanel Width="210">
                    <TextBlock Text="{Binding Text, ElementName=MusicTitle}" Foreground="#D4AF37" Margin="0,0,0,8"/>
                    <Button x:Name="MusicTracks" Content="Elegir pista / Choose track" Margin="0,0,0,8"/>
                    <Slider x:Name="MusicVolume" Minimum="0" Maximum="100" Value="20"/>
                    <TextBlock x:Name="MusicPercent" Text="20%" Foreground="#D4AF37"/>
                  </StackPanel>
                </Border>
              </Popup>
            </StackPanel>
          </Border>
      <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Right">
        <TextBlock Text="CAMBIAR IDIOMA / SWITCH LANGUAGE&#10;Pulsa la bandera / Click the flag" TextAlignment="Right" VerticalAlignment="Center" FontSize="10" FontWeight="SemiBold" Foreground="#C8C8C8" Margin="0,0,9,0"/>
        <StackPanel x:Name="ClockPanel" VerticalAlignment="Center" HorizontalAlignment="Center" Margin="0,0,12,0">
          <TextBlock x:Name="ClockText" Text="00:00:00" FontSize="19" FontWeight="Bold" TextAlignment="Center" Foreground="#D4AF37"/>
          <TextBlock x:Name="DateText" Text="sábado, 12 diciembre 2026" FontSize="10" TextAlignment="Center" Foreground="#C8C8C8"/>
        </StackPanel>
        <Button x:Name="BtnLanguageToggle" Content="🇪🇸" ToolTip="CAMBIAR IDIOMA / SWITCH LANGUAGE - Pulsa esta bandera para cambiar entre Español e English / Click this flag to switch between Spanish and English." Width="58" Height="40" FontSize="22" FontWeight="Bold" Margin="0,2,4,2" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
        <Button x:Name="BtnCheckUpdates" Content="&#x21BB;" ToolTip="Buscar actualizaciones / Check for updates" AutomationProperties.Name="Buscar actualizaciones / Check for updates" Width="44" Height="40" FontSize="22" Margin="4,2,2,2" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
        <Button x:Name="BtnOptimized" Content="⚡" ToolTip="Modo optimizado" Width="44" Height="40" FontSize="22" Margin="8,2,2,2" Foreground="#D4AF37" BorderBrush="#80651D"/>
        <Button x:Name="BtnThemeToggle" Content="☾" ToolTip="Cambiar tema claro / oscuro" Width="44" Height="40" FontSize="22" Margin="8,2,2,2" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
      </StackPanel>
    </Grid>

    <Grid Grid.Row="1">
      <TabControl x:Name="MainTabs" TabStripPlacement="Left" Background="#1C1C1C" BorderBrush="#80651D">
        <TabControl.Resources>
          <Style TargetType="{x:Type TabItem}">
            <Setter Property="Width" Value="158"/>
            <Setter Property="MinHeight" Value="48"/>
            <Setter Property="Padding" Value="12,10"/>
            <Setter Property="Margin" Value="3"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Foreground" Value="#EAEAEA"/>
            <Setter Property="Background" Value="#242424"/>
            <Setter Property="BorderBrush" Value="#80651D"/>
            <Setter Property="Template">
              <Setter.Value>
                <ControlTemplate TargetType="{x:Type TabItem}">
                  <Grid>
                    <Border x:Name="TabBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                      <Grid><StackPanel Orientation="Horizontal" Margin="0,0,16,0"><TextBlock x:Name="CWTabIcon" FontFamily="Segoe MDL2 Assets" Text="{TemplateBinding Tag}" Foreground="{TemplateBinding Foreground}" Margin="0,0,9,0" VerticalAlignment="Center"/><ContentPresenter ContentSource="Header" VerticalAlignment="Center"><ContentPresenter.Style><Style TargetType="ContentPresenter"><Style.Triggers><DataTrigger Binding="{Binding Header, RelativeSource={RelativeSource TemplatedParent}}" Value="Gestor de Apps"><Setter Property="ToolTip"><Setter.Value><ToolTip Background="#222222" Foreground="#D4AF37" BorderBrush="#D4AF37" BorderThickness="1" Padding="10,6">Gestión de aplicaciones</ToolTip></Setter.Value></Setter></DataTrigger><DataTrigger Binding="{Binding Header, RelativeSource={RelativeSource TemplatedParent}}" Value="App Manager"><Setter Property="ToolTip"><Setter.Value><ToolTip Background="#222222" Foreground="#D4AF37" BorderBrush="#D4AF37" BorderThickness="1" Padding="10,6">Application Management</ToolTip></Setter.Value></Setter></DataTrigger></Style.Triggers></Style></ContentPresenter.Style></ContentPresenter></StackPanel><TextBlock x:Name="CWRightLock" FontFamily="Segoe MDL2 Assets" Text="&#xE72E;" Foreground="#D4AF37" HorizontalAlignment="Right" VerticalAlignment="Center" Visibility="Collapsed" IsHitTestVisible="False"/></Grid>
                    </Border>
                    <Border x:Name="TabLed" Width="3" HorizontalAlignment="Left" Margin="1,7,0,7" CornerRadius="2" Background="#FFDA65" Visibility="Collapsed" IsHitTestVisible="False">
                      <Border.Effect><DropShadowEffect Color="#FFD54A" BlurRadius="8" ShadowDepth="0" Opacity="0.8"/></Border.Effect>
                    </Border>
                    <Border x:Name="TabGlow" BorderThickness="1" BorderBrush="#EAC34D" CornerRadius="6" Visibility="Collapsed" IsHitTestVisible="False">
                      <Border.Effect><DropShadowEffect Color="#D4AF37" BlurRadius="7" ShadowDepth="0" Opacity="0.55"/></Border.Effect>
                    </Border>
                  </Grid>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsSelected" Value="True">
                      <Setter TargetName="TabBorder" Property="Background" Value="#3B3119"/>
                      <Setter TargetName="TabBorder" Property="BorderBrush" Value="#D4AF37"/>
                      <Setter TargetName="TabLed" Property="Visibility" Value="Visible"/>
                      <Setter Property="Foreground" Value="White"/>
                    </Trigger>
                    <Trigger SourceName="TabBorder" Property="IsMouseOver" Value="True">
                      <Setter TargetName="TabBorder" Property="Background" Value="#39301C"/>
                      <Setter TargetName="TabBorder" Property="BorderBrush" Value="#EAC34D"/>
                      <Setter TargetName="TabLed" Property="Visibility" Value="Visible"/>
                      <Setter TargetName="TabGlow" Property="Visibility" Value="Visible"/>
                      <Setter Property="Foreground" Value="#FFE49B"/>
                    </Trigger>
                    <Trigger Property="ToolTip" Value="PRO">
                      <Setter TargetName="CWRightLock" Property="Visibility" Value="Visible"/>
                    </Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Setter.Value>
            </Setter>
          </Style>
        </TabControl.Resources>
        <TabItem Header="INICIO" Tag="&#xE80F;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="14">
              <DockPanel Margin="0,0,0,12"><Button x:Name="BtnCopySystemInfo" DockPanel.Dock="Right" Content="COPIAR INFORMACION DEL SISTEMA" Padding="12,6" Foreground="#D4AF37" Background="#292416" BorderBrush="#80651D"/><TextBlock Text="PANEL DEL SISTEMA" Foreground="#D4AF37" FontSize="20" FontWeight="Bold" VerticalAlignment="Center"/></DockPanel>
              <UniformGrid Columns="2" Rows="2" Margin="0,0,0,10">
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="PROCESADOR" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="CpuName" Text="Leyendo..." Foreground="White" TextWrapping="Wrap" Margin="0,7,0,4"/><TextBlock Text="Uso de CPU" Foreground="#AAAAAA"/><TextBlock x:Name="CpuLoad" Text="--" Foreground="White" FontSize="18" FontWeight="Bold"/><ProgressBar x:Name="CpuLoadBar" Height="8" Maximum="100" Value="0" Foreground="#D4AF37" Background="#444444"/></StackPanel>
                </Border>
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="MEMORIA RAM" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="RamInfo" Text="Leyendo..." Foreground="White" FontSize="18" FontWeight="Bold" Margin="0,7,0,4"/><ProgressBar x:Name="RamInfoBar" Height="8" Maximum="100" Value="0" Foreground="#D4AF37" Background="#444444"/><TextBlock Text="Uso de memoria fisica" Foreground="#AAAAAA" Margin="0,5,0,0"/></StackPanel>
                </Border>
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="TARJETA GRAFICA" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="GpuName" Text="Leyendo..." Foreground="White" TextWrapping="Wrap" Margin="0,7,0,4"/><TextBlock Text="Temperatura GPU" Foreground="#AAAAAA"/><TextBlock x:Name="GpuTemp" Text="Sensor no disponible" Foreground="White" FontSize="18" FontWeight="Bold"/></StackPanel>
                </Border>
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="TEMPERATURA CPU" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="CpuTemp" Text="Sensor no disponible" Foreground="White" FontSize="22" FontWeight="Bold" Margin="0,7,0,4"/><TextBlock x:Name="CpuSensorStatus" Text="Requiere sensor compatible" Foreground="#AAAAAA"/></StackPanel>
                </Border>
              </UniformGrid>
              <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <StackPanel Grid.Column="0" Margin="0,0,12,0"><TextBlock Text="PLACA MADRE" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="Motherboard" Text="Leyendo..." Foreground="White" TextWrapping="Wrap" Margin="0,8,0,0"/></StackPanel>
                  <Border Grid.Column="1" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="10">
                    <StackPanel>
                      <DockPanel><Button x:Name="BtnRefreshActivation" DockPanel.Dock="Right" Content="↻" Width="30" ToolTip="Consultar activacion / Check activation"/><Path Fill="#D4AF37" Width="22" Height="22" Stretch="Uniform" Margin="0,0,8,0" Data="M0,0 H10 V10 H0 Z M12,0 H22 V10 H12 Z M0,12 H10 V22 H0 Z M12,12 H22 V22 H12 Z"/><TextBlock x:Name="WindowsInfo" Text="Leyendo..." Foreground="White" FontWeight="Bold" TextWrapping="Wrap"/></DockPanel>
                      <UniformGrid Columns="2" Margin="0,8,0,0">
                        <StackPanel Margin="4"><TextBlock Text="ACTIVACION / ACTIVATION" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsActivationStatus" Text="..." TextWrapping="Wrap"/></StackPanel>
                        <StackPanel Margin="4"><TextBlock Text="LICENCIA / LICENSE" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsLicenseChannel" Text="..." Foreground="#D4AF37" TextWrapping="Wrap"/></StackPanel>
                        <StackPanel Margin="4"><TextBlock Text="VERSION" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsDisplayVersion" Text="..." Foreground="White"/></StackPanel>
                        <StackPanel Margin="4"><TextBlock Text="ARQUITECTURA / ARCHITECTURE" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsArchitecture" Text="..." Foreground="White"/></StackPanel>
                      </UniformGrid>
                    </StackPanel>
                  </Border>
                </Grid>
              </Border>
              <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="12" Margin="4">
                <StackPanel><TextBlock Text="HISTORIAL DE TEMPERATURAS (ULTIMAS 30 LECTURAS)" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,6"/><Canvas x:Name="TempChart" Height="80" Background="#141414" ClipToBounds="True"/><TextBlock Text="CPU: dorado   |   GPU: naranja" Foreground="#AAAAAA" Margin="0,5,0,0"/></StackPanel>
              </Border>
              <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="12" Margin="4">
                <StackPanel>
                  <TextBlock Text="TODAS LAS TEMPERATURAS DETECTADAS" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/>
                  <ListView x:Name="TemperatureList" Height="340" MinHeight="100" MaxHeight="650" Background="#181818" Foreground="White" BorderBrush="#555555" ScrollViewer.VerticalScrollBarVisibility="Auto">
                    <ListView.View><GridView>
                      <GridViewColumn Header="Componente" DisplayMemberBinding="{Binding Hardware}" Width="210"/>
                      <GridViewColumn Header="Sensor" DisplayMemberBinding="{Binding Sensor}" Width="230"/>
                      <GridViewColumn Header="Lectura" DisplayMemberBinding="{Binding Temperature}" Width="105"/>
                    </GridView></ListView.View>
                  </ListView>
                  <Thumb x:Name="TemperatureResize" Height="12" Margin="0,4,0,0" Cursor="SizeNS" Background="#80651D" ToolTip="Arrastra para ajustar la altura / Drag to resize"/>
                  <Grid Margin="0,5,0,0">
                    <TextBlock Text="Achicar / Smaller" Foreground="#AAAAAA" HorizontalAlignment="Left"/>
                    <TextBlock Text="Agrandar / Larger" Foreground="#AAAAAA" HorizontalAlignment="Right"/>
                  </Grid>
                  <Slider x:Name="TemperatureSizeSlider" Minimum="100" Maximum="650" Value="{Binding Height, ElementName=TemperatureList, Mode=TwoWay}" TickFrequency="10" Margin="0,4,0,4" ToolTip="Ajustar altura / Adjust height"/>
                  <TextBlock Text="Se muestran las lecturas que exponga el hardware y LibreHardwareMonitor: temperaturas, carga, frecuencia, ventiladores, potencia y voltaje, si están disponibles." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,7,0,0"/>
                </StackPanel>
              </Border>
              <TextBlock Text="Las lecturas se actualizan automaticamente cada 1 segundo. Las temperaturas requieren LibreHardwareMonitorLib.dll compatible." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="5,8,5,0"/>
            </StackPanel>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Diagnostico" Tag="&#xE9D9;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="14">
            <TextBlock Text="DIAGNOSTICO DEL SISTEMA" FontSize="20" FontWeight="Bold" Foreground="#D4AF37" Margin="0,0,0,12"/>
            <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10"><StackPanel><TextBlock Text="BIOS Y HARDWARE" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/><StackPanel x:Name="DiagRows0"/><TextBlock x:Name="Diag0" Visibility="Collapsed"/></StackPanel></Border><Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10"><StackPanel><TextBlock Text="RENDIMIENTO" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/><StackPanel x:Name="DiagRows1"/><TextBlock x:Name="Diag1" Visibility="Collapsed"/></StackPanel></Border><Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10"><StackPanel><TextBlock Text="SEGURIDAD DE WINDOWS" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/><StackPanel x:Name="DiagRows2"/><TextBlock x:Name="Diag2" Visibility="Collapsed"/></StackPanel></Border>
            <WrapPanel><Button x:Name="BtnDiagRefresh" Content="ACTUALIZAR" Padding="12,6" Margin="0,0,8,0"/><Button x:Name="BtnDiagCopy" Content="COPIAR INFO" Padding="12,6"/><TextBlock x:Name="DiagAutoLabel" Text="Auto Refresh" VerticalAlignment="Center" Margin="12,0,6,0"/><ComboBox x:Name="DiagAutoInterval" Width="140" VerticalAlignment="Center" SelectedIndex="0"><ComboBoxItem Content="Desactivado" Tag="0"/><ComboBoxItem Content="5 s" Tag="5"/><ComboBoxItem Content="10 s" Tag="10"/><ComboBoxItem Content="30 s" Tag="30"/><ComboBoxItem Content="1 min" Tag="60"/><ComboBoxItem Content="5 min" Tag="300"/><ComboBoxItem Content="10 min" Tag="600"/><ComboBoxItem Content="20 min" Tag="1200"/><ComboBoxItem Content="30 min" Tag="1800"/></ComboBox><Ellipse x:Name="DiagAutoDot" Width="9" Height="9" Fill="#888888" Margin="10,0,5,0" VerticalAlignment="Center"/><TextBlock x:Name="DiagAutoCountdown" Text="OFF" FontFamily="Consolas" FontSize="15" Width="62" VerticalAlignment="Center"/></WrapPanel>
            <ProgressBar x:Name="DiagAutoProgress" Height="4" Minimum="0" Maximum="100" Value="0" Foreground="#D4AF37" Margin="0,4,0,8"/>
          </StackPanel></ScrollViewer>
        </TabItem>
        <TabItem Header="Privacidad" Tag="&#xEA18;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelPrivacidad" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Desbloat" Tag="&#xE74D;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelDesbloat" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Gaming" Tag="&#xE7FC;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelGaming" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Servicios" Tag="&#xE713;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelServicios" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Informes" Tag="&#xE9F9;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="14">
            <TextBlock Text="INFORME DEL SISTEMA" FontSize="20" FontWeight="Bold" Margin="0,0,0,10"/>
            <TextBlock Text="Genera un reporte HTML con el hardware detectado, uso de CPU/RAM y lecturas de sensores disponibles." TextWrapping="Wrap" Margin="0,0,0,12"/>
            <Button x:Name="BtnExportReport" Content="EXPORTAR INFORME HTML" Width="220" Height="36" HorizontalAlignment="Left"/>
          </StackPanel></ScrollViewer>
        </TabItem>
        <TabItem Header="Configuracion" Tag="&#xE713;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="14">
            <TextBlock Text="CONFIGURACION DE LA APLICACION" FontSize="20" FontWeight="Bold" Margin="0,0,0,10"/>
            <TextBlock Text="Guarda o recupera tus preferencias de la aplicacion en un archivo JSON. La importacion no ejecuta ni aplica cambios de Windows." TextWrapping="Wrap" Margin="0,0,0,14"/>
            <Border BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,14"><StackPanel>
              <TextBlock x:Name="CWPerfTitle" Text="SMART PERFORMANCE" Foreground="#D4AF37" FontSize="20" FontWeight="Bold"/>
              <TextBlock x:Name="CWPerfStatus" Text="FREE / PRO" Margin="0,6,0,6"/>
              <TextBlock x:Name="CWPerfMetrics" Text="CPU / RAM" Foreground="#D4AF37"/>
              <StackPanel x:Name="CWPerfModules" Margin="0,8,0,0"/>
            </StackPanel></Border>
            <Button x:Name="BtnExportSettings" Content="EXPORTAR CONFIGURACION JSON" Width="260" Height="38" HorizontalAlignment="Left" Margin="0,0,0,10"/>
            <Button x:Name="BtnImportSettings" Content="IMPORTAR CONFIGURACION JSON" Width="260" Height="38" HorizontalAlignment="Left"/>
          </StackPanel></ScrollViewer>
        </TabItem>
        <TabItem Header="Gestor de Apps" Tag="&#xE7B8;">
          
          <Grid Margin="14">
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
            <StackPanel>
              <TextBlock Text="Programas instalados" FontSize="24" FontWeight="Bold" Margin="0,0,0,6"/>
              <TextBlock Text="Revisa los programas registrados en Windows." Margin="0,0,0,12"/>
              <Border CornerRadius="8" BorderBrush="#80651D" BorderThickness="1" Padding="10" Margin="0,0,0,8"><DockPanel><TextBlock x:Name="CWSizeStatus" DockPanel.Dock="Right" Foreground="#22C55E" Text="● LISTO" VerticalAlignment="Center"/><StackPanel><TextBlock x:Name="CWSizeTitle" Text="DETECCIÓN INTELIGENTE DE TAMAÑO 2.0" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="CWSizeSummary" Text="Programas: —   |   Espacio detectado: —   |   Sin datos: —" Margin="0,6,0,0"/></StackPanel></DockPanel></Border><WrapPanel Margin="0,0,0,12">
                <TextBlock Foreground="#22C55E" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Muy liviano (16,9 MB)"/>
                <TextBlock Foreground="#84CC16" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Liviano (250,3 MB)"/>
                <TextBlock Foreground="#EAB308" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Mediano (780,5 MB)"/>
                <TextBlock Foreground="#EF4444" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Pesado (2,45 GB)"/>
                <TextBlock Foreground="#999999" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Sin datos (N/D)"/>
              </WrapPanel>
            </StackPanel>
            <DockPanel Grid.Row="1" Margin="0,0,0,10">
              <Button x:Name="BtnScanPrograms" Background="#222222" Foreground="#D4AF37" BorderBrush="#80651D" DockPanel.Dock="Right" Content="Analizar programas" Padding="12,6" Margin="8,0,0,0"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="B" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
              <TextBox x:Name="ProgramSearch" Background="#222222" Foreground="#EEEEEE" BorderBrush="#80651D" Padding="8" ToolTip="Buscar Programa..."><TextBox.Template><ControlTemplate TargetType="TextBox"><Border CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><Grid><ScrollViewer x:Name="PART_ContentHost"/><TextBlock x:Name="SearchHint" Text="{TemplateBinding ToolTip}" Foreground="#888888" VerticalAlignment="Center" IsHitTestVisible="False" Visibility="Collapsed"/></Grid></Border><ControlTemplate.Triggers><Trigger Property="Text" Value=""><Setter TargetName="SearchHint" Property="Visibility" Value="Visible"/></Trigger></ControlTemplate.Triggers></ControlTemplate></TextBox.Template></TextBox>
            </DockPanel>
            <DataGrid x:Name="ProgramsGrid" Background="#191919" RowBackground="#191919" AlternatingRowBackground="#222222" Foreground="#EEEEEE" BorderBrush="#393939" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="#333333" HeadersVisibility="Column" MinRowHeight="30" Grid.Row="2" AutoGenerateColumns="False" IsReadOnly="True" SelectionMode="Extended" SelectionUnit="FullRow" CanUserAddRows="False" RowDetailsVisibilityMode="VisibleWhenSelected" EnableRowVirtualization="False">
              <DataGrid.ColumnHeaderStyle><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#292929"/><Setter Property="Foreground" Value="#D4AF37"/><Setter Property="Padding" Value="8,6"/><Setter Property="BorderBrush" Value="#393939"/><Setter Property="BorderThickness" Value="0,0,1,1"/></Style></DataGrid.ColumnHeaderStyle>
              <DataGrid.RowDetailsTemplate><DataTemplate>
<Border Background="#181818" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="12" Margin="8,4">
<Border.Resources><Style x:Key="CWInlineActionStyle" TargetType="Button"><Setter Property="Background" Value="#181818"/><Setter Property="Foreground" Value="#EEEEEE"/><Setter Property="BorderBrush" Value="#80651D"/><Setter Property="Padding" Value="10,8"/><Setter Property="Margin" Value="0,0,7,4"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="ActionBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}"><ContentPresenter VerticalAlignment="Center" HorizontalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ActionBorder" Property="BorderBrush" Value="#D4AF37"/><Setter TargetName="ActionBorder" Property="Background" Value="#30291B"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="ActionBorder" Property="Opacity" Value="0.75"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style></Border.Resources>
<StackPanel><StackPanel Orientation="Horizontal" Margin="0,0,0,8" TextBlock.Foreground="#D4AF37" TextBlock.FontWeight="SemiBold"><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Localizador de aplicaciones"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Application locator"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel>
<StackPanel TextBlock.Foreground="#BBBBBB" Margin="0,0,0,4"><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Ubicación de instalación"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Installation location"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel>
<TextBlock Text="{Binding InstallLocation, TargetNullValue=N/D}" Foreground="#EEEEEE" TextWrapping="Wrap" Margin="0,0,0,9"/>
<WrapPanel><Button Tag="CWInline:CWPathOpen" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8B7;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Abrir carpeta"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Open folder"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathPick" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Localizar"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Locate"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathCopy" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8C8;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Copiar ruta"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Copy path"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathCalc" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE950;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Calcular tamaño"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Calculate size"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathSave" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE74E;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Guardar"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Save"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button></WrapPanel></StackPanel></Border></DataTemplate></DataGrid.RowDetailsTemplate>
              <DataGrid.Columns>
                <DataGridTemplateColumn Header="Programa" SortMemberPath="Name" Width="2*">
                  <DataGridTemplateColumn.CellTemplate><DataTemplate>
                    <Grid Margin="2,0"><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                      <Button Tag="CWInline:Toggle" Width="22" Height="24" Padding="0" Margin="0,0,4,0" HorizontalAlignment="Left" VerticalAlignment="Center" Background="Transparent" BorderThickness="0" Foreground="#D4AF37" ToolTip="Detalles / Details">
                    <Button.Style><Style TargetType="Button"><Setter Property="Content" Value="&#x25BE;"/><Style.Triggers><DataTrigger Binding="{Binding DetailsVisibility, RelativeSource={RelativeSource AncestorType=DataGridRow}}" Value="Visible"><Setter Property="Content" Value="&#x25B4;"/></DataTrigger></Style.Triggers></Style></Button.Style>
                  </Button>
                      <TextBlock Grid.Column="1" Text="{Binding Name}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" ToolTip="{Binding Name}"/>
                    </Grid>
                  </DataTemplate></DataGridTemplateColumn.CellTemplate>
                </DataGridTemplateColumn>
                <DataGridTextColumn Header="Version" Binding="{Binding Version}" Width="*"/>
                <DataGridTextColumn Header="Descripcion" Binding="{Binding Description}" Width="2*"/>
                <DataGridTextColumn Header="Fabricante" Binding="{Binding Publisher}" Width="*"/>
                <DataGridTextColumn Header="Peso" Binding="{Binding SizeText}" SortMemberPath="SizeMB" Width="100">
                  <DataGridTextColumn.ElementStyle>
                    <Style TargetType="TextBlock">
                      <Setter Property="Foreground" Value="{Binding SizeColor}"/>
                      <Setter Property="FontWeight" Value="SemiBold"/>
                      <Setter Property="Padding" Value="4,2"/>
                    </Style>
                  </DataGridTextColumn.ElementStyle>
                </DataGridTextColumn>
                <DataGridTextColumn Header="Origen" Binding="{Binding SizeOrigin}" Width="100"/><DataGridTemplateColumn Header="Fecha" SortMemberPath="DateSort" Width="125"><DataGridTemplateColumn.CellTemplate><DataTemplate><StackPanel Margin="4,3"><TextBlock Text="{Binding Date}"/><TextBlock Text="{Binding DateOrigin}" FontSize="10" Opacity="0.72"/></StackPanel></DataTemplate></DataGridTemplateColumn.CellTemplate></DataGridTemplateColumn>
              </DataGrid.Columns>
            </DataGrid>
            <StackPanel Grid.Row="3" Margin="0,8,0,0">
              <Border x:Name="CWPathPanel" Visibility="Collapsed" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="8" Margin="0,0,0,8"><StackPanel>
                <TextBlock x:Name="CWPathTitle" Text="LOCALIZADOR DE APLICACIONES" Foreground="#D4AF37" FontWeight="Bold"/>
                <TextBlock x:Name="CWPathValue" Text="Selecciona un programa para ver su ubicacion." TextWrapping="Wrap" Margin="0,4,0,6"/>
                <WrapPanel><Button x:Name="CWPathPick" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathOpen" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathCalc" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathSave" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathCopy" Padding="8,4"/></WrapPanel>
              </StackPanel></Border>
              <StackPanel Orientation="Horizontal">
              <Button x:Name="BtnOpenInstalledApps" Background="#222222" Foreground="#D4AF37" BorderBrush="#80651D" Content="Desinstalar seleccionados" Padding="12,8"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="B" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
              <Button x:Name="BtnProgramHistory" Background="#222222" Foreground="#D4AF37" BorderBrush="#80651D" Content="Historial de desinstalaciones" Padding="12,8" Margin="8,0,0,0"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="B" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
              <TextBlock x:Name="ProgramsCount" Margin="12,0,0,0" VerticalAlignment="Center"/>
            </StackPanel></StackPanel>
          </Grid>
        </TabItem>
        <TabItem x:Name="CWDisksTab" Header="Discos" Tag="&#xE7F1;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><Border Margin="16" Padding="14" Background="#111111" BorderBrush="#393939" BorderThickness="1" CornerRadius="10"><StackPanel>
            <DockPanel Margin="0,0,0,12">
              <Button x:Name="BtnCWScanDisks" DockPanel.Dock="Right" Width="175" Height="38" BorderBrush="#D4AF37" Foreground="#D4AF37" Background="#191919"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="RefreshBorder" CornerRadius="6" BorderThickness="1" BorderBrush="{TemplateBinding BorderBrush}" Background="{TemplateBinding Background}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="RefreshBorder" Property="Background" Value="#292315"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template><StackPanel Orientation="Horizontal"><Grid Width="20" Height="20" VerticalAlignment="Center"><Canvas x:Name="CWRefreshVector" Width="20" Height="20" HorizontalAlignment="Center" VerticalAlignment="Center"><Path x:Name="CWRefreshPath" Data="M 4,10 A 6,6 0 1 1 7,15.196 M 4,5 L 4,10 L 9,10" Stretch="None" Stroke="#D4AF37" StrokeThickness="1.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"><Path.RenderTransform><RotateTransform CenterX="10" CenterY="10"/></Path.RenderTransform></Path></Canvas><TextBlock x:Name="CWRefreshIcon" Visibility="Collapsed" FontSize="16" TextAlignment="Center" VerticalAlignment="Center"/></Grid><TextBlock x:Name="CWRefreshLabel" Text="ACTUALIZAR" Margin="6,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" Margin="0,0,14,0" VerticalAlignment="Center"><Ellipse Width="8" Height="8" Fill="#54C98B" Margin="0,0,6,0"><Ellipse.Triggers><EventTrigger RoutedEvent="FrameworkElement.Loaded"><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetProperty="Opacity" From="1" To="0.3" Duration="0:0:0.8" AutoReverse="True" RepeatBehavior="Forever"/></Storyboard></BeginStoryboard></EventTrigger></Ellipse.Triggers></Ellipse><TextBlock Text="LIVE" Foreground="#54C98B"/></StackPanel>
              <StackPanel><TextBlock x:Name="CWDisksHeading" Text="DISCOS" Foreground="#D4AF37" FontSize="20" FontWeight="Bold"/><TextBlock Text="SMART MONITORING" FontSize="10" Foreground="#999999"/></StackPanel>
            </DockPanel>
            <Border BorderBrush="#393939" BorderThickness="0,1,0,0" Padding="0,10,0,10" Margin="0,0,0,4">
              <DockPanel LastChildFill="True">
                <Border DockPanel.Dock="Right" Background="#193B2C" CornerRadius="8" Padding="8,3" VerticalAlignment="Center" Visibility="Collapsed">
                  <TextBlock x:Name="CWDisksLiveBadge" Text="&#x25CF; LIVE" Foreground="#54C98B" FontSize="11" FontWeight="SemiBold"/>
                </Border>
                <TextBlock x:Name="CWDisksStatus" DockPanel.Dock="Right" Foreground="#AAAAAA" FontSize="10" TextWrapping="Wrap" VerticalAlignment="Center"/>
                <TextBlock x:Name="CWDisksLiveTitle" Text="MONITOREO EN TIEMPO REAL" Foreground="#AAAAAA" FontSize="11" VerticalAlignment="Center"/>
              </DockPanel>
            </Border>
            <UniformGrid x:Name="CWDisksCards" Columns="1" HorizontalAlignment="Stretch"/>
          </StackPanel></Border></ScrollViewer>
        </TabItem>
        <TabItem Header="Info" Tag="&#xE946;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="12">
              <TextBlock Foreground="#DDDDDD" FontSize="13" TextWrapping="Wrap" LineHeight="22"
                Text="USO:&#10;1. Marca las casillas que quieras (pestanas Privacidad / Desbloat / Gaming / Servicios).&#10;2. Pulsa APLICAR SELECCION.&#10;3. Para revertir: marca las mismas casillas y pulsa DESHACER SELECCION.&#10;&#10;Antes de aplicar cambios se exige crear un punto de restauracion. Si falla, la operacion se cancela.&#10;Las apps UWP desinstaladas pueden reinstalarse desde Microsoft Store.&#10;&#10;Marcar todo / Desmarcar todo afecta a las cuatro pestanas a la vez."/>
            </StackPanel>
          </ScrollViewer>
        </TabItem>
        <TabItem x:Name="CWSubscriptionTab" Header="PRO" Tag="&#xE735;">
<ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel MaxWidth="920" Margin="24">
<TextBlock Text="&#x265B;" FontSize="36" Foreground="#D4AF37" HorizontalAlignment="Center"/>
<TextBlock Text="CW TECH PREMIUM" FontSize="28" FontWeight="Bold" Foreground="#D4AF37" HorizontalAlignment="Center"/>
<TextBlock x:Name="CWSubscriptionStatus" Text="PLAN / $($script:CWVerifiedPlan)" HorizontalAlignment="Center" Margin="0,12,0,20"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Border Grid.Column="0" BorderBrush="#555555" BorderThickness="1" CornerRadius="12" Padding="22" Margin="8"><StackPanel><TextBlock Text="FREE" Foreground="#EEEEEE" FontSize="24" FontWeight="Bold" HorizontalAlignment="Center"/><TextBlock Text="USD 0" FontSize="28" Foreground="#D4AF37" HorizontalAlignment="Center" Margin="0,12"/><Separator Margin="0,8"/><TextBlock Text="&#x2713; Inicio&#10;&#x2713; Privacidad&#10;&#xE72E; Debloat avanzado&#10;&#xE72E; Gaming&#10;&#xE72E; Diagnostico&#10;&#xE72E; Servicios" FontFamily="Segoe UI, Segoe MDL2 Assets" FontSize="16" LineHeight="30" Foreground="#D4AF37"/><TextBlock Text="Acceso gratuito" HorizontalAlignment="Center" Margin="0,16,0,0"/></StackPanel></Border>
<Border Grid.Column="1" BorderBrush="#D4AF37" BorderThickness="2" CornerRadius="12" Padding="22" Margin="8"><StackPanel><TextBlock Text="&#x265B; PRO" Foreground="#D4AF37" FontSize="24" FontWeight="Bold" HorizontalAlignment="Center"/><TextBlock Text="USD 4.99 / mes" FontSize="28" Foreground="#D4AF37" HorizontalAlignment="Center" Margin="0,12"/><Separator Margin="0,8"/><TextBlock Text="&#x2713; Inicio&#10;&#x2713; Privacidad&#10;&#x2713; Debloat avanzado&#10;&#x2713; Gaming&#10;&#x2713; Diagnostico&#10;&#x2713; Servicios" FontFamily="Segoe UI, Segoe MDL2 Assets" FontSize="16" LineHeight="30" Foreground="#D4AF37"/><TextBlock Text="Acceso completo" HorizontalAlignment="Center" Margin="0,16,0,0"/></StackPanel></Border></Grid>
<TextBlock Text="ELEGIR SUSCRIPCION / CHOOSE PLAN" Foreground="#D4AF37" FontSize="18" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,20,0,8"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Border Grid.Column="0" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="16" Margin="8"><RadioButton GroupName="CWPlans" IsChecked="False" Foreground="#D4AF37" HorizontalAlignment="Center"><StackPanel><TextBlock Text="MENSUAL" FontWeight="Bold" FontSize="16"/><TextBlock Text="USD 4.99" FontSize="23" Margin="0,8"/></StackPanel></RadioButton></Border>
<Border Grid.Column="1" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="16" Margin="8"><RadioButton GroupName="CWPlans" IsChecked="True" Foreground="#D4AF37" HorizontalAlignment="Center"><StackPanel><TextBlock Text="ANUAL" FontWeight="Bold" FontSize="16"/><TextBlock Text="USD 39.99" FontSize="23" Margin="0,8"/></StackPanel></RadioButton></Border>
<Border Grid.Column="2" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="16" Margin="8"><RadioButton GroupName="CWPlans" IsChecked="False" Foreground="#D4AF37" HorizontalAlignment="Center"><StackPanel><TextBlock Text="LIFETIME" FontWeight="Bold" FontSize="16"/><TextBlock Text="USD 79.99" FontSize="23" Margin="0,8"/></StackPanel></RadioButton></Border></Grid>
<Button x:Name="CWCheckoutButton" Background="#D4AF37" Foreground="#151515" FontWeight="Bold" Padding="14" Margin="8,12" Content="CONTINUAR AL PAGO / CHECKOUT"/>
<TextBlock Text="Precios de ejemplo. Pagos no habilitados / Sample prices. Payments disabled." TextWrapping="Wrap" HorizontalAlignment="Center"/>
</StackPanel></ScrollViewer></TabItem>
      </TabControl>
    </Grid>

    <Grid Grid.Row="2" Margin="0,8,0,0">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
      </Grid.RowDefinitions>
      <WrapPanel x:Name="ActionBar" Grid.Row="0" Margin="0,0,0,6" Visibility="Collapsed">
        <Button x:Name="BtnSelectAll" Content="Marcar todo" Width="130" Height="30" Margin="0,0,8,0" Background="#2D2F3A" Foreground="White" BorderBrush="#D4AF37"/>
        <Button x:Name="BtnUnselectAll" Content="Desmarcar todo" Width="130" Height="30" Margin="0,0,8,0" Background="#2D2F3A" Foreground="White" BorderBrush="#D4AF37"/>
        <Button x:Name="BtnApply" Content="APLICAR SELECCION" Width="170" Height="30" Margin="0,0,8,0" Background="#8A6A12" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnUndo" Content="DESHACER SELECCION" Width="170" Height="30" Margin="0,0,8,0" Background="#8E24AA" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnUndoAll" Content="Deshacer todo (registro)" Width="170" Height="30" Margin="0,0,8,0" Background="#5F6B7A" Foreground="White"/>
        <Button x:Name="BtnBloatAll" Content="Desinstalar TODO bloat" Width="160" Height="30" Background="#B71C1C" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnCleanTemp" Content="LIMPIAR TEMPORALES" Width="170" Height="30" Margin="8,0,0,0" Background="#6F5410" Foreground="White" FontWeight="Bold"/>
      </WrapPanel>
      <TextBox x:Name="LogBox" Grid.Row="1" Background="#12131A" Foreground="#9FE8FF" FontFamily="Consolas" FontSize="12"
               IsReadOnly="True" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
    </Grid>
  </Grid>
</Window>
"@

    $reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
    $window = [Windows.Markup.XamlReader]::Load($reader)
    Set-CWStartupStage 50 'Ventana base preparada...' 'Base window ready...'
    if (Test-Path -LiteralPath $script:IconPath) {
        try {
            $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([Uri]$script:IconPath)
        } catch { Write-Log "No se pudo cargar el icono: $($_.Exception.Message)" 'Yellow' }
    }
    if (Test-Path -LiteralPath $script:LogoPath) {
        try {
            $logoControl = $window.FindName('LogoImage')
            $bitmap = New-Object System.Windows.Media.Imaging.BitmapImage
            $bitmap.BeginInit(); $bitmap.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bitmap.UriSource = [Uri]$script:LogoPath; $bitmap.EndInit()
            $logoControl.Source = $bitmap
        } catch { Write-Log "No se pudo cargar el logo: $($_.Exception.Message)" 'Yellow' }
    }
    foreach ($name in @('CpuName','CpuLoad','CpuLoadBar','RamInfo','RamInfoBar','GpuName','GpuTemp','CpuTemp','CpuSensorStatus','Motherboard','WindowsInfo','TempChart','TemperatureList')) {
        $script:DashboardControls[$name] = $window.FindName($name)
    }

    $script:TemperatureResizeList = $window.FindName('TemperatureList')
    $window.FindName('TemperatureResize').Add_DragDelta({
        param($sender,$e)
        $list = $script:TemperatureResizeList
        $list.Height = [Math]::Max($list.MinHeight, [Math]::Min($list.MaxHeight, $list.Height + $e.VerticalChange))
    })
    $script:LogBox = $window.FindName('LogBox')
    $script:MainWindow = $window
    $script:ActionBar = $window.FindName('ActionBar')
    $script:MainTabsControl = $window.FindName('MainTabs')
    $window.FindName('CWCheckoutButton').Add_Click({
        $d = New-Object Windows.Window
        $d.Title = 'CW TECH - Checkout'
        $d.Width = 480
        $d.SizeToContent = 'Height'
        $d.WindowStartupLocation = 'CenterOwner'
        $d.Owner = $script:MainWindow
        $d.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#1C1C1C')
        $p = New-Object Windows.Controls.StackPanel
        $p.Margin = '24'
        $h = New-Object Windows.Controls.TextBlock
        $h.Text = 'FINALIZAR COMPRA / CHECKOUT'
        $h.FontSize = 22
        $h.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
        $h.HorizontalAlignment = 'Center'
        [void]$p.Children.Add($h)
        foreach ($method in @('Mercado Pago','PayPal','Tarjeta de credito o debito / Card')) {
            $radio = New-Object Windows.Controls.RadioButton
            $radio.GroupName = 'CWPaymentMethod'
            $radio.Content = $method
            $radio.Foreground = [Windows.Media.Brushes]::White
            $radio.FontSize = 16
            $radio.Margin = '0,16,0,8'
            [void]$p.Children.Add($radio)
        }
        $notice = New-Object Windows.Controls.TextBlock
        $notice.Text = 'Vista previa: pagos no habilitados. / Preview: payments disabled.'
        $notice.Foreground = $h.Foreground
        $notice.TextWrapping = 'Wrap'
        $notice.Margin = '0,16,0,12'
        [void]$p.Children.Add($notice)
        $back = New-Object Windows.Controls.Button
        $back.Content = 'Volver / Back'
        $back.Padding = '10'
        $back.Background = $h.Foreground
        $back.Add_Click({ param($sender,$eventArgs) [Windows.Window]::GetWindow($sender).Close() })
        [void]$p.Children.Add($back)
        $d.Content = $p
        [void]$d.ShowDialog()
    })

    if ($script:CWVerifiedPlan -ne 'PRO') {
        foreach ($index in @(1,3,4,5)) {
            $lockedTab = $script:MainTabsControl.Items[$index]
            $lockedTab.ToolTip = 'PRO'
            $lockedTab.Content.IsEnabled = $false
        }
        $script:MainTabsControl.Add_SelectionChanged({
            param($sender,$e)
            if ($e.Source -ne $sender -or $sender.SelectedIndex -notin @(1,3,4,5)) { return }
            $sender.SelectedIndex = 0
            $en = $script:Language -eq 'en'
            $dialog = New-Object Windows.Window
            $dialog.Owner = $script:MainWindow
            $dialog.Title = 'CW TECH | PRO'
            $dialog.Width = 520
            $dialog.SizeToContent = 'Height'
            $dialog.WindowStartupLocation = 'CenterOwner'
            $dialog.ResizeMode = 'NoResize'
            $dialog.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#171717')
            $panel = New-Object Windows.Controls.StackPanel
            $panel.Margin = '24'
            $heading = New-Object Windows.Controls.TextBlock
            $heading.Text = if ($en) { 'PRO EXCLUSIVE FEATURE' } else { 'FUNCION EXCLUSIVA PRO' }
            $heading.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
            $heading.FontSize = 22
            $heading.TextAlignment = 'Center'
            $heading.FontWeight = 'Bold'
            $heading.TextWrapping = 'Wrap'
            $lockIcon = New-Object Windows.Controls.TextBlock
            $lockIcon.FontFamily = 'Segoe MDL2 Assets'
            $lockIcon.Text = [string][char]0xE72E
            $lockIcon.Foreground = $heading.Foreground
            $lockIcon.FontSize = 28
            $lockIcon.HorizontalAlignment = 'Center'
            $lockIcon.Margin = '0,0,0,12'
            [void]$panel.Children.Add($lockIcon)
            [void]$panel.Children.Add($heading)
            $message = New-Object Windows.Controls.TextBlock
            $message.Text = if ($en) { 'Debloat, Gaming, Diagnostics and Services require a PRO license.' } else { 'Debloat, Gaming, Diagnostico y Servicios requieren una licencia PRO.' }
            $message.Foreground = [Windows.Media.Brushes]::White
            $message.TextWrapping = 'Wrap'
            $message.Margin = '0,16,0,16'
            $message.TextAlignment = 'Center'
            [void]$panel.Children.Add($message)
            $benefits = if ($en) { @('Advanced Debloat','Gaming optimization','System diagnostics','Service management') } else { @('Debloat avanzado','Optimizacion Gaming','Diagnostico del sistema','Gestion de servicios') }
            foreach ($benefit in $benefits) {
                $line = New-Object Windows.Controls.TextBlock
                $line.Text = ([string][char]0x2713) + '  ' + $benefit
                $line.Foreground = $heading.Foreground
                $line.Margin = '0,5,0,5'
                [void]$panel.Children.Add($line)
            }
            $close = New-Object Windows.Controls.Button
            $close.Content = if ($en) { 'Back' } else { 'Volver' }
            $close.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
            $close.Foreground = [Windows.Media.Brushes]::Black
            $close.Padding = '12'
            $close.Add_Click({ param($sender,$eventArgs) [Windows.Window]::GetWindow($sender).Close() })
            $plans = New-Object Windows.Controls.Button
            $plans.Content = if ($en) { 'View PRO plans' } else { 'Ver planes PRO' }
            $plans.Background = $heading.Foreground
            $plans.Foreground = [Windows.Media.Brushes]::Black
            $plans.Padding = '12'
            $plans.Margin = '0,12,0,8'
            $plans.Add_Click({
                param($sender,$eventArgs)
                [Windows.Window]::GetWindow($sender).Close()
                $script:MainTabsControl.SelectedItem = $script:MainWindow.FindName('CWSubscriptionTab')
            })
            [void]$panel.Children.Add($plans)
            [void]$panel.Children.Add($close)
            $dialog.Content = $panel
            [void]$dialog.ShowDialog()
        })
    }
    $script:MainTabsControl.Add_SelectionChanged({
        param($sender,$e)
        if ($e.Source -ne $sender) { return }
        $script:ActionBar.Visibility = 'Collapsed'
    })
    $script:ActionBar.Visibility = 'Collapsed'
    $script:Language = Resolve-CWLanguage
    $script:DiagControls = @(0..2 | ForEach-Object { $window.FindName("Diag$_") })
    function script:Get-CWDisplayModes {
        if (-not ('CWDisplayMode' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CWDisplayMode {
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplaySettings(string device, int mode, IntPtr data);
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
 struct DISPLAY_DEVICE {
  public int cb;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string DeviceName;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceString;
  public int StateFlags;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceID;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceKey;
 }
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplayDevices(string device, uint index, ref DISPLAY_DEVICE info, uint flags);
 public static string MonitorId(string device) {
  for(uint i=0;i<32;i++) {
   DISPLAY_DEVICE d=new DISPLAY_DEVICE(); d.cb=Marshal.SizeOf(typeof(DISPLAY_DEVICE));
   if(!EnumDisplayDevices(device,i,ref d,1)) break;
   if((d.StateFlags & 1)!=0) return d.DeviceID;
  }
  return null;
 }
 public static int[] Current(string device) {
  IntPtr p=Marshal.AllocHGlobal(220);
  try {
   for(int i=0;i<220;i++) Marshal.WriteByte(p,i,0);
   Marshal.WriteInt16(p,68,220);
   if(!EnumDisplaySettings(device,-1,p)) return null;
   return new int[]{Marshal.ReadInt32(p,172),Marshal.ReadInt32(p,176),Marshal.ReadInt32(p,184)};
  } finally { Marshal.FreeHGlobal(p); }
 }
}
'@
        }
        Add-Type -AssemblyName System.Windows.Forms
        $monitorIds = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue | Where-Object Active)
        foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
            $name = $screen.DeviceName
            $mode = $null
            try {
                $id = [CWDisplayMode]::MonitorId($screen.DeviceName)
                if ($id) {
                    $parts = $id -split '#'
                    if ($parts.Count -ge 3) {
                        $instance = 'DISPLAY\' + $parts[1] + '\' + $parts[2]
                        $matched = @($monitorIds | Where-Object { ($_.InstanceName -replace '_\d+$','') -eq $instance })
                        if ($matched.Count -eq 1) {
                            $friendly = -join @($matched[0].UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
                            if ($friendly) { $name = $friendly }
                        }
                    }
                }
            } catch {}
            try { $mode = [CWDisplayMode]::Current($screen.DeviceName) } catch {}
            if ($mode -and $mode[2] -gt 1) { "$($name): $($mode[0])x$($mode[1]) | $($mode[2]) Hz" }
            else { "$($name): $($screen.Bounds.Width)x$($screen.Bounds.Height) | N/D" }
        }
    }
    function script:Get-CWHagsStatus {
        try {
            if (-not ('CWHagsNative' -as [type])) {
                Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CWHagsNative {
 [StructLayout(LayoutKind.Sequential)]
 struct Luid { public uint Low; public int High; }
 [StructLayout(LayoutKind.Sequential)]
 struct Adapter { public uint Handle; public Luid Id; public uint Sources; public uint Precise; }
 [StructLayout(LayoutKind.Sequential)]
 struct EnumArgs { public uint Count; public IntPtr Adapters; }
 [StructLayout(LayoutKind.Sequential)]
 struct Query { public uint Handle; public uint Type; public IntPtr Data; public uint Size; }
 [DllImport("gdi32.dll")] static extern int D3DKMTEnumAdapters2(ref EnumArgs args);
 [DllImport("gdi32.dll")] static extern int D3DKMTQueryAdapterInfo(ref Query args);
 [DllImport("gdi32.dll")] static extern int D3DKMTCloseAdapter(ref uint handle);
 public static string Read() {
  EnumArgs e = new EnumArgs();
  D3DKMTEnumAdapters2(ref e);
  if(e.Count==0 || e.Count>256) return "Unknown";
  int stride=Marshal.SizeOf(typeof(Adapter)); uint capacity=e.Count;
  e.Adapters=Marshal.AllocHGlobal(stride*(int)capacity);
  IntPtr data=IntPtr.Zero;
  try {
   data=Marshal.AllocHGlobal(4);
   if(D3DKMTEnumAdapters2(ref e)!=0 || e.Count>capacity) return "Unknown";
   bool enabled=false,supported=false,failed=false,seen=false;
   for(int i=0;i<(int)e.Count;i++) {
    Adapter a=(Adapter)Marshal.PtrToStructure(IntPtr.Add(e.Adapters,i*stride),typeof(Adapter));
    try {
     Marshal.WriteInt32(data,0);
     Query q=new Query {Handle=a.Handle,Type=70,Data=data,Size=4};
     if(D3DKMTQueryAdapterInfo(ref q)!=0) {failed=true;continue;}
     seen=true; int flags=Marshal.ReadInt32(data);
     enabled |= (flags&2)!=0; supported |= (flags&1)!=0;
    } finally {D3DKMTCloseAdapter(ref a.Handle);}
   }
   if(enabled) return "Enabled";
   if(failed || !seen) return "Unknown";
   return supported ? "Disabled" : "Unsupported";
  } finally {if(data!=IntPtr.Zero) Marshal.FreeHGlobal(data); Marshal.FreeHGlobal(e.Adapters);}
 }
}
'@ -ErrorAction Stop
            }
            return [CWHagsNative]::Read()
        } catch { return 'Unknown' }
    }
    $script:CWOptimized = $true
    $script:CWStaticDiag = $null
    $script:CWDiagWorkerCode = '    function script:Get-CWDisplayModes {
        if (-not (''CWDisplayMode'' -as [type])) {
            Add-Type -TypeDefinition @''
using System;
using System.Runtime.InteropServices;
public static class CWDisplayMode {
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplaySettings(string device, int mode, IntPtr data);
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
 struct DISPLAY_DEVICE {
  public int cb;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string DeviceName;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceString;
  public int StateFlags;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceID;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceKey;
 }
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplayDevices(string device, uint index, ref DISPLAY_DEVICE info, uint flags);
 public static string MonitorId(string device) {
  for(uint i=0;i<32;i++) {
   DISPLAY_DEVICE d=new DISPLAY_DEVICE(); d.cb=Marshal.SizeOf(typeof(DISPLAY_DEVICE));
   if(!EnumDisplayDevices(device,i,ref d,1)) break;
   if((d.StateFlags & 1)!=0) return d.DeviceID;
  }
  return null;
 }
 public static int[] Current(string device) {
  IntPtr p=Marshal.AllocHGlobal(220);
  try {
   for(int i=0;i<220;i++) Marshal.WriteByte(p,i,0);
   Marshal.WriteInt16(p,68,220);
   if(!EnumDisplaySettings(device,-1,p)) return null;
   return new int[]{Marshal.ReadInt32(p,172),Marshal.ReadInt32(p,176),Marshal.ReadInt32(p,184)};
  } finally { Marshal.FreeHGlobal(p); }
 }
}
''@
        }
        Add-Type -AssemblyName System.Windows.Forms
        $monitorIds = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue | Where-Object Active)
        foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
            $name = $screen.DeviceName
            $mode = $null
            try {
                $id = [CWDisplayMode]::MonitorId($screen.DeviceName)
                if ($id) {
                    $parts = $id -split ''#''
                    if ($parts.Count -ge 3) {
                        $instance = ''DISPLAY\'' + $parts[1] + ''\'' + $parts[2]
                        $matched = @($monitorIds | Where-Object { ($_.InstanceName -replace ''_\d+$'','''') -eq $instance })
                        if ($matched.Count -eq 1) {
                            $friendly = -join @($matched[0].UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
                            if ($friendly) { $name = $friendly }
                        }
                    }
                }
            } catch {}
            try { $mode = [CWDisplayMode]::Current($screen.DeviceName) } catch {}
            if ($mode -and $mode[2] -gt 1) { "$($name): $($mode[0])x$($mode[1]) | $($mode[2]) Hz" }
            else { "$($name): $($screen.Bounds.Width)x$($screen.Bounds.Height) | N/D" }
        }
    }
    function script:Get-CWHagsStatus {
        try {
            if (-not (''CWHagsNative'' -as [type])) {
                Add-Type -TypeDefinition @''
using System;
using System.Runtime.InteropServices;
public static class CWHagsNative {
 [StructLayout(LayoutKind.Sequential)]
 struct Luid { public uint Low; public int High; }
 [StructLayout(LayoutKind.Sequential)]
 struct Adapter { public uint Handle; public Luid Id; public uint Sources; public uint Precise; }
 [StructLayout(LayoutKind.Sequential)]
 struct EnumArgs { public uint Count; public IntPtr Adapters; }
 [StructLayout(LayoutKind.Sequential)]
 struct Query { public uint Handle; public uint Type; public IntPtr Data; public uint Size; }
 [DllImport("gdi32.dll")] static extern int D3DKMTEnumAdapters2(ref EnumArgs args);
 [DllImport("gdi32.dll")] static extern int D3DKMTQueryAdapterInfo(ref Query args);
 [DllImport("gdi32.dll")] static extern int D3DKMTCloseAdapter(ref uint handle);
 public static string Read() {
  EnumArgs e = new EnumArgs();
  D3DKMTEnumAdapters2(ref e);
  if(e.Count==0 || e.Count>256) return "Unknown";
  int stride=Marshal.SizeOf(typeof(Adapter)); uint capacity=e.Count;
  e.Adapters=Marshal.AllocHGlobal(stride*(int)capacity);
  IntPtr data=IntPtr.Zero;
  try {
   data=Marshal.AllocHGlobal(4);
   if(D3DKMTEnumAdapters2(ref e)!=0 || e.Count>capacity) return "Unknown";
   bool enabled=false,supported=false,failed=false,seen=false;
   for(int i=0;i<(int)e.Count;i++) {
    Adapter a=(Adapter)Marshal.PtrToStructure(IntPtr.Add(e.Adapters,i*stride),typeof(Adapter));
    try {
     Marshal.WriteInt32(data,0);
     Query q=new Query {Handle=a.Handle,Type=70,Data=data,Size=4};
     if(D3DKMTQueryAdapterInfo(ref q)!=0) {failed=true;continue;}
     seen=true; int flags=Marshal.ReadInt32(data);
     enabled |= (flags&2)!=0; supported |= (flags&1)!=0;
    } finally {D3DKMTCloseAdapter(ref a.Handle);}
   }
   if(enabled) return "Enabled";
   if(failed || !seen) return "Unknown";
   return supported ? "Disabled" : "Unsupported";
  } finally {if(data!=IntPtr.Zero) Marshal.FreeHGlobal(data); Marshal.FreeHGlobal(e.Adapters);}
 }
}
''@ -ErrorAction Stop
            }
            return [CWHagsNative]::Read()
        } catch { return ''Unknown'' }
    }
    function Get-CWDiagnosticData {
        $data = @('''','''','''')
        $unknown = ''N/D''
        if ($script:CWOptimized -and $null -ne $script:CWStaticDiag) {
            $data[0] = $script:CWStaticDiag
        } else {
        $biosCim = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
        $bios = Get-ItemProperty ''HKLM:\HARDWARE\DESCRIPTION\System\BIOS'' -ErrorAction SilentlyContinue
        $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        $fw = 0
        try {
            if (-not (''CWFirmwareNative'' -as [type])) {
                Add-Type -TypeDefinition @''
using System.Runtime.InteropServices;
public static class CWFirmwareNative {
    [DllImport("kernel32.dll", SetLastError=true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetFirmwareType(out uint firmwareType);
}
''@ -ErrorAction Stop
            }
            [uint32]$nativeFirmware = 0
            if ([CWFirmwareNative]::GetFirmwareType([ref]$nativeFirmware)) { $fw = $nativeFirmware }
        } catch {}
        if ($fw -notin 1,2) {
            $fw = (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Control'' -ErrorAction SilentlyContinue).PEFirmwareType
        }
        $mode = switch ($fw) { 1 {''Legacy''} 2 {''UEFI''} default {''N/D''} }
        $virt = if ($null -eq $cpu.VirtualizationFirmwareEnabled) { $unknown } else { [string]$cpu.VirtualizationFirmwareEnabled }
        $data[0] = "BIOS: $(if ($biosCim.SMBIOSBIOSVersion) { $biosCim.SMBIOSBIOSVersion } elseif ($bios.BIOSVersion) { $bios.BIOSVersion } else { ''N/D'' })`nBIOS Mode: $mode`nResizable BAR: N/D (driver confirmation required)`nVirtualization firmware: $virt"
            if ($script:CWOptimized) { $script:CWStaticDiag = $data[0] }
        }
        $hags = (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'' -ErrorAction SilentlyContinue).HwSchMode
        $hs = Get-CWHagsStatus
        if ($hs -eq ''Unknown'') {
            $hs = switch ($hags) { 2 {''Unknown (configured: on)''} 1 {''Unknown (configured: off)''} default {''Unknown''} }
        }
        $gm = (Get-ItemProperty ''HKCU:\Software\Microsoft\GameBar'' -ErrorAction SilentlyContinue).AutoGameModeEnabled
        $gs = switch ($gm) { 1 {''Enabled (configured)''} 0 {''Disabled (configured)''} default {''Default / N/D''} }
        $data[1] = "Hardware-accelerated GPU scheduling: $hs`nWindows Game Mode: $gs"
        $sb = $unknown
        try { $sb = [string](Confirm-SecureBootUEFI -ErrorAction Stop) } catch {}
        $dg = Get-CimInstance -Namespace root/Microsoft/Windows/DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
        $vbs = switch ($dg.VirtualizationBasedSecurityStatus) { 0 {''Disabled''} 1 {''Enabled, not running''} 2 {''Running''} default {''N/D''} }
        $mi = if ($null -eq $dg) { $unknown } elseif ($dg.SecurityServicesRunning -contains 2) { ''Running'' } elseif ($dg.SecurityServicesConfigured -contains 2) { ''Configured, not running'' } else { ''Not running'' }
        $ts = $unknown
        try {
            $bcd = & "$env:SystemRoot\System32\bcdedit.exe" /enum ''{current}'' 2>$null
            if ($LASTEXITCODE -eq 0) { $line = $bcd | Where-Object { $_ -match ''^\s*testsigning\s+'' } | Select-Object -First 1; if ($line) { $ts = ($line -replace ''^\s*testsigning\s+'','''').Trim() } else { $ts = ''Not explicitly configured'' } }
        } catch {}
        $data[2] = "Secure Boot: $sb`nTest signing: $ts`nVirtualization-based security: $vbs`nMemory integrity: $mi"
        try {
            $gpuDevices = @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass=''Display''" -ErrorAction Stop)
            foreach ($gpuDevice in $gpuDevices) {
                $resources = @(Get-CimAssociatedInstance -InputObject $gpuDevice -Association Win32_PnPAllocatedResource -ErrorAction SilentlyContinue | Where-Object { $_.CimClass.CimClassName -eq ''Win32_DeviceMemoryAddress'' })
                $large = @($resources | Where-Object { $_.EndingAddress -ge $_.StartingAddress -and ([decimal]$_.EndingAddress - [decimal]$_.StartingAddress + 1) -gt 256MB })
                if ($large.Count) { $data[0] += "`nPCIe large memory ($($gpuDevice.Name)): Detected (ReBAR not confirmed)" }
            }
        } catch {}
        try {
            $displays = @(Get-CWDisplayModes)
            if ($displays.Count -eq 0) { $data[0] += "`nMonitor: N/D" }
            foreach ($display in $displays) { $data[0] += "`nMonitor $display" }
        } catch {
            $data[0] += "`nMonitor: N/D"
        }
        if ($data[0] -match ''Detected \(ReBAR not confirmed\)'') {
            $data[0] = $data[0].Replace(''Resizable BAR: N/D (driver confirmation required)'',''Resizable BAR: Partial (driver confirmation required)'')
        }
        $tpm = $null
        try { $tpm = Get-CimInstance -Namespace root/cimv2/Security/MicrosoftTpm -ClassName Win32_Tpm -ErrorAction Stop } catch {}
        $data[2] += "`nTPM: $(if ($tpm.SpecVersion) { ($tpm.SpecVersion -split '','')[0] } else { ''N/D'' })"
        return $data
    }

$script:CWOptimized = $false
Get-CWDiagnosticData'
    function script:Show-CWDiagFallback {
        param([string]$Message)
        for ($i=0; $i -lt 3; $i++) {
            $control = $script:DiagControls[$i]
            if (-not $control) { continue }
            if (-not $control.Text) {
                $control.Text = @((@('BIOS: N/D','BIOS Mode: N/D','Resizable BAR: N/D','Virtualization firmware: N/D','Monitor: N/D') -join [Environment]::NewLine),(@('Hardware-accelerated GPU scheduling: N/D','Windows Game Mode: N/D') -join [Environment]::NewLine),(@('Secure Boot: N/D','Test signing: N/D','Virtualization-based security: N/D','Memory integrity: N/D','TPM: N/D') -join [Environment]::NewLine))[$i]
            }
            $control.Visibility = 'Visible'
            $control.TextWrapping = 'Wrap'
            $panel = $script:MainWindow.FindName("DiagRows$i")
            if ($panel) { $panel.Visibility = 'Collapsed' }
        }
        if ($Message) { Write-Log $Message 'Yellow' }
    }
    function script:Update-CWDiagnostics {
    if ($script:CWVerifiedPlan -ne 'PRO') { return }
        if ($script:CWDiagJob) { return }
        if ($script:CWDiagLastSuccess -and ([datetime]::UtcNow - $script:CWDiagLastSuccess).TotalSeconds -lt 5) { return }
        try {
            $script:CWDiagJob = [PowerShell]::Create()
            [void]$script:CWDiagJob.AddScript($script:CWDiagWorkerCode)
            $script:CWDiagAsync = $script:CWDiagJob.BeginInvoke()
            $script:CWDiagPoll.Start()
        } catch {
            if ($script:CWDiagJob) { $script:CWDiagJob.Dispose(); $script:CWDiagJob = $null }
            Write-Log "Diagnostic refresh failed: $($_.Exception.Message)" 'Yellow'
        }
    }
    function script:Render-CWDiagnostics {
        param($data)
        for ($i=0; $i -lt 3; $i++) { $script:DiagControls[$i].Text = [string]$data[$i] }
        if ($script:Language -eq 'es') {
            $dict = [ordered]@{'Hardware-accelerated GPU scheduling'='Programacion GPU por hardware';'Windows Game Mode'='Modo Juego de Windows';'Virtualization-based security'='Seguridad basada en virtualizacion';'Memory integrity'='Integridad de memoria';'Virtualization firmware'='Virtualizacion de firmware';'BIOS Mode'='Modo BIOS';'Secure Boot'='Arranque seguro';'Test signing'='Firma de prueba';'PCIe large memory'='Memoria PCIe ampliada';'Display ' = 'Pantalla ';'Unknown (configured: on)'='No detectado (configurado: si)';'Unknown (configured: off)'='No detectado (configurado: no)';'Unknown'='No detectado';'Unsupported'='No compatible';'Partial'='Parcial';'driver confirmation required'='requiere confirmacion del controlador';'Detected (ReBAR not confirmed)'='Detectada (ReBAR no confirmado)';'Not explicitly configured'='Sin configuracion explicita';'Enabled, not running'='Activado, no ejecutandose';'Configured, not running'='Configurado, no ejecutandose';'Not running'='No ejecutandose';'Enabled (configured)'='Activado (configurado)';'Disabled (configured)'='Desactivado (configurado)';'Default / N/D'='Predeterminado / N/D';'Enabled'='Activado';'Disabled'='Desactivado';'Running'='En ejecucion';'True'='Si';'False'='No'}
            foreach ($control in $script:DiagControls) { foreach ($key in $dict.Keys) { $control.Text = $control.Text.Replace($key,$dict[$key]) } }
        }
        for ($i = 0; $i -lt 3; $i++) {
            $panel = $script:MainWindow.FindName("DiagRows$i")
            $panel.Children.Clear()
            $panel.Visibility = 'Visible'
            foreach ($line in ($script:DiagControls[$i].Text -split '`n|\r?\n')) {
                $parts = $line -split ': ',2
                if ($parts.Count -ne 2) { continue }
                $row = New-Object Windows.Controls.DockPanel
                $row.Margin = '0,5,0,5'
                $value = New-Object Windows.Controls.TextBlock
                $value.Text = $parts[1]
                $value.FontWeight = 'SemiBold'
                $value.Foreground = if ($parts[0] -like 'Monitor *' -and $parts[1] -match ' Hz$') { [Windows.Media.Brushes]::Goldenrod } elseif ($parts[1] -match 'N/D|Unknown|No detectado|Partial|Parcial|Default|not running|not explicitly|Predeterminado|no ejecutandose|Sin configuracion') { [Windows.Media.Brushes]::Goldenrod } elseif ($parts[1] -match '^(Enabled|Running|True|Activado|En ejecucion|Si)$') { [Windows.Media.Brushes]::SeaGreen } elseif ($parts[1] -match '^(Disabled|Desactivado)$') { [Windows.Media.Brushes]::IndianRed } else { [Windows.Media.Brushes]::Gray }
                [Windows.Controls.DockPanel]::SetDock($value,'Right')
                [void]$row.Children.Add($value)
                $label = New-Object Windows.Controls.TextBlock
                $label.Text = $parts[0]
                $label.TextWrapping = 'Wrap'
                $label.SetBinding([Windows.Controls.TextBlock]::ForegroundProperty,(New-Object Windows.Data.Binding -Property @{Source=$script:DiagControls[$i];Path='Foreground'})) | Out-Null
                [void]$row.Children.Add($label)
                $row.Margin = '8,5,8,5'
                $frame = New-Object Windows.Controls.Border
                $frame.Background = [Windows.Media.Brushes]::Transparent
                $frame.BorderBrush = [Windows.Media.Brushes]::Transparent
                $frame.BorderThickness = '1'
                $frame.CornerRadius = '4'
                $layout = New-Object Windows.Controls.Grid
                [void]$layout.Children.Add($row)
                $led = New-Object Windows.Controls.Border
                $led.Width = 3
                $led.HorizontalAlignment = 'Left'
                $led.Margin = '1,4,0,4'
                $led.CornerRadius = '2'
                $led.Background = [Windows.Media.Brushes]::Gold
                $led.Visibility = 'Collapsed'
                $led.IsHitTestVisible = $false
                [void]$layout.Children.Add($led)
                $frame.Child = $layout
                $frame.Tag = $led
                $frame.Add_MouseEnter({
                    param($sender,$eventArgs)
                    $sender.Background = if ($script:IsDarkTheme) { [Windows.Media.BrushConverter]::new().ConvertFromString('#39301C') } else { [Windows.Media.BrushConverter]::new().ConvertFromString('#FFF3D1') }
                    $sender.BorderBrush = [Windows.Media.Brushes]::Goldenrod
                    $sender.Tag.Visibility = 'Visible'
                    $glow = New-Object Windows.Media.Effects.DropShadowEffect
                    $glow.Color = [Windows.Media.Colors]::Gold
                    $glow.BlurRadius = 7
                    $glow.ShadowDepth = 0
                    $glow.Opacity = 0.65
                    $sender.Tag.Effect = $glow
                })
                $frame.Add_MouseLeave({
                    param($sender,$eventArgs)
                    $sender.Background = [Windows.Media.Brushes]::Transparent
                    $sender.BorderBrush = [Windows.Media.Brushes]::Transparent
                    $sender.Tag.Visibility = 'Collapsed'
                    $sender.Tag.Effect = $null
                })
                [void]$panel.Children.Add($frame)
                $sep = New-Object Windows.Controls.Separator
                $sep.Opacity = 0.3
                [void]$panel.Children.Add($sep)
            }
            if ($panel.Children.Count -gt 0) { $script:DiagControls[$i].Visibility = 'Collapsed' }
        }

    }
    $script:DiagAutoCombo = $window.FindName('DiagAutoInterval')
    $script:DiagAutoCountdown = $window.FindName('DiagAutoCountdown')
    $script:DiagAutoDot = $window.FindName('DiagAutoDot')
    $script:DiagAutoProgress = $window.FindName('DiagAutoProgress')
    $script:CWDiagPoll = New-Object System.Windows.Threading.DispatcherTimer
    $script:CWDiagPoll.Interval = [TimeSpan]::FromMilliseconds(200)
    $script:CWDiagPoll.Add_Tick({
        if ($script:CWDiagJob -and $script:CWDiagAsync.IsCompleted) {
            $script:CWDiagPoll.Stop()
            try {
                $result = @($script:CWDiagJob.EndInvoke($script:CWDiagAsync))
                $groups = @($result | Where-Object { ([string]$_) -match ':' })
                if ($groups.Count -ge 3) {
                    $script:CWDiagCachedGroups = @($groups | Select-Object -Last 3 | ForEach-Object { [string]$_ })
                    Render-CWDiagnostics $script:CWDiagCachedGroups
                    $script:CWDiagLastSuccess = [datetime]::UtcNow
                    $script:DiagAutoFlashUntil = [datetime]::UtcNow.AddSeconds(1)
                } else {
                    $details = ($script:CWDiagJob.Streams.Error | ForEach-Object { $_.ToString() }) -join '; '
                    Write-Log ("Diagnostic worker returned " + $groups.Count + " groups: " + $details) 'Yellow'
                    if (-not $script:CWDiagCachedGroups) {
                        Render-CWDiagnostics @("BIOS: N/D`nBIOS Mode: N/D`nResizable BAR: N/D`nVirtualization firmware: N/D`nMonitor: N/D","Hardware-accelerated GPU scheduling: N/D`nWindows Game Mode: N/D","Secure Boot: N/D`nTest signing: N/D`nVirtualization-based security: N/D`nMemory integrity: N/D`nTPM: N/D")
                    }
                }
            } catch { if (-not $script:CWDiagCachedGroups) { Show-CWDiagFallback ("Diagnostic refresh failed: " + $_.Exception.Message) } else { Write-Log ('Diagnostic refresh failed: ' + $_.Exception.Message) 'Yellow' } }
            finally { $script:CWDiagJob.Dispose(); $script:CWDiagJob = $null; Sync-CWDiagAutoTimer }
        }
    })
    $window.Add_Closed({ $script:CWDiagPoll.Stop(); if ($script:CWDiagJob) { $script:CWDiagJob.Dispose() } })
    $script:DiagAutoTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:DiagAutoTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:CWOptimizedButton = $window.FindName('BtnOptimized')
    function script:Update-CWOptimizedButton {
        $script:CWOptimizedButton.Foreground = if ($script:CWOptimized) { [Windows.Media.Brushes]::Goldenrod } else { [Windows.Media.Brushes]::Gray }
        $script:CWOptimizedButton.ToolTip = if ($script:Language -eq 'en') {
            if ($script:CWOptimized) { 'Optimized mode: ON' } else { 'Optimized mode: OFF' }
        } else {
            if ($script:CWOptimized) { 'Modo optimizado: Activado' } else { 'Modo optimizado: Desactivado' }
        }
    }
    $script:CWOptimizedButton.Add_Click({
        $script:CWOptimized = -not $script:CWOptimized
        $script:CWStaticDiag = $null
        $script:DiagAutoTimer.Interval = if ($script:CWOptimized) { [TimeSpan]::FromSeconds(1) } else { [TimeSpan]::FromMilliseconds(250) }
        Update-CWOptimizedButton
    })
    Update-CWOptimizedButton
    $script:DiagAutoClock = New-Object System.Diagnostics.Stopwatch
    $script:DiagAutoFlashUntil = [datetime]::MinValue
    function script:Paint-CWDiagAuto {
        $seconds = [int]$script:DiagAutoCombo.SelectedItem.Tag
        $active = $seconds -gt 0 -and $script:MainTabsControl.SelectedIndex -eq 1
        $flash = [datetime]::UtcNow -lt $script:DiagAutoFlashUntil
        $color = if ($flash) { '#22A65A' } elseif ($active) { '#B89527' } else { '#888888' }
        $brush = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
        $script:DiagAutoDot.Fill = $brush
        $script:DiagAutoCountdown.Foreground = $brush
        $script:DiagAutoProgress.Foreground = $brush
        if ($active) {
            $left = [Math]::Max(0, [Math]::Ceiling($seconds - $script:DiagAutoClock.Elapsed.TotalSeconds))
            $script:DiagAutoCountdown.Text = '{0:00}:{1:00}' -f [Math]::Floor($left / 60), ($left % 60)
            $script:DiagAutoProgress.Value = [Math]::Min(100,100 * $left / $seconds)
        } else {
            $script:DiagAutoCountdown.Text = 'OFF'
            $script:DiagAutoProgress.Value = 0
        }
    }
    function script:Sync-CWDiagAutoTimer {
        $script:DiagAutoTimer.Stop()
        $script:DiagAutoClock.Restart()
        Paint-CWDiagAuto
        if ($script:MainTabsControl.SelectedIndex -eq 1 -and ([int]$script:DiagAutoCombo.SelectedItem.Tag -gt 0 -or [datetime]::UtcNow -lt $script:DiagAutoFlashUntil)) {
            $script:DiagAutoTimer.Start()
        }
    }
    function script:Invoke-CWDiagRefresh {
        $script:DiagAutoTimer.Stop()
        try {
            Update-CWDiagnostics
            $script:DiagAutoFlashUntil = [datetime]::UtcNow.AddSeconds(1)
        } catch {
            $script:DiagAutoFlashUntil = [datetime]::MinValue
        } finally { Sync-CWDiagAutoTimer }
    }
    $script:DiagAutoTimer.Add_Tick({
        if ($script:MainTabsControl.SelectedIndex -ne 1) { $script:DiagAutoTimer.Stop(); return }
        $seconds = [int]$script:DiagAutoCombo.SelectedItem.Tag
        if ($seconds -gt 0 -and $script:DiagAutoClock.Elapsed.TotalSeconds -ge $seconds) {
            Invoke-CWDiagRefresh
        } else {
            Paint-CWDiagAuto
            if ($seconds -eq 0 -and [datetime]::UtcNow -ge $script:DiagAutoFlashUntil) { $script:DiagAutoTimer.Stop() }
        }
    })
    $script:DiagAutoCombo.Add_SelectionChanged({ $script:DiagAutoFlashUntil = [datetime]::MinValue; Sync-CWDiagAutoTimer })
    $script:MainTabsControl.Add_SelectionChanged({ param($sender,$e) if ($e.Source -eq $sender) { $script:DiagAutoFlashUntil = [datetime]::MinValue; Sync-CWDiagAutoTimer } })
    $window.Add_Closed({ $script:DiagAutoTimer.Stop() })
    Show-CWDiagFallback
    $window.FindName('BtnDiagRefresh').Add_Click({ $script:CWStaticDiag = $null; $script:CWDiagLastSuccess = $null; Invoke-CWDiagRefresh })
    $window.FindName('BtnDiagCopy').Add_Click({ [System.Windows.Clipboard]::SetText(($script:DiagControls | ForEach-Object Text) -join [Environment]::NewLine) })
    $script:MainTabsControl.Add_SelectionChanged({ param($sender,$e) if ($e.Source -eq $sender -and $sender.SelectedIndex -eq 1 -and -not $script:CWDiagCachedGroups) { Update-CWDiagnostics } })
    $script:WindowsActivationStatus = $window.FindName('WindowsActivationStatus')
    $script:WindowsLicenseChannel = $window.FindName('WindowsLicenseChannel')
    $script:WindowsDisplayVersion = $window.FindName('WindowsDisplayVersion')
    $script:WindowsArchitecture = $window.FindName('WindowsArchitecture')
    function script:Update-CWActivationStatus {
        $script:WindowsActivationStatus.Foreground = [Windows.Media.Brushes]::Gray
        $script:WindowsLicenseChannel.Text = '-'
        try {
            $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
            $script:WindowsDisplayVersion.Text = [string]$cv.DisplayVersion
            $script:WindowsArchitecture.Text = if ([Environment]::Is64BitOperatingSystem) { '64 bits' } else { '32 bits' }
        } catch { }
        try {
            $products = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction Stop)
            $product = $products | Sort-Object -Property @{Expression={ $_.LicenseStatus -eq 1 }; Descending=$true} | Select-Object -First 1
            if ($null -eq $product) {
                $script:WindowsActivationStatus.Text = 'Sin licencia detectada / No license detected'
                return
            }
            $status = switch ([int]$product.LicenseStatus) {
                0 { 'No activado / Not activated' }
                1 { 'Activado / Activated' }
                2 { 'Periodo de gracia inicial / Initial grace period' }
                3 { 'Periodo de gracia adicional / Additional grace period' }
                4 { 'Periodo de gracia no genuino / Non-genuine grace period' }
                5 { 'Requiere activacion / Notification' }
                6 { 'Periodo de gracia extendido / Extended grace period' }
                default { 'Estado desconocido / Unknown status' }
            }
            $script:WindowsActivationStatus.Text = $status
            $script:WindowsActivationStatus.Foreground = if ($product.LicenseStatus -eq 1) { [Windows.Media.Brushes]::LimeGreen } else { [Windows.Media.Brushes]::OrangeRed }
            $script:WindowsLicenseChannel.Text = if ($product.Description -match 'RETAIL') { 'Retail' } elseif ($product.Description -match 'OEM') { 'OEM' } elseif ($product.Description -match 'VOLUME') { 'Volume' } else { 'Desconocida / Unknown' }
        } catch {
            $script:WindowsActivationStatus.Text = 'No se pudo consultar / Unable to query'
        }
    }
    $window.FindName('BtnRefreshActivation').Add_Click({ Update-CWActivationStatus })
    Update-CWActivationStatus
    $btnSelectAll   = $window.FindName('BtnSelectAll')
    $btnUnselectAll = $window.FindName('BtnUnselectAll')
    $btnApply       = $window.FindName('BtnApply')
    $btnUndo        = $window.FindName('BtnUndo')
    $btnUndoAll     = $window.FindName('BtnUndoAll')
    $btnBloatAll    = $window.FindName('BtnBloatAll')
    $btnCleanTemp   = $window.FindName('BtnCleanTemp')
    $script:CWDisksLiveTitle = $window.FindName('CWDisksLiveTitle')
    $script:CWDisksLiveBadge = $window.FindName('CWDisksLiveBadge')
    $script:CWDisksLiveTitle.Tag = 'CWDebloatDynamic'
    $script:CWDisksLiveBadge.Tag = 'CWDebloatDynamic'
    $script:CWDisksLiveBadge.Text = '...'
    $script:CWDisksCards = $window.FindName('CWDisksCards')
    $script:CWDisksCards.Add_SizeChanged({
        param($sender,$e)
        $columns = if ($sender.ActualWidth -ge 720) { 2 } else { 1 }
        if ($sender.Columns -ne $columns) { $sender.Columns = $columns }
    })
    Set-CWStartupStage 60 'Preparando monitoreo de discos...' 'Preparing drive monitoring...'
    $script:CWDisksStatus = $window.FindName('CWDisksStatus')
    $script:CWDisksHeading = $window.FindName('CWDisksHeading')
    $script:CWDisksHeading.Tag = 'CWDebloatDynamic'
    $script:CWDisksButton = $window.FindName('BtnCWScanDisks')
    $script:CWRefreshIcon = $window.FindName('CWRefreshIcon')
    $script:CWRefreshVector = $window.FindName('CWRefreshVector')
    $script:CWRefreshPath = $window.FindName('CWRefreshPath')
    $script:CWRefreshLabel = $window.FindName('CWRefreshLabel')
    $script:CWRefreshIcon.Tag = 'CWDebloatDynamic'
    $script:CWRefreshLabel.Tag = 'CWDebloatDynamic'
    $script:CWRefreshState = 'idle'
    $script:CWRefreshManual = $false
    $script:CWRefreshReset = New-Object Windows.Threading.DispatcherTimer
    $script:CWRefreshReset.Interval = [TimeSpan]::FromSeconds(2)
    $script:CWRefreshReset.Add_Tick({ $script:CWRefreshReset.Stop(); Set-CWRefreshVisual 'idle' })
    function script:Set-CWRefreshVisual {
        param([string]$State)
        $script:CWRefreshState = $State
        $en = $script:Language -eq 'en'
        $icon = $script:CWRefreshIcon
        $label = $script:CWRefreshLabel
        $brush = if ($State -eq 'done') { [Windows.Media.Brushes]::MediumSeaGreen } elseif ($State -eq 'error') { [Windows.Media.Brushes]::IndianRed } else { [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37') }
        $script:CWDisksButton.BorderBrush = $brush
        $icon.Foreground = $brush; $label.Foreground = $brush
        $script:CWRefreshPath.Stroke = $brush
        $script:CWRefreshPath.Data = [Windows.Media.Geometry]::Parse($(if ($State -eq 'busy') {'M 10,4 A 6,6 0 0 1 16,10 A 6,6 0 0 1 10,16 A 6,6 0 0 1 4,10'} else {'M 4,10 A 6,6 0 1 1 7,15.196 M 4,5 L 4,10 L 9,10'}))
        $icon.Visibility = if ($State -in @("done","error")) {"Visible"} else {"Collapsed"}
        $script:CWRefreshVector.Visibility = if ($State -in @("done","error")) {"Collapsed"} else {"Visible"}
        $script:CWRefreshPath.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty,$null)
        $script:CWRefreshPath.RenderTransform.Angle = 0
        switch ($State) {
            'busy' {
                $icon.Text = [string][char]0x27F2
                $label.Text = if ($en) {'REFRESHING...'} else {'ACTUALIZANDO...'}
                $animation = [Windows.Media.Animation.DoubleAnimation]::new(0,-360,[Windows.Duration]::new([TimeSpan]::FromMilliseconds(750)))
                $animation.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
                $script:CWRefreshPath.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty,$animation)
            }
            'done' { $icon.Text = [string][char]0x2713; $label.Text = if ($en) {'UPDATED'} else {'ACTUALIZADO'} }
            'error' { $icon.Text = '!'; $label.Text = if ($en) {'FAILED'} else {'ERROR'} }
            default { $icon.Text = [string][char]0x27F2; $label.Text = if ($en) {'REFRESH'} else {'ACTUALIZAR'} }
        }
    }
    $script:CWDisksButton.Add_Click({
        if (-not $script:CWRefreshAutomatic) {
            $script:CWRefreshReset.Stop()
            $script:CWRefreshManual = $true
            Set-CWRefreshVisual 'busy'
        }
        if ($script:CWDisksWorker) { return }
        if ($null -eq $script:CWDisksLastRows) { $script:CWDisksStatus.Text = if ($script:Language -eq 'en') {'Scanning...'} else {'Analizando...'} }
        $script:CWDisksWorker = [PowerShell]::Create()
        [void]$script:CWDisksWorker.AddScript({
            $physicalDisks = @()
            try { $physicalDisks = @(Get-PhysicalDisk -ErrorAction Stop) } catch {}
            if (-not $physicalDisks.Count) {
                foreach ($d in @(Get-CimInstance Win32_DiskDrive -ErrorAction Stop)) {
                    [pscustomobject]@{Name=[string]$d.Model; Media=[string]$d.MediaType; Bus=[string]$d.InterfaceType; Size=[math]::Round($d.Size/1GB,1); Health='Unknown'; Temperature=$null; Wear=$null; Hours=$null; Source='Windows CIM'}
                }
                return
            }
            foreach ($disk in $physicalDisks) {
                $smart = $null
                try { $smart = Get-StorageReliabilityCounter -PhysicalDisk $disk -ErrorAction Stop } catch {}
                if ($null -eq $smart) { try { $smart = $disk | Get-StorageReliabilityCounter -ErrorAction Stop } catch {} }
                $hours = $smart.PowerOnHours
                if ($null -eq $hours) { try { $counter = Get-CimAssociatedInstance -InputObject $disk -ResultClassName MSFT_StorageReliabilityCounter -ErrorAction Stop | Select-Object -First 1; $hours = $counter.PowerOnHours } catch {} }
                $temperature = $smart.Temperature
                $wear = $smart.Wear
                $healthStatus = [string]$disk.HealthStatus
                $source = 'Windows'
                if ([string]$disk.BusType -eq 'NVMe') {
                    try {
                        if (-not ('CWNativeNvme' -as [type])) {
                            Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class CWNativeNvme {
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
 static extern SafeFileHandle CreateFile(string path,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
 [DllImport("kernel32.dll", SetLastError=true)]
 static extern bool DeviceIoControl(SafeFileHandle h,uint code,byte[] input,uint inSize,byte[] output,uint outSize,out uint returned,IntPtr overlapped);
 static void Put(byte[] b,int o,uint v){Buffer.BlockCopy(BitConverter.GetBytes(v),0,b,o,4);}
 public static byte[] Read(int number) {
  using(var h=CreateFile(@"\\.\PhysicalDrive"+number,0,3,IntPtr.Zero,3,0,IntPtr.Zero)){
   if(h.IsInvalid)return null;
   foreach(uint property in new uint[]{50,49}){
    byte[] input=new byte[560], output=new byte[560]; uint n;
    Put(input,0,property); Put(input,8,3); Put(input,12,2); Put(input,16,2); Put(input,24,40); Put(input,28,512);
    if(!DeviceIoControl(h,0x2D1400,input,560,output,560,out n,IntPtr.Zero)||n<48)continue;
    uint offset=BitConverter.ToUInt32(output,24), len=BitConverter.ToUInt32(output,28);
    if(offset<40||offset>552||len<512||8UL+offset+512>n||8UL+offset+512>560)continue;
    byte[] log=new byte[512]; Buffer.BlockCopy(output,8+(int)offset,log,0,512); return log;
   }
   return null;
  }
 }
}
'@
                        }
                        $matchesDisk = @(Get-Disk -ErrorAction Stop | Where-Object { $_.SerialNumber -and $disk.SerialNumber -and $_.SerialNumber.Trim() -eq $disk.SerialNumber.Trim() })
                        if ($matchesDisk.Count -eq 1) {
                            $log = [CWNativeNvme]::Read([int]$matchesDisk[0].Number)
                            if ($log -and $log.Length -eq 512) {
                                $kelvin = [BitConverter]::ToUInt16($log,1)
                                if ($kelvin -gt 273 -and $kelvin -lt 403) { $temperature = $kelvin - 273; $source = 'NVMe SMART' }
                                if (-not @($log[136..143] | Where-Object {$_ -ne 0}).Count) { $hours = [BitConverter]::ToUInt64($log,128) }
                                $wear = [int]$log[5]
                            }
                        }
                    } catch {}
                }

                $tool = Get-Command smartctl.exe -CommandType Application -ErrorAction SilentlyContinue
                $exe = if ($tool) { $tool.Source } else { Join-Path $env:ProgramFiles 'smartmontools\bin\smartctl.exe' }
                if (Test-Path -LiteralPath $exe) {
                    try {
                        $physical = @(Get-Disk -ErrorAction Stop | Where-Object { $_.SerialNumber -and $disk.SerialNumber -and $_.SerialNumber.Trim() -eq $disk.SerialNumber.Trim() })
                        if ($physical.Count -eq 1) {
                            $json = (& $exe -a -j ("/dev/pd"+$physical[0].Number) 2>$null | Out-String) | ConvertFrom-Json -ErrorAction Stop
                            if ($json.serial_number -and $json.serial_number.Trim() -eq $disk.SerialNumber.Trim()) {
                                if ($null -ne $json.power_on_time.hours) { $hours = $json.power_on_time.hours; $source = 'SMART' }
                                if ($json.temperature.current -gt 0 -and $json.temperature.current -lt 130) { $temperature = $json.temperature.current; $source = 'SMART' }
                                if ($null -ne $json.nvme_smart_health_information_log.percentage_used) { $wear = $json.nvme_smart_health_information_log.percentage_used }
                                if ($json.smart_status.passed -eq $false) { $healthStatus = "Unhealthy" }
                            }
                        }
                    } catch {}
                }
                [pscustomobject]@{Name=$disk.FriendlyName; Media=$disk.MediaType; Bus=$disk.BusType; Size=[math]::Round($disk.Size/1GB,1); Health=$healthStatus; Temperature=$temperature; Wear=$wear; Hours=$hours; Source=$source}
            }
        })
        try {
            $script:CWDisksAsync = $script:CWDisksWorker.BeginInvoke()
            $script:CWDisksTimer.Start()
        } catch {
            $script:CWDisksWorker.Dispose(); $script:CWDisksWorker = $null
            $script:CWDisksStatus.Text = "SMART: $($_.Exception.Message)"
            if ($script:CWRefreshManual) {
                $script:CWRefreshManual = $false
                Set-CWRefreshVisual 'error'
                $script:CWRefreshReset.Start()
            }
        }
    })
    $script:CWDisksTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWDisksTimer.Interval = [TimeSpan]::FromMilliseconds(200)
    $script:CWDisksTimer.Add_Tick({
        if (-not $script:CWDisksAsync.IsCompleted) { return }
        $script:CWDisksTimer.Stop()
        $refreshSucceeded = $false
        try {
            $rows = @($script:CWDisksWorker.EndInvoke($script:CWDisksAsync) | Where-Object { $_.Name -and $_.PSObject.Properties['Size'] })
            if ($rows.Count -gt 0 -or $null -eq $script:CWDisksLastRows) { $script:CWDisksLastRows = $rows; $script:CWDisksReadAt = Get-Date }
            $script:CWDisksLiveBadge.Text = ([string][char]0x25CF) + " LIVE"
            $script:CWDisksLiveBadge.Foreground = [Windows.Media.Brushes]::MediumSeaGreen
            Render-CWDisks
            $refreshSucceeded = $rows.Count -gt 0
            if ($script:CWDisksWorker.HadErrors) {
                foreach ($readError in $script:CWDisksWorker.Streams.Error) { Write-Log ("SMART provider: " + $readError.ToString()) 'Yellow' }
            }
            if (-not $refreshSucceeded) { $script:CWDisksStatus.Text = if ($script:Language -eq 'en') {'No fresh drive data'} else {'Sin datos nuevos de discos'} }
        } catch { foreach ($view in $script:CWDisksViews) { $view.LiveBadge.Text = "OFF"; $view.LiveBadge.Foreground = [Windows.Media.Brushes]::IndianRed }; $script:CWDisksLiveBadge.Text = "OFF"; $script:CWDisksLiveBadge.Foreground = [Windows.Media.Brushes]::IndianRed; $script:CWDisksStatus.Text = "Error: $($_.Exception.Message)"; Write-Log ("SMART: " + $_.Exception.Message) 'Yellow' }
        finally {
            $script:CWDisksWorker.Dispose(); $script:CWDisksWorker=$null
            if ($script:CWRefreshManual) {
                $script:CWRefreshManual = $false
                Set-CWRefreshVisual $(if ($refreshSucceeded) {'done'} else {'error'})
                $script:CWRefreshReset.Start()
            }
        }
    })
    function script:Render-CWDisks {
        param([string]$DiskLanguage = $script:Language)
        $en = $DiskLanguage -eq 'en'
        $script:CWDisksLiveTitle.Text = $(if ($en) {'  REAL-TIME MONITORING'} else {'  MONITOREO EN TIEMPO REAL'})
        $script:CWDisksTab.Header = if ($en) {'Drives'} else {'Discos'}
        $script:CWDisksHeading.Text = if ($en) {'DRIVES'} else {'DISCOS'}
        if ($null -eq $script:CWDisksLastRows) {
            $script:CWDisksStatus.Text = if ($en) {'Scanning...'} else {'Analizando...'}
            return
        }
        $rows = @($script:CWDisksLastRows)
        if ($rows.Count -eq 0) {
            $script:CWDisksCards.Children.Clear()
            $script:CWDisksViews = @()
            $script:CWDisksSignature = $null
            $script:CWDisksStatus.Text = if ($en) {'No drives detected. Click Refresh to retry.'} else {'No se detectaron discos. Pulsa Actualizar para reintentar.'}
            return
        }
        $signature = ($rows | ForEach-Object { "$($_.Name)|$($_.Bus)|$($_.Size)" }) -join ';'
        if ($script:CWDisksSignature -ne $signature -or $script:CWDisksViews.Count -ne $rows.Count) {
            $script:CWDisksCards.Children.Clear()
            $script:CWDisksViews = @()
            $script:CWDisksSignature = $signature
        }
        $index = 0
            foreach ($disk in $rows) {
                if ($index -lt $script:CWDisksViews.Count) {
                    $view = $script:CWDisksViews[$index]
                } else { $view = $null }
                $temp = if ($null -ne $disk.Temperature -and $disk.Temperature -gt 0 -and $disk.Temperature -lt 130) {"$($disk.Temperature) $([char]0x00B0)C"} else {'N/D'}
                $hasWear = $null -ne $disk.Wear -and $disk.Wear -ge 0 -and $disk.Wear -le 255
                $life = if ($hasWear) { [math]::Max(0,100-[double]$disk.Wear) } else { 0 }
                $wear = if ($hasWear) {"$($disk.Wear)%"} else {'N/D'}
                $hours = if ($null -ne $disk.Hours -and $disk.Hours -ge 0 -and $disk.Hours -lt 4294967295) {"$($disk.Hours) h"} else {'N/D'}
                $state = if ($disk.Health -eq 'Unhealthy' -or ($hasWear -and $disk.Wear -ge 100)) {'bad'} elseif ($disk.Health -eq 'Warning' -or ($hasWear -and $disk.Wear -ge 80)) {'warning'} elseif ($disk.Health -eq 'Healthy') {'good'} else {'unknown'}
                $color = switch ($state) { 'good' {'#45CF83'} 'warning' {'#E5C04B'} 'bad' {'#F06464'} default {'#999999'} }
                $health = switch ($state) { 'good' {if ($en) {'Good health'} else {'Estado bueno'}} 'warning' {if ($en) {'Caution'} else {'Estado de alerta'}} 'bad' {if ($en) {'Bad health'} else {'Estado malo'}} default {if ($en) {'Unknown health'} else {'Estado desconocido'}} }
                $brush = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
                if (-not $view) {
                    $card = New-Object Windows.Controls.Border
                    $card.CornerRadius = [Windows.CornerRadius]::new(7)
                    $card.BorderThickness = [Windows.Thickness]::new(1)
                    $card.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString('#353535')
                    $card.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#191919')
                    $card.Padding = [Windows.Thickness]::new(14)
                    $card.Margin = [Windows.Thickness]::new(0,0,10,10)
                    $stack = New-Object Windows.Controls.StackPanel
                    $parts = @{}
                    foreach ($key in @('Title','Temp','Health','Life','Meta','Stamp','LiveTitle','LiveBadge')) {
                        $t = New-Object Windows.Controls.TextBlock
                        $t.FontFamily = 'Segoe UI'
                        $t.Tag = 'CWDebloatDynamic'
                        $t.TextWrapping = 'Wrap'
                        $t.FontSize = 12
                        $t.Foreground = [Windows.Media.Brushes]::LightGray
                        $t.Margin = [Windows.Thickness]::new(0,0,0,5)
                        $parts[$key] = $t
                    }
                    $parts.Title.FontWeight = 'SemiBold'
                    $parts.Title.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
                    $parts.Temp.FontSize = 24
                    $parts.Temp.Foreground = [Windows.Media.Brushes]::WhiteSmoke
                    foreach ($key in @('Title','Temp','Health','Life')) { [void]$stack.Children.Add($parts[$key]) }
                    $bar = New-Object Windows.Controls.ProgressBar
                    $bar.Minimum=0; $bar.Maximum=100; $bar.Height=5
                    $bar.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#303030')
                    [void]$stack.Children.Add($bar)
                    $details = New-Object Windows.Controls.Expander
                    $details.Foreground = [Windows.Media.Brushes]::LightGray
                    $details.Margin = [Windows.Thickness]::new(0,8,0,0)
                    $detailStack = New-Object Windows.Controls.StackPanel
                    [void]$detailStack.Children.Add($parts.Meta)
                    [void]$detailStack.Children.Add($parts.Stamp)
                    $details.Content = $detailStack
                    [void]$stack.Children.Add($details)
                    $card.Child = $stack
                    [void]$script:CWDisksCards.Children.Add($card)
                    $view = @{Title=$parts.Title; Temp=$parts.Temp; Health=$parts.Health; Life=$parts.Life; Meta=$parts.Meta; Stamp=$parts.Stamp; LiveTitle=$parts.LiveTitle; LiveBadge=$parts.LiveBadge; Bar=$bar; Details=$details}
                    $script:CWDisksViews += $view
                }
                $view.Title.Text = ([string][char]0x25A3) + " " + $disk.Name
                $view.Temp.Text = $temp
                $view.Health.Text = ([string][char]0x25CF) + " " + $health
                $view.Health.Foreground = $brush
                $view.Life.Text = $(if ($en) {'Remaining life: '} else {'Vida ' + [char]0x00FA + 'til: '}) + $(if ($hasWear) {"$life%"} else {'N/D'})
                $view.Life.Foreground = $brush
                $view.Bar.Value = $life
                $view.Bar.Foreground = $brush
                $view.Bar.Visibility = if ($hasWear) {'Visible'} else {'Collapsed'}
                $view.Details.Header = if ($en) {'SMART details'} else {'Detalles SMART'}
                $view.Meta.Text = "$($disk.Media) / $($disk.Bus) | $($disk.Size) GB | $($disk.Source)" + [Environment]::NewLine + $(if ($en) {"Power-on hours: $hours | Wear: $wear"} else {"Horas: $hours | Desgaste: $wear"})
                $view.Stamp.Text = $script:CWDisksReadAt.ToString('HH:mm:ss')
                $index++
            }
            $script:CWDisksStatus.Tag = "CWDebloatDynamic"
            $script:CWDisksStatus.Foreground = [Windows.Media.Brushes]::SeaGreen
            $script:CWDisksStatus.Text = $(if ($en) {"Automatic refresh"} else {("Actualizaci" + [char]0x00F3 + "n autom" + [char]0x00E1 + "tica")}) + " | $($rows.Count) SSD / HDD | SMART LIVE | " + $script:CWDisksReadAt.ToString("HH:mm:ss")
    }
    $script:CWDisksTab = $window.FindName('CWDisksTab')
    $script:CWDisksViews = @()
    $script:CWDisksSignature = $null
    $script:CWDisksLastRows = $null
    try {
        $inventory = @(Get-CimInstance -ClassName Win32_DiskDrive -OperationTimeoutSec 5 -ErrorAction Stop | ForEach-Object {
            [pscustomobject]@{Name=[string]$_.Model; Media=[string]$_.MediaType; Bus=[string]$_.InterfaceType; Size=[math]::Round($_.Size/1GB,1); Health='Unknown'; Temperature=$null; Wear=$null; Hours=$null; Source='Windows CIM'}
        })
        if ($inventory.Count) {
            $script:CWDisksLastRows = $inventory
            $script:CWDisksReadAt = Get-Date
        }
    } catch { Write-Warning ('Disk inventory: ' + $_.Exception.Message) }
    $script:CWDisksButton.Tag='CWDebloatDynamic'
    $script:CWDisksStatus.Tag='CWDebloatDynamic'
    $script:CWDisksTab.Tag=[string][char]0xE7F1
    $script:CWDisksAuto = New-Object Windows.Threading.DispatcherTimer
    $script:CWDisksAuto.Interval = [TimeSpan]::FromSeconds(3)
    $script:CWDisksAuto.Add_Tick({
        $active = $script:CWDisksTab.IsSelected -and $script:MainWindow.WindowState -ne 'Minimized'
        $script:CWDisksAuto.Interval = if ($active) { [TimeSpan]::FromSeconds(3) } else { [TimeSpan]::FromSeconds(10) }
        if ($active -and -not $script:CWDisksWorker) {
            $script:CWRefreshAutomatic = $true; try { $script:CWDisksButton.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) } finally { $script:CWRefreshAutomatic = $false }
        }
    })
    $script:CWDisksAuto.Start()
    $script:MainTabsControl.Add_SelectionChanged({
        param($sender,$e)
        if ($script:CWDisksTab.IsSelected -and -not $script:CWDisksWorker) {
            $script:CWRefreshAutomatic = $true; try { $script:CWDisksButton.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) } finally { $script:CWRefreshAutomatic = $false }
        }
    })
    try { Render-CWDisks } catch { $script:CWDisksStatus.Text = 'SMART UI: ' + $_.Exception.Message; Write-Warning $script:CWDisksStatus.Text }
    $window.Add_Loaded({
        if (-not $script:CWDisksWorker) {
            $script:CWRefreshAutomatic = $true; try { $script:CWDisksButton.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) } finally { $script:CWRefreshAutomatic = $false }
        }
    })
    $copySystemInfo = $window.FindName('BtnCopySystemInfo')
    Set-CWStartupStage 68 'Configurando herramientas...' 'Configuring tools...'
    $copySystemInfo.Add_Click({
        try {
            $lines = New-Object 'System.Collections.Generic.List[string]'
            $lines.Add('CW-WinOptimizer | System Info')
            foreach ($cpu in @(Get-CimInstance Win32_Processor -ErrorAction Stop)) { $lines.Add("CPU: $($cpu.Name)") }
            foreach ($gpu in @(Get-CimInstance Win32_VideoController -ErrorAction Stop)) {
                $lines.Add("GPU: $($gpu.Name) | Driver: $($gpu.DriverVersion)")

            }
            try {
                $monitors = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction Stop | Where-Object Active)
                $modes = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorListedSupportedSourceModes -ErrorAction SilentlyContinue)
                foreach ($monitor in $monitors) {
                    $name = -join @($monitor.UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
                    if (-not $name) { $name = 'Unknown monitor' }
                    $mode = $modes | Where-Object { $_.InstanceName -eq $monitor.InstanceName } | Select-Object -First 1
                    $rates = @($mode.MonitorSourceModes | ForEach-Object { if ($_.VerticalRefreshRateDenominator) { [math]::Round($_.VerticalRefreshRateNumerator / $_.VerticalRefreshRateDenominator, 1) } })
                    $maxRate = ($rates | Measure-Object -Maximum).Maximum
                    $lines.Add("Monitor: $name | EDID maximum refresh: $(if ($maxRate) { "$maxRate Hz" } else { 'Unavailable' })")
                }
                Add-Type -AssemblyName System.Windows.Forms
                foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
                    $role = if ($screen.Primary) { 'Primary' } else { 'Secondary' }
                    $lines.Add("Display: $($screen.DeviceName) | $role | $($screen.Bounds.Width)x$($screen.Bounds.Height)")
                }
            } catch { $lines.Add('Monitor details unavailable') }
            $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
            $total = ($ram | Measure-Object Capacity -Sum).Sum
            $speeds = ($ram | ForEach-Object { if ($_.ConfiguredClockSpeed) { $_.ConfiguredClockSpeed } else { $_.Speed } } | Sort-Object -Unique) -join ', '
            $lines.Add("RAM: $([math]::Round($total / 1GB, 1)) GB | $speeds MT/s")
            $board = Get-CimInstance Win32_BaseBoard -ErrorAction Stop | Select-Object -First 1
            $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
            $biosReg = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS' -ErrorAction SilentlyContinue
            $biosVersion = @($bios.SMBIOSBIOSVersion; $biosReg.BIOSVersion; $bios.Version) | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | Select-Object -First 1
            if (-not $biosVersion) { $biosVersion = 'Unavailable' }
            $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
            $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
            $lines.Add("Motherboard: $($board.Manufacturer) $($board.Product)")
            $lines.Add("BIOS: $biosVersion")
            $lines.Add("OS: $($os.Caption) | $($cv.DisplayVersion) | Build $($os.BuildNumber) | $($os.OSArchitecture)")
            Update-CWDiagnostics
            foreach ($diag in $script:DiagControls) { $lines.Add($diag.Text) }
            [System.Windows.Clipboard]::SetText(($lines -join [Environment]::NewLine))
            Write-Log 'System info copied / Informacion del sistema copiada.' 'Green'
        } catch { Write-Log "System info: $($_.Exception.Message)" 'Yellow' }
    })
    $btnExportReport = $window.FindName('BtnExportReport')
    $script:CWPerfMetrics = $window.FindName('CWPerfMetrics')
    $script:CWPerfStatus = $window.FindName('CWPerfStatus')
    $script:CWPerfTitle = $window.FindName('CWPerfTitle')
    $script:CWPerfModules = $window.FindName('CWPerfModules')
    function script:Update-CWPerfLanguage {
        $en = $script:Language -eq 'en'
        $script:CWPerfTitle.Text = if ($en) {'SMART PERFORMANCE'} else {'RENDIMIENTO INTELIGENTE'}
        $script:CWPerfStatus.Text = if ($en) {'Automatic | FREE / PRO'} else {'Automatico | FREE / PRO'}
        $script:CWPerfModules.Children.Clear()
        $names = if ($en) {@('Smart Cache','Lazy Loading','Fast Diagnostics','Smart Refresh','Adaptive Monitoring','Smart Shutdown')} else {@('Cache inteligente','Carga bajo demanda','Diagnostico rapido','Actualizacion inteligente','Monitoreo adaptativo','Cierre inteligente')}
        for ($i=0; $i -lt $names.Count; $i++) {
            $row = New-Object Windows.Controls.StackPanel
            $row.Orientation = 'Horizontal'
            $row.Margin = '0,4,0,4'
            $led = New-Object Windows.Shapes.Ellipse
            $led.Width = 8; $led.Height = 8; $led.Margin = '0,0,9,0'
            $enabled = ($i -ne 2 -or $script:CWVerifiedPlan -eq 'PRO')
            $led.Fill = if ($enabled) {[Windows.Media.Brushes]::Goldenrod} else {[Windows.Media.Brushes]::Gray}
            if ($enabled) {
                $glow = New-Object Windows.Media.Effects.DropShadowEffect
                $glow.Color = [Windows.Media.Colors]::Goldenrod
                $glow.BlurRadius = 9; $glow.ShadowDepth = 0; $glow.Opacity = 0.65
                $led.Effect = $glow
            }
            $label = New-Object Windows.Controls.TextBlock
            $label.Tag = 'CWDebloatDynamic'
            $label.Text = $names[$i] + $(if ($i -eq 2) {' (PRO)'} else {''})
            [void]$row.Children.Add($led)
            [void]$row.Children.Add($label)
            [void]$script:CWPerfModules.Children.Add($row)
        }
    }
    Update-CWPerfLanguage
    $script:CWPerfLastCpu = $null
    $script:CWPerfLastAt = [datetime]::UtcNow
    $script:CWPerfTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWPerfTimer.Interval = [TimeSpan]::FromSeconds(3)
    $script:CWPerfTimer.Add_Tick({
        if ($script:MainWindow.WindowState -eq 'Minimized' -or -not $script:CWPerfMetrics.IsVisible) { $script:CWPerfLastCpu = $null; return }
        try {
            $p = [Diagnostics.Process]::GetCurrentProcess()
            try {
                $now = [datetime]::UtcNow
                $cpu = $p.TotalProcessorTime.TotalSeconds
                $ram = [math]::Round($p.WorkingSet64 / 1MB,1)
                $usage = '--'
                if ($null -ne $script:CWPerfLastCpu) {
                    $elapsed = ($now - $script:CWPerfLastAt).TotalSeconds
                    if ($elapsed -gt 0) { $usage = [math]::Round(100 * ($cpu - $script:CWPerfLastCpu) / ($elapsed * [Environment]::ProcessorCount),1) }
                }
                $script:CWPerfLastCpu = $cpu
                $script:CWPerfLastAt = $now
                $script:CWPerfMetrics.Text = "CPU: $usage% | RAM: $ram MB"
                $script:CWPerfStatus.Text = if ($script:Language -eq 'en') {'Automatic | FREE / PRO | Adaptive refresh'} else {'Automatico | FREE / PRO | Actualizacion adaptativa'}
            } finally { $p.Dispose() }
        } catch {}
    })
    $script:CWPerfTimer.Start()
    $window.Add_Closed({ $script:CWPerfTimer.Stop() })
    $btnExportSettings = $window.FindName('BtnExportSettings')
    $btnImportSettings = $window.FindName('BtnImportSettings')
    $script:ClockText = $window.FindName('ClockText')
    $script:DateText = $window.FindName('DateText')
    Update-CWClock
    $languageToggle = $window.FindName('BtnLanguageToggle')
    $script:MainWindow = $window
    $btnCheckUpdates = $window.FindName('BtnCheckUpdates')
    if ($btnCheckUpdates) {
        $btnCheckUpdates.Add_Click({
            $en = $script:Language -eq 'en'
            $installed = 'v' + $script:Version
            $remote = '-'
            $offer = $false
            $url = 'https://github.com/chrisforj/CW-WinOptimizer/releases'
            $accent = '#D4AF37'
            try {
                $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/chrisforj/CW-WinOptimizer/releases/latest' -Headers @{'User-Agent'='CW-WinOptimizer'; 'Accept'='application/vnd.github+json'} -TimeoutSec 8 -ErrorAction Stop
                $tag = [string]$release.tag_name
                if ($tag -notmatch '^v?(\d+\.\d+(\.\d+){0,2})$') { throw 'Invalid release version' }
                $remote = $tag
                $latest = [version]$Matches[1]
                $current = [version]$script:Version
                if ($latest -gt $current) {
                    $headline = if ($en) { 'Update available' } else { 'Actualizacion disponible' }
                    $detail = if ($en) { 'Open GitHub to download the new release.' } else { 'Abre GitHub para descargar la nueva version.' }
                    $offer = $true
                    $url += '/latest'
                } else {
                    $headline = if ($en) { 'You are up to date!' } else { 'Tu programa esta actualizado!' }
                    $detail = if ($en) { 'No newer stable release is available.' } else { 'No hay una version estable mas reciente.' }
                    $accent = '#65C99A'
                }
            } catch {
                $notFound = $false
                try { $notFound = ([int]$_.Exception.Response.StatusCode -eq 404) } catch {}
                $headline = if ($notFound) { if ($en) { 'No stable release yet' } else { 'Sin version estable publicada' } } else { if ($en) { 'Unable to check updates' } else { 'No se pudo consultar GitHub' } }
                $detail = if ($en) { 'Visit GitHub Releases for more information.' } else { 'Consulta GitHub Releases para mas informacion.' }
                $offer = $true
            }
            [xml]$updateXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CW-WinOptimizer Update" Width="460" SizeToContent="Height" ResizeMode="NoResize" WindowStartupLocation="CenterOwner" ShowInTaskbar="False" Background="#141414" Foreground="#F4F4F4" FontFamily="Segoe UI">
  <Border BorderBrush="#80651D" BorderThickness="1" Padding="24">
    <StackPanel>
      <TextBlock Text="CW-WinOptimizer  /  UPDATE" Foreground="#D4AF37" FontWeight="Bold" FontSize="14"/>
      <Separator Background="#80651D" Margin="0,14,0,18"/>
      <TextBlock x:Name="UpdateHeadline" FontSize="22" FontWeight="SemiBold" TextWrapping="Wrap"/>
      <TextBlock x:Name="UpdateDetail" Foreground="#C8C8C8" TextWrapping="Wrap" Margin="0,8,0,18"/>
      <Border Background="#202020" CornerRadius="6" Padding="14">
        <StackPanel>
          <TextBlock x:Name="InstalledLabel" Margin="0,0,0,6"/>
          <TextBlock x:Name="LatestLabel"/>
          <TextBlock Text="GitHub / Stable" Foreground="#D4AF37" Margin="0,10,0,0"/>
        </StackPanel>
      </Border>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,22,0,0">
        <Button x:Name="OpenRelease" Background="#D4AF37" Foreground="#141414" BorderBrush="#D4AF37" Padding="14,8" Margin="0,0,8,0"/>
        <Button x:Name="CloseUpdate" Background="#292929" Foreground="#F4F4F4" BorderBrush="#80651D" Padding="14,8" IsCancel="True"/>
      </StackPanel>
    </StackPanel>
  </Border>
</Window>
'@
            $reader = New-Object System.Xml.XmlNodeReader $updateXaml
            $dialog = [Windows.Markup.XamlReader]::Load($reader)
            $dialog.Owner = $script:MainWindow
            $dialog.FindName('UpdateHeadline').Text = $headline
            $dialog.FindName('UpdateHeadline').Foreground = $accent
            $dialog.FindName('UpdateDetail').Text = $detail
            $dialog.FindName('InstalledLabel').Text = if ($en) { "Installed: $installed" } else { "Version instalada: $installed" }
            $dialog.FindName('LatestLabel').Text = if ($en) { "Latest: $remote" } else { "Ultima version: $remote" }
            $open = $dialog.FindName('OpenRelease')
            $open.Content = if ($en) { 'Open GitHub' } else { 'Abrir GitHub' }
            $open.Tag = $url
            $open.Add_Click({ param($sender,$e) Start-Process ([string]$sender.Tag) })
            if (-not $offer) { $open.Visibility = 'Collapsed' }
            $close = $dialog.FindName('CloseUpdate')
            $close.Content = if ($en) { 'OK' } else { 'Aceptar' }
            $close.Add_Click({ param($sender,$e) [System.Windows.Window]::GetWindow($sender).Close() })
            $dialog.ShowDialog() | Out-Null
        })
    }
    $btnThemeToggle = $window.FindName('BtnThemeToggle')
    if ($btnThemeToggle) {
        $btnThemeToggle.Add_Click({ Set-CWTheme -Window $script:MainWindow -Dark (-not $script:IsDarkTheme); if (Get-Command Update-CWDebloatRows -ErrorAction SilentlyContinue) { Update-CWDebloatRows } })
    }
    $initialDark = $true
    try {
        $personalize = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop
        $initialDark = ($personalize.AppsUseLightTheme -eq 0)
    } catch {}
    Set-CWTheme -Window $window -Dark $initialDark

    $panelMap = @{
        'Privacidad' = $window.FindName('PanelPrivacidad')
        'Desbloat'   = $window.FindName('PanelDesbloat')
        'Gaming'     = $window.FindName('PanelGaming')
        'Servicios'  = $window.FindName('PanelServicios')
    }
    foreach ($tabName in @('Privacidad','Desbloat','Gaming','Servicios')) {
        $panel = $panelMap[$tabName]
        $items = $script:Catalog | Where-Object Tab -eq $tabName
        if ($tabName -ne 'Desbloat') {
            $CWSectionActions = New-Object Windows.Controls.WrapPanel
            $CWSectionActions.Margin = '8,8,8,12'
            foreach ($action in @('Marcar todo','Desmarcar todo','APLICAR SELECCION','DESHACER SELECCION')) {
                $sectionButton = New-Object Windows.Controls.Button
                $sectionButton.Content = $action
                $sectionButton.Tag = @{Section=$tabName; Action=$action}
                $sectionButton.Margin = '0,0,8,6'
                $sectionButton.Padding = '12,8,12,8'
                $sectionButton.BorderBrush = [Windows.Media.Brushes]::Goldenrod
                $sectionButton.Add_Click({
                    param($sender,$eventArgs)
                    $section = $sender.Tag.Section
                    switch ($sender.Tag.Action) {
                        'Marcar todo' { foreach ($item in $script:Catalog) { if ($item.Tab -eq $section) { $script:CheckBoxes[$item.Id].IsChecked = $true } } }
                        'Desmarcar todo' { foreach ($item in $script:Catalog) { if ($item.Tab -eq $section) { $script:CheckBoxes[$item.Id].IsChecked = $false } } }
                        'APLICAR SELECCION' { Invoke-Apply -Section $section }
                        'DESHACER SELECCION' { Invoke-UndoSelected -Section $section }
                    }
                })
                [void]$CWSectionActions.Children.Add($sectionButton)
            }
            [void]$panel.Children.Add($CWSectionActions)
        }
        if ($tabName -eq 'Desbloat') {
            $debloatGroups = @{}
            $heading = New-Object System.Windows.Controls.TextBlock
            $heading.Text = 'Debloat de Windows'
            $heading.FontSize = 26
            $heading.FontWeight = 'Bold'
            $heading.Margin = New-Object System.Windows.Thickness 8,8,8,4
            $panel.Children.Add($heading) | Out-Null
            $subtitle = New-Object System.Windows.Controls.TextBlock
            $subtitle.Text = 'Selecciona las aplicaciones que deseas gestionar.'
            $subtitle.Margin = New-Object System.Windows.Thickness 8,0,8,12
            $panel.Children.Add($subtitle) | Out-Null
            $optCard = New-Object Windows.Controls.Border
            $optCard.Tag = 'CWDebloatCard'
            $optCard.CornerRadius = '14'
            $optCard.Padding = '14'
            $optCard.Margin = '8,0,8,12'
            $optCard.BorderThickness = '1'
            $optLayout = New-Object Windows.Controls.DockPanel
            $optActive = New-Object Windows.Controls.TextBlock
            $optActive.FontWeight = 'SemiBold'
            $optActive.VerticalAlignment = 'Center'
            [Windows.Controls.DockPanel]::SetDock($optActive,'Right')
            [void]$optLayout.Children.Add($optActive)
            $optIcon = New-Object Windows.Controls.TextBlock
            $optIcon.Text = [string][char]0x26A1
            $optIcon.FontSize = 23
            $optIcon.Margin = '0,0,12,0'
            $optIcon.VerticalAlignment = 'Center'
            [Windows.Controls.DockPanel]::SetDock($optIcon,'Left')
            [void]$optLayout.Children.Add($optIcon)
            $optText = New-Object Windows.Controls.StackPanel
            $optTitle = New-Object Windows.Controls.TextBlock
            $optTitle.FontWeight = 'Bold'
            $optTitle.FontSize = 15
            $optSubtitle = New-Object Windows.Controls.TextBlock
            $optSubtitle.Margin = '0,4,0,0'
            [void]$optText.Children.Add($optTitle)
            [void]$optText.Children.Add($optSubtitle)
            [void]$optLayout.Children.Add($optText)
            $optCard.Child = $optLayout
            [void]$panel.Children.Add($optCard)
            $script:CWDebloatOpt = @{Title=$optTitle; Subtitle=$optSubtitle; Active=$optActive; Icon=$optIcon; Layout=$optLayout; Text=$optText}
            $summary = New-Object Windows.Controls.StackPanel
            $summary.Margin = '8,0,8,12'
            $summaryGrid = New-Object Windows.Controls.Primitives.UniformGrid
            $summaryGrid.Columns = 3
            $summaryLabels = @()
            $summaryValues = @()
            foreach ($color in @('#D4AF37','#4ADE80','#F87171')) {
                $tile = New-Object Windows.Controls.Border
                $tile.Tag = 'CWDebloatCard'
                $tile.CornerRadius = '10'
                $tile.BorderThickness = '1'
                $tile.BorderBrush = [Windows.Media.Brushes]::Goldenrod
                $tile.Margin = '0,0,6,6'
                $tile.Padding = '12'
                $tileStack = New-Object Windows.Controls.StackPanel
                $tileLabel = New-Object Windows.Controls.TextBlock
                $tileValue = New-Object Windows.Controls.TextBlock
                $tileValue.Tag = 'CWDebloatDynamic'
                $tileValue.FontSize = 28
                $tileValue.FontWeight = 'Bold'
                $tileValue.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
                $tileValue.Text = '-'
                [void]$tileStack.Children.Add($tileLabel)
                [void]$tileStack.Children.Add($tileValue)
                $tile.Child = $tileStack
                [void]$summaryGrid.Children.Add($tile)
                $summaryLabels += $tileLabel
                $summaryValues += $tileValue
            }
            [void]$summary.Children.Add($summaryGrid)
            $summaryBar = New-Object Windows.Controls.ProgressBar
            $summaryBar.Tag = 'CWDebloatDynamic'
            $summaryBar.Height = 8
            $summaryBar.Maximum = 100
            $summaryBar.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#4ADE80')
            $summaryBar.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#F87171')
            [void]$summary.Children.Add($summaryBar)
            [void]$panel.Children.Add($summary)
            $script:CWDebloatSummary = @{Labels=$summaryLabels; Values=$summaryValues; Bar=$summaryBar}
            $toolbar = New-Object System.Windows.Controls.WrapPanel
            foreach ($action in @('Predeterminado','Seleccionar instaladas','Seleccionar todo','Limpiar seleccion')) {
                $button = New-Object System.Windows.Controls.Button
                $button.Content = $action
                $button.Tag = $action
                $button.Padding = New-Object System.Windows.Thickness 12,8,12,8
                $button.Margin = New-Object System.Windows.Thickness 4
                $button.Add_Click({
                    param($sender,$eventArgs)
                    $installed = @()
                    if ($sender.Tag -eq 'Seleccionar instaladas') {
                        $installed = @(Get-AppxPackage -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
                    }
                    foreach ($entry in $script:CheckBoxes.GetEnumerator()) {
                        if ($entry.Key -notlike 'Appx:*') { continue }
                        $entry.Value.IsChecked = ($sender.Tag -eq 'Seleccionar todo' -or ($sender.Tag -eq 'Seleccionar instaladas' -and $installed -contains $entry.Key.Substring(5)))
                    }
                })
                $toolbar.Children.Add($button) | Out-Null
            }
            $queueButton = New-Object Windows.Controls.Button
            $queueButton.Content = 'Instalar seleccionadas / Install selected'
            $queueButton.Padding='12,8'; $queueButton.Margin='4'
            $script:CWQueueStatus = New-Object Windows.Controls.TextBlock
            $script:CWQueueStatus.Margin='8,4,8,8'
            $script:CWQueueStatus.Tag='CWDebloatDynamic'
            $script:CWQueue = New-Object System.Collections.Queue
            $queueButton.Add_Click({
                if ($script:CWVerifiedPlan -ne 'PRO') { return }
                if ($script:CWQueue.Count -or @($script:CWDebloatRows | Where-Object Busy).Count) { return }
                Update-CWDebloatRows
                $selected = @($script:CWDebloatRows | Where-Object { -not $_.Installed -and $_.Mode -eq 'install' -and $script:CheckBoxes["Appx:$($_.Package)"].IsChecked })
                if (-not $selected.Count) { return }
                if ([Windows.MessageBox]::Show("Instalar / Install $($selected.Count) apps?",'CW-WinOptimizer','YesNo','Question') -ne 'Yes') { return }
                foreach ($row in $selected) { $script:CWQueue.Enqueue($row) }
                $script:CWQueueTotal=$selected.Count
                $script:CWQueueStatus.Text="Cola / Queue: $($selected.Count)"
            })
            [void]$toolbar.Children.Add($queueButton)
            $panel.Children.Add($toolbar) | Out-Null
            [void]$panel.Children.Add($script:CWQueueStatus)
            $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
            $grid.Columns = 2
            $left = New-Object System.Windows.Controls.StackPanel
            $right = New-Object System.Windows.Controls.StackPanel
            $grid.Children.Add($left) | Out-Null
            $grid.Children.Add($right) | Out-Null
            $index = 0
            foreach ($group in @('Aplicaciones Microsoft','Bing y servicios web','Ecosistema Microsoft','Herramientas de desarrollo','Utilidades y productividad','Xbox y Gaming')) {
                $card = New-Object System.Windows.Controls.Border
                $card.Tag = 'CWDebloatCard'
                $card.CornerRadius = New-Object System.Windows.CornerRadius 10
                $card.BorderThickness = New-Object System.Windows.Thickness 1
                $card.Margin = New-Object System.Windows.Thickness 5
                $card.Padding = New-Object System.Windows.Thickness 14
                $stack = New-Object System.Windows.Controls.StackPanel
                $title = New-Object System.Windows.Controls.TextBlock
                $title.Text = $group
                $title.Tag = 'CWDebloatTitle'
                $title.FontSize = 17
                $title.FontWeight = 'SemiBold'
                $title.Margin = New-Object System.Windows.Thickness 0,0,0,10
                $stack.Children.Add($title) | Out-Null
                $card.Child = $stack
                $debloatGroups[$group] = $stack
                if ($index % 2 -eq 0) { $left.Children.Add($card) | Out-Null } else { $right.Children.Add($card) | Out-Null }
                $index++
            }
            $panel.Children.Add($grid) | Out-Null
        }
        foreach ($item in $items) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Content    = "$($item.Name)  -  $($item.Desc)"
            $cb.Foreground = [System.Windows.Media.Brushes]::LightGray
            $cb.Margin     = New-Object System.Windows.Thickness 0,3,0,3
            $cb.ToolTip    = $item.Desc
            if ($tabName -eq 'Desbloat') {
                $cb.Content = $item.Name
                $group = if ($item.Appx -match 'Xbox|GamingApp|Solitaire') { 'Xbox y Gaming' }
                    elseif ($item.Appx -match 'Bing|Copilot') { 'Bing y servicios web' }
                    elseif ($item.Appx -match 'DevHome|PowerAutomate') { 'Herramientas de desarrollo' }
                    elseif ($item.Appx -match 'YourPhone|CrossDevice') { 'Ecosistema Microsoft' }
                    elseif ($item.Appx -match 'Calculator|Alarms|Notepad|Paint|Photos|QuickAssist|ScreenSketch|SoundRecorder|Camera|Clipchamp|Zune|StickyNotes|Todos') { 'Utilidades y productividad' }
                    else { 'Aplicaciones Microsoft' }
                $appRow = New-Object Windows.Controls.Border
                $appRow.BorderThickness = '0,0,0,1'
                $appRow.CornerRadius = '0'
                $appRow.Margin = '0'
                $appRow.Tag = 'CWDebloatRow'
                $appRow.MinHeight = 76
                $appRow.BorderBrush = [Windows.Media.Brushes]::DimGray
                $appRow.Padding = '14,12,14,12'
                $appRow.Background = [Windows.Media.Brushes]::Transparent
                $layout = New-Object Windows.Controls.DockPanel
                $installButton = New-Object Windows.Controls.Button
                $installButton.Tag = 'CWDebloatDynamic'
                $installButton.MinWidth = 90
                $installButton.Padding = '10,6'
                $installButton.Margin = '10,0,0,0'
                $installButton.VerticalAlignment = 'Center'
                $installButton.FontSize = 12
                $installButton.Template = [Windows.Markup.XamlReader]::Parse('<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button"><Border x:Name="ActionBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="7" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><MultiTrigger><MultiTrigger.Conditions><Condition Property="IsMouseOver" Value="True"/><Condition Property="IsEnabled" Value="True"/></MultiTrigger.Conditions><Setter TargetName="ActionBorder" Property="BorderBrush" Value="#D4AF37"/><Setter TargetName="ActionBorder" Property="BorderThickness" Value="2"/><Setter Property="Cursor" Value="Hand"/></MultiTrigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.55"/></Trigger></ControlTemplate.Triggers></ControlTemplate>')
                [Windows.Controls.DockPanel]::SetDock($installButton,'Right')
                [void]$layout.Children.Add($installButton)
                $icon = New-Object Windows.Controls.TextBlock
                $icon.FontFamily = 'Segoe MDL2 Assets'
                $glyph = switch ([string]$item.Appx) {
                    'MicrosoftWindows.CrossDevice' { 0xE8EA; break }
                    'Microsoft.Copilot' { 0xE945; break }
                    'Microsoft.Windows.DevHome' { 0xE943; break }
                    'Microsoft.WindowsCalculator' { 0xE8EF; break }
                    'Microsoft.WindowsAlarms' { 0xE916; break }
                    'Microsoft.WindowsNotepad' { 0xE70B; break }
                    'Microsoft.Paint' { 0xE790; break }
                    'Microsoft.Windows.Photos' { 0xEB9F; break }
                    'MicrosoftCorporationII.QuickAssist' { 0xE897; break }
                    'Microsoft.ScreenSketch' { 0xE8C6; break }
                    'Microsoft.WindowsSoundRecorder' { 0xE720; break }
                    'Microsoft.GamingApp' { 0xE7FC; break }
                    'Microsoft.XboxGamingOverlay' { 0xE7FC; break }
                    'Microsoft.XboxIdentityProvider' { 0xE77B; break }
                    'Microsoft.XboxSpeechToTextOverlay' { 0xE720; break }
                    'Microsoft.Xbox.TCUI' { 0xE8D7; break }
                    'MSTeams' { 0xE902; break }
                    'Microsoft.549981C3F5F10' { 0xE91C; break }
                    'Microsoft.BingNews' { 0xE900; break }
                    'Microsoft.BingWeather' { 0xE9C9; break }
                    'Microsoft.GetHelp' { 0xE897; break }
                    'Microsoft.Getstarted' { 0xE82F; break }
                    'Microsoft.MicrosoftOfficeHub' { 0xE8A5; break }
                    'Microsoft.MicrosoftSolitaireCollection' { 0xE7FC; break }
                    'Microsoft.MixedReality.Portal' { 0xE7B8; break }
                    'Microsoft.People' { 0xE77B; break }
                    'Microsoft.SkypeApp' { 0xE8BD; break }
                    'Microsoft.Todos' { 0xE73A; break }
                    'Microsoft.WindowsFeedbackHub' { 0xE939; break }
                    'Microsoft.WindowsMaps' { 0xE707; break }
                    'Microsoft.YourPhone' { 0xE8EA; break }
                    'Microsoft.ZuneMusic' { 0xE8D6; break }
                    'Microsoft.ZuneVideo' { 0xE714; break }
                    'Microsoft.PowerAutomateDesktop' { 0xE8AB; break }
                    'MicrosoftTeams' { 0xE902; break }
                    'Clipchamp.Clipchamp' { 0xE714; break }
                    'Microsoft.OutlookForWindows' { 0xE715; break }
                    'Microsoft.MicrosoftStickyNotes' { 0xE70B; break }
                    'microsoft.windowscommunicationsapps' { 0xE715; break }
                    'Microsoft.WindowsCamera' { 0xE722; break }
                    default { 0xE7B8 }
                }
                $icon.Text = [string][char]$glyph
                $icon.FontSize = 19
                $icon.Width = 25
                $icon.Margin = '0,0,10,0'
                $icon.VerticalAlignment = 'Center'
                [Windows.Controls.DockPanel]::SetDock($icon,'Left')
                [void]$layout.Children.Add($icon)
                $details = New-Object Windows.Controls.StackPanel
                $cb.FontWeight = 'SemiBold'
                $cb.FontSize = 14
                [void]$details.Children.Add($cb)
                $status = New-Object Windows.Controls.TextBlock
                $status.FontSize = 12
                $status.Margin = '0,3,0,4'
                $status.Tag = 'CWDebloatDynamic'
                $statusLine = New-Object Windows.Controls.DockPanel
                $percent = New-Object Windows.Controls.TextBlock
                $percent.FontSize = 12
                $percent.FontWeight = 'SemiBold'
                $percent.Margin = '8,3,0,4'
                $percent.Foreground = [Windows.Media.Brushes]::Goldenrod
                [Windows.Controls.DockPanel]::SetDock($percent,'Right')
                [void]$statusLine.Children.Add($percent)
                [void]$statusLine.Children.Add($status)
                [void]$details.Children.Add($statusLine)
                $bar = New-Object Windows.Controls.ProgressBar
                $bar.Height = 5
                $bar.Minimum = 0
                $bar.Maximum = 100
                $bar.Foreground = [Windows.Media.Brushes]::Goldenrod
                $bar.Visibility = 'Collapsed'
                [void]$details.Children.Add($bar)
                $optNote = New-Object Windows.Controls.TextBlock
                $optNote.FontSize = 12
                $optNote.Margin = '0,6,0,0'
                $optNote.Visibility = 'Collapsed'
                [void]$details.Children.Add($optNote)
                [void]$layout.Children.Add($details)
                $appRow.Child = $layout
                    $ids = @{
                        'Microsoft.WindowsCalculator'='9WZDNCRFHVN5'
                        'Microsoft.Windows.Photos'='9WZDNCRFJBH4'
                        'Microsoft.WindowsAlarms'='9WZDNCRFJ3PR'
                        'Microsoft.WindowsNotepad'='9MSMLRH6LZF3'
                        'Microsoft.Paint'='9PCFS5B6T72H'
                        'Microsoft.ScreenSketch'='9MZ95KL8MR0L'
                        'Microsoft.WindowsCamera'='9WZDNCRFJBBG'
                        'Clipchamp.Clipchamp'='9P1J8S7CCWWT'
                        'Microsoft.WindowsSoundRecorder'='9WZDNCRFHWKN'
                        'Microsoft.MicrosoftStickyNotes'='9NBLGGH4QGHW'
                        'Microsoft.GamingApp'='9MV0B5HZVK9Z'
                        'Microsoft.XboxGamingOverlay'='9NZKPSTSNW4P'
                        'Microsoft.YourPhone'='9NMPJ99VJBWV'
                        'Microsoft.WindowsFeedbackHub'='9NBLGGH4R32N'
                        'MSTeams'='Microsoft.Teams'
                        'Microsoft.OutlookForWindows'='9NRX63209R7B'
                        'Microsoft.GetHelp'='9PKDZBMV1H3T'
                        'Microsoft.MicrosoftOfficeHub'='9WZDNCRD29V9'
                        'Microsoft.Copilot'='9NHT9RB2F4HD'
                        'MicrosoftCorporationII.QuickAssist'='9P7BP5VNWKX5'
                        'Microsoft.XboxIdentityProvider'='9WZDNCRD1HKW'
                        'Microsoft.BingNews'='9WZDNCRFHVFW'
                        'Microsoft.BingWeather'='9WZDNCRFJ3Q2'
                        'Microsoft.MicrosoftSolitaireCollection'='9WZDNCRFHWD2'
                        'Microsoft.Todos'='9NBLGGH5R558'
                        'Microsoft.ZuneMusic'='9WZDNCRFJ3PT'
                        'Microsoft.ZuneVideo'='9WZDNCRFJ3P2'
                        'Microsoft.PowerAutomateDesktop'='Microsoft.PowerAutomateDesktop'
                    }

                $entry = [pscustomobject]@{Package=[string]$item.Appx; Id=$ids[[string]$item.Appx]; Button=$installButton; Status=$status; Percent=$percent; Bar=$bar; OptNote=$optNote; Busy=$false; Installed=$false; Manifest=$null; Replacement=$null; Mode='none'; ErrorText=$null; WorkerMode=$false; OutputPath=$null; ErrorPath=$null; CompletedUntil=$null; OutputLength=-1; StartedAt=$null; Stage='prepare'}
                $installButton.Tag = $entry
                $appRow.Tag = 'CWDebloatRow'
                
                if (-not (Get-Variable CWDebloatRows -Scope Script -ErrorAction SilentlyContinue)) { $script:CWDebloatRows = @() }
                $script:CWDebloatRows += $entry
                $installButton.Add_Click({
                    param($sender,$e)
                    if ($script:CWVerifiedPlan -ne 'PRO') { return }
                    $entry = $sender.Tag
                    if ($entry.Busy -or @($script:CWDebloatRows | Where-Object Busy).Count) { return }
                    if ($script:CWQueue.Count -and -not $script:CWQueueDispatch) { return }
                    $en = $script:Language -eq 'en'
                    $remove = $entry.Installed
                    if (-not $remove -and $entry.Mode -eq 'none') { return }
                    $entry.ErrorText = $null
                    $verb = if ($remove) { if ($en) {'Uninstall'} else {'Desinstalar'} } else { if ($en) {'Install'} else {'Instalar'} }
                    if ($entry.Mode -eq 'recover') { $verb = if ($en) {'Recover'} else {'Recuperar'} }
                    $target = if ($entry.Mode -eq 'replacement') { $entry.Replacement } else { $entry.Package }
                    if (-not $script:CWQueueDispatch -and [Windows.MessageBox]::Show(($verb+' '+$target+'?'),'CW-WinOptimizer','YesNo','Question') -ne 'Yes') { return }
                    try {
                        $entry.WorkerMode = $remove -or $entry.Mode -eq 'recover'
                        if ($entry.WorkerMode) {
                            $worker = [PowerShell]::Create()
                            if ($remove) { [void]$worker.AddScript({param($name) Get-AppxPackage -Name $name -ErrorAction Stop | Remove-AppxPackage -ErrorAction Stop}).AddArgument($entry.Package) } else { [void]$worker.AddScript({param($manifest) Add-AppxPackage -Register $manifest -DisableDevelopmentMode -ErrorAction Stop}).AddArgument($entry.Manifest) }
                            $entry | Add-Member -NotePropertyName Worker -NotePropertyValue $worker -Force
                            $entry | Add-Member -NotePropertyName Async -NotePropertyValue ($worker.BeginInvoke()) -Force
                        } else {
                            if (-not $script:CWDebloatWinget -or -not (Test-Path -LiteralPath $script:CWDebloatWinget.Source)) { $script:CWDebloatWinget = Get-Command winget.exe -CommandType Application -ErrorAction Stop }
                            $winget = $script:CWDebloatWinget
                            $installId = if ($entry.Mode -eq 'replacement') { if ($entry.Replacement -eq 'Outlook') {'9NRX63209R7B'} else {'Microsoft.Teams'} } else { $entry.Id }
                            $token = [guid]::NewGuid().ToString('N')
                            $entry.OutputPath = Join-Path $env:TEMP ('CW-Debloat-'+$token+'.out')
                            $entry.ErrorPath = Join-Path $env:TEMP ('CW-Debloat-'+$token+'.err')
                            $proc = Start-Process -FilePath $winget.Source -ArgumentList @('install','--id',$installId,'--exact','--source',$(if ($installId -in @('Microsoft.Teams','Microsoft.PowerAutomateDesktop')) {'winget'} else {'msstore'}),'--silent','--accept-source-agreements','--accept-package-agreements','--disable-interactivity') -WindowStyle Hidden -RedirectStandardOutput $entry.OutputPath -RedirectStandardError $entry.ErrorPath -PassThru -ErrorAction Stop
                            $entry | Add-Member -NotePropertyName Process -NotePropertyValue $proc -Force
                        }
                        $entry.Busy = $true
                        $entry | Add-Member -NotePropertyName Removing -NotePropertyValue $remove -Force
                        $entry.Button.IsEnabled = $false
                        $entry.CompletedUntil = $null
                        $entry.OutputLength = -1
                        $entry.Stage = 'prepare'
                        $entry.StartedAt = [datetime]::UtcNow
                        $entry.Percent.Text = '...'
                        $entry.Percent.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.Bar.Value = 0
                        $entry.Bar.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.Status.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.Status.Text = if ($remove) { if ($en) {'Removing...'} else {'Desinstalando...'} } else { if ($en) {'Preparing...'} else {'Preparando...'} }
                        $entry.OptNote.Text = ([string][char]0x26A1) + $(if ($en) {' Optimized background operation'} else {' Operacion optimizada en segundo plano'})
                        $entry.OptNote.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.OptNote.Visibility = 'Visible'
                        $entry.Bar.Visibility = 'Visible'
                        $entry.Bar.IsIndeterminate = $true
                    } catch { Write-Log ("Debloat: "+$_.Exception.Message) 'Red' }
                })
                [void]$debloatGroups[$group].Children.Add($appRow)
            } else { $panel.Children.Add($cb) | Out-Null }
            $script:CheckBoxes[$item.Id] = $cb
        }
    }
    function script:Update-CWDebloatRows {
        param([switch]$UseCache)
        if ($script:CWDebloatOpt) {
            $enOpt = $script:Language -eq 'en'
            $o = $script:CWDebloatOpt
            $o.Title.Text = if ($enOpt) {'OPTIMIZED INSTALLATION'} else {'INSTALACION OPTIMIZADA'}
            $o.Subtitle.Text = if ($enOpt) {'Background processing'} else {'Procesamiento en segundo plano'}
            $o.Active.Text = if ($enOpt) {'ACTIVE'} else {'ACTIVO'}
            $o.Title.Foreground = $o.Icon.Foreground = [Windows.Media.Brushes]::Goldenrod
            $o.Active.Foreground = [Windows.Media.Brushes]::SeaGreen
            $o.Layout.Background = $o.Text.Background = [Windows.Media.Brushes]::Transparent
        }
        if (-not $UseCache -or -not $script:CWDebloatCacheAt) {
            try {
                $snapshot = @(Get-AppxPackage -ErrorAction Stop | ForEach-Object Name | Sort-Object -Unique)
                $script:CWDebloatInstalledCache = $snapshot
                $script:CWDebloatCacheAt = [datetime]::UtcNow
            } catch {
                Write-Log ('AppX inventory: ' + $_.Exception.Message) 'Yellow'
                if (-not $script:CWDebloatCacheAt) {
                    if ($script:CWDebloatSummary) { foreach ($v in $script:CWDebloatSummary.Values) { $v.Text = 'N/D' } }
                    foreach ($entry in $script:CWDebloatRows) { $entry.Status.Text = 'N/D'; $entry.Button.IsEnabled = $false }
                    return
                }
            }
            try { $script:CWDebloatLocalCache = @(Get-AppxPackage -AllUsers -ErrorAction Stop) } catch { }
        }
        $installed = $script:CWDebloatInstalledCache
        $localPackages = $script:CWDebloatLocalCache
        if ($script:CWDebloatSummary) {
            $summaryRows = @($script:CWDebloatRows | Where-Object { $_.Package } | Sort-Object -Property Package -Unique)
            $totalCount = $summaryRows.Count
            $installedCount = @($summaryRows | Where-Object { $installed -contains $_.Package }).Count
            $missingCount = $totalCount - $installedCount
            $summaryNames = if ($script:Language -eq 'en') { @('Total','Installed','Not installed') } else { @('Total','Instaladas','No instaladas') }
            $summaryCounts = @($totalCount,$installedCount,$missingCount)
            for ($i=0; $i -lt 3; $i++) {
                $script:CWDebloatSummary.Labels[$i].Text = $summaryNames[$i]
                $script:CWDebloatSummary.Values[$i].Text = [string]$summaryCounts[$i]
            }
            $script:CWDebloatSummary.Bar.Value = if ($totalCount -gt 0) { 100.0 * $installedCount / $totalCount } else { 0 }
        }
        foreach ($entry in $script:CWDebloatRows) {
            if ($entry.Busy) { continue }
            $entry.Installed = $installed -contains $entry.Package
            $en = $script:Language -eq 'en'
            $entry.Status.Text = if ($entry.Installed) { if ($en) {'Installed'} else {'Instalado'} } else { if ($en) {'Not installed'} else {'No instalado'} }
            $entry.Status.Foreground = if ($entry.Installed) { [Windows.Media.Brushes]::SeaGreen } else { [Windows.Media.Brushes]::Gray }
            $entry.Button.Content = if ($entry.Installed) { if ($en) {'Uninstall'} else {'Desinstalar'} } else { ([string][char]0x2193) + $(if ($en) {' Install'} else {' Instalar'}) }
            $entry.Button.Foreground = if ($entry.Installed) { [Windows.Media.Brushes]::IndianRed } else { [Windows.Media.Brushes]::MediumSeaGreen }
            $entry.Button.Background = [Windows.Media.BrushConverter]::new().ConvertFromString($(if ($entry.Installed) { if ($script:IsDarkTheme) {'#202020'} else {'#FFFFFF'} } else { if ($script:IsDarkTheme) {'#193B2C'} else {'#DCFCE7'} }))
            $entry.Button.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString($(if ($entry.Installed) {'#555555'} else {'#286044'}))
            $entry.Button.IsEnabled = $entry.Installed -or [bool]$entry.Id
            if (-not $entry.Button.IsEnabled) {
                $entry.Button.Content = if ($en) {'Unavailable'} else {'No disponible'}
                $entry.Button.ToolTip = if ($en) {'No direct installation package configured.'} else {'Sin paquete de instalacion directa configurado.'}
                [Windows.Controls.ToolTipService]::SetShowOnDisabled($entry.Button,$true)
            } else { $entry.Button.ToolTip = $null }
            $entry.Mode = if ($entry.Installed) {'remove'} elseif ($entry.Id) {'install'} else {'none'}
            $entry.Manifest = $null
            $entry.Replacement = $null
            if ($entry.Mode -eq 'none') {
                foreach ($pkg in @($localPackages | Where-Object Name -eq $entry.Package)) {
                    if (-not $pkg.InstallLocation) { continue }
                    $manifest = Join-Path $pkg.InstallLocation 'AppxManifest.xml'
                    if (Test-Path -LiteralPath $manifest -PathType Leaf) { $entry.Manifest = $manifest; break }
                }
                if ($entry.Manifest) {
                    $entry.Mode = 'recover'
                    $entry.Button.Content = if ($en) {'Recover'} else {'Recuperar'}
                    $entry.Status.Text = if ($en) {'Local AppX available'} else {'AppX local disponible'}
                    $entry.Button.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#30291B')
                    $entry.Button.Foreground = [Windows.Media.Brushes]::Goldenrod
                    $entry.Button.IsEnabled = $true
                } elseif ($entry.Package -in @('microsoft.windowscommunicationsapps','MicrosoftTeams','Microsoft.SkypeApp')) {
                    $entry.Mode = 'replacement'
                    $entry.Replacement = if ($entry.Package -eq 'microsoft.windowscommunicationsapps') {'Outlook'} else {'Teams'}
                    $entry.Button.Content = $(if ($en) {'Install '} else {'Instalar '}) + $entry.Replacement
                    $entry.Status.Text = $(if ($en) {'Replaced by '} else {'Reemplazado por '}) + $entry.Replacement
                    $entry.Button.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#18334D')
                    $entry.Button.Foreground = [Windows.Media.Brushes]::LightSkyBlue
                    $entry.Button.IsEnabled = $true
                } elseif ($entry.Package -in @('Microsoft.549981C3F5F10','Microsoft.Windows.DevHome','Microsoft.WindowsMaps')) {
                    $entry.Button.Content = if ($en) {'Discontinued'} else {'Discontinuado'}
                    $entry.Status.Text = if ($en) {'Discontinued application'} else {'Aplicacion discontinuada'}
                }
            }
            if ($entry.Button.IsEnabled) { $entry.Button.ToolTip = $null }
            if ($entry.CompletedUntil -and -not $entry.ErrorText) { $entry.Status.Text = if ($en) {'Operation completed'} else {'Operacion completada'} }
            if ($entry.ErrorText) { $entry.Status.Text = $(if ($en) {'Error: '} else {'Error: '}) + $entry.ErrorText; $entry.Status.Foreground = [Windows.Media.Brushes]::IndianRed }
        }
    }
    $script:CWDebloatTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWDebloatTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:CWDebloatTimer.Add_Tick({
        $changed = $false
        $refreshOnly = $false
        foreach ($entry in $script:CWDebloatRows) {
            if (-not $entry.Busy) {
                if ($entry.CompletedUntil -and [datetime]::UtcNow -ge $entry.CompletedUntil) { $entry.CompletedUntil=$null; $entry.Percent.Text=''; $entry.OptNote.Visibility='Collapsed'; $entry.Bar.Visibility='Collapsed'; $refreshOnly=$true }
                continue
            }
            try {
                if ($entry.WorkerMode) {
                    if (-not $entry.Async.IsCompleted) { continue }
                    try { [void]$entry.Worker.EndInvoke($entry.Async) } finally { $entry.Worker.Dispose() }
                } else {
                    if (-not $entry.Process.HasExited) {
                        try {
                            if ($entry.OutputPath -and (Test-Path -LiteralPath $entry.OutputPath)) {
                                $length = (Get-Item -LiteralPath $entry.OutputPath -ErrorAction Stop).Length
                                if ($length -eq $entry.OutputLength) { continue }
                                $stream = [IO.File]::Open($entry.OutputPath,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
                                try {
                                    if ($stream.Length -gt 32768) { [void]$stream.Seek(-32768,[IO.SeekOrigin]::End) }
                                    $reader = New-Object IO.StreamReader($stream)
                                    try { $output = $reader.ReadToEnd() } finally { $reader.Dispose() }
                                } finally { $stream.Dispose() }
                                $entry.OutputLength = $length
                                $output = [regex]::Replace($output, '\x1b\[[0-?]*[ -/]*[@-~]', '')
                                $events = [regex]::Matches($output,'(?im)(?<install>Starting package install|Installing package|Iniciando instalaci[oó]n|Instalando paquete)|(?<download>Downloading\s+https?://|Descargando\s+https?://)|(?<bytes>(?<done>[0-9]+(?:[.,][0-9]+)?)\s*(?<du>KiB|MiB|GiB|TiB|KB|MB|GB|TB|B)\s*/\s*(?<total>[0-9]+(?:[.,][0-9]+)?)\s*(?<tu>KiB|MiB|GiB|TiB|KB|MB|GB|TB|B)\b)|(?<percent>^\s*[\p{So}\p{Pd}\u2580-\u259f\s]*(?<pct>\d{1,3})\s*%\s*$)')
                                if ($events.Count) {
                                    $m = $events[$events.Count-1]
                                    $en = $script:Language -eq 'en'
                                    $pct = $null
                                    if ($m.Groups['install'].Success) {
                                        $entry.Stage = 'install'
                                    } elseif ($m.Groups['download'].Success) {
                                        $entry.Stage = 'download'
                                    } elseif ($m.Groups['bytes'].Success) {
                                        $entry.Stage = 'download'
                                        $units = @{B=1;KB=1024;MB=1048576;GB=1073741824;TB=1099511627776;KiB=1024;MiB=1048576;GiB=1073741824;TiB=1099511627776}
                                        $done = [double]::Parse($m.Groups['done'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)*$units[$m.Groups['du'].Value]
                                        $total = [double]::Parse($m.Groups['total'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)*$units[$m.Groups['tu'].Value]
                                        if ($total -gt 0) { $pct = [math]::Min(100,[math]::Floor(100*$done/$total)) }
                                    } elseif ($m.Groups['percent'].Success -and $entry.Stage -in @('download','install')) {
                                        $n = [int]$m.Groups['pct'].Value
                                        if ($n -le 100) { $pct = $n }
                                    }
                                    $entry.Status.Text = if ($entry.Stage -eq 'install') { if ($en) {'Installing...'} else {'Instalando...'} } elseif ($entry.Stage -eq 'download') { if ($en) {'Downloading via WinGet...'} else {'Descargando mediante WinGet...'} } else { if ($en) {'WinGet running...'} else {'WinGet en ejecucion...'} }
                                    $entry.Bar.IsIndeterminate = $null -eq $pct
                                    $entry.Percent.Text = if ($null -eq $pct) {'...'} else {"$pct%"}
                                    if ($null -ne $pct) { $entry.Bar.Value = $pct }
                                } elseif ($entry.Stage -eq 'prepare') {
                                    $entry.Status.Text = if ($script:Language -eq 'en') {'WinGet running...'} else {'WinGet en ejecucion...'}
                                }
                            }
                        } catch { }
                        continue
                    }
                    $entry.Process.WaitForExit()
                    $code = $entry.Process.ExitCode
                    $targetPackage = if ($entry.Mode -eq 'replacement') { if ($entry.Replacement -eq 'Outlook') {'Microsoft.OutlookForWindows'} else {'MSTeams'} } else { $entry.Package }
                    $present = @(Get-AppxPackage -Name $targetPackage -ErrorAction SilentlyContinue).Count -gt 0
                    $detail = ''
                    if ($entry.ErrorPath -and (Test-Path -LiteralPath $entry.ErrorPath)) { $detail = (Get-Content -LiteralPath $entry.ErrorPath -Tail 4 -ErrorAction SilentlyContinue) -join ' ' }
                    if (-not $detail -and $entry.OutputPath -and (Test-Path -LiteralPath $entry.OutputPath)) { $detail = (Get-Content -LiteralPath $entry.OutputPath -Tail 4 -ErrorAction SilentlyContinue) -join ' ' }
                    $entry.Process.Dispose()
                    foreach ($path in @($entry.OutputPath,$entry.ErrorPath)) { if ($path) { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue } }
                    $entry.OutputPath=$null; $entry.ErrorPath=$null
                    if ($present) {
                        $entry.ErrorText = $null
                        if ($null -eq $code -or $code -ne 0) { Write-Log ("Debloat: package detected; WinGet exit code: "+$code+" "+$detail) 'Yellow' }
                    } elseif ($null -eq $code -or $code -ne 0) {
                        $codeText = if ($null -eq $code) {'N/D'} else {[string]$code}
                        $entry.ErrorText = "WinGet: $codeText"
                        if ($detail) { $entry.ErrorText += " - " + $detail.Trim() }
                        Write-Log ("Debloat: "+$entry.ErrorText) 'Yellow'
                    } else {
                        $entry.ErrorText = if ($script:Language -eq 'en') {'Installation not verified'} else {'Instalacion no verificada'}
                    }
                }
            } catch { $entry.ErrorText = $_.Exception.Message; Write-Log ("Debloat: "+$_.Exception.Message) 'Red' }
            $entry.Busy = $false
            $entry.Bar.IsIndeterminate = $false
            $entry.Bar.Visibility = 'Visible'
            $entry.Bar.Value = if ($entry.ErrorText) {0} else {100}
            $entry.Bar.Foreground = if ($entry.ErrorText) {[Windows.Media.Brushes]::IndianRed} else {[Windows.Media.Brushes]::MediumSeaGreen}
            $entry.Percent.Text = if ($entry.ErrorText) {''} else {'100%'}
            $entry.Percent.Foreground = $entry.Bar.Foreground
            $entry.CompletedUntil = [datetime]::UtcNow.AddSeconds(4)
            if ($entry.StartedAt) { Write-Log ('Debloat: '+$entry.Package+' - '+[math]::Round(([datetime]::UtcNow-$entry.StartedAt).TotalSeconds,1)+' s') 'Gray' }
            $changed = $true
        }
        if ($changed) { Update-CWDebloatRows } elseif ($refreshOnly) { Update-CWDebloatRows -UseCache }
        if ($script:CWQueue -and $script:CWQueue.Count -gt 0 -and -not @($script:CWDebloatRows | Where-Object Busy).Count) {
            $next = $script:CWQueue.Dequeue()
            if (-not $next.Installed -and $next.Mode -eq 'install') {
                $script:CWQueueDispatch=$true
                try { $next.Button.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) }
                finally { $script:CWQueueDispatch=$false }
            }
            $script:CWQueueStatus.Text = "Cola / Queue: $($script:CWQueue.Count) pendientes / pending"
        }
    })
    $script:CWDebloatTimer.Start()
    $window.Add_Closed({ $script:CWDebloatTimer.Stop() })
    $script:MainTabsControl.Add_SelectionChanged({param($sender,$e) if ($e.Source -eq $sender -and $sender.SelectedIndex -eq 3) { Update-CWDebloatRows -UseCache } })
    Update-CWDebloatRows
    # Los controles dinamicos se crean despues de la primera aplicacion del tema.
    # Volvemos a aplicar el tema para que sus textos no queden con LightGray fijo.
    Set-CWTheme -Window $window -Dark $script:IsDarkTheme
    Update-CWDebloatRows

    $btnSelectAll.Add_Click({
        $tab = $script:MainWindow.FindName('MainTabs').SelectedIndex
        $target = @{2='Privacidad';3='Desbloat';4='Gaming';5='Servicios'}[$tab]
        foreach ($item in $script:Catalog) { if ($item.Tab -eq $target) { $script:CheckBoxes[$item.Id].IsChecked = $true } }
        Write-Log 'Todas las casillas marcadas.' 'Gray'
    })
    $btnUnselectAll.Add_Click({
        $tab = $script:MainWindow.FindName('MainTabs').SelectedIndex
        $target = @{2='Privacidad';3='Desbloat';4='Gaming';5='Servicios'}[$tab]
        foreach ($item in $script:Catalog) { if ($item.Tab -eq $target) { $script:CheckBoxes[$item.Id].IsChecked = $false } }
        Write-Log 'Todas las casillas desmarcadas.' 'Gray'
    })

    $script:ProgramsGrid = $window.FindName('ProgramsGrid')
    $script:CWManualPaths=@{}
    $script:CWManualPathFile=Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\program-paths.json'
    try { if (Test-Path -LiteralPath $script:CWManualPathFile) { foreach ($prop in (Get-Content -LiteralPath $script:CWManualPathFile -Raw | ConvertFrom-Json).PSObject.Properties) { $script:CWManualPaths[$prop.Name]=[string]$prop.Value } } } catch {}
    $script:ProgramsGrid.Add_SelectionChanged({ Update-CWPathPanel })
    $script:ProgramsGrid.Tag=$script:Language
    $script:ProgramsGrid.RowDetailsVisibilityMode=[System.Windows.Controls.DataGridRowDetailsVisibilityMode]::Collapsed
    $script:ProgramsGrid.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,[System.Windows.RoutedEventHandler]{
        param($sender,$e)
        $button=$e.Source
        if (-not ($button -is [System.Windows.Controls.Button])) { $button=$e.OriginalSource }
        if (-not ($button -is [System.Windows.Controls.Button])) { return }
        $tag=[string]$button.Tag
        if ($tag -notlike 'CWInline:*') { return }
        $row=$button.DataContext
        if (-not $row) { return }
        $container=$sender.ItemContainerGenerator.ContainerFromItem($row)
        if ($tag -eq 'CWInline:Toggle') {
            if (-not $container) { return }
            $opening=$container.DetailsVisibility -ne 'Visible'
            foreach ($item in $sender.Items) {
                $other=$sender.ItemContainerGenerator.ContainerFromItem($item)
                if ($other) { $other.DetailsVisibility='Collapsed' }
            }
            if ($opening) { $container.DetailsVisibility=[System.Windows.Visibility]::Visible }
            $container.InvalidateMeasure()
            $sender.InvalidateMeasure()
            $sender.UpdateLayout()
            $e.Handled=$true
            return
        }
        $sender.SelectedItems.Clear()
        $sender.SelectedItem=$row
        Update-CWPathPanel
        $target=$script:MainWindow.FindName($tag.Substring(9))
        if ($tag -eq 'CWInline:CWPathOpen' -and (-not $target -or -not $target.IsEnabled)) {
            $msg=if ($script:Language -eq 'en') {'Installation folder not found. Use Locate to select it.'} else {'No se encontró la carpeta de instalación. Usá Localizar para seleccionarla.'}
            [void][System.Windows.MessageBox]::Show($msg)
        }
        if ($target -and $target.IsEnabled) {
            $target.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
            $sender.Items.Refresh()
        }
        $e.Handled=$true
    },$true)
    $window.FindName('CWPathCopy').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if ($row -and $script:ProgramsGrid.SelectedItems.Count -eq 1 -and $row.InstallLocation) { try { [System.Windows.Clipboard]::SetText([string]$row.InstallLocation) } catch { [void][System.Windows.MessageBox]::Show($_.Exception.Message) } }
    })
    Update-CWPathPanel
    $window.FindName('CWPathPick').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if (-not $row) { return }
        Add-Type -AssemblyName System.Windows.Forms
        $dialog=New-Object System.Windows.Forms.FolderBrowserDialog
        try { if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $row.InstallLocation=$dialog.SelectedPath; Update-CWPathPanel } } finally { $dialog.Dispose() }
    })
    $window.FindName('CWPathOpen').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if ($row -and $row.InstallLocation -and (Test-Path -LiteralPath $row.InstallLocation -PathType Container)) { Invoke-Item -LiteralPath $row.InstallLocation }
    })
    $window.FindName('CWPathCalc').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if ($row -and -not $script:CWSizeWorker) { Start-CWSizeScan -OnlyRow $row; Update-CWPathPanel }
    })
    $window.FindName('CWPathSave').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if (-not $row -or -not $row.InstallLocation) { return }
        try {
            $script:CWManualPaths[$row.RegistryPath]=$row.InstallLocation
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:CWManualPathFile))
            $script:CWManualPaths | ConvertTo-Json | Set-Content -LiteralPath $script:CWManualPathFile -Encoding UTF8 -ErrorAction Stop
            $script:MainWindow.FindName('CWPathValue').Text=$row.InstallLocation+$(if ($script:Language -eq 'en') {' (saved)'} else {' (guardado)'})
        } catch { [void][System.Windows.MessageBox]::Show($_.Exception.Message) }
    })

    $script:ProgramsGrid.Add_Loaded({ Set-CWProgramsPalette $script:MainWindow $script:IsDarkTheme })
    Set-CWProgramsPalette $window $script:IsDarkTheme
    $script:ProgramSearch = $window.FindName('ProgramSearch')
    $script:ProgramsCount = $window.FindName('ProgramsCount')
    $script:InstalledPrograms = @()
    Update-CWProgramsLanguage
    $window.FindName('BtnScanPrograms').Add_Click({
        $paths = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')
        $script:InstalledPrograms = @(Get-ItemProperty -Path $paths -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and $_.SystemComponent -ne 1 } | ForEach-Object {
            $sizeMB = if ($_.EstimatedSize -gt 0) { [double]$_.EstimatedSize / 1024 } else { $null }
            $sizeText = if ($null -eq $sizeMB) { 'N/D' } else { Format-CWProgramSize $sizeMB }
            $dateValue = [datetime]::MinValue
            $dateText = if ([datetime]::TryParseExact([string]$_.InstallDate,'yyyyMMdd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$dateValue)) { $dateValue.ToString('dd/MM/yyyy',[Globalization.CultureInfo]::InvariantCulture) } else { 'N/D' }
            $description = [string]$_.Comments
            if ([string]::IsNullOrWhiteSpace($description)) { $description = [string]$_.DisplayName }
            [pscustomobject]@{Name=[string]$_.DisplayName; SizeText=$sizeText; SizeOrigin=if ($sizeMB -gt 0) {'Registro'} else {'N/D'}; Description=$description; DateSort=$dateValue; Version=[string]$_.DisplayVersion; Publisher=[string]$_.Publisher; SizeMB=if ($_.EstimatedSize) { [math]::Round($_.EstimatedSize / 1024,1) } else { $null }; SizeColor=if (-not $_.EstimatedSize) { '#888888' } elseif ($_.EstimatedSize -lt 102400) { '#15803D' } elseif ($_.EstimatedSize -lt 512000) { '#65A30D' } elseif ($_.EstimatedSize -lt 1024000) { '#A16207' } else { '#DC2626' }; Date=$dateText; DateOrigin=if ($dateValue -eq [datetime]::MinValue) {'No disponible'} else {'Registro'}; Uninstall=[string]$_.UninstallString; NoRemove=$_.NoRemove; RegistryPath=[string]$_.PSPath; InstallLocation=[string]$_.InstallLocation; DisplayIcon=[string]$_.DisplayIcon}
        } | Sort-Object Name,Version,Publisher -Unique)
        foreach ($row in $script:InstalledPrograms) { if ($script:CWManualPaths.ContainsKey($row.RegistryPath)) { $row.InstallLocation=$script:CWManualPaths[$row.RegistryPath] } }
        $script:ProgramSearch.Text = ''
        $script:ProgramsGrid.ItemsSource = $script:InstalledPrograms
        $script:ProgramsCount.Text = [string]$script:InstalledPrograms.Count
        Update-CWProgramsLanguage
        Start-CWSizeScan
    })
    $script:ProgramSearch.Add_TextChanged({
        $query = $script:ProgramSearch.Text
        $script:ProgramsGrid.ItemsSource = @($script:InstalledPrograms | Where-Object { $_.Name.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0 })
        $script:ProgramsCount.Text = [string]$script:ProgramsGrid.Items.Count
    })
    $script:ProgramHistoryPath = Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\uninstall-history.json'
    try {
        New-Item -ItemType Directory -Path (Split-Path -Parent $script:ProgramHistoryPath) -Force -ErrorAction Stop | Out-Null
        if (-not (Test-Path -LiteralPath $script:ProgramHistoryPath)) {
            Set-Content -LiteralPath $script:ProgramHistoryPath -Value '[]' -Encoding UTF8 -ErrorAction Stop
        }
        $rawHistory = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ })
        $validHistory = @($rawHistory | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) })
        if ($rawHistory.Count -ne $validHistory.Count) {
            Copy-Item -LiteralPath $script:ProgramHistoryPath -Destination ($script:ProgramHistoryPath + '.backup-' + [guid]::NewGuid().ToString()) -ErrorAction Stop
            ConvertTo-Json -InputObject $validHistory -Depth 4 | Set-Content -LiteralPath $script:ProgramHistoryPath -Encoding UTF8 -ErrorAction Stop
        }
        Write-Log "History path: $script:ProgramHistoryPath" 'Gray'
    } catch { Write-Log "History initialization: $($_.Exception.Message)" 'Yellow' }
    $window.FindName('BtnProgramHistory').Add_Click({
        $english = $script:Language -eq 'en'
        $history = @()
        if (Test-Path -LiteralPath $script:ProgramHistoryPath) {
            try { $history = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) }) } catch { Write-Log $_.Exception.Message 'Yellow'; return }
        }
        $dialog = New-Object System.Windows.Window
        $dialog.Title = if ($english) { 'Uninstall history' } else { 'Historial de desinstalaciones' }
        $dialog.Width = 780; $dialog.Height = 480
        $dialog.Owner = $script:MainWindow
        $dialog.WindowStartupLocation = 'CenterOwner'
        $dialog.Background = '#101722'
        $panel = New-Object System.Windows.Controls.DockPanel
        $panel.Margin = '18'
        $heading = New-Object System.Windows.Controls.TextBlock
        $heading.Text = if ($english) { 'Uninstall history' } else { 'Historial de desinstalaciones' }
        $heading.FontSize = 24; $heading.FontWeight = 'Bold'; $heading.Foreground = '#D4AF37'; $heading.Margin = '0,0,0,12'
        [System.Windows.Controls.DockPanel]::SetDock($heading,'Top')
        [void]$panel.Children.Add($heading)
        $search = New-Object System.Windows.Controls.TextBox
        $search.Margin = '0,0,0,12'; $search.Padding = '8'
        $search.ToolTip = if ($english) { 'Search' } else { 'Buscar programa' }
        [System.Windows.Controls.DockPanel]::SetDock($search,'Top')
        [void]$panel.Children.Add($search)
        $scroll = New-Object System.Windows.Controls.ScrollViewer
        $scroll.VerticalScrollBarVisibility = 'Auto'
        $cards = New-Object System.Windows.Controls.StackPanel
        $scroll.Content = $cards
        [void]$panel.Children.Add($scroll)
        $render = {
            $cards.Children.Clear()
            if (@($history).Count -eq 0) {
                $empty = New-Object System.Windows.Controls.TextBlock
                $empty.Text = if ($english) { 'No recorded uninstallations yet.' } else { 'Todavia no hay desinstalaciones registradas.' }
                $empty.Foreground = '#AAB7C8'; $empty.Margin = '0,12,0,0'
                [void]$cards.Children.Add($empty)
            }
            foreach ($item in $history) {
                if ([string]$item.Name -notlike ('*'+$search.Text+'*')) { continue }
                $card = New-Object System.Windows.Controls.Border
                $card.Background = '#192536'; $card.CornerRadius = '8'; $card.Padding = '12'; $card.Margin = '0,0,0,8'
                $row = New-Object System.Windows.Controls.DockPanel
                $button = New-Object System.Windows.Controls.Button
                $button.Content = if ($english) { 'Reinstall' } else { 'Reinstalar' }
                $button.Foreground = '#4ADE80'; $button.Background = '#26354A'; $button.Padding = '12,8'; $button.Tag = $item
                [System.Windows.Controls.DockPanel]::SetDock($button,'Right')
                [void]$row.Children.Add($button)
                $button.Add_Click({
                    param($sender,$eventArgs)
                    $item = $sender.Tag
                    $name = ([string]$item.Name -replace '\s+(?:version|v)\s*\d[\d.]*\s*$','').Trim()
                    if (-not $name -or $name -match '[\x00-\x1F"]') { return }
                    $knownPackages = @{
                        'Discord'='Discord.Discord'
                        'OBS Studio'='OBSProject.OBSStudio'
                        'Steam'='Valve.Steam'
                        'Google Chrome'='Google.Chrome'
                        'Spotify'='Spotify.Spotify'
                        'WinRAR'='RARLab.WinRAR'
                        'Git'='Git.Git'
                    }
                    if ($name -match '^WinRAR(?:\s+(?:(?:\d+(?:[.,]\d+)*|x64|x86|32-bit|64-bit|beta|final|version|v|\([^)]*\))))*$' -or $name -match '^WinRAR\s+\([^)]*\)(?:\s+\d+(?:[.,]\d+)*)?$') {
                        $name = 'WinRAR'
                    }
                    if ($knownPackages.ContainsKey($name)) {
                        $id = $knownPackages[$name]
                        $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
                        if ($winget) {
                            $prompt = if ($script:Language -eq 'en') { "Install $name from WinGet ($id)? Review installer prompts." } else { "Reinstalar $name desde WinGet ($id)? Revisa los avisos del instalador." }
                            if ([System.Windows.MessageBox]::Show($prompt,'CW-WinOptimizer','YesNo','Question','No') -eq 'Yes') {
                                try {
                                    $result = & $winget.Source install --id $id --exact --source winget 2>&1 | Out-String
                                    $exit = $LASTEXITCODE
                                    $installed = $exit -eq 0
                                    if (-not $installed) {
                                        $check = & $winget.Source list --id $id --exact --source winget --disable-interactivity 2>&1 | Out-String
                                        $checkExit = $LASTEXITCODE
                                        $installed = ($checkExit -eq 0 -and $check -match [regex]::Escape($id))
                                    }
                                    if ($installed) { Write-Log "WinGet ($name): installed or already present" 'Green' }
                                    else { Write-Log "WinGet ($name): exit code $exit" 'Red' }
                                    if ($installed) {
                                        $historyPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CW-WinOptimizer\uninstall-history.json'
                                        if (-not (Test-Path -LiteralPath $historyPath -PathType Leaf)) {
                                            throw 'Reinstall completed, but uninstall history file was not found.'
                                        }
                                        $remaining = @(Get-Content -LiteralPath $historyPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object {
                                            $entryName = ([string]$_.Name -replace '\s+(?:version|v)\s*\d[\d.]*\s*$','').Trim()
                                            if ($entryName -match '^WinRAR(?:\s+(?:(?:\d+(?:[.,]\d+)*|x64|x86|32-bit|64-bit|beta|final|version|v|\([^)]*\))))*$' -or $entryName -match '^WinRAR\s+\([^)]*\)(?:\s+\d+(?:[.,]\d+)*)?$') { $entryName = 'WinRAR' }
                                            $entryName -ne $name
                                        })
                                        Copy-Item -LiteralPath $historyPath -Destination ($historyPath + '.reinstall-backup') -Force -ErrorAction Stop
                                        ConvertTo-Json -InputObject $remaining -Depth 4 | Set-Content -LiteralPath $historyPath -Encoding UTF8 -ErrorAction Stop
                                        $historyWindow = [System.Windows.Window]::GetWindow($sender)
                                        if ($historyWindow) { $historyWindow.Close() }
                                    }
                                    if ($installed) {
                                        $successText = if ($script:Language -eq 'en') { "$name is installed. History updated." } else { "$name instalado. Historial actualizado." }
                                        [void][System.Windows.MessageBox]::Show($successText,'WinGet')
                                    } else {
                                        [void][System.Windows.MessageBox]::Show(("Exit code: $exit" + [Environment]::NewLine + $result),'WinGet')
                                    }
                                } catch { Write-Log $_.Exception.Message 'Red'; [void][System.Windows.MessageBox]::Show($_.Exception.Message) }
                                return
                            }
                        }
                    }
                    $choice = New-Object System.Windows.Window
                    $choice.Title = 'Recovery / Recuperacion'
                    $choice.Width = 440; $choice.SizeToContent = 'Height'; $choice.WindowStartupLocation = 'CenterScreen'
                    $choice.Background = '#101722'
                    $stack = New-Object System.Windows.Controls.StackPanel
                    $stack.Margin = '16'
                    $english = $script:Language -eq 'en'
                    $title = New-Object System.Windows.Controls.TextBlock
                    $title.Text = $name; $title.Foreground = '#D4AF37'; $title.FontSize = 18; $title.TextWrapping = 'Wrap'; $title.Margin = '0,0,0,12'
                    [void]$stack.Children.Add($title)
                    foreach ($mode in @('winget','web','local')) {
                        $btn = New-Object System.Windows.Controls.Button
                        $btn.Tag = @{Mode=$mode;Name=$name}
                        $btn.Margin = '0,0,0,8'; $btn.Padding = '12,8'
                        $btn.Content = switch ($mode) {
                            'winget' { if ($english) { 'Search WinGet' } else { 'Buscar en WinGet' } }
                            'web' { if ($english) { 'Search for official website' } else { 'Buscar pagina oficial' } }
                            'local' { if ($english) { 'Locate local installer' } else { 'Seleccionar instalador local' } }
                        }
                        $btn.Add_Click({
                            param($sender,$eventArgs)
                            $data = $sender.Tag
                            try {
                                switch ($data.Mode) {
                                    'winget' {
                                        $winget = Get-Command winget.exe -CommandType Application -ErrorAction Stop
                                        $result = & $winget.Source search --name $data.Name --source winget --disable-interactivity 2>&1 | Out-String
                                        [void][System.Windows.MessageBox]::Show($result,'WinGet - verify package / verificar paquete')
                                    }
                                    'web' {
                                        $query = [uri]::EscapeDataString($data.Name + ' official website')
                                        Start-Process ('https://www.google.com/search?q=' + $query)
                                    }
                                    'local' {
                                        $picker = New-Object Microsoft.Win32.OpenFileDialog
                                        $picker.Filter = 'Installers (*.exe;*.msi)|*.exe;*.msi'
                                        if ($picker.ShowDialog() -eq $true) {
                                            $file = Get-Item -LiteralPath $picker.FileName -ErrorAction Stop
                                            if ($file.PSIsContainer -or $file.Extension -notin @('.exe','.msi')) { throw 'Invalid installer' }
                                            $signature = Get-AuthenticodeSignature -LiteralPath $file.FullName
                                            if ($signature.Status -ne 'Valid') {
                                                $english = $script:Language -eq 'en'
                                                $warning = New-Object System.Windows.Window
                                                $warning.Title = if ($english) { 'Installer verification' } else { 'Verificacion del instalador' }
                                                $warning.Width = 520; $warning.SizeToContent = 'Height'; $warning.WindowStartupLocation = 'CenterScreen'; $warning.Background = '#101722'
                                                $body = New-Object System.Windows.Controls.StackPanel
                                                $body.Margin = '20'
                                                $heading = New-Object System.Windows.Controls.TextBlock
                                                $heading.Text = ([string][char]0x26A0) + '  ' + $warning.Title
                                                $heading.Foreground = '#EAB308'; $heading.FontSize = 20; $heading.FontWeight = 'Bold'
                                                [void]$body.Children.Add($heading)
                                                $details = New-Object System.Windows.Controls.TextBlock
                                                $reason = switch ([string]$signature.Status) {
                                                    'NotSigned' { if ($english) { 'The file has no digital signature.' } else { 'El archivo no tiene firma digital.' } }
                                                    'HashMismatch' { if ($english) { 'The file does not match its signature.' } else { 'El archivo no coincide con su firma.' } }
                                                    'NotTrusted' { if ($english) { 'The signature is not trusted.' } else { 'La firma no es de confianza.' } }
                                                    default { if ($english) { 'Windows could not validate the signature.' } else { 'Windows no pudo validar la firma.' } }
                                                }
                                                $details.Text = $file.Name + [Environment]::NewLine + $reason + [Environment]::NewLine + $(if ($english) { 'Installation blocked. Obtain a trusted installer.' } else { 'Instalacion bloqueada. Obten un instalador de confianza.' })
                                                $details.Foreground = '#FFFFFF'; $details.TextWrapping = 'Wrap'; $details.Margin = '0,12,0,16'
                                                [void]$body.Children.Add($details)
                                                $info = New-Object System.Windows.Controls.Button
                                                $info.Content = if ($english) { 'Signature details' } else { 'Ver detalles de la firma' }
                                                $info.Padding = '12,8'; $info.Margin = '0,0,0,8'
                                                $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
                                                $hashBox = New-Object System.Windows.Controls.TextBox
                                                if ($signature.Status -eq 'NotSigned' -and $file.Name -eq 'FaceITDemoAutoManagerSetup.exe' -and $hash -eq 'D2AF909C7360BE4C7B23AE5D8A78CF58D6C4B1A4DE00E8B744A6EDD5F16088AA') {
                                                    $details.Text += [Environment]::NewLine + $(if ($english) { 'SHA-256 matches GitHub release v1.1.0. Signature remains unverified.' } else { 'SHA-256 coincide con la publicacion GitHub v1.1.0. Firma no verificada.' })
                                                }
                                                $hashBox.Text = $hash; $hashBox.IsReadOnly = $true; $hashBox.TextWrapping = 'Wrap'; $hashBox.Margin = '0,0,0,8'
                                                $hashBox.ToolTip = 'SHA-256'
                                                [void]$body.Children.Add($hashBox)
                                                $compare = New-Object System.Windows.Controls.TextBox
                                                $compare.Margin = '0,0,0,8'
                                                $compare.ToolTip = if ($english) { 'Paste SHA-256 published by the official developer' } else { 'Pega el SHA-256 publicado por el desarrollador oficial' }
                                                [void]$body.Children.Add($compare)
                                                $check = New-Object System.Windows.Controls.Button
                                                $check.Content = if ($english) { 'Compare SHA-256' } else { 'Comparar SHA-256' }
                                                $check.Tag = @{Input=$compare;Hash=$hash;English=$english}
                                                $check.Margin = '0,0,0,8'
                                                $check.Add_Click({
                                                    param($sender,$eventArgs)
                                                    $d = $sender.Tag
                                                    $expected = $d.Input.Text.Trim()
                                                    $msg = if ($expected -notmatch '^[0-9a-fA-F]{64}$') { 'SHA-256 invalido / Invalid SHA-256' } elseif ($expected -eq $d.Hash) { 'Hash coincide / Hash matches. Verify official source. Signature protection remains active.' } else { 'Hash no coincide / Hash mismatch' }
                                                    [void][System.Windows.MessageBox]::Show($msg,'SHA-256')
                                                })
                                                [void]$body.Children.Add($check)
                                                $info.Tag = "$($file.FullName)" + [Environment]::NewLine + "$($signature.Status)" + [Environment]::NewLine + "$($signature.StatusMessage)"
                                                $info.Add_Click({ param($sender,$eventArgs) [void][System.Windows.MessageBox]::Show([string]$sender.Tag,'Authenticode') })
                                                [void]$body.Children.Add($info)
                                                $close = New-Object System.Windows.Controls.Button
                                                $close.Content = if ($english) { 'Close' } else { 'Cerrar' }
                                                $close.IsCancel = $true; $close.Padding = '12,8'
                                                [void]$body.Children.Add($close)
                                                $warning.Content = $body
                                                [void]$warning.ShowDialog()
                                                return
                                            }
                                            $publisher = $signature.SignerCertificate.Subject
                                            $prompt = "Install / Instalar: $($file.FullName)" + [Environment]::NewLine + "Publisher / Fabricante: $publisher"
                                            $confirm = New-Object System.Windows.Window
                                            $confirm.Title = 'CW-WinOptimizer'
                                            $confirm.Width = 520; $confirm.SizeToContent = 'Height'; $confirm.WindowStartupLocation = 'CenterScreen'
                                            $confirm.Background = '#101722'
                                            $body = New-Object System.Windows.Controls.StackPanel
                                            $body.Margin = '20'
                                            $heading = New-Object System.Windows.Controls.TextBlock
                                            $heading.Text = if ($script:Language -eq 'en') { 'Confirm installation' } else { 'Confirmar instalacion' }
                                            $heading.Foreground = '#D4AF37'; $heading.FontSize = 22; $heading.FontWeight = 'Bold'
                                            [void]$body.Children.Add($heading)
                                            $details = New-Object System.Windows.Controls.TextBlock
                                            $details.Text = $prompt; $details.Foreground = '#FFFFFF'; $details.TextWrapping = 'Wrap'; $details.Margin = '0,12,0,16'
                                            [void]$body.Children.Add($details)
                                            $buttons = New-Object System.Windows.Controls.StackPanel
                                            $buttons.Orientation = 'Horizontal'; $buttons.HorizontalAlignment = 'Right'
                                            $cancel = New-Object System.Windows.Controls.Button
                                            $cancel.Content = if ($script:Language -eq 'en') { 'Cancel' } else { 'Cancelar' }
                                            $cancel.IsCancel = $true; $cancel.Padding = '16,10'; $cancel.Margin = '0,0,8,0'
                                            [void]$buttons.Children.Add($cancel)
                                            $install = New-Object System.Windows.Controls.Button
                                            $install.Content = ([string][char]0x2193) + '  ' + $(if ($script:Language -eq 'en') { 'Install' } else { 'Instalar' })
                                            $install.Background = '#163B29'; $install.Foreground = '#4ADE80'; $install.FontWeight = 'Bold'; $install.Padding = '20,10'
                                            $install.Tag = $confirm
                                            $install.Add_Click({ param($sender,$eventArgs) $sender.Tag.DialogResult = $true })
                                            [void]$buttons.Children.Add($install)
                                            [void]$body.Children.Add($buttons)
                                            $confirm.Content = $body
                                            if ($confirm.ShowDialog() -eq $true) {
                                                if ($file.Extension -eq '.msi') {
                                                    Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\msiexec.exe') -ArgumentList ('/i "' + $file.FullName + '"') -ErrorAction Stop
                                                } else {
                                                    Start-Process -FilePath $file.FullName -ErrorAction Stop
                                                }
                                            }
                                        }
                                    }
                                }
                            } catch { Write-Log $_.Exception.Message 'Red'; [void][System.Windows.MessageBox]::Show($_.Exception.Message) }
                        })
                        [void]$stack.Children.Add($btn)
                    }
                    $choice.Content = $stack
                    [void]$choice.ShowDialog()
                })
                $icon = New-Object System.Windows.Controls.TextBlock
                $icon.Text = [string][char]0x25A3; $icon.FontSize = 28; $icon.Foreground = '#94A3B8'; $icon.Margin = '0,0,12,0'
                [System.Windows.Controls.DockPanel]::SetDock($icon,'Left')
                [void]$row.Children.Add($icon)
                $details = New-Object System.Windows.Controls.StackPanel
                $name = New-Object System.Windows.Controls.TextBlock
                $name.Text = $item.Name; $name.Foreground = '#FFFFFF'; $name.FontWeight = 'Bold'; $name.FontSize = 15; $name.TextWrapping = 'Wrap'
                [void]$details.Children.Add($name)
                $meta = New-Object System.Windows.Controls.TextBlock
                $status = if ($item.Status -eq 'Pending verification') { if ($english) { 'Pending verification' } else { 'Pendiente de verificar' } } elseif ($english) { 'Uninstalled' } else { 'Desinstalado' }
                $meta.Text = "$($item.SizeText) | $status | $($item.RemovedAt)"; $meta.Foreground = '#AAB7C8'; $meta.TextWrapping = 'Wrap'
                [void]$details.Children.Add($meta)
                [void]$row.Children.Add($details)
                $card.Child = $row
                [void]$cards.Children.Add($card)
            }
        }.GetNewClosure()
        $search.Add_TextChanged({ & $render }.GetNewClosure())
        & $render
        $dialog.Content = $panel
        [void]$dialog.ShowDialog()
    })
    $window.FindName('BtnOpenInstalledApps').Add_Click({
        $selected = @($script:ProgramsGrid.SelectedItems)
        if ($selected.Count -eq 0) { return }
        $names = ($selected | ForEach-Object Name) -join [Environment]::NewLine
        if ([System.Windows.MessageBox]::Show($names,'Confirmar desinstalacion / Confirm uninstall','YesNo','Warning') -ne 'Yes') { return }
        try { New-RestorePointIfNeeded } catch { return }
        foreach ($app in $selected) {
            try {
                if ($app.NoRemove -eq 1 -or $app.Name -match 'Microsoft Visual C\+\+|Microsoft.*Runtime|Windows.*Update|Microsoft Edge WebView|Driver|Controlador|Security Update') { throw 'Protected component' }
                $command = [Environment]::ExpandEnvironmentVariables($app.Uninstall).Trim()
                if ($command -match '^"?msiexec(?:\.exe)?"?\s+[/\-][IX]\s*(\{[0-9A-Fa-f-]{36}\})\s*$') {
                    $exe = Join-Path $env:SystemRoot 'System32\msiexec.exe'
                    $arguments = '/x ' + $Matches[1]
                } elseif ($command -match '^"([^"]+\.exe)"(?:\s+(.*))?$' -or $command -match '^([A-Za-z]:\\[^"]*?\.exe)(?:\s+(.*))?$') {
                    $exe = $Matches[1]
                    $arguments = $Matches[2]
                    if ($exe -notmatch '^[A-Za-z]:\\' -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Uninstaller not found' }
                    if ($exe -match '\\(?:cmd|powershell|pwsh|rundll32|regsvr32|wscript|cscript|mshta|msiexec)\.exe$') { throw 'Unsupported uninstaller' }
                } else { throw 'Unsupported uninstall command' }
                $params = @{FilePath=$exe; Wait=$true; PassThru=$true; ErrorAction='Stop'}
                if ($arguments) { $params.ArgumentList = $arguments }
                $process = Start-Process @params
                Write-Log "Uninstall: $($app.Name) - Exit code: $($process.ExitCode)" 'Gray'
                if ($process.ExitCode -in @(0,1641,3010) -or ($app.RegistryPath -and -not (Test-Path -LiteralPath $app.RegistryPath))) {
                    try {
                        $history = @()
                        if (Test-Path -LiteralPath $script:ProgramHistoryPath) { $history = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) }) }
                        $history += [pscustomobject]@{Name=$app.Name;Version=$app.Version;Publisher=$app.Publisher;SizeText=$app.SizeText;RemovedAt=(Get-Date -Format 'dd/MM/yyyy HH:mm'); Status=if ($app.RegistryPath -and -not (Test-Path -LiteralPath $app.RegistryPath)) { 'Verified' } else { 'Pending verification' }}
                        New-Item -ItemType Directory -Path (Split-Path -Parent $script:ProgramHistoryPath) -Force -ErrorAction Stop | Out-Null
                        ConvertTo-Json -InputObject @($history) -Depth 4 | Set-Content -LiteralPath $script:ProgramHistoryPath -Encoding UTF8 -ErrorAction Stop
                        Write-Log "History saved: $($app.Name)" 'Gray'
                    } catch { Write-Log "History: $($_.Exception.Message)" 'Yellow' }
                }
                if ($process.ExitCode -eq 0 -and $app.RegistryPath -and (Test-Path -LiteralPath $app.RegistryPath)) {
                    $entry = Get-ItemProperty -LiteralPath $app.RegistryPath -ErrorAction Stop
                    $nativeKey = (Get-Item -LiteralPath $app.RegistryPath -ErrorAction Stop).Name
                    if ($nativeKey -match '^HKEY_(LOCAL_MACHINE|CURRENT_USER)\\SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows\\CurrentVersion\\Uninstall\\[^\\]+$' -and $entry.DisplayName -eq $app.Name -and $entry.UninstallString -eq $app.Uninstall -and $entry.SystemComponent -ne 1 -and $entry.NoRemove -ne 1 -and -not $entry.WindowsInstaller -and -not $entry.ParentKeyName) {
                        $prompt = if ($script:Language -eq 'en') { 'Possible leftover uninstall entry. Remove only if the program is fully uninstalled? A registry backup will be saved.' } else { 'Posible registro residual de desinstalacion. Eliminar solo si el programa ya no esta instalado? Se guardara una copia del registro.' }
                        if ([System.Windows.MessageBox]::Show(($prompt + [Environment]::NewLine + $nativeKey),'CW-WinOptimizer','YesNo','Warning') -eq 'Yes') {
                            $backupDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'CW-WinOptimizer-RegistryBackups'
                            New-Item -ItemType Directory -Path $backupDir -Force -ErrorAction Stop | Out-Null
                            $backup = Join-Path $backupDir ([guid]::NewGuid().ToString() + '.reg')
                            & (Join-Path $env:SystemRoot 'System32\reg.exe') export $nativeKey $backup /y | Out-Null
                            if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $backup -PathType Leaf)) { throw 'Registry backup failed; cleanup cancelled' }
                            $children = @(Get-ChildItem -LiteralPath $app.RegistryPath -ErrorAction Stop)
                            if ($children.Count -ne 0) { throw 'Registry entry contains subkeys; cleanup skipped' }
                            Remove-Item -LiteralPath $app.RegistryPath -ErrorAction Stop
                            Write-Log "Registry backup: $backup" 'Green'
                        }
                    }
                }
                if ($process.ExitCode -eq 0 -and $app.InstallLocation -and (Test-Path -LiteralPath $app.InstallLocation -PathType Container)) {
                    $folder = Get-Item -LiteralPath $app.InstallLocation -Force -ErrorAction Stop
                    $full = $folder.FullName.TrimEnd('\')
                    $roots = @($env:ProgramFiles, [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) | Where-Object { $_ }
                    $allowed = @($roots | Where-Object { [IO.Path]::GetDirectoryName($full) -eq $_.TrimEnd('\') }).Count -gt 0
                    $protected = $folder.Name -match '^(Common Files|Windows.*|Microsoft.*|Internet Explorer|ModifiableWindowsApps|Uninstall Information|dotnet|Reference Assemblies|MSBuild|NVIDIA.*|AMD.*|Intel.*)$'
                    $sameName = $folder.Name -eq $app.Name
                    if ($allowed -and -not $protected -and -not ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                        $others = @(Get-ItemProperty -Path @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') -ErrorAction SilentlyContinue | Where-Object { $_.InstallLocation -and $_.InstallLocation.TrimEnd('\').StartsWith($full,[StringComparison]::OrdinalIgnoreCase) })
                        if ($others.Count -eq 0) {
                            $items = @(Get-ChildItem -LiteralPath $full -Force -Recurse -ErrorAction Stop)
                            if (@($items | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count -eq 0) {
                                $prompt = if ($script:Language -eq 'en') { 'Remaining installation folder. Move to Recycle Bin? Review first; it may contain personal files.' } else { 'Carpeta residual. Mover a la Papelera? Revisa primero: puede contener archivos personales.' }
                                if (-not $sameName) {
                                    $prompt += [Environment]::NewLine + 'Registered program / Programa: ' + $app.Name + [Environment]::NewLine + 'Folder name differs. Verify ownership / Verifica que pertenezca al programa.'
                                }
                                if ([System.Windows.MessageBox]::Show(($prompt + [Environment]::NewLine + $full),'CW-WinOptimizer','YesNo','Warning','No') -eq 'Yes') {
                                    Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
                                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($full,[Microsoft.VisualBasic.FileIO.UIOption]::AllDialogs,[Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin,[Microsoft.VisualBasic.FileIO.UICancelOption]::ThrowException)
                                    if (Test-Path -LiteralPath $full) { Write-Log "Folder remains: $full" 'Yellow' } else { Write-Log "Moved to Recycle Bin: $full" 'Green' }
                                }
                            } else { Write-Log "Folder contains links; review only: $full" 'Yellow' }
                        } else { Write-Log "Folder still registered; review only: $full" 'Yellow' }
                    } else {
                        Write-Log "Folder review: $full | Registered name: $($app.Name) | Folder name: $($folder.Name) | Allowed root: $allowed | Protected: $protected | Exact name: $sameName | Reparse point: $([bool]($folder.Attributes -band [IO.FileAttributes]::ReparsePoint))" 'Yellow'
                        if ($allowed -and -not $protected -and -not ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                            if ([System.Windows.MessageBox]::Show("Abrir carpeta para revisar su contenido? / Open folder for review?"+[Environment]::NewLine+$full,'CW-WinOptimizer','YesNo','Question') -eq 'Yes') {
                                Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList ('"' + $full + '"')
                            }
                        }
                    }
                }
            } catch { Write-Log "$($app.Name): $($_.Exception.Message)" 'Red' }
        }
        $script:MainWindow.FindName('BtnScanPrograms').RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Button]::ClickEvent)))
    })

    $btnApply.Add_Click({ Invoke-Apply })
    # Registrar el boton antes de inicializar el idioma para que Set-CWLanguage lo actualice.
    $script:LanguageToggle = $languageToggle
    Set-CWLanguage -Language (Resolve-CWLanguage)
    $btnUndo.Add_Click({ Invoke-UndoSelected })
    $btnUndoAll.Add_Click({ Invoke-UndoAllFromLog })
    $btnBloatAll.Add_Click({
        $msg = 'Seguro que quieres desinstalar TODO el bloatware (pestana Desbloat)?'
        if ([System.Windows.MessageBox]::Show($msg, 'Confirmar', 'YesNo', 'Warning') -eq 'Yes') {
            Invoke-UninstallAllBloat
        }
    })

    if ($btnExportReport) { $btnExportReport.Add_Click({ Export-CWSystemReport }) }
    if ($btnExportSettings) { $btnExportSettings.Add_Click({ Export-CWAppSettings }) }
    if ($btnImportSettings) { $btnImportSettings.Add_Click({ Import-CWAppSettings }) }
    if ($languageToggle) {
        Register-CWLanguageGesture $languageToggle $false
    }

    $btnCleanTemp.Add_Click({
        $msg = 'Se eliminaran archivos de las carpetas temporales de Windows y del usuario. Los archivos en uso se omitiran. Descargas, Documentos y Papelera no se tocaran. Continuar?'
        if ([System.Windows.MessageBox]::Show($msg, 'Confirmar limpieza', 'YesNo', 'Warning') -eq 'Yes') { Invoke-CleanTemporaryFiles }
    })

    $script:InventoryPath = Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\program-inventory.json'
    $script:InventoryCheck = {
        try {
            $roots = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
            $current = @(foreach ($root in $roots) {
                if (-not (Test-Path -LiteralPath $root)) { continue }
                foreach ($key in Get-ChildItem -LiteralPath $root -ErrorAction Stop) {
                    $p = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop
                    if (-not $p.DisplayName -or $p.SystemComponent -eq 1 -or $p.ParentKeyName) { continue }
                    $size = if ($p.EstimatedSize -gt 0) { '{0:N1} MB' -f ($p.EstimatedSize / 1024) } else { 'N/D' }
                    [pscustomobject]@{Name=[string]$p.DisplayName;Publisher=[string]$p.Publisher;Version=[string]$p.DisplayVersion;SizeText=$size}
                }
            })
            if ($current.Count -eq 0) { return }
            if (Test-Path -LiteralPath $script:InventoryPath) {
                $previous = @(Get-Content -LiteralPath $script:InventoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) })
                $history = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) })
                $names = @{}; foreach ($p in $current) { $names[$p.Name] = $true }
                $changed = $false
                foreach ($old in $previous) {
                    if (-not $old.Name -or $names.ContainsKey($old.Name)) { continue }
                    if (@($history | Where-Object { $_.Name -eq $old.Name -and $_.Version -eq $old.Version }).Count -gt 0) { continue }
                    $history += [pscustomobject]@{Name=$old.Name;Publisher=$old.Publisher;Version=$old.Version;SizeText=$old.SizeText;RemovedAt=(Get-Date -Format 'dd/MM/yyyy HH:mm');Status='Pending verification'}
                    $changed = $true
                    Write-Log "External removal candidate: $($old.Name)" 'Gray'
                }
                if ($changed) { ConvertTo-Json -InputObject @($history) -Depth 4 | Set-Content -LiteralPath $script:ProgramHistoryPath -Encoding UTF8 -ErrorAction Stop }
            }
            ConvertTo-Json -InputObject @($current) -Depth 4 | Set-Content -LiteralPath $script:InventoryPath -Encoding UTF8 -ErrorAction Stop
        } catch { Write-Log "Inventory: $($_.Exception.Message)" 'Yellow' }
    }
    & $script:InventoryCheck
    $script:InventoryTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:InventoryTimer.Interval = [TimeSpan]::FromSeconds(60)
    $script:InventoryTimer.Add_Tick({ & $script:InventoryCheck })
    $script:InventoryTimer.Start()

    Update-SystemDashboard
    Update-CpuLoad
    $script:CpuLoadTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:CpuLoadTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:CpuLoadTimer.Add_Tick({ if ($script:MainTabsControl.SelectedIndex -eq 0 -and $script:MainWindow.WindowState -ne 'Minimized') { Update-CpuLoad } })
    $script:CpuLoadTimer.Start()

    $script:DashboardTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:DashboardTimer.Interval = [TimeSpan]::FromSeconds(2)
    $script:DashboardTimer.Add_Tick({ if ($script:MainTabsControl.SelectedIndex -eq 0 -and $script:MainWindow.WindowState -ne 'Minimized') { Update-SystemDashboard } })
    $script:DashboardTimer.Start()

    $script:ClockTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:ClockTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:ClockTimer.Add_Tick({ Update-CWClock })
    $script:ClockTimer.Start()
    $script:ActivityLed = $window.FindName('ActivityLed')
    $pulse = New-Object System.Windows.Media.Animation.DoubleAnimation
    $pulse.From = 0.35
    $pulse.To = 1.0
    $pulse.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(850))
    $pulse.AutoReverse = $true
    $pulse.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $pulse.EasingFunction = New-Object System.Windows.Media.Animation.SineEase
    $pulse.EasingFunction.EasingMode = 'EaseInOut'
    $script:ActivityLed.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $pulse)
    $script:ActivityTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:ActivityTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:ShowActivityDiagnostics = {
        if (-not $script:ActivityLastError) { return }
        $en = $script:Language -eq 'en'
        $dialog = New-Object System.Windows.Window
        $dialog.Title = if ($en) { 'Error diagnostics' } else { 'Diagnostico de errores' }
        $dialog.Width = 650
        $dialog.Height = 420
        $dialog.Owner = $script:MainWindow
        $dialog.WindowStartupLocation = 'CenterOwner'
        $panel = New-Object System.Windows.Controls.DockPanel
        $panel.Margin = '16'
        $buttons = New-Object System.Windows.Controls.StackPanel
        $buttons.Orientation = 'Horizontal'
        [System.Windows.Controls.DockPanel]::SetDock($buttons, 'Bottom')
        $copy = New-Object System.Windows.Controls.Button
        $copy.Content = if ($en) { 'Copy errors' } else { 'Copiar errores' }
        $copy.Padding = '12,6'
        $close = New-Object System.Windows.Controls.Button
        $close.Content = if ($en) { 'Close' } else { 'Cerrar' }
        $close.Padding = '12,6'
        $close.IsCancel = $true
        [void]$buttons.Children.Add($copy)
        [void]$buttons.Children.Add($close)
        [void]$panel.Children.Add($buttons)
        $details = New-Object System.Windows.Controls.TextBox
        $details.IsReadOnly = $true
        $details.TextWrapping = 'Wrap'
        $details.VerticalScrollBarVisibility = 'Auto'
        $details.Margin = '0,0,0,12'
        $details.Text = (@($script:ActivityErrors | Sort-Object Date -Descending | ForEach-Object {
            $severity = if ($_.Severity -eq 'Red') { 'Error' } elseif ($en) { 'Warning' } else { 'Advertencia' }
            "$($_.Date) | $severity | $($_.Component)" + [Environment]::NewLine + $_.Message
        }) -join ([Environment]::NewLine + [Environment]::NewLine))
        $copy.Add_Click({ try { [System.Windows.Clipboard]::SetText($details.Text) } catch { [void][System.Windows.MessageBox]::Show($_.Exception.Message) } }.GetNewClosure())
        [void]$panel.Children.Add($details)
        $dialog.Content = $panel
        [void]$dialog.ShowDialog()
    }
    $script:ActivityLed.Add_MouseLeftButtonUp({ & $script:ShowActivityDiagnostics })
    $window.FindName('ActivityStatus').Add_MouseLeftButtonUp({ & $script:ShowActivityDiagnostics })
    $script:ActivityTipKey = ''
    $script:UpdateActivityTip = {
        param([bool]$failed)
        $en = $script:Language -eq 'en'
        $key = "$failed|$en|$($script:ActivityLastError)"
        if ($script:ActivityTipKey -eq $key) { return }
        $script:ActivityTipKey = $key
        foreach ($target in @($script:ActivityLed, $script:MainWindow.FindName('ActivityStatus'))) {
            $tip = New-Object System.Windows.Controls.ToolTip
            $tip.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#252525')
            $tip.Foreground = [System.Windows.Media.Brushes]::White
            $tip.Padding = '12'
            $stack = New-Object System.Windows.Controls.StackPanel
            $stack.MaxWidth = 360
            $heading = New-Object System.Windows.Controls.TextBlock
            $heading.FontWeight = 'Bold'
            $heading.Text = if ($en) { 'Optimizer status' } else { 'Estado del optimizador' }
            $body = New-Object System.Windows.Controls.TextBlock
            $body.TextWrapping = 'Wrap'
            $body.Margin = '0,6,0,6'
            $body.Text = if ($failed) { $script:ActivityLastError } elseif ($en) { 'No errors detected during the current session.' } else { 'No se han detectado errores durante la sesion actual.' }
            $foot = New-Object System.Windows.Controls.TextBlock
            $foot.TextWrapping = 'Wrap'
            $foot.Foreground = if ($failed) { [System.Windows.Media.Brushes]::Salmon } else { [System.Windows.Media.Brushes]::LightGreen }
            $foot.Text = if ($failed) { if ($en) { 'Click to view diagnostics' } else { 'Haz clic para consultar el diagnostico' } } else { if ($en) { 'Normal operation' } else { 'Funcionamiento normal' } }
            [void]$stack.Children.Add($heading)
            [void]$stack.Children.Add($body)
            [void]$stack.Children.Add($foot)
            $tip.Content = $stack
            $target.ToolTip = $tip
        }
    }
    $script:ActivityTimer.Add_Tick({
        $status = $script:MainWindow.FindName('ActivityStatus')
        if ($status) {
            if ($script:ActivityLastError) {
                $detail = $script:ActivityLastError
                $status.Text = if ($script:Language -eq 'en') { 'Error detected' } else { 'Error detectado' }
                $status.Foreground = if ($script:IsDarkTheme) { [System.Windows.Media.Brushes]::Salmon } else { [System.Windows.Media.Brushes]::DarkRed }
                $status.Cursor = [System.Windows.Input.Cursors]::Hand
                $script:ActivityLed.Cursor = [System.Windows.Input.Cursors]::Hand

                $script:ActivityLed.Fill = [System.Windows.Media.Brushes]::Red
                $script:ActivityLed.Effect.Color = [System.Windows.Media.Colors]::Red
                & $script:UpdateActivityTip $true
            } else {
                $script:ActivityLed.Fill = [System.Windows.Media.Brushes]::LimeGreen
                $script:ActivityLed.Effect.Color = [System.Windows.Media.Colors]::LimeGreen
                & $script:UpdateActivityTip $false
                $status.Cursor = [System.Windows.Input.Cursors]::Arrow
                $script:ActivityLed.Cursor = [System.Windows.Input.Cursors]::Arrow

                $status.Text = if ($script:Language -eq 'en') { 'Everything is working correctly' } else { 'Todo funciona correctamente' }
                $status.Foreground = if ($script:IsDarkTheme) { [System.Windows.Media.Brushes]::LightGreen } else { [System.Windows.Media.Brushes]::ForestGreen }
            }
        }
    })
    $script:ActivityTimer.Start()



    $script:CWMusicEnabled = $false # Temporary feature switch
    $window.FindName("CWMusicPanel").Visibility = if ($script:CWMusicEnabled) {"Visible"} else {"Collapsed"}
    if ($script:CWMusicEnabled) {
    # Native MCI waveaudio: no Windows Media Player dependency.
    $script:MusicPlaying = $false
    $script:MusicPath = $null
    $script:MusicName = 'Music'
    $script:CurrentTrack = 0
    $script:MusicTitle = $window.FindName('MusicTitle')
    $script:MusicPlay = $window.FindName('MusicPlay')
    $script:MusicMute = $window.FindName('MusicMute')
    $script:MusicPercent = $window.FindName('MusicPercent')
    $script:CWAudioReady = $false
    $script:CWAudioOpen = $false
    $script:CWAudioMuted = $false
    $script:CWAudioVolume = 20
    try {
        if (-not ('CWNativeAudio' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class CWNativeAudio {
    [DllImport("winmm.dll", CharSet=CharSet.Unicode)]
    public static extern int mciSendString(string command, StringBuilder result, int length, IntPtr callback);
    [DllImport("winmm.dll")]
    public static extern int waveOutSetVolume(IntPtr device, uint volume);
}
'@ -ErrorAction Stop
        }
        $script:CWAudioReady = $true
    } catch { $script:MusicTitle.Text = 'Audio unavailable' }
    function script:Invoke-CWAudioCommand([string]$Command) {
        if (-not $script:CWAudioReady) { return -1 }
        return [CWNativeAudio]::mciSendString($Command,$null,0,[IntPtr]::Zero)
    }
    function script:Stop-CWNativeAudio {
        if ($script:CWAudioOpen) { [void](Invoke-CWAudioCommand 'close cwmusic') }
        $script:CWAudioOpen = $false
        $script:MusicPlaying = $false
    }
    function script:Set-CWNativeVolume {
        if ($script:CWAudioOpen) {
            $level = if ($script:CWAudioMuted) { 0 } else { [int]($script:CWAudioVolume * 10) }
            [void](Invoke-CWAudioCommand "setaudio cwmusic volume to $level")
        }
    }
    $script:StartMusic = {
        if (-not $script:CWAudioReady -or -not $script:MusicPath -or -not (Test-Path -LiteralPath $script:MusicPath -PathType Leaf)) { return }
        Stop-CWNativeAudio
        $resolvedAudio = (Get-Item -LiteralPath $script:MusicPath).FullName
        $audioType = if ([IO.Path]::GetExtension($resolvedAudio) -eq '.mp3') { 'mpegvideo' } else { 'waveaudio' }
        $command = 'open "' + $resolvedAudio + '" type ' + $audioType + ' alias cwmusic'
        if ((Invoke-CWAudioCommand $command) -ne 0) { $script:MusicTitle.Text = 'Audio unavailable'; return }
        $script:CWAudioOpen = $true
        Set-CWNativeVolume
        if ((Invoke-CWAudioCommand 'play cwmusic from 0') -eq 0) {
            $script:MusicPlaying = $true
            if ($script:CWAudioMuted) { [void](Invoke-CWAudioCommand 'pause cwmusic') }
            $script:MusicPlay.Content = 'Pause'
            $script:MusicTitle.Text = $script:MusicName
        } else { Stop-CWNativeAudio; $script:MusicTitle.Text = 'Audio unavailable' }
    }
    $script:CWAudioTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWAudioTimer.Interval = [TimeSpan]::FromMilliseconds(500)
    $script:CWAudioTimer.Add_Tick({
        if ($script:MusicPlaying -and $script:CWAudioOpen -and -not $script:CWAudioMuted) {
            $result = New-Object Text.StringBuilder 64
            if ([CWNativeAudio]::mciSendString('status cwmusic mode',$result,64,[IntPtr]::Zero) -eq 0 -and $result.ToString() -eq 'stopped') {
                if ((Invoke-CWAudioCommand 'play cwmusic from 0') -ne 0) { Stop-CWNativeAudio; $script:MusicPlay.Content = 'Play' }
            }
        }
    })
    $script:CWAudioTimer.Start()
    $script:MusicPlay.Add_Click({
        if ($script:MusicPlaying) { [void](Invoke-CWAudioCommand 'pause cwmusic'); $script:MusicPlaying = $false; $script:MusicPlay.Content = 'Play' }
        elseif ($script:CWAudioOpen) {
            if ((Invoke-CWAudioCommand 'play cwmusic') -eq 0) { $script:MusicPlaying = $true; if ($script:CWAudioMuted) { [void](Invoke-CWAudioCommand 'pause cwmusic') }; $script:MusicPlay.Content = 'Pause' }
        } else { & $script:SelectBuiltInMusic $script:CurrentTrack }
    })
    $script:MusicMute.Add_Click({
        $script:CWAudioMuted = -not $script:CWAudioMuted
        if ($script:CWAudioOpen -and $script:MusicPlaying) {
            if ($script:CWAudioMuted) { [void](Invoke-CWAudioCommand 'pause cwmusic') }
            else { [void](Invoke-CWAudioCommand 'play cwmusic') }
        }
        $script:MusicMute.Content = if ($script:CWAudioMuted) { 'Unmute' } else { 'Mute' }
    })
    $window.FindName('MusicVolume').Add_ValueChanged({
        param($sender,$eventArgs)
        $script:CWAudioVolume = $sender.Value
        Set-CWNativeVolume
        $script:MusicPercent.Text = ('{0:0}%' -f $sender.Value)
    })
    $script:SelectBuiltInMusic = {
    param([int]$track = 4)
    $track = 4
    $script:CurrentTrack = $track
    $names = @('RKT - Cumbia')
    if ($track -eq 4) {
        $rktPath = Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\Rkt.mp3'
        try {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($rktPath))
            if (-not (Test-Path -LiteralPath $rktPath -PathType Leaf)) {
                $rktTemp = $rktPath + '.tmp'
                Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/chrisforj/CW-WinOptimizer/main/Rkt.mp3' -OutFile $rktTemp -TimeoutSec 30 -ErrorAction Stop
                Move-Item -LiteralPath $rktTemp -Destination $rktPath -Force
            }
            $script:MusicPath = $rktPath
            $script:MusicName = $names[0]
            & $script:StartMusic
            Set-Content -LiteralPath (Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\music-track-v9.13.9.txt') -Value $track -ErrorAction SilentlyContinue
        } catch { Write-Log ("RKT audio: " + $_.Exception.Message) 'Yellow' }
        return
    }
    }
    $trackIndex = 4
    $script:MusicPopup = $window.FindName('MusicPopup')
    $window.FindName('MusicOpen').Add_Click({ $script:MusicPopup.IsOpen = -not $script:MusicPopup.IsOpen })
    $window.FindName('MusicPrev').Add_Click({ & $script:SelectBuiltInMusic 4 })
    $window.FindName('MusicNext').Add_Click({ & $script:SelectBuiltInMusic 4 })
    $musicMenu = $window.FindName('MusicTracks')
    $musicMenu.Content = 'Elegir pista / Choose track'
    $musicMenu.Add_Click({
        param($sender,$e)
        $menu = New-Object System.Windows.Controls.ContextMenu
        $names = @('RKT - Cumbia')
        for ($j=0; $j -lt $names.Count; $j++) {
            $item = New-Object System.Windows.Controls.MenuItem
            $item.Header = $names[$j]
            $item.Tag = 4
            $item.Add_Click({ param($sender,$e) & $script:SelectBuiltInMusic ([int]$sender.Tag) })
            [void]$menu.Items.Add($item)
        }
        $menu.PlacementTarget = $sender
        $menu.IsOpen = $true
    })
    & $script:SelectBuiltInMusic $trackIndex
    }

    $window.Add_Closed({
        if ($script:CWAudioTimer) { $script:CWAudioTimer.Stop() }
        if ($script:CWMusicEnabled) { Stop-CWNativeAudio }
        if ($script:ActivityTimer) { $script:ActivityTimer.Stop() }
        if ($script:InventoryTimer) { $script:InventoryTimer.Stop() }
        if ($script:ClockTimer) { $script:ClockTimer.Stop() }
        if ($script:CWDisksAuto) { $script:CWDisksAuto.Stop() }
        if ($script:CWDisksTimer) { $script:CWDisksTimer.Stop() }
        if ($script:CWRefreshReset) { $script:CWRefreshReset.Stop() }
        if ($script:CWDisksWorker) { $script:CWDisksWorker.Dispose() }
        if ($script:DashboardTimer) { $script:DashboardTimer.Stop() }
        if ($script:CpuLoadTimer) { $script:CpuLoadTimer.Stop() }
        if ($script:CpuPerformanceCounter) { try { $script:CpuPerformanceCounter.Dispose() } catch { } }
        if ($script:SensorComputer) { try { $script:SensorComputer.Close() } catch { } }
    })

    Set-CWStartupStage 82 'Finalizando controles...' 'Finalizing controls...'
    return $window
}

# -----------------------------------------------------------------------------
# 6. MAIN
# -----------------------------------------------------------------------------
# Standalone authentication preview; does not unlock optimizer features.
Add-Type -AssemblyName PresentationFramework
$script:Base = 'https://hfjmylamcavlnqzyyudp.supabase.co'
$script:PublicKey = 'sb_publishable_Hg4IgBpBgVnTdhVENFg_lQ_A6tZ10O9'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CW-WinOptimizer - Login" Width="710" SizeToContent="Height" WindowStartupLocation="CenterScreen" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" Foreground="#EEEEEE" FontFamily="Segoe UI">
<Window.Resources>
<Style TargetType="Button">
<Setter Property="Background" Value="#1B1B1B"/><Setter Property="Foreground" Value="#EEEEEE"/><Setter Property="BorderBrush" Value="#444444"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Height" Value="44"/><Setter Property="FontSize" Value="14"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5"><Grid><Ellipse x:Name="HoverLed" Width="7" Height="7" Fill="#FFE18A" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="12,0,0,0" Opacity="0"><Ellipse.Effect><DropShadowEffect Color="#FFD700" BlurRadius="13" ShadowDepth="0" Opacity="0.95"/></Ellipse.Effect></Ellipse><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/><Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="HoverLed" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.12"/></Storyboard></BeginStoryboard></Trigger.EnterActions><Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="HoverLed" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.18"/></Storyboard></BeginStoryboard></Trigger.ExitActions></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
</Style>
<Style TargetType="CheckBox"><Setter Property="Foreground" Value="#EEEEEE"/><Setter Property="FontSize" Value="14"/><Setter Property="Background" Value="Transparent"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox"><Border Background="Transparent" Padding="0,3"><StackPanel Orientation="Horizontal" Background="Transparent"><Border Width="15" Height="15" Background="Transparent" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="2" Margin="0,0,7,0" VerticalAlignment="Center"><TextBlock x:Name="Tick" Text="&#x2713;" Foreground="#D4AF37" FontSize="12" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/></Border><ContentPresenter VerticalAlignment="Center" RecognizesAccessKey="True" IsHitTestVisible="False"/></StackPanel></Border><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Tick" Property="Visibility" Value="Visible"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/><Setter Property="Cursor" Value="Arrow"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border Background="#1B1B1B" BorderBrush="#444444" BorderThickness="1" CornerRadius="14" Padding="14">
<StackPanel>
<StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,0,0,4">
<Button x:Name="LoginLanguage" Width="86" Height="28" Margin="0,0,8,0" BorderBrush="#806735" Foreground="#D4AF37" Cursor="Hand"/>
<Button x:Name="CloseLogin" Content="&#x2715;" Width="28" Height="28" BorderThickness="0" ToolTip="Cerrar / Close"/>
</StackPanel>
<Grid Width="180" Height="140" HorizontalAlignment="Center" Margin="0,5,0,0">
<Rectangle x:Name="CWLogoGlow" Width="80" Height="80" IsHitTestVisible="False" Panel.ZIndex="2"/>
<Image x:Name="CWLoginLogo" Width="80" Height="80" Stretch="Uniform" Panel.ZIndex="1"/>
</Grid>
<TextBlock x:Name="CWMetalTitle" Text="CW TECH" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,0">
<TextBlock.Foreground><LinearGradientBrush StartPoint="0,0.3" EndPoint="1,0.7"><GradientStop Color="#A17A32" Offset="0"/><GradientStop Color="#D4AF60" Offset="0.35"/><GradientStop Color="#FFF1B7" Offset="0.5"/><GradientStop Color="#D4AF60" Offset="0.65"/><GradientStop Color="#A17A32" Offset="1"/></LinearGradientBrush></TextBlock.Foreground>
<TextBlock.Triggers><EventTrigger RoutedEvent="FrameworkElement.Loaded"><BeginStoryboard><Storyboard RepeatBehavior="Forever"><DoubleAnimation Storyboard.TargetProperty="(TextBlock.Foreground).(LinearGradientBrush.GradientStops)[2].(GradientStop.Offset)" From="0" To="1" Duration="0:0:2.8"/></Storyboard></BeginStoryboard></EventTrigger></TextBlock.Triggers>
</TextBlock>
<Rectangle Width="220" Height="1" Margin="0,10,0,7" HorizontalAlignment="Center"><Rectangle.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="Transparent" Offset="0"/><GradientStop Color="#B9954B" Offset="0.5"/><GradientStop Color="Transparent" Offset="1"/></LinearGradientBrush></Rectangle.Fill></Rectangle>
<TextBlock Text="W I N O P T I M I Z E R" Foreground="#C9AC6B" FontSize="10" HorizontalAlignment="Center"/>
<Border Height="1" Margin="0,10,0,14" Background="Transparent"/>
<TextBlock x:Name="LoginEmailLabel" Text="Correo / Email" Foreground="#CCCCCC" FontWeight="SemiBold"/>
<Border Background="White" CornerRadius="5" Margin="0,10,0,12" Padding="7,0"><TextBox x:Name="Email" Height="38" Background="Transparent" BorderThickness="0" Foreground="#222222" FontSize="14" VerticalContentAlignment="Center"/></Border>
<TextBlock x:Name="LoginPasswordLabel" Text="Contraseña / Password" Foreground="#CCCCCC" FontWeight="SemiBold"/>
<Border Background="White" CornerRadius="5" Margin="0,10,0,14" Padding="7,0"><PasswordBox x:Name="Password" Height="38" Background="Transparent" BorderThickness="0" Foreground="#222222" FontSize="14" VerticalContentAlignment="Center"/></Border>
<CheckBox x:Name="RememberAccount" Content="Recordar mi cuenta" Margin="0,0,0,14"/>
<CheckBox x:Name="AutoLogin" Content="Iniciar sesión automáticamente" IsEnabled="False" Margin="0,0,0,14"/>
<Button x:Name="CWCaptcha" Content="Verificar / Verify" Foreground="#D4AF37" BorderBrush="#806735" Margin="0,0,0,10"/>
<Button x:Name="Login" Content="INICIAR SESIÓN / SIGN IN" Background="#D4AF37" Foreground="#151515" BorderBrush="#D4AF37" FontWeight="Bold" Margin="0,0,0,10" IsDefault="True"/>
<Button x:Name="Register" Content="CREAR CUENTA / SIGN UP" Margin="0,0,0,10"/>
<Button x:Name="Logout" Content="OLVIDAR CUENTA / FORGET ACCOUNT" Height="39"/>
<CheckBox x:Name="CWLoginSoundEnabled" Content="Efectos sonoros / Sound effects" IsChecked="True" Margin="0,12,0,0"/>
<TextBlock x:Name="Status" TextWrapping="Wrap" Margin="0,5,0,0" Foreground="#D4AF37"/>
<Border BorderBrush="#333333" BorderThickness="0,1,0,0" Margin="0,12,0,0" Padding="0,10,0,0">
<StackPanel>
<StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
<Path x:Name="CWConnectionShield" Data="M 8,1 L 15,4 L 15,9 Q 15,14 8,17 Q 1,14 1,9 L 1,4 Z M 4,9 L 7,12 L 12,6" Stroke="#D4AF37" StrokeThickness="1.5" Width="16" Height="18" Stretch="Uniform" Margin="0,0,7,0"/>
<TextBlock x:Name="CWConnectionText" Text="Verificando conexión..." Foreground="#D4AF37" VerticalAlignment="Center"/>
</StackPanel>
<TextBlock Text="CW TECH · Supabase · HTTPS/TLS" Foreground="#999999" FontSize="11" HorizontalAlignment="Center" Margin="0,5,0,0"/>
</StackPanel>
</Border>
</StackPanel>
</Border>
</Window>
'@
$w = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
$w.FindName('CloseLogin').Add_Click({ $w.Close() })

$script:CWLoginWindow = $w
function script:Update-CWLoginLanguage {
    $en = $script:Language -eq 'en'
    $labels = @{
        LoginEmailLabel = @('Correo electrónico','Email')
        LoginPasswordLabel = @('Contraseña','Password')
        RememberAccount = @('Recordar mi cuenta','Remember my account')
        AutoLogin = @('Iniciar sesión automáticamente','Sign in automatically')
        Login = @('INICIAR SESIÓN','SIGN IN')
        Register = @('CREAR CUENTA','SIGN UP')
        Logout = @('OLVIDAR CUENTA','FORGET ACCOUNT')
        CWLoginSoundEnabled = @('Efectos sonoros','Sound effects')
    }
    foreach ($name in $labels.Keys) {
        $control = $script:CWLoginWindow.FindName($name)
        $value = $labels[$name][[int]$en]
        if ($control -is [Windows.Controls.TextBlock]) { $control.Text = $value } else { $control.Content = $value }
    }
    $button = $script:CWLoginWindow.FindName('LoginLanguage')
    $button.Content = if ($en) { 'EN ▾' } else { 'ES ▾' }
    $button.ToolTip = if ($script:CWLanguageMode -eq 'auto') { 'Windows / Auto' } else { 'Manual' }
}
Register-CWLanguageGesture ($w.FindName('LoginLanguage')) $true
Update-CWLoginLanguage

try {
    $cwLogo = $w.FindName('CWLoginLogo')
    $cwGlow = $w.FindName('CWLogoGlow')
    if (Test-Path -LiteralPath $script:LogoPath) {
        $cwBitmap = [Windows.Media.Imaging.BitmapImage]::new()
        $cwBitmap.BeginInit()
        $cwBitmap.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $cwBitmap.UriSource = [Uri]$script:LogoPath
        $cwBitmap.EndInit()
        # Remove only dark background connected to the image edges.
        $cwConverted = [Windows.Media.Imaging.FormatConvertedBitmap]::new($cwBitmap,[Windows.Media.PixelFormats]::Bgra32,$null,0)
        $cwWidth = $cwConverted.PixelWidth
        $cwHeight = $cwConverted.PixelHeight
        $cwStride = $cwWidth * 4
        $cwPixels = New-Object byte[] ($cwStride * $cwHeight)
        $cwConverted.CopyPixels($cwPixels,$cwStride,0)
        $cwSeen = New-Object bool[] ($cwWidth * $cwHeight)
        $cwQueue = [System.Collections.Generic.Queue[int]]::new()
        for ($cx=0; $cx -lt $cwWidth; $cx++) { $cwQueue.Enqueue($cx); $cwQueue.Enqueue(($cwHeight-1)*$cwWidth+$cx) }
        for ($cy=0; $cy -lt $cwHeight; $cy++) { $cwQueue.Enqueue($cy*$cwWidth); $cwQueue.Enqueue($cy*$cwWidth+$cwWidth-1) }
        while ($cwQueue.Count -gt 0) {
            $cp = $cwQueue.Dequeue()
            if ($cwSeen[$cp]) { continue }
            $cwSeen[$cp] = $true
            $cb = $cp*4
            if ($cwPixels[$cb+3] -ne 0 -and [Math]::Max([int]$cwPixels[$cb],[Math]::Max([int]$cwPixels[$cb+1],[int]$cwPixels[$cb+2])) -gt 32) { continue }
            $cwPixels[$cb+3] = 0
            $cx = $cp % $cwWidth
            if ($cx -gt 0) { $cwQueue.Enqueue($cp-1) }
            if ($cx -lt ($cwWidth-1)) { $cwQueue.Enqueue($cp+1) }
            if ($cp -ge $cwWidth) { $cwQueue.Enqueue($cp-$cwWidth) }
            if ($cp -lt ($cwWidth*($cwHeight-1))) { $cwQueue.Enqueue($cp+$cwWidth) }
        }
        $cwLogo.Source = [Windows.Media.Imaging.BitmapSource]::Create($cwWidth,$cwHeight,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$cwPixels,$cwStride)
        $script:CWTransparentLogo = $cwLogo.Source
        $script:CWTransparentLogo.Freeze()
        # Mask the moving highlight to the gold pixels of the original logo.
        $cwMaskPixels = New-Object byte[] ($cwStride*$cwHeight)
        for ($m=0; $m -lt $cwPixels.Length; $m+=4) {
            $b=[int]$cwPixels[$m]; $g=[int]$cwPixels[$m+1]; $r=[int]$cwPixels[$m+2]
            if ($r -gt 85 -and $g -gt 45 -and $r -gt ($b+25) -and $g -gt ($b+10)) {
                $cwMaskPixels[$m]=255; $cwMaskPixels[$m+1]=255; $cwMaskPixels[$m+2]=255
                $cwMaskPixels[$m+3]=$cwPixels[$m+3]
            }
        }
        $cwMaskBitmap=[Windows.Media.Imaging.BitmapSource]::Create($cwWidth,$cwHeight,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$cwMaskPixels,$cwStride)
        $cwMask=[Windows.Media.ImageBrush]::new($cwMaskBitmap)
        $cwMask.Stretch='Uniform'
        $cwGlow.OpacityMask=$cwMask
        $cwShine=[Windows.Media.LinearGradientBrush]::new()
        $cwShine.StartPoint=[Windows.Point]::new(0,0.25)
        $cwShine.EndPoint=[Windows.Point]::new(1,0.75)
        $cwShine.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Colors]::Transparent,0.32))
        $cwShine.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Color]::FromArgb(220,255,249,213),0.5))
        $cwShine.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Colors]::Transparent,0.68))
        $cwShift=[Windows.Media.TranslateTransform]::new(-1.0,0)
        $cwShine.RelativeTransform=$cwShift
        $cwGlow.Fill=$cwShine
        $cwSweep=[Windows.Media.Animation.DoubleAnimation]::new()
        $cwSweep.From=-1.0; $cwSweep.To=1.0
        $cwSweep.Duration=[Windows.Duration]::new([TimeSpan]::FromSeconds(2.8))
        $cwSweep.RepeatBehavior=[Windows.Media.Animation.RepeatBehavior]::Forever
        $w.Add_ContentRendered({ $cwShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty,$cwSweep) })
        $w.Add_Closed({ $cwShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty,$null) })
    } else { $cwLogo.Parent.Visibility = 'Collapsed' }
} catch { if ($cwLogo) { $cwLogo.Parent.Visibility = 'Collapsed' } }

$email = $w.FindName('Email')
$password = $w.FindName('Password')
$status = $w.FindName('Status')
$script:CWLoginSoundToggle = $w.FindName('CWLoginSoundEnabled')
$script:CWLoginSoundPlayers = @{}
$script:CWLoginSoundStreams = @{}
$script:CWLoginSoundLast = [DateTime]::MinValue
function New-CWLoginTone([double]$frequency,[int]$milliseconds,[double]$endFrequency) {
    $rate = 22050
    $count = [int]($rate*$milliseconds/1000)
    $stream = [IO.MemoryStream]::new()
    $writer = [IO.BinaryWriter]::new($stream,[Text.Encoding]::ASCII,$true)
    $writer.Write([Text.Encoding]::ASCII.GetBytes('RIFF'))
    $writer.Write([int](36+$count*2))
    $writer.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt '))
    $writer.Write([int]16); $writer.Write([int16]1); $writer.Write([int16]1)
    $writer.Write([int]$rate); $writer.Write([int]($rate*2))
    $writer.Write([int16]2); $writer.Write([int16]16)
    $writer.Write([Text.Encoding]::ASCII.GetBytes('data')); $writer.Write([int]($count*2))
    $phase = 0.0
    for ($n=0; $n -lt $count; $n++) {
        $t = $n/[double]$count
        $phase += 2*[Math]::PI*($frequency+($endFrequency-$frequency)*$t)/$rate
        $env = [Math]::Min(1.0,$t*20)*[Math]::Pow(1-$t,2)
        $writer.Write([int16]([Math]::Sin($phase)*$env*6553))
    }
    $writer.Flush(); $writer.Dispose(); $stream.Position=0
    return ,$stream
}
function Play-CWLoginSound([string]$kind) {
    if (-not $script:CWLoginSoundToggle.IsChecked) { return }
    if ($kind -eq 'hover' -and ([DateTime]::UtcNow-$script:CWLoginSoundLast).TotalMilliseconds -lt 90) { return }
    $script:CWLoginSoundLast = [DateTime]::UtcNow
    try { if ($script:CWLoginSoundPlayers.ContainsKey($kind)) { $script:CWLoginSoundPlayers[$kind].Play() } } catch {}
}
try {
    $specs = @{hover=@(780,75,420);click=@(550,85,850);success=@(520,180,1040);error=@(360,150,190)}
    foreach ($kind in $specs.Keys) {
        $spec = $specs[$kind]
        $stream = New-CWLoginTone $spec[0] $spec[1] $spec[2]
        $player = [System.Media.SoundPlayer]::new($stream)
        $player.Load()
        $script:CWLoginSoundStreams[$kind] = $stream
        $script:CWLoginSoundPlayers[$kind] = $player
    }
    foreach ($name in @('Login','Register','Logout','CloseLogin')) {
        $control = $w.FindName($name)
        $control.Add_MouseEnter({ Play-CWLoginSound 'hover' })
        $control.Add_PreviewMouseLeftButtonDown({ Play-CWLoginSound 'click' })
    }
    $w.Add_Closed({
        foreach ($kind in @('hover','click','error')) {
            if ($script:CWLoginSoundPlayers.ContainsKey($kind)) { $script:CWLoginSoundPlayers[$kind].Dispose(); $script:CWLoginSoundStreams[$kind].Dispose() }
        }
    })
} catch {}

$login = $w.FindName('Login')
$register = $w.FindName('Register')
$logout = $w.FindName('Logout')
$script:Token = $null
$script:CWVerifiedPlan = $null
$script:CWAccountEmail = ''
$script:CWExpires = $null
$remember = $w.FindName('RememberAccount')
$auto = $w.FindName('AutoLogin')
$remember.Add_Checked({ $auto.IsEnabled = $true })
$remember.Add_Unchecked({ $auto.IsChecked = $false; $auto.IsEnabled = $false })
$script:CWSessionPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CW-WinOptimizer\session.dat'
Add-Type -AssemblyName System.Security
function Clear-CWSession {
    Remove-Item -LiteralPath $script:CWSessionPath -Force -ErrorAction SilentlyContinue
}
function Save-CWSession($response) {
    if (-not $remember.IsChecked) { Clear-CWSession; return }
    try {
        $data = @{email=$script:CWAccountEmail; auto=[bool]$auto.IsChecked; refresh= $(if ($auto.IsChecked) { $response.refresh_token } else { '' })} | ConvertTo-Json -Compress
        $bytes = [Text.Encoding]::UTF8.GetBytes($data)
        $protected = [Security.Cryptography.ProtectedData]::Protect($bytes,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:CWSessionPath))
        [IO.File]::WriteAllBytes($script:CWSessionPath,$protected)
    } catch { Clear-CWSession; Write-Warning 'No se pudo guardar la sesión.' }
}
function Confirm-CWSession($response) {
    if (-not $response.access_token) { throw 'No session' }
    $headers = @{apikey=$script:PublicKey; Authorization=('Bearer '+$response.access_token)}
    $license = @(Invoke-RestMethod -Uri ($script:Base+'/rest/v1/licenses?select=plan,active,expires_at') -Headers $headers -TimeoutSec 15 -ErrorAction Stop)
    if ($license.Count -ne 1) { throw 'No license' }
    $l = $license[0]
    if (-not $l.active -or $l.plan -notin @('free','pro') -or ($null -ne $l.expires_at -and [DateTimeOffset]::Parse($l.expires_at) -le [DateTimeOffset]::UtcNow)) { throw 'Licencia inactiva o vencida' }
    $script:Token = $response.access_token
    $script:CWAccountEmail = [string]$response.user.email
    $script:CWExpires = $l.expires_at
    $script:CWVerifiedPlan = $l.plan.ToUpperInvariant()
    Save-CWSession $response
}

$script:CWCaptchaButton = $w.FindName('CWCaptcha')
$script:CWCaptchaButton.Tag = @{ Token = $null; At = [DateTime]::MinValue; Phase = 'idle' }
$global:CWWinOptimizerCaptchaState = $script:CWCaptchaButton.Tag
function script:Stop-CWCaptcha {
    if ($script:CWCaptchaTimer) { $script:CWCaptchaTimer.Stop() }
    if ($script:CWCaptchaListener) { try { $script:CWCaptchaListener.Close() } catch {} }
    $script:CWCaptchaListener = $null
}
function script:Reset-CWCaptcha {
    param([string]$reason = 'initial or new challenge')
    Write-Host ('[CW CAPTCHA] Reset: ' + $reason)
    $global:CWWinOptimizerCaptchaState.Phase = 'idle'
    $script:CWCaptchaButton.IsEnabled = $true
    $global:CWWinOptimizerCaptchaState.Token = $null
    $global:CWWinOptimizerCaptchaState.At = [DateTime]::MinValue
    $script:CWCaptchaButton.Content = if ($script:Language -eq 'en') { 'Verify human / hCaptcha' } else { 'Verificar con imagenes' }
    $script:CWCaptchaButton.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
}
$script:CWCaptchaButton.Add_Click({
    Stop-CWCaptcha
    if ($global:CWWinOptimizerCaptchaState.Phase -eq 'verified') { return }
    Reset-CWCaptcha 'new challenge'
    $global:CWWinOptimizerCaptchaState.Phase = 'waiting'
    try {
        $probe = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0)
        $probe.Start()
        $port = $probe.LocalEndpoint.Port
        $probe.Stop()
        $bytes = New-Object byte[] 32
        $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
        try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
        $script:CWCaptchaState = [BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant()
        $script:CWCaptchaListener = [Net.HttpListener]::new()
        $script:CWCaptchaListener.Prefixes.Add("http://127.0.0.1:$port/")
        $script:CWCaptchaListener.Start()
        $script:CWCaptchaPending = $script:CWCaptchaListener.GetContextAsync()
        $script:CWCaptchaDeadline = [DateTime]::UtcNow.AddMinutes(5)
        $script:CWCaptchaTimer = [Windows.Threading.DispatcherTimer]::new()
        $script:CWCaptchaTimer.Interval = [TimeSpan]::FromMilliseconds(200)
        $script:CWCaptchaTimer.Add_Tick({
            param($timerSender,$timerEvent)
            if ($global:CWWinOptimizerCaptchaState.Phase -ne 'waiting') { if ($timerSender) { $timerSender.Stop() }; return }
            try {
                if ([DateTime]::UtcNow -gt $script:CWCaptchaDeadline) { Stop-CWCaptcha; Reset-CWCaptcha 'challenge timeout'; return }
                if (-not $script:CWCaptchaPending.IsCompleted) { return }
                $ctx = $script:CWCaptchaPending.GetAwaiter().GetResult()
                $token = $null
                if ($ctx.Request.HttpMethod -eq 'POST' -and $ctx.Request.Url.AbsolutePath -eq '/captcha' -and $ctx.Request.QueryString['state'] -ceq $script:CWCaptchaState -and $ctx.Request.ContentLength64 -gt 0 -and $ctx.Request.ContentLength64 -le 16384 -and $ctx.Request.ContentType -like 'application/x-www-form-urlencoded*') {
                    $reader = [IO.StreamReader]::new($ctx.Request.InputStream, [Text.Encoding]::UTF8)
                    try { $formBody = $reader.ReadToEnd() } finally { $reader.Dispose() }
                    if ($formBody -match '^token=([^&]+)$') { $token = [Net.WebUtility]::UrlDecode($Matches[1]) }
                }
                $valid = $ctx.Request.HttpMethod -eq 'POST' -and $ctx.Request.Url.AbsolutePath -eq '/captcha' -and $ctx.Request.QueryString['state'] -ceq $script:CWCaptchaState -and $token -and $token.Length -le 8192
                if ($valid) {
                    $global:CWWinOptimizerCaptchaState.Phase = 'verified'
                    $global:CWWinOptimizerCaptchaState.Token = [string]$token
                    $global:CWWinOptimizerCaptchaState.At = [DateTime]::UtcNow
                }
                $ctx.Response.StatusCode = if ($valid) { 200 } else { 400 }
                $ctx.Response.Headers.Add('Cache-Control','no-store')
                $ctx.Response.ContentType = 'text/plain; charset=utf-8'
                $msg = if ($valid) { 'Return to CW-WinOptimizer / Volve a CW-WinOptimizer.' } else { 'Invalid request.' }
                $out = [Text.Encoding]::UTF8.GetBytes($msg)
                $ctx.Response.OutputStream.Write($out,0,$out.Length)
                $ctx.Response.Close()
                if ($valid) {
                    $global:CWWinOptimizerCaptchaState.Token = $token
                    $global:CWWinOptimizerCaptchaState.At = [DateTime]::UtcNow
                    Write-Host '[CW CAPTCHA] Callback accepted; token stored.'
                    $script:CWCaptchaButton.IsEnabled = $false
                    $script:CWCaptchaButton.Content = if ($script:Language -eq 'en') { 'Challenge completed' } else { 'Desafio completado' }
                    $script:CWCaptchaButton.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#22C55E')
                    Stop-CWCaptcha
                } else { $script:CWCaptchaPending = $script:CWCaptchaListener.GetContextAsync() }
            } catch { Stop-CWCaptcha; if (-not $global:CWWinOptimizerCaptchaState.Token) { Reset-CWCaptcha }; Write-Warning ('CAPTCHA callback: ' + $_.Exception.Message) }
        })
        $script:CWCaptchaTimer.Start()
        Start-Process ("https://chrisforj.github.io/CW-WinOptimizer/hcaptcha-login.html?port=$port&state="+$script:CWCaptchaState)
    } catch {
        Stop-CWCaptcha
        $script:CWCaptchaButton.Content = 'CAPTCHA unavailable / no disponible'
    }
})
$w.Add_Closed({ Stop-CWCaptcha })
Reset-CWCaptcha

function Invoke-CWAuth([bool]$signup) {
    if (-not $email.Text.Trim() -or -not $password.Password) { $status.Text = if ($script:Language -eq 'en') { 'Enter your email and password.' } else { 'Ingresá correo y contraseña.' }; return }
    if (-not $global:CWWinOptimizerCaptchaState.Token -or ([DateTime]::UtcNow - $global:CWWinOptimizerCaptchaState.At).TotalSeconds -gt 100) {
        Reset-CWCaptcha 'missing or expired token at sign-in'
        $status.Text = if ($script:Language -eq 'en') { 'Complete CAPTCHA first.' } else { 'Completa primero el CAPTCHA.' }
        return
    }
    $body = @{email=$email.Text.Trim();password=$password.Password;gotrue_meta_security=@{captcha_token=$global:CWWinOptimizerCaptchaState.Token}} | ConvertTo-Json -Depth 4 -Compress
    Write-Host '[CW CAPTCHA] Sending token to authentication.'
    $global:CWWinOptimizerCaptchaState.Phase = 'submitted'
    Stop-CWCaptcha
    $global:CWWinOptimizerCaptchaState.Token = $null
    $password.Clear()
    try {
        $endpoint = if ($signup) { '/auth/v1/signup' } else { '/auth/v1/token?grant_type=password' }
        $response = Invoke-RestMethod -Uri ($script:Base+$endpoint) -Method Post -Headers @{apikey=$script:PublicKey} -ContentType 'application/json' -Body $body -TimeoutSec 15 -ErrorAction Stop
        if ($signup) { Reset-CWCaptcha 'signup response'; $status.Text = if ($script:Language -eq 'en') { 'Check your email to confirm registration.' } else { 'Revisá tu correo para confirmar el registro.' }; return }
        Confirm-CWSession $response
        Play-CWLoginSound 'success'
        $w.Close()
    } catch { Write-Host '[CW CAPTCHA] Authentication failed.'; Reset-CWCaptcha 'authentication failed'; $script:Token = $null; $status.Text = if ($script:Language -eq 'en') { 'Could not sign in or validate the license.' } else { 'No se pudo iniciar sesión o validar la licencia.' }; Play-CWLoginSound 'error' }
}
$login.Add_Click({ Invoke-CWAuth $false })
$register.Add_Click({ Invoke-CWAuth $true })
Update-CWLoginLanguage
$logout.IsEnabled = $true
$logout.Add_Click({ Clear-CWSession; $email.Clear(); $password.Clear(); $remember.IsChecked = $false; $status.Text = if ($script:Language -eq 'en') { 'Saved account removed.' } else { 'Cuenta olvidada.' } })
if (Test-Path -LiteralPath $script:CWSessionPath) {
    try {
        $bytes = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($script:CWSessionPath),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
        $saved = [Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
        $email.Text = [string]$saved.email
        $remember.IsChecked = $true
        $auto.IsChecked = [bool]$saved.auto
        if ($saved.auto -and $saved.refresh) {
            $response = Invoke-RestMethod -Uri ($script:Base+'/auth/v1/token?grant_type=refresh_token') -Method Post -Headers @{apikey=$script:PublicKey} -ContentType 'application/json' -Body (@{refresh_token=$saved.refresh}|ConvertTo-Json -Compress) -TimeoutSec 15 -ErrorAction Stop
            Confirm-CWSession $response
        }
    } catch { Clear-CWSession; $auto.IsChecked = $false; $status.Text = if ($script:Language -eq 'en') { 'Please sign in again.' } else { 'Iniciá sesión nuevamente.' } }
}
if (-not $script:CWVerifiedPlan) {
    $script:CWHealthClient = $null
    $script:CWHealthTask = $null
    $script:CWHealthTimer = $null
    $script:CWHealthNext = [DateTime]::MinValue
    $script:CWHealthText = $w.FindName('CWConnectionText')
    $script:CWHealthShield = $w.FindName('CWConnectionShield')
    function Set-CWHealthState([string]$message,[string]$color) {
        $brush = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
        $script:CWHealthText.Text = $message
        $script:CWHealthText.Foreground = $brush
        $script:CWHealthShield.Stroke = $brush
    }
    try {
        Add-Type -AssemblyName System.Net.Http -ErrorAction Stop
        $handler = [System.Net.Http.HttpClientHandler]::new()
        $handler.AllowAutoRedirect = $false
        $script:CWHealthClient = [System.Net.Http.HttpClient]::new($handler)
        $script:CWHealthClient.Timeout = [TimeSpan]::FromSeconds(8)
        $script:CWHealthClient.DefaultRequestHeaders.Add('apikey',$script:PublicKey)
        $script:CWHealthTimer = [Windows.Threading.DispatcherTimer]::new()
        $script:CWHealthTimer.Interval = [TimeSpan]::FromMilliseconds(300)
        $script:CWHealthTimer.Add_Tick({
            try {
                if ($null -ne $script:CWHealthTask) {
                    if (-not $script:CWHealthTask.IsCompleted) { return }
                    $reply = $script:CWHealthTask.GetAwaiter().GetResult()
                    try {
                        if ($reply.IsSuccessStatusCode) { Set-CWHealthState 'Conexión segura' '#22C55E' }
                        else { Set-CWHealthState 'Servidor no disponible' '#EF4444' }
                    } finally { $reply.Dispose() }
                    $script:CWHealthTask = $null
                    $script:CWHealthNext = [DateTime]::UtcNow.AddSeconds(30)
                } elseif ([DateTime]::UtcNow -ge $script:CWHealthNext) {
                    Set-CWHealthState 'Verificando conexión...' '#D4AF37'
                    $script:CWHealthTask = $script:CWHealthClient.GetAsync($script:Base+'/auth/v1/health')
                }
            } catch {
                $script:CWHealthTask = $null
                $script:CWHealthNext = [DateTime]::UtcNow.AddSeconds(30)
                Set-CWHealthState 'Servidor no disponible' '#EF4444'
            }
        })
        $script:CWHealthTimer.Start()
    } catch { Set-CWHealthState 'No se pudo verificar la conexión' '#EF4444' }
    try { [void]$w.ShowDialog() }
    finally {
        if ($script:CWHealthTimer) { $script:CWHealthTimer.Stop() }
        if ($script:CWHealthClient) { $script:CWHealthClient.Dispose() }
    }
}
if (-not $script:CWVerifiedPlan) { return }

# Welcome transition after successful authentication.
[xml]$cwWelcomeXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="700" Height="300" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterScreen" ShowInTaskbar="False" Topmost="True">
  <Border Background="#1B1B1B" BorderBrush="#444444" BorderThickness="1" CornerRadius="14" Padding="22">
    <StackPanel>
      <TextBlock Text="&#xE77B;" FontFamily="Segoe MDL2 Assets" FontSize="28" Foreground="#D4AF37" HorizontalAlignment="Center"/>
      <TextBlock Text="¡Bienvenido a CW TECH!" FontSize="19" FontWeight="SemiBold" Foreground="#D4AF37" HorizontalAlignment="Center" Margin="0,8,0,12"/>
      <Border x:Name="WelcomePlanBadge" Background="#292013" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="5" Padding="14,3" HorizontalAlignment="Center"><TextBlock x:Name="WelcomePlan" Foreground="#EFCA70" FontSize="14" FontWeight="Bold" HorizontalAlignment="Center"/></Border>
      <TextBlock Text="Autenticación exitosa" Foreground="#22C55E" HorizontalAlignment="Center" Margin="0,5,0,0"/>
      <TextBlock Text="SMART STARTUP ENGINE" Foreground="#D4AF37" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,8,0,4"/>
      <TextBlock TextWrapping="Wrap" TextAlignment="Center" x:Name="WelcomeStage" Text="Iniciando CW-WinOptimizer..." Foreground="#DDDDDD" HorizontalAlignment="Center" Margin="0,5,0,8"/>
      <ProgressBar x:Name="WelcomeProgress" Height="6" Margin="0,4,0,0" Minimum="0" Maximum="100" Foreground="#D4AF37" Background="#353535" BorderThickness="0"/>
    </StackPanel>
  </Border>
</Window>
'@
try {
    $cwWelcome = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($cwWelcomeXaml))
    $cwPlanText = $cwWelcome.FindName('WelcomePlan')
    $cwPlanBadge = $cwWelcome.FindName('WelcomePlanBadge')
    $cwPlanText.Text = $script:CWVerifiedPlan
    if ($script:CWVerifiedPlan -eq 'PRO') {
        $cwPlanText.Text = ([string][char]0x265B) + ' PRO'
    } elseif ($script:CWVerifiedPlan -eq 'FREE') {
        $cwBrush = [Windows.Media.BrushConverter]::new()
        $cwPlanBadge.Background = $cwBrush.ConvertFromString('#191919')
        $cwPlanBadge.BorderBrush = $cwBrush.ConvertFromString('#777777')
        $cwPlanText.Foreground = $cwBrush.ConvertFromString('#CCCCCC')
    }
    $cwProgress = $cwWelcome.FindName('WelcomeProgress')
    $script:CWStartupWindow = $cwWelcome
    $script:CWStartupProgress = $cwProgress
    $script:CWStartupStage = $cwWelcome.FindName('WelcomeStage')
    $cwWelcome.Show()
} catch {
    Write-Warning 'Welcome window unavailable; continuing startup.'
}
function script:Set-CWStartupStage {
    param([int]$Percent,[string]$Spanish,[string]$English)
    if ($script:CWStartupProgress -and $script:CWStartupStage) {
        $script:CWStartupProgress.Value = $Percent
        $script:CWStartupStage.Text = if ($script:Language -eq 'en') { $English } else { $Spanish }
        $script:CWStartupWindow.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::Render)
    }
}
Set-CWStartupStage 20 'Autenticacion verificada' 'Authentication verified'
try {
    $script:Catalog = Get-Catalog
    Set-CWStartupStage 45 'Catalogo preparado; construyendo interfaz...' 'Catalog ready; building interface...'
    $window = Build-GUI
    Set-CWStartupStage 85 'Interfaz preparada; finalizando inicio...' 'Interface ready; finalizing startup...'
} catch {
    if ($script:CWStartupWindow) { $script:CWStartupWindow.Close() }
    throw
}
$window.Title = $window.Title + ' | ' + $script:CWVerifiedPlan
$badge = $window.FindName('CWLicenseBadge')
$badgeText = $window.FindName('CWLicenseBadgeText')
if ($badge -and $badgeText -and $script:CWVerifiedPlan -eq 'FREE') {
    $badge.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#D1D5DB')
    $badge.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString('#9CA3AF')
}

Write-Log "CW-WinOptimizer v$script:Version iniciado como Administrador." 'Green'
Write-Log "Version $script:Version : correcciones visuales y sensores." 'Gray'
Write-Log 'Panel de hardware: CPU cada 500 ms; RAM y sensores termicos cada 1 segundo.' 'Gray'
Write-Log 'Antes de aplicar cambios se exige crear un punto de restauracion. Si falla, la operacion se cancela.' 'Gray'
Write-Log 'Selecciona casillas y pulsa APLICAR SELECCION.' 'Gray'
$cwAccountButton = $window.FindName('CWAccountButton')
if ($cwAccountButton) {
    $cwAccountButton.Add_Click({
        $expiry = 'Sin vencimiento / No expiry'
        if ($script:CWExpires) {
            try {
                $cwDate = [DateTimeOffset]::Parse([string]$script:CWExpires)
                $cwZone = [TimeZoneInfo]::FindSystemTimeZoneById('Argentina Standard Time')
                $expiry = [TimeZoneInfo]::ConvertTime($cwDate,$cwZone).ToString('dd/MM/yyyy - HH:mm') + ' ART'
            } catch { $expiry = [string]$script:CWExpires }
        }
        [xml]$cwAccountXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CW TECH - Mi cuenta" Width="440" SizeToContent="Height" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterOwner" ShowInTaskbar="False" FontFamily="Segoe UI">
<Window.Resources>
<Style TargetType="Button"><Setter Property="Height" Value="40"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="ButtonFrame" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ButtonFrame" Property="BorderBrush" Value="#FFD66B"/><Setter TargetName="ButtonFrame" Property="Effect"><Setter.Value><DropShadowEffect Color="#D4AF37" BlurRadius="12" ShadowDepth="0" Opacity="0.65"/></Setter.Value></Setter></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border x:Name="AccountFrame" Background="#1B1B1B" BorderBrush="#806735" BorderThickness="1" CornerRadius="14" Padding="20">
<StackPanel x:Name="AccountBody" TextBlock.Foreground="#EEEEEE">
<DockPanel><Button x:Name="AccountClose" DockPanel.Dock="Right" Content="&#x2715;" Width="28" Height="26" Background="Transparent" Foreground="#AAAAAA" BorderBrush="Transparent" IsCancel="True"/><TextBlock Text="CW TECH - Mi cuenta" Foreground="#D4AF37" FontWeight="Bold" VerticalAlignment="Center"/></DockPanel>
<Image x:Name="AccountLogo" Width="72" Height="72" Stretch="Uniform" Margin="0,12,0,8"/>
<TextBlock Text="Mi cuenta / My account" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center"/>
<Border x:Name="AccountPlanBadge" Background="#292013" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="5" Padding="15,4" HorizontalAlignment="Center" Margin="0,10,0,14"><TextBlock x:Name="AccountPlan" Foreground="#EFCA70" FontWeight="Bold"/></Border>
<Border x:Name="AccountInfo" Background="#111111" CornerRadius="8" Padding="14"><StackPanel>
<TextBlock Text="Correo / Email" Opacity="0.75" FontSize="12"/><TextBlock x:Name="AccountEmail" TextWrapping="Wrap" Margin="0,4,0,12"/>
<TextBlock Text="Vencimiento / Expiry" Opacity="0.75" FontSize="12"/><TextBlock x:Name="AccountExpiry" TextWrapping="Wrap" Margin="0,4,0,10"/>
<TextBlock x:Name="AccountStatus" Foreground="#22C55E" FontWeight="SemiBold"/>
</StackPanel></Border>
<TextBlock Text="Cerrar sesi&#xF3;n y salir? / Sign out and exit?" TextWrapping="Wrap" TextAlignment="Center" Margin="0,18,0,14"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Button x:Name="AccountConfirm" Content="Cerrar sesi&#xF3;n / Sign out" Background="#D4AF37" Foreground="#151515" BorderBrush="#D4AF37" FontWeight="Bold" Margin="0,0,5,0"/><Button x:Name="AccountCancel" Grid.Column="1" Content="Cancelar / Cancel" Background="#252525" Foreground="#EEEEEE" BorderBrush="#555555" Margin="5,0,0,0" IsCancel="True"/></Grid>
</StackPanel></Border></Window>
'@
        $cwDialog = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($cwAccountXaml))
        $cwDialog.Owner = $window
        $cwBrush = [Windows.Media.BrushConverter]::new()
        $cwDialog.FindName('AccountEmail').Text = [string]$script:CWAccountEmail
        $cwDialog.FindName('AccountExpiry').Text = $expiry
        $cwDialog.FindName('AccountStatus').Text = 'Licencia verificada / Verified license'
        $cwPlan = $cwDialog.FindName('AccountPlan')
        $cwPlan.Text = $script:CWVerifiedPlan
        if ($script:CWVerifiedPlan -eq 'PRO') { $cwPlan.Text = ([string][char]0x265B) + ' PRO' }
        else {
            $cwDialog.FindName('AccountPlanBadge').Background = $cwBrush.ConvertFromString('#303030')
            $cwDialog.FindName('AccountPlanBadge').BorderBrush = $cwBrush.ConvertFromString('#999999')
            $cwPlan.Foreground = $cwBrush.ConvertFromString('#DDDDDD')
        }
        try {
            if ($cwLogo -and $cwLogo.Source) { $cwDialog.FindName('AccountLogo').Source = $cwLogo.Source }
            elseif (Test-Path -LiteralPath $script:LogoPath) { $cwDialog.FindName('AccountLogo').Source = [Windows.Media.Imaging.BitmapImage]::new([Uri]$script:LogoPath) }
        } catch {}
        if (-not $script:IsDarkTheme) {
            $cwDialog.FindName('AccountFrame').Background = $cwBrush.ConvertFromString('#FAFAFA')
            $cwDialog.FindName('AccountInfo').Background = $cwBrush.ConvertFromString('#EEEEEE')
            $cwDialog.FindName('AccountBody').SetValue([Windows.Controls.TextBlock]::ForegroundProperty,$cwBrush.ConvertFromString('#222222'))
            $cwDialog.FindName('AccountStatus').Foreground = $cwBrush.ConvertFromString('#166534')
        }
        foreach ($cwName in @('AccountConfirm','AccountCancel','AccountClose')) {
            $cwControl = $cwDialog.FindName($cwName)
            $cwControl.Add_MouseEnter({ if ($script:CWLoginSoundToggle -and $script:CWLoginSoundToggle.IsChecked) { [System.Media.SystemSounds]::Asterisk.Play() } })
        }
        $cwDialog.FindName('AccountConfirm').Add_Click({ $cwDialog.DialogResult = $true }.GetNewClosure())
        $cwDialog.FindName('AccountCancel').Add_Click({ $cwDialog.DialogResult = $false }.GetNewClosure())
        $cwDialog.FindName('AccountClose').Add_Click({ $cwDialog.DialogResult = $false }.GetNewClosure())
        if ($cwDialog.ShowDialog() -eq $true) {
            Clear-CWSession
            $cwRemoteEnded = $false
            try { Invoke-RestMethod -Uri ($script:Base+'/auth/v1/logout?scope=local') -Method Post -Headers @{apikey=$script:PublicKey;Authorization=('Bearer '+$script:Token)} -TimeoutSec 10 -ErrorAction Stop | Out-Null; $cwRemoteEnded = $true } catch { Write-Warning 'Remote logout unavailable; local session removed.' }
            $script:Token = $null
            Show-CWBye -Owner $window -Detail $(if ($cwRemoteEnded) {'Hasta pronto!'} else {'No se pudo confirmar el cierre remoto.'}) -Logo ($cwDialog.FindName('AccountLogo').Source)
            $script:CWExitApproved = $true
            $window.Close()
        }
    })
}

function script:Show-CWBye {
    param($Owner,[string]$Detail,$Logo)
            try {
                [xml]$cwByeXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="440" SizeToContent="Height" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterOwner" ShowInTaskbar="False">
<Border Background="#111111" BorderBrush="#806735" BorderThickness="1" CornerRadius="14" Padding="26">
<StackPanel>
<Image x:Name="ByeLogo" Width="72" Height="72" Stretch="Uniform" Margin="0,0,0,8"><Image.Effect><DropShadowEffect Color="#D4AF37" BlurRadius="18" ShadowDepth="0" Opacity="0.55"/></Image.Effect></Image>
<TextBlock Text="CW TECH" FontSize="34" FontWeight="Bold" HorizontalAlignment="Center"><TextBlock.Foreground><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#A47B2E" Offset="0"/><GradientStop Color="#FFF0B2" Offset="0.5"/><GradientStop Color="#A47B2E" Offset="1"/></LinearGradientBrush></TextBlock.Foreground></TextBlock>
<TextBlock Text="W I N O P T I M I Z E R" Foreground="#C9AA65" FontSize="10" HorizontalAlignment="Center" Margin="0,4,0,20"/>
<TextBlock Text="&#x2713;" Foreground="#D4AF37" FontSize="34" HorizontalAlignment="Center"/>
<TextBlock x:Name="ByeStatus" Foreground="#EEEEEE" FontSize="19" FontWeight="SemiBold" TextWrapping="Wrap" TextAlignment="Center" Margin="0,8,0,8"/>
<TextBlock x:Name="ByeDetail" Foreground="#AAAAAA" TextWrapping="Wrap" TextAlignment="Center" Margin="0,0,0,14"/>
<ProgressBar x:Name="ByeProgress" Height="5" Minimum="0" Maximum="100" Foreground="#D4AF37" Background="#333333" BorderThickness="0"/>
<TextBlock x:Name="ByeThanks" Foreground="#C7A85E" HorizontalAlignment="Center" Margin="0,18,0,0"/>
</StackPanel></Border></Window>
'@
                $cwBye = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($cwByeXaml))
                $cwBye.Owner = $Owner
                $cwBye.FindName('ByeStatus').Text = $(if ($script:Language -eq 'en') {'Thank you for using CW TECH'} else {'Gracias por utilizar CW TECH'})
                $cwBye.FindName('ByeDetail').Text = $Detail
                $cwBye.FindName('ByeThanks').Text = if ($script:Language -eq 'en') {'Thank you for using CW-WinOptimizer'} else {'Gracias por utilizar CW-WinOptimizer'}
                try { $cwBye.FindName('ByeLogo').Source = $script:CWTransparentLogo; if (-not $script:CWTransparentLogo) { $cwBye.FindName('ByeLogo').Visibility = 'Collapsed' } } catch {}
                $cwByeProgress = $cwBye.FindName('ByeProgress')
                $cwByeAnimation = [Windows.Media.Animation.DoubleAnimation]::new()
                $cwByeAnimation.From = 0
                $cwByeAnimation.To = 100
                $cwByeAnimation.Duration = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(2800))
                $cwByeTimer = [Windows.Threading.DispatcherTimer]::new()
                $cwByeTimer.Interval = [TimeSpan]::FromMilliseconds(3000)
                $cwByeTimer.Add_Tick({ $cwByeTimer.Stop(); $cwBye.Close() }.GetNewClosure())
                $cwBye.Add_Closed({ $cwByeTimer.Stop() }.GetNewClosure())
                $cwBye.Add_ContentRendered({
                    $cwByeProgress.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty,$cwByeAnimation)
                    $cwByeTimer.Start()
                }.GetNewClosure())
                if ($script:CWLoginSoundToggle -and $script:CWLoginSoundToggle.IsChecked) { [System.Media.SystemSounds]::Asterisk.Play() }
                [void]$cwBye.ShowDialog()
            } catch { Write-Warning ('Farewell: ' + $_.Exception.Message) }

}
$script:CWExitApproved = $false
$window.Add_Closing({
    param($sender,$e)
    if ($script:CWExitApproved) { return }
    $e.Cancel = $true
    try {
        [xml]$exitXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="460" SizeToContent="Height" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterOwner" ShowInTaskbar="False">
<Window.Resources><Style TargetType="Button"><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="14,10"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="#806735" BorderThickness="1" CornerRadius="7" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#FFF0B2"/><Setter TargetName="B" Property="Effect"><Setter.Value><DropShadowEffect Color="#D4AF37" BlurRadius="15" ShadowDepth="0"/></Setter.Value></Setter></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style></Window.Resources>
<Border Background="#111111" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="14" Margin="12" Padding="24"><Border.Effect><DropShadowEffect x:Name="ExitGlow" Color="#D4AF37" ShadowDepth="0" BlurRadius="18" Opacity="0.55"/></Border.Effect>
<StackPanel><DockPanel><Button x:Name="ExitX" DockPanel.Dock="Right" Content="&#x2715;" Background="#222222" Foreground="#EEEEEE" Padding="8,3"/><TextBlock Text="C W  T E C H" Foreground="#D4AF37" FontWeight="Bold" FontSize="17" VerticalAlignment="Center"/></DockPanel>
<Separator Background="#685528" Margin="0,12"/>
<Border Width="64" Height="64" CornerRadius="32" BorderBrush="#D4AF37" BorderThickness="1" Margin="0,12"><TextBlock Text="&#x23FB;" Foreground="#D4AF37" FontSize="36" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
<TextBlock x:Name="ExitTitle" Foreground="#FFFFFF" FontSize="22" FontWeight="Bold" TextAlignment="Center" TextWrapping="Wrap"/>
<TextBlock x:Name="ExitThanks" Foreground="#AAAAAA" TextAlignment="Center" Margin="0,10"/>
<TextBlock x:Name="ExitDetail" Foreground="#CCCCCC" TextAlignment="Center" TextWrapping="Wrap" Margin="0,0,0,22"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Button x:Name="ExitCancel" Background="#222222" Foreground="#FFFFFF" Margin="0,0,6,0" IsCancel="True"/><Button x:Name="ExitConfirm" Grid.Column="1" Background="#D4AF37" Foreground="#111111" FontWeight="Bold" Margin="6,0,0,0"/></Grid>
<TextBlock Text="CW TECH &#xB7; PREMIUM EXPERIENCE" Foreground="#C7A85E" FontSize="10" HorizontalAlignment="Center" Margin="0,20,0,0"/>
</StackPanel></Border></Window>
'@
        $exitDialog = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($exitXaml))
        $exitDialog.Owner = $sender
        $en = $script:Language -eq 'en'
        $exitDialog.FindName('ExitTitle').Text = if ($en) { 'Close CW-WinOptimizer?' } else { 'Cerrar CW-WinOptimizer?' }
        $exitDialog.FindName('ExitThanks').Text = if ($en) { 'Thank you for using CW TECH.' } else { 'Gracias por utilizar CW TECH.' }
        $exitDialog.FindName('ExitDetail').Text = if ($en) { 'Your saved session will remain available.' } else { 'Tu sesion guardada se conservara.' }
        $exitDialog.FindName('ExitCancel').Content = if ($en) { 'Cancel' } else { 'Cancelar' }
        $exitDialog.FindName('ExitConfirm').Content = if ($en) { 'Close application' } else { 'Cerrar aplicacion' }
        $exitDialog.FindName('ExitX').Add_Click({ $exitDialog.DialogResult = $false }.GetNewClosure())
        $exitDialog.FindName('ExitConfirm').Add_Click({ $exitDialog.DialogResult = $true }.GetNewClosure())
        $pulse = [Windows.Media.Animation.DoubleAnimation]::new(0.25,0.9,[Windows.Duration]::new([TimeSpan]::FromMilliseconds(850)))
        $pulse.AutoReverse = $true
        $pulse.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $glow = $exitDialog.FindName('ExitGlow')
        if ($glow) { $glow.BeginAnimation([Windows.Media.Effects.DropShadowEffect]::OpacityProperty,$pulse) }
        if ($exitDialog.ShowDialog() -ne $true) { return }
        $script:CWExitApproved = $true
        if ($script:CWLoginSoundToggle -and $script:CWLoginSoundToggle.IsChecked) { [System.Media.SystemSounds]::Asterisk.Play() }
        $script:CWExitWindow = $sender
        [void]$sender.Dispatcher.BeginInvoke([Action]{
            $logo = $null
            $logo = $script:CWTransparentLogo
            if ($script:CWDisksAuto) { $script:CWDisksAuto.Stop() }
            if ($script:DashboardTimer) { $script:DashboardTimer.Stop() }
            if ($script:CpuLoadTimer) { $script:CpuLoadTimer.Stop() }
            foreach ($timer in @($script:CWPerfTimer,$script:ActivityTimer,$script:InventoryTimer,$script:ClockTimer,$script:DiagAutoTimer)) {
                if ($timer) { $timer.Stop() }
            }
            # Request cancellation asynchronously while the farewell animation is visible.
            foreach ($worker in @($script:CWDisksWorker,$script:CWDiagJob)) {
                if ($worker -and $worker.InvocationStateInfo.State -eq 'Running') {
                    try { [void]$worker.BeginStop($null,$null) } catch { Write-Warning ('Shutdown cancellation: ' + $_.Exception.Message) }
                }
            }
            Show-CWBye -Owner $script:CWExitWindow -Detail $(if ($script:Language -eq 'en') {'See you soon!'} else {'Hasta pronto!'}) -Logo $logo
            $script:CWExitWindow.Close()
        })

    } catch {
        $script:CWExitApproved = $false
        $sender.IsEnabled = $true
        $sender.Opacity = 1
        Write-Warning ('Exit dialog: ' + $_.Exception.Message)
        if ([Windows.MessageBox]::Show('Cerrar CW-WinOptimizer?','CW TECH','YesNo','Question') -eq 'Yes') { $e.Cancel = $false }
    }
})
$window.Add_ContentRendered({
    if ($script:CWStartupWindow) {
        Set-CWStartupStage 100 'Inicio completado' 'Startup complete'
        $script:CWStartupWindow.Close()
        $script:CWStartupWindow = $null
        $script:CWStartupProgress = $null
        $script:CWStartupStage = $null
    }
    if ($script:CWVerifiedPlan -eq 'PRO' -and (Get-Command Update-CWDiagnostics -ErrorAction SilentlyContinue)) {
        [void]$window.Dispatcher.BeginInvoke([Action]{ Update-CWDiagnostics },[Windows.Threading.DispatcherPriority]::Background)
    }
})
try { $window.ShowDialog() | Out-Null } finally {
    if ($script:CWStartupWindow) { $script:CWStartupWindow.Close(); $script:CWStartupWindow = $null }
}
) {
                            foreach ($folder in @('Program Files','Program Files (x86)','Programs','Apps')) { $roots += (Join-Path $drive.Root $folder) }
                        }
                    }
                    foreach ($root in @($roots | Where-Object { $_ } | Select-Object -Unique)) {
                        $candidate=Join-Path $root $safeName
                        if (Test-Path -LiteralPath $candidate -PathType Container -ErrorAction SilentlyContinue) { $candidates += $candidate }
                    }
                }
                $p=$null
                foreach ($candidate in $candidates) {
                    try {
                        $q=[IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($candidate.Trim('"'))).TrimEnd('\')
                        if ($q -notmatch '^[A-Za-z]:\\.+') { continue }
                        if ($q -match '(?i)\\Windows(\\|$)|\\(Users|ProgramData|Program Files( \(x86\))?|Common Files|AppData|Local|Roaming|LocalLow|Programs|Packages|Temp|Downloads|Desktop|Documents|System32|Installer)$') { continue }
                        $parent=[IO.Directory]::GetParent($q)
                        if (-not $parent -or -not $parent.Parent) { continue }
                        if ($q -match '(?i)\\Users\\[^\\]+$') { continue }
                        $dir=Get-Item -LiteralPath $q -ErrorAction Stop
                        if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
                        $overlap=$false
                        foreach ($prior in $seen.Keys) { if ($q -eq $prior -or $q.StartsWith($prior+'\',[StringComparison]::OrdinalIgnoreCase) -or $prior.StartsWith($q+'\',[StringComparison]::OrdinalIgnoreCase)) { $overlap=$true; break } }
                        if ($row.Name -eq 'Steam' -and -not (Test-Path -LiteralPath (Join-Path $q 'steam.exe') -PathType Leaf)) { continue }
                        $p=$q; break
                    } catch {}
                }
                if (-not $p) { continue }
                [pscustomobject]@{Key=$row.RegistryPath; DetectedPath=$p; MB=$null}
                if ($row.DateSort -eq [datetime]::MinValue) {
                    $created=(Get-Item -LiteralPath $p -ErrorAction Stop).CreationTime
                    if ($created.Year -ge 1995 -and $created -le [datetime]::Now) { [pscustomobject]@{Key=$row.RegistryPath; DateEstimate=$created; MB=$null} }
                }
                if ($null -ne $row.SizeMB -or $overlap) { continue }
                $stack=[Collections.Generic.Stack[string]]::new(); $stack.Push($p)
                $bytes=0L; $count=0; $deadline=[datetime]::UtcNow.AddSeconds(12)
                while($stack.Count) {
                    $folder=$stack.Pop()
                    foreach($item in Get-ChildItem -LiteralPath $folder -Force -ErrorAction Stop) {
                        $count++
                        if ([datetime]::UtcNow -gt $deadline -or $count -gt 500000) { throw 'Scan limit' }
                        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                        if ($row.Name -eq 'Steam' -and $item.PSIsContainer -and $item.Name -in @('steamapps','userdata')) { continue }
                        if ($item.PSIsContainer) { $stack.Push($item.FullName) } else { $bytes += $item.Length }
                    }
                }
                $seen[$p]=$true
                [pscustomobject]@{Key=$row.RegistryPath; MB=($bytes/1MB)}
            } catch {}
        }
    }).AddArgument($pending)
    $script:CWSizeAsync=$script:CWSizeWorker.BeginInvoke()
    $script:CWSizeTimer=[Windows.Threading.DispatcherTimer]::new()
    $script:CWSizeTimer.Interval=[timespan]::FromMilliseconds(500)
    $script:CWSizeTimer.Add_Tick({
        if (-not $script:CWSizeAsync.IsCompleted) { return }
        $script:CWSizeTimer.Stop()
        try {
            foreach($result in $script:CWSizeWorker.EndInvoke($script:CWSizeAsync)) {
                $row=$script:InstalledPrograms | Where-Object RegistryPath -eq $result.Key | Select-Object -First 1
                if ($row) {
                    if ($result.DetectedPath -and (-not $row.InstallLocation -or -not (Test-Path -LiteralPath $row.InstallLocation -PathType Container -ErrorAction SilentlyContinue))) { $row.InstallLocation=$result.DetectedPath }
                    if ($result.DateEstimate -and $row.DateSort -eq [datetime]::MinValue) {
                        $row.DateSort=$result.DateEstimate
                        $row.Date=$result.DateEstimate.ToString('dd/MM/yyyy',[Globalization.CultureInfo]::InvariantCulture)
                        $row.DateOrigin='Estimada'
                    }
                    if ($null -eq $result.MB) { continue }
                    $row.SizeMB=$result.MB
                    $row.SizeText=Format-CWProgramSize $result.MB
                    $row.SizeOrigin='Estimado / Estimated'
                    $row.SizeColor=if($result.MB -lt 100){'#22C55E'}elseif($result.MB -lt 500){'#84CC16'}elseif($result.MB -lt 1000){'#EAB308'}else{'#EF4444'}
                }
            }
            $script:ProgramsGrid.Items.Refresh()
            Update-CWSizeSummary
        } finally {
            $script:CWSizeWorker.Dispose(); $script:CWSizeWorker=$null
            $script:MainWindow.FindName('BtnScanPrograms').IsEnabled=$true
            Update-CWProgramsLanguage
        }
    })
    $script:CWSizeTimer.Start()
}

function Set-CWProgramsPalette {
    param($Window,[bool]$Dark)
    $grid = $Window.FindName('ProgramsGrid')
    if (-not $grid) { return }
    $bc = [Windows.Media.BrushConverter]::new()
    $bg = $bc.ConvertFromString($(if ($Dark) {'#191919'} else {'#FFFFFF'}))
    $alt = $bc.ConvertFromString($(if ($Dark) {'#222222'} else {'#F1F1F1'}))
    $fg = $bc.ConvertFromString($(if ($Dark) {'#EEEEEE'} else {'#222222'}))
    $head = $bc.ConvertFromString($(if ($Dark) {'#292929'} else {'#E9E9E9'}))
    $gold = $bc.ConvertFromString($(if ($Dark) {'#D4AF37'} else {'#705600'}))
    $line = $bc.ConvertFromString($(if ($Dark) {'#393939'} else {'#CCCCCC'}))
    $grid.Background=$bg; $grid.RowBackground=$bg; $grid.AlternatingRowBackground=$alt
    $grid.Foreground=$fg; $grid.BorderBrush=$line; $grid.HorizontalGridLinesBrush=$line
    $grid.Resources[[System.Windows.SystemColors]::ControlBrushKey]=$head
    $grid.Resources[[System.Windows.SystemColors]::WindowBrushKey]=$bg
    $grid.Resources[[System.Windows.SystemColors]::ControlTextBrushKey]=$fg
    $grid.Resources[[System.Windows.SystemColors]::HighlightBrushKey]=$bc.ConvertFromString($(if ($Dark) {'#594723'} else {'#E5D5A0'}))
    $grid.Resources[[System.Windows.SystemColors]::HighlightTextBrushKey]=$fg
    $header = [System.Windows.Style]::new([System.Windows.Controls.Primitives.DataGridColumnHeader])
    $header.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::BackgroundProperty,$head))
    $header.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::ForegroundProperty,$gold))
    $header.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::PaddingProperty,[Windows.Thickness]::new(8,6,8,6)))
    $grid.ColumnHeaderStyle=$header
    foreach ($name in @('ProgramSearch','BtnScanPrograms','BtnOpenInstalledApps','BtnProgramHistory')) {
        $c=$Window.FindName($name)
        if ($c) { $c.Background=$alt; $c.Foreground=if ($name -eq 'ProgramSearch') {$fg} else {$gold}; $c.BorderBrush=$line }
    }
}

function Set-CWTheme {
    param([System.Windows.Window]$Window, [bool]$Dark)
    if ($null -eq $Window) { return }

    $script:IsDarkTheme = $Dark
    # Restore original local brush values, including unset values inherited from styles.
    if ($Dark) {
        foreach ($entry in @($script:CWThemeOriginals)) {
            if ($null -eq $entry) { continue }
            if ($entry.Value -eq [System.Windows.DependencyProperty]::UnsetValue) {
                $entry.Control.ClearValue($entry.Property)
            } else {
                $entry.Control.SetValue($entry.Property, $entry.Value)
            }
        }
        $script:CWThemeOriginals = @()
        $themeButton = $Window.FindName('BtnThemeToggle')
        if ($themeButton) { $themeButton.Content = [string][char]0x263E }
        Set-CWProgramsPalette $Window $Dark
        return
    }
    if (@($script:CWThemeOriginals).Count -gt 0) { return }
    $script:CWThemeOriginals = @()
    foreach ($element in @($Window) + @(Get-CWVisualChildren -Parent $Window)) {
        if ($element -isnot [System.Windows.FrameworkElement] -or $element.TemplatedParent) { continue }
        foreach ($property in @(
            $(if ($element -is [System.Windows.Controls.Control]) { [System.Windows.Controls.Control]::ForegroundProperty; [System.Windows.Controls.Control]::BackgroundProperty; [System.Windows.Controls.Control]::BorderBrushProperty })
            $(if ($element -is [System.Windows.Controls.TextBlock]) { [System.Windows.Controls.TextBlock]::ForegroundProperty })
            $(if ($element -is [System.Windows.Controls.Border]) { [System.Windows.Controls.Border]::BackgroundProperty; [System.Windows.Controls.Border]::BorderBrushProperty })
            $(if ($element -is [System.Windows.Controls.Panel]) { [System.Windows.Controls.Panel]::BackgroundProperty })
        )) {
            if ($null -eq $property) { continue }
            $script:CWThemeOriginals += [PSCustomObject]@{ Control = $element; Property = $property; Value = $element.ReadLocalValue($property) }
        }
    }
    $brushConverter = New-Object System.Windows.Media.BrushConverter
    $bg         = if ($Dark) { '#101010' } else { '#F1F1F1' }
    $surface    = if ($Dark) { '#202020' } else { '#FFFFFF' }
    $surfaceAlt = if ($Dark) { '#181818' } else { '#E7E7E7' }
    $fg         = if ($Dark) { '#F2F2F2' } else { '#171717' }
    $muted      = if ($Dark) { '#BDBDBD' } else { '#555555' }
    $gold       = if ($Dark) { '#D4AF37' } else { '#795B0B' }
    $goldBorder = if ($Dark) { '#80651D' } else { '#A8872B' }
    $inputBg    = if ($Dark) { '#121212' } else { '#FFFFFF' }
    $itemBg     = if ($Dark) { '#242424' } else { '#E5E5E5' }

    $Window.Background = $brushConverter.ConvertFromString($bg)

    # Las banderas son imagenes vectoriales con colores propios: excluir
    # tanto sus botones como los Canvas internos para que el tema no los pinte.
    $flagButtons = @($Window.FindName('BtnLanguageToggle')) | Where-Object { $null -ne $_ }
    $flagCanvases = @($flagButtons | ForEach-Object {
        if ($_.Content -is [System.Windows.Controls.Canvas]) { $_.Content }
    })
    # Excluir el Canvas Y todos sus elementos internos (rectangulos/poligonos).
    # Si solo se excluye el Canvas, el tema claro puede reemplazar su fondo azul/rojo.
    $flagVisuals = @()
    foreach ($flagCanvas in $flagCanvases) {
        $flagVisuals += $flagCanvas
        $flagVisuals += @(Get-CWVisualChildren -Parent $flagCanvas)
    }

    # Reaplica los colores desde una paleta fija. No consulta el color anterior:
    # así los cambios repetidos entre temas no acumulan colores incorrectos.
    foreach ($control in @(Get-CWVisualChildren -Parent $Window)) {
        if ($null -eq $control -or $control.TemplatedParent) { continue }
        if (@($flagButtons | Where-Object { [object]::ReferenceEquals($_, $control) }).Count -gt 0) { continue }
        if (@($flagVisuals | Where-Object { [object]::ReferenceEquals($_, $control) }).Count -gt 0) { continue }

        if ($control.Name -eq 'ProgramsGrid') {
            $control.Background = $brushConverter.ConvertFromString($(if ($Dark) {'#191919'} else {'#FFFFFF'}))
            $control.RowBackground = $control.Background
            $control.AlternatingRowBackground = $brushConverter.ConvertFromString($(if ($Dark) {'#222222'} else {'#F1F1F1'}))
            $control.Foreground = $brushConverter.ConvertFromString($fg)
            $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#393939'} else {'#CCCCCC'}))
            $control.HorizontalGridLinesBrush = $control.BorderBrush
            $headerStyle = New-Object System.Windows.Style ([System.Windows.Controls.Primitives.DataGridColumnHeader])
            $headerStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::BackgroundProperty,$brushConverter.ConvertFromString($(if ($Dark) {'#292929'} else {'#E9E9E9'}))))
            $headerStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::ForegroundProperty,$brushConverter.ConvertFromString($(if ($Dark) {'#D4AF37'} else {'#705600'}))))
            $headerStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.Control]::PaddingProperty,[Windows.Thickness]::new(8,6,8,6)))
            $control.ColumnHeaderStyle = $headerStyle
            continue
        }
        if ($control.Name -in @('ProgramSearch','BtnScanPrograms','BtnOpenInstalledApps','BtnProgramHistory')) {
            $control.Background = $brushConverter.ConvertFromString($(if ($Dark) {'#222222'} else {'#FFFFFF'}))
            $control.Foreground = $brushConverter.ConvertFromString($(if ($Dark -and $control.Name -ne 'ProgramSearch') {'#D4AF37'} else {$fg}))
            $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#80651D'} else {'#AAAAAA'}))
            continue
        }
        if ($control -is [System.Windows.Controls.TextBlock]) {
            $control.Foreground = $brushConverter.ConvertFromString($fg)
        }
        elseif ($control -is [System.Windows.Controls.Control]) {
            $control.Foreground = $brushConverter.ConvertFromString($fg)

            if ($control -is [System.Windows.Controls.TextBox] -or
                $control -is [System.Windows.Controls.ComboBox] -or
                $control -is [System.Windows.Controls.ListBox] -or
                $control -is [System.Windows.Controls.ListView] -or
                $control -is [System.Windows.Controls.DataGrid]) {
                $control.Background = $brushConverter.ConvertFromString($inputBg)
                $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
            }
            elseif ($control -is [System.Windows.Controls.TabControl]) {
                $control.Background = $brushConverter.ConvertFromString($surfaceAlt)
                $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
            }
            elseif ($control -is [System.Windows.Controls.TabItem] -or
                    $control -is [System.Windows.Controls.ListBoxItem] -or
                    $control -is [System.Windows.Controls.ComboBoxItem] -or
                    $control -is [System.Windows.Controls.DataGridRow]) {
                $control.Background = $brushConverter.ConvertFromString($itemBg)
            }
            elseif ($control -is [System.Windows.Controls.Button]) {
                if ($control.Name -eq 'BtnThemeToggle') {
                    $control.Content = if ($Dark) { '☾' } else { '☀' }
                    $control.Background = $brushConverter.ConvertFromString($itemBg)
                    $control.Foreground = $brushConverter.ConvertFromString($gold)
                }
                else {
                    $control.Background = $brushConverter.ConvertFromString($surface)
                }
                $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
            }
            elseif ($control -is [System.Windows.Controls.CheckBox] -or
                    $control -is [System.Windows.Controls.RadioButton] -or
                    $control -is [System.Windows.Controls.GroupBox] -or
                    $control -is [System.Windows.Controls.Expander] -or
                    $control -is [System.Windows.Controls.Label]) {
                $control.Foreground = $brushConverter.ConvertFromString($fg)
            }
            elseif ($control -is [System.Windows.Controls.ProgressBar]) {
                $control.Background = $brushConverter.ConvertFromString($(if ($Dark) { '#444444' } else { '#D0D0D0' }))
            }
        }
        elseif ($control -is [System.Windows.Controls.Border]) {
            if ($control.Tag -eq 'CWDebloatRow') {
                $control.Background = [Windows.Media.Brushes]::Transparent
                $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#383838'} else {'#DDDDDD'}))
                continue
            }
            if ($control.Tag -eq 'CWDebloatCard') {
                $control.Background = $brushConverter.ConvertFromString($(if ($Dark) { '#1C1C1C' } else { '#FFFFFF' }))
                $control.BorderBrush = $brushConverter.ConvertFromString($(if ($Dark) {'#383838'} else {'#DDDDDD'}))
                continue
            }
            $control.Background = $brushConverter.ConvertFromString($surface)
            $control.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
        }
        elseif ($control -is [System.Windows.Controls.Panel]) {
            $control.Background = $brushConverter.ConvertFromString($surfaceAlt)
        }
    }

    # La caja de registro mantiene contraste propio en ambos temas.
    $logBox = $Window.FindName('LogBox')
    if ($logBox -is [System.Windows.Controls.TextBox]) {
        $logBox.Background = $brushConverter.ConvertFromString($inputBg)
        $logBox.Foreground = $brushConverter.ConvertFromString($(if ($Dark) { '#9FE8FF' } else { '#174A5B' }))
        $logBox.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
    }

    $themeButton = $Window.FindName('BtnThemeToggle')
    if ($themeButton) {
        $themeButton.Content = if ($Dark) { '☾' } else { '☀' }
        $themeButton.Background = $brushConverter.ConvertFromString($itemBg)
        $themeButton.Foreground = $brushConverter.ConvertFromString($gold)
        $themeButton.BorderBrush = $brushConverter.ConvertFromString($goldBorder)
    }
}

# -----------------------------------------------------------------------------
# 5. GUI (WPF)
# -----------------------------------------------------------------------------

function Export-CWAppSettings {
    try {
        $dialog = New-Object Microsoft.Win32.SaveFileDialog
        $dialog.Title = 'Exportar configuracion CW-WinOptimizer'
        $dialog.Filter = 'Archivo JSON (*.json)|*.json'
        $dialog.FileName = 'CW-WinOptimizer-config.json'
        if ($dialog.ShowDialog() -ne $true) { return }
        $selected = @()
        foreach ($entry in $script:CheckBoxes.GetEnumerator()) {
            if ($entry.Value.IsChecked -eq $true) { $selected += [string]$entry.Key }
        }
        $payload = [ordered]@{
            App = 'CW-WinOptimizer'
            SchemaVersion = 1
            ExportedAt = (Get-Date).ToString('o')
            Settings = [ordered]@{
                Language = [string]$script:Language
                DarkTheme = [bool]$script:IsDarkTheme
                SelectedTweaks = @($selected)
            }
        }
        $json = $payload | ConvertTo-Json -Depth 6
        Set-Content -LiteralPath $dialog.FileName -Value $json -Encoding UTF8
        [System.Windows.MessageBox]::Show('Configuracion exportada correctamente.','CW-WinOptimizer','OK','Information') | Out-Null
        Write-Log "Configuracion exportada: $($dialog.FileName)" 'Green'
    } catch {
        Write-Log "Error exportando configuracion: $($_.Exception.Message)" 'Red'
        [System.Windows.MessageBox]::Show($_.Exception.Message,'Error de exportacion','OK','Error') | Out-Null
    }
}

function Import-CWAppSettings {
    try {
        $dialog = New-Object Microsoft.Win32.OpenFileDialog
        $dialog.Title = 'Importar configuracion CW-WinOptimizer'
        $dialog.Filter = 'Archivo JSON (*.json)|*.json'
        $dialog.Multiselect = $false
        if ($dialog.ShowDialog() -ne $true) { return }
        $raw = Get-Content -LiteralPath $dialog.FileName -Raw -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($raw) -or $raw.Length -gt 1MB) { throw 'Archivo vacio o demasiado grande.' }
        $data = $raw | ConvertFrom-Json -ErrorAction Stop
        if ($data.App -ne 'CW-WinOptimizer' -or [int]$data.SchemaVersion -ne 1 -or
            $null -eq $data.Settings -or $null -eq $data.Settings.SelectedTweaks -or
            $data.Settings.Language -notin @('es','en') -or
            $data.Settings.DarkTheme -isnot [bool]) {
            throw 'El archivo JSON no es valido o no corresponde a CW-WinOptimizer.'
        }
        # Solo restaura preferencias visuales y casillas. No ejecuta acciones Apply.
        foreach ($cb in $script:CheckBoxes.Values) { $cb.IsChecked = $false }
        foreach ($id in @($data.Settings.SelectedTweaks)) {
            $key = [string]$id
            if ($script:CheckBoxes.ContainsKey($key)) { $script:CheckBoxes[$key].IsChecked = $true }
        }
        Set-CWTheme -Window $script:MainWindow -Dark ([bool]$data.Settings.DarkTheme)
        Set-CWLanguage -Language ([string]$data.Settings.Language)
        Update-CWClock
        [System.Windows.MessageBox]::Show('Configuracion importada. Revisa las casillas antes de aplicar cambios.','CW-WinOptimizer','OK','Information') | Out-Null
        Write-Log "Configuracion importada: $($dialog.FileName). No se aplicaron tweaks automaticamente." 'Green'
    } catch {
        Write-Log "Error importando configuracion: $($_.Exception.Message)" 'Red'
        [System.Windows.MessageBox]::Show($_.Exception.Message,'Error de importacion','OK','Error') | Out-Null
    }
}

function Build-GUI {
    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="CW WinUtil-Optimizer v$($script:Version) - Windows 11"
        Height="850" Width="1180" MinHeight="540" MinWidth="1000" WindowState="Maximized" WindowStartupLocation="CenterScreen"
        Background="#101010">
  <Grid Margin="10">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="120"/>
    </Grid.RowDefinitions>

    <Grid Grid.Row="0" Margin="0,0,0,8">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <StackPanel Grid.Column="0" Orientation="Horizontal">
        <Image x:Name="LogoImage" Width="46" Height="46" Margin="0,0,12,0" Stretch="Uniform">
          <Image.Clip><EllipseGeometry Center="23,23" RadiusX="22" RadiusY="22"/></Image.Clip>
        </Image>
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="CW WinUtil-Optimizer" FontSize="22" FontWeight="Bold" Foreground="#D4AF37"/>
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="v$($script:Version)  |  Gaming + Windows" FontSize="12" Foreground="#C8C8C8"/>
            <Button x:Name="CWAccountButton" Content="Mi cuenta / Account" Margin="6,0,0,0" Padding="5,1" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
            <Border x:Name="CWLicenseBadge" Background="#D4AF37" BorderBrush="#F4D77A" BorderThickness="1" CornerRadius="4" Padding="8,1" Margin="8,0,0,0" VerticalAlignment="Center">
              <TextBlock x:Name="CWLicenseBadgeText" Text="$($script:CWVerifiedPlan)" Foreground="#151515" FontSize="11" FontWeight="Bold"/>
            </Border>
          </StackPanel>
          <StackPanel Orientation="Horizontal" Margin="0,4,0,0">
            <Ellipse x:Name="ActivityLed" Width="11" Height="11" Fill="#22C55E" VerticalAlignment="Center" Margin="0,0,0,0" ToolTip="Todo funciona correctamente / Everything is working correctly">
              <Ellipse.Effect><DropShadowEffect Color="#22C55E" BlurRadius="10" ShadowDepth="0" Opacity="0.8"/></Ellipse.Effect>
            </Ellipse>
            <TextBlock x:Name="ActivityStatus" Text="Todo funciona correctamente" Foreground="#22C55E" FontSize="12" FontWeight="SemiBold" VerticalAlignment="Center" Margin="6,0,0,0"/> 

          </StackPanel>

        </StackPanel>
      </StackPanel>
                <Border x:Name="CWMusicPanel" Visibility="Collapsed" Grid.Column="1" VerticalAlignment="Center" Background="#151515" BorderBrush="#80651D" BorderThickness="1" CornerRadius="6" Padding="4" Margin="6,0" HorizontalAlignment="Center">
            <Border.Resources>
              <Style x:Key="MusicControlStyle" TargetType="Button">
                <Setter Property="Foreground" Value="#D4AF37"/>
                <Setter Property="Background" Value="#252525"/>
                <Setter Property="BorderBrush" Value="#80651D"/>
                <Setter Property="BorderThickness" Value="1"/>
                <Setter Property="FontSize" Value="11"/>
                <Setter Property="Height" Value="26"/>
                <Setter Property="Template">
                  <Setter.Value><ControlTemplate TargetType="Button">
                    <Border x:Name="MusicButtonBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="5,2">
                      <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="MusicButtonBorder" Property="Background" Value="#40351C"/></Trigger>
                      <Trigger Property="IsPressed" Value="True"><Setter TargetName="MusicButtonBorder" Property="Background" Value="#594723"/></Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate></Setter.Value>
                </Setter>
              </Style>
            </Border.Resources>
            <StackPanel Orientation="Horizontal">
              <TextBlock x:Name="MusicTitle" Visibility="Collapsed" Text="Music"/>
              <Button x:Name="MusicPrev" Style="{StaticResource MusicControlStyle}" Content="&#x23EE;" Width="32" ToolTip="Anterior / Previous"/>
              <Button x:Name="MusicPlay" Style="{StaticResource MusicControlStyle}" Content="Play" Width="44" Margin="3,0" ToolTip="Play / Pause"/>
              <Button x:Name="MusicNext" Style="{StaticResource MusicControlStyle}" Content="&#x23ED;" Width="32" ToolTip="Siguiente / Next"/>
              <Button x:Name="MusicMute" Style="{StaticResource MusicControlStyle}" Content="Mute" Width="48" Margin="3,0"/>
              <Button x:Name="MusicOpen" Style="{StaticResource MusicControlStyle}" Content="&#9835;" Width="32" ToolTip="Pistas y volumen / Tracks and volume"/>
              <Popup x:Name="MusicPopup" Placement="Bottom" PlacementTarget="{Binding ElementName=MusicOpen}" StaysOpen="False" AllowsTransparency="True">
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" Padding="10" CornerRadius="6">
                  <StackPanel Width="210">
                    <TextBlock Text="{Binding Text, ElementName=MusicTitle}" Foreground="#D4AF37" Margin="0,0,0,8"/>
                    <Button x:Name="MusicTracks" Content="Elegir pista / Choose track" Margin="0,0,0,8"/>
                    <Slider x:Name="MusicVolume" Minimum="0" Maximum="100" Value="20"/>
                    <TextBlock x:Name="MusicPercent" Text="20%" Foreground="#D4AF37"/>
                  </StackPanel>
                </Border>
              </Popup>
            </StackPanel>
          </Border>
      <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Right">
        <TextBlock Text="CAMBIAR IDIOMA / SWITCH LANGUAGE&#10;Pulsa la bandera / Click the flag" TextAlignment="Right" VerticalAlignment="Center" FontSize="10" FontWeight="SemiBold" Foreground="#C8C8C8" Margin="0,0,9,0"/>
        <StackPanel x:Name="ClockPanel" VerticalAlignment="Center" HorizontalAlignment="Center" Margin="0,0,12,0">
          <TextBlock x:Name="ClockText" Text="00:00:00" FontSize="19" FontWeight="Bold" TextAlignment="Center" Foreground="#D4AF37"/>
          <TextBlock x:Name="DateText" Text="sábado, 12 diciembre 2026" FontSize="10" TextAlignment="Center" Foreground="#C8C8C8"/>
        </StackPanel>
        <Button x:Name="BtnLanguageToggle" Content="🇪🇸" ToolTip="CAMBIAR IDIOMA / SWITCH LANGUAGE - Pulsa esta bandera para cambiar entre Español e English / Click this flag to switch between Spanish and English." Width="58" Height="40" FontSize="22" FontWeight="Bold" Margin="0,2,4,2" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
        <Button x:Name="BtnCheckUpdates" Content="&#x21BB;" ToolTip="Buscar actualizaciones / Check for updates" AutomationProperties.Name="Buscar actualizaciones / Check for updates" Width="44" Height="40" FontSize="22" Margin="4,2,2,2" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
        <Button x:Name="BtnOptimized" Content="⚡" ToolTip="Modo optimizado" Width="44" Height="40" FontSize="22" Margin="8,2,2,2" Foreground="#D4AF37" BorderBrush="#80651D"/>
        <Button x:Name="BtnThemeToggle" Content="☾" ToolTip="Cambiar tema claro / oscuro" Width="44" Height="40" FontSize="22" Margin="8,2,2,2" Background="#242424" Foreground="#D4AF37" BorderBrush="#80651D"/>
      </StackPanel>
    </Grid>

    <Grid Grid.Row="1">
      <TabControl x:Name="MainTabs" TabStripPlacement="Left" Background="#1C1C1C" BorderBrush="#80651D">
        <TabControl.Resources>
          <Style TargetType="{x:Type TabItem}">
            <Setter Property="Width" Value="158"/>
            <Setter Property="MinHeight" Value="48"/>
            <Setter Property="Padding" Value="12,10"/>
            <Setter Property="Margin" Value="3"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Foreground" Value="#EAEAEA"/>
            <Setter Property="Background" Value="#242424"/>
            <Setter Property="BorderBrush" Value="#80651D"/>
            <Setter Property="Template">
              <Setter.Value>
                <ControlTemplate TargetType="{x:Type TabItem}">
                  <Grid>
                    <Border x:Name="TabBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                      <Grid><StackPanel Orientation="Horizontal" Margin="0,0,16,0"><TextBlock x:Name="CWTabIcon" FontFamily="Segoe MDL2 Assets" Text="{TemplateBinding Tag}" Foreground="{TemplateBinding Foreground}" Margin="0,0,9,0" VerticalAlignment="Center"/><ContentPresenter ContentSource="Header" VerticalAlignment="Center"><ContentPresenter.Style><Style TargetType="ContentPresenter"><Style.Triggers><DataTrigger Binding="{Binding Header, RelativeSource={RelativeSource TemplatedParent}}" Value="Gestor de Apps"><Setter Property="ToolTip"><Setter.Value><ToolTip Background="#222222" Foreground="#D4AF37" BorderBrush="#D4AF37" BorderThickness="1" Padding="10,6">Gestión de aplicaciones</ToolTip></Setter.Value></Setter></DataTrigger><DataTrigger Binding="{Binding Header, RelativeSource={RelativeSource TemplatedParent}}" Value="App Manager"><Setter Property="ToolTip"><Setter.Value><ToolTip Background="#222222" Foreground="#D4AF37" BorderBrush="#D4AF37" BorderThickness="1" Padding="10,6">Application Management</ToolTip></Setter.Value></Setter></DataTrigger></Style.Triggers></Style></ContentPresenter.Style></ContentPresenter></StackPanel><TextBlock x:Name="CWRightLock" FontFamily="Segoe MDL2 Assets" Text="&#xE72E;" Foreground="#D4AF37" HorizontalAlignment="Right" VerticalAlignment="Center" Visibility="Collapsed" IsHitTestVisible="False"/></Grid>
                    </Border>
                    <Border x:Name="TabLed" Width="3" HorizontalAlignment="Left" Margin="1,7,0,7" CornerRadius="2" Background="#FFDA65" Visibility="Collapsed" IsHitTestVisible="False">
                      <Border.Effect><DropShadowEffect Color="#FFD54A" BlurRadius="8" ShadowDepth="0" Opacity="0.8"/></Border.Effect>
                    </Border>
                    <Border x:Name="TabGlow" BorderThickness="1" BorderBrush="#EAC34D" CornerRadius="6" Visibility="Collapsed" IsHitTestVisible="False">
                      <Border.Effect><DropShadowEffect Color="#D4AF37" BlurRadius="7" ShadowDepth="0" Opacity="0.55"/></Border.Effect>
                    </Border>
                  </Grid>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsSelected" Value="True">
                      <Setter TargetName="TabBorder" Property="Background" Value="#3B3119"/>
                      <Setter TargetName="TabBorder" Property="BorderBrush" Value="#D4AF37"/>
                      <Setter TargetName="TabLed" Property="Visibility" Value="Visible"/>
                      <Setter Property="Foreground" Value="White"/>
                    </Trigger>
                    <Trigger SourceName="TabBorder" Property="IsMouseOver" Value="True">
                      <Setter TargetName="TabBorder" Property="Background" Value="#39301C"/>
                      <Setter TargetName="TabBorder" Property="BorderBrush" Value="#EAC34D"/>
                      <Setter TargetName="TabLed" Property="Visibility" Value="Visible"/>
                      <Setter TargetName="TabGlow" Property="Visibility" Value="Visible"/>
                      <Setter Property="Foreground" Value="#FFE49B"/>
                    </Trigger>
                    <Trigger Property="ToolTip" Value="PRO">
                      <Setter TargetName="CWRightLock" Property="Visibility" Value="Visible"/>
                    </Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Setter.Value>
            </Setter>
          </Style>
        </TabControl.Resources>
        <TabItem Header="INICIO" Tag="&#xE80F;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="14">
              <DockPanel Margin="0,0,0,12"><Button x:Name="BtnCopySystemInfo" DockPanel.Dock="Right" Content="COPIAR INFORMACION DEL SISTEMA" Padding="12,6" Foreground="#D4AF37" Background="#292416" BorderBrush="#80651D"/><TextBlock Text="PANEL DEL SISTEMA" Foreground="#D4AF37" FontSize="20" FontWeight="Bold" VerticalAlignment="Center"/></DockPanel>
              <UniformGrid Columns="2" Rows="2" Margin="0,0,0,10">
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="PROCESADOR" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="CpuName" Text="Leyendo..." Foreground="White" TextWrapping="Wrap" Margin="0,7,0,4"/><TextBlock Text="Uso de CPU" Foreground="#AAAAAA"/><TextBlock x:Name="CpuLoad" Text="--" Foreground="White" FontSize="18" FontWeight="Bold"/><ProgressBar x:Name="CpuLoadBar" Height="8" Maximum="100" Value="0" Foreground="#D4AF37" Background="#444444"/></StackPanel>
                </Border>
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="MEMORIA RAM" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="RamInfo" Text="Leyendo..." Foreground="White" FontSize="18" FontWeight="Bold" Margin="0,7,0,4"/><ProgressBar x:Name="RamInfoBar" Height="8" Maximum="100" Value="0" Foreground="#D4AF37" Background="#444444"/><TextBlock Text="Uso de memoria fisica" Foreground="#AAAAAA" Margin="0,5,0,0"/></StackPanel>
                </Border>
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="TARJETA GRAFICA" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="GpuName" Text="Leyendo..." Foreground="White" TextWrapping="Wrap" Margin="0,7,0,4"/><TextBlock Text="Temperatura GPU" Foreground="#AAAAAA"/><TextBlock x:Name="GpuTemp" Text="Sensor no disponible" Foreground="White" FontSize="18" FontWeight="Bold"/></StackPanel>
                </Border>
                <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                  <StackPanel><TextBlock Text="TEMPERATURA CPU" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="CpuTemp" Text="Sensor no disponible" Foreground="White" FontSize="22" FontWeight="Bold" Margin="0,7,0,4"/><TextBlock x:Name="CpuSensorStatus" Text="Requiere sensor compatible" Foreground="#AAAAAA"/></StackPanel>
                </Border>
              </UniformGrid>
              <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="4">
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <StackPanel Grid.Column="0" Margin="0,0,12,0"><TextBlock Text="PLACA MADRE" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="Motherboard" Text="Leyendo..." Foreground="White" TextWrapping="Wrap" Margin="0,8,0,0"/></StackPanel>
                  <Border Grid.Column="1" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="10">
                    <StackPanel>
                      <DockPanel><Button x:Name="BtnRefreshActivation" DockPanel.Dock="Right" Content="↻" Width="30" ToolTip="Consultar activacion / Check activation"/><Path Fill="#D4AF37" Width="22" Height="22" Stretch="Uniform" Margin="0,0,8,0" Data="M0,0 H10 V10 H0 Z M12,0 H22 V10 H12 Z M0,12 H10 V22 H0 Z M12,12 H22 V22 H12 Z"/><TextBlock x:Name="WindowsInfo" Text="Leyendo..." Foreground="White" FontWeight="Bold" TextWrapping="Wrap"/></DockPanel>
                      <UniformGrid Columns="2" Margin="0,8,0,0">
                        <StackPanel Margin="4"><TextBlock Text="ACTIVACION / ACTIVATION" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsActivationStatus" Text="..." TextWrapping="Wrap"/></StackPanel>
                        <StackPanel Margin="4"><TextBlock Text="LICENCIA / LICENSE" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsLicenseChannel" Text="..." Foreground="#D4AF37" TextWrapping="Wrap"/></StackPanel>
                        <StackPanel Margin="4"><TextBlock Text="VERSION" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsDisplayVersion" Text="..." Foreground="White"/></StackPanel>
                        <StackPanel Margin="4"><TextBlock Text="ARQUITECTURA / ARCHITECTURE" Foreground="#AAAAAA"/><TextBlock x:Name="WindowsArchitecture" Text="..." Foreground="White"/></StackPanel>
                      </UniformGrid>
                    </StackPanel>
                  </Border>
                </Grid>
              </Border>
              <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="12" Margin="4">
                <StackPanel><TextBlock Text="HISTORIAL DE TEMPERATURAS (ULTIMAS 30 LECTURAS)" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,6"/><Canvas x:Name="TempChart" Height="80" Background="#141414" ClipToBounds="True"/><TextBlock Text="CPU: dorado   |   GPU: naranja" Foreground="#AAAAAA" Margin="0,5,0,0"/></StackPanel>
              </Border>
              <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="12" Margin="4">
                <StackPanel>
                  <TextBlock Text="TODAS LAS TEMPERATURAS DETECTADAS" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/>
                  <ListView x:Name="TemperatureList" Height="340" MinHeight="100" MaxHeight="650" Background="#181818" Foreground="White" BorderBrush="#555555" ScrollViewer.VerticalScrollBarVisibility="Auto">
                    <ListView.View><GridView>
                      <GridViewColumn Header="Componente" DisplayMemberBinding="{Binding Hardware}" Width="210"/>
                      <GridViewColumn Header="Sensor" DisplayMemberBinding="{Binding Sensor}" Width="230"/>
                      <GridViewColumn Header="Lectura" DisplayMemberBinding="{Binding Temperature}" Width="105"/>
                    </GridView></ListView.View>
                  </ListView>
                  <Thumb x:Name="TemperatureResize" Height="12" Margin="0,4,0,0" Cursor="SizeNS" Background="#80651D" ToolTip="Arrastra para ajustar la altura / Drag to resize"/>
                  <Grid Margin="0,5,0,0">
                    <TextBlock Text="Achicar / Smaller" Foreground="#AAAAAA" HorizontalAlignment="Left"/>
                    <TextBlock Text="Agrandar / Larger" Foreground="#AAAAAA" HorizontalAlignment="Right"/>
                  </Grid>
                  <Slider x:Name="TemperatureSizeSlider" Minimum="100" Maximum="650" Value="{Binding Height, ElementName=TemperatureList, Mode=TwoWay}" TickFrequency="10" Margin="0,4,0,4" ToolTip="Ajustar altura / Adjust height"/>
                  <TextBlock Text="Se muestran las lecturas que exponga el hardware y LibreHardwareMonitor: temperaturas, carga, frecuencia, ventiladores, potencia y voltaje, si están disponibles." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="0,7,0,0"/>
                </StackPanel>
              </Border>
              <TextBlock Text="Las lecturas se actualizan automaticamente cada 1 segundo. Las temperaturas requieren LibreHardwareMonitorLib.dll compatible." Foreground="#AAAAAA" TextWrapping="Wrap" Margin="5,8,5,0"/>
            </StackPanel>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Diagnostico" Tag="&#xE9D9;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="14">
            <TextBlock Text="DIAGNOSTICO DEL SISTEMA" FontSize="20" FontWeight="Bold" Foreground="#D4AF37" Margin="0,0,0,12"/>
            <Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10"><StackPanel><TextBlock Text="BIOS Y HARDWARE" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/><StackPanel x:Name="DiagRows0"/><TextBlock x:Name="Diag0" Visibility="Collapsed"/></StackPanel></Border><Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10"><StackPanel><TextBlock Text="RENDIMIENTO" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/><StackPanel x:Name="DiagRows1"/><TextBlock x:Name="Diag1" Visibility="Collapsed"/></StackPanel></Border><Border Background="#202020" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10"><StackPanel><TextBlock Text="SEGURIDAD DE WINDOWS" Foreground="#D4AF37" FontWeight="Bold" Margin="0,0,0,8"/><StackPanel x:Name="DiagRows2"/><TextBlock x:Name="Diag2" Visibility="Collapsed"/></StackPanel></Border>
            <WrapPanel><Button x:Name="BtnDiagRefresh" Content="ACTUALIZAR" Padding="12,6" Margin="0,0,8,0"/><Button x:Name="BtnDiagCopy" Content="COPIAR INFO" Padding="12,6"/><TextBlock x:Name="DiagAutoLabel" Text="Auto Refresh" VerticalAlignment="Center" Margin="12,0,6,0"/><ComboBox x:Name="DiagAutoInterval" Width="140" VerticalAlignment="Center" SelectedIndex="0"><ComboBoxItem Content="Desactivado" Tag="0"/><ComboBoxItem Content="5 s" Tag="5"/><ComboBoxItem Content="10 s" Tag="10"/><ComboBoxItem Content="30 s" Tag="30"/><ComboBoxItem Content="1 min" Tag="60"/><ComboBoxItem Content="5 min" Tag="300"/><ComboBoxItem Content="10 min" Tag="600"/><ComboBoxItem Content="20 min" Tag="1200"/><ComboBoxItem Content="30 min" Tag="1800"/></ComboBox><Ellipse x:Name="DiagAutoDot" Width="9" Height="9" Fill="#888888" Margin="10,0,5,0" VerticalAlignment="Center"/><TextBlock x:Name="DiagAutoCountdown" Text="OFF" FontFamily="Consolas" FontSize="15" Width="62" VerticalAlignment="Center"/></WrapPanel>
            <ProgressBar x:Name="DiagAutoProgress" Height="4" Minimum="0" Maximum="100" Value="0" Foreground="#D4AF37" Margin="0,4,0,8"/>
          </StackPanel></ScrollViewer>
        </TabItem>
        <TabItem Header="Privacidad" Tag="&#xEA18;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelPrivacidad" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Desbloat" Tag="&#xE74D;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelDesbloat" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Gaming" Tag="&#xE7FC;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelGaming" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Servicios" Tag="&#xE713;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelServicios" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Informes" Tag="&#xE9F9;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="14">
            <TextBlock Text="INFORME DEL SISTEMA" FontSize="20" FontWeight="Bold" Margin="0,0,0,10"/>
            <TextBlock Text="Genera un reporte HTML con el hardware detectado, uso de CPU/RAM y lecturas de sensores disponibles." TextWrapping="Wrap" Margin="0,0,0,12"/>
            <Button x:Name="BtnExportReport" Content="EXPORTAR INFORME HTML" Width="220" Height="36" HorizontalAlignment="Left"/>
          </StackPanel></ScrollViewer>
        </TabItem>
        <TabItem Header="Configuracion" Tag="&#xE713;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="14">
            <TextBlock Text="CONFIGURACION DE LA APLICACION" FontSize="20" FontWeight="Bold" Margin="0,0,0,10"/>
            <TextBlock Text="Guarda o recupera tus preferencias de la aplicacion en un archivo JSON. La importacion no ejecuta ni aplica cambios de Windows." TextWrapping="Wrap" Margin="0,0,0,14"/>
            <Border BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,14"><StackPanel>
              <TextBlock x:Name="CWPerfTitle" Text="SMART PERFORMANCE" Foreground="#D4AF37" FontSize="20" FontWeight="Bold"/>
              <TextBlock x:Name="CWPerfStatus" Text="FREE / PRO" Margin="0,6,0,6"/>
              <TextBlock x:Name="CWPerfMetrics" Text="CPU / RAM" Foreground="#D4AF37"/>
              <StackPanel x:Name="CWPerfModules" Margin="0,8,0,0"/>
            </StackPanel></Border>
            <Button x:Name="BtnExportSettings" Content="EXPORTAR CONFIGURACION JSON" Width="260" Height="38" HorizontalAlignment="Left" Margin="0,0,0,10"/>
            <Button x:Name="BtnImportSettings" Content="IMPORTAR CONFIGURACION JSON" Width="260" Height="38" HorizontalAlignment="Left"/>
          </StackPanel></ScrollViewer>
        </TabItem>
        <TabItem Header="Gestor de Apps" Tag="&#xE7B8;">
          
          <Grid Margin="14">
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
            <StackPanel>
              <TextBlock Text="Programas instalados" FontSize="24" FontWeight="Bold" Margin="0,0,0,6"/>
              <TextBlock Text="Revisa los programas registrados en Windows." Margin="0,0,0,12"/>
              <Border CornerRadius="8" BorderBrush="#80651D" BorderThickness="1" Padding="10" Margin="0,0,0,8"><DockPanel><TextBlock x:Name="CWSizeStatus" DockPanel.Dock="Right" Foreground="#22C55E" Text="● LISTO" VerticalAlignment="Center"/><StackPanel><TextBlock x:Name="CWSizeTitle" Text="DETECCIÓN INTELIGENTE DE TAMAÑO 2.0" Foreground="#D4AF37" FontWeight="Bold"/><TextBlock x:Name="CWSizeSummary" Text="Programas: —   |   Espacio detectado: —   |   Sin datos: —" Margin="0,6,0,0"/></StackPanel></DockPanel></Border><WrapPanel Margin="0,0,0,12">
                <TextBlock Foreground="#22C55E" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Muy liviano (16,9 MB)"/>
                <TextBlock Foreground="#84CC16" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Liviano (250,3 MB)"/>
                <TextBlock Foreground="#EAB308" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Mediano (780,5 MB)"/>
                <TextBlock Foreground="#EF4444" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Pesado (2,45 GB)"/>
                <TextBlock Foreground="#999999" FontWeight="SemiBold" Margin="0,0,14,4" Text="● Sin datos (N/D)"/>
              </WrapPanel>
            </StackPanel>
            <DockPanel Grid.Row="1" Margin="0,0,0,10">
              <Button x:Name="BtnScanPrograms" Background="#222222" Foreground="#D4AF37" BorderBrush="#80651D" DockPanel.Dock="Right" Content="Analizar programas" Padding="12,6" Margin="8,0,0,0"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="B" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
              <TextBox x:Name="ProgramSearch" Background="#222222" Foreground="#EEEEEE" BorderBrush="#80651D" Padding="8" ToolTip="Buscar Programa..."><TextBox.Template><ControlTemplate TargetType="TextBox"><Border CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><Grid><ScrollViewer x:Name="PART_ContentHost"/><TextBlock x:Name="SearchHint" Text="{TemplateBinding ToolTip}" Foreground="#888888" VerticalAlignment="Center" IsHitTestVisible="False" Visibility="Collapsed"/></Grid></Border><ControlTemplate.Triggers><Trigger Property="Text" Value=""><Setter TargetName="SearchHint" Property="Visibility" Value="Visible"/></Trigger></ControlTemplate.Triggers></ControlTemplate></TextBox.Template></TextBox>
            </DockPanel>
            <DataGrid x:Name="ProgramsGrid" Background="#191919" RowBackground="#191919" AlternatingRowBackground="#222222" Foreground="#EEEEEE" BorderBrush="#393939" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="#333333" HeadersVisibility="Column" MinRowHeight="30" Grid.Row="2" AutoGenerateColumns="False" IsReadOnly="True" SelectionMode="Extended" SelectionUnit="FullRow" CanUserAddRows="False" RowDetailsVisibilityMode="VisibleWhenSelected" EnableRowVirtualization="False">
              <DataGrid.ColumnHeaderStyle><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#292929"/><Setter Property="Foreground" Value="#D4AF37"/><Setter Property="Padding" Value="8,6"/><Setter Property="BorderBrush" Value="#393939"/><Setter Property="BorderThickness" Value="0,0,1,1"/></Style></DataGrid.ColumnHeaderStyle>
              <DataGrid.RowDetailsTemplate><DataTemplate>
<Border Background="#181818" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="12" Margin="8,4">
<Border.Resources><Style x:Key="CWInlineActionStyle" TargetType="Button"><Setter Property="Background" Value="#181818"/><Setter Property="Foreground" Value="#EEEEEE"/><Setter Property="BorderBrush" Value="#80651D"/><Setter Property="Padding" Value="10,8"/><Setter Property="Margin" Value="0,0,7,4"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="ActionBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}"><ContentPresenter VerticalAlignment="Center" HorizontalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ActionBorder" Property="BorderBrush" Value="#D4AF37"/><Setter TargetName="ActionBorder" Property="Background" Value="#30291B"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="ActionBorder" Property="Opacity" Value="0.75"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style></Border.Resources>
<StackPanel><StackPanel Orientation="Horizontal" Margin="0,0,0,8" TextBlock.Foreground="#D4AF37" TextBlock.FontWeight="SemiBold"><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Localizador de aplicaciones"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Application locator"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel>
<StackPanel TextBlock.Foreground="#BBBBBB" Margin="0,0,0,4"><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Ubicación de instalación"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Installation location"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel>
<TextBlock Text="{Binding InstallLocation, TargetNullValue=N/D}" Foreground="#EEEEEE" TextWrapping="Wrap" Margin="0,0,0,9"/>
<WrapPanel><Button Tag="CWInline:CWPathOpen" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8B7;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Abrir carpeta"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Open folder"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathPick" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Localizar"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Locate"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathCopy" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8C8;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Copiar ruta"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Copy path"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathCalc" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE950;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Calcular tamaño"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Calculate size"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button>
<Button Tag="CWInline:CWPathSave" Style="{StaticResource CWInlineActionStyle}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE74E;" FontFamily="Segoe MDL2 Assets" Foreground="#D4AF37" VerticalAlignment="Center" Margin="0,0,7,0"/><TextBlock VerticalAlignment="Center"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Text" Value="Guardar"/><Style.Triggers><DataTrigger Binding="{Binding Tag, RelativeSource={RelativeSource AncestorType=DataGrid}}" Value="en"><Setter Property="Text" Value="Save"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock></StackPanel></Button></WrapPanel></StackPanel></Border></DataTemplate></DataGrid.RowDetailsTemplate>
              <DataGrid.Columns>
                <DataGridTemplateColumn Header="Programa" SortMemberPath="Name" Width="2*">
                  <DataGridTemplateColumn.CellTemplate><DataTemplate>
                    <Grid Margin="2,0"><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                      <Button Tag="CWInline:Toggle" Width="22" Height="24" Padding="0" Margin="0,0,4,0" HorizontalAlignment="Left" VerticalAlignment="Center" Background="Transparent" BorderThickness="0" Foreground="#D4AF37" ToolTip="Detalles / Details">
                    <Button.Style><Style TargetType="Button"><Setter Property="Content" Value="&#x25BE;"/><Style.Triggers><DataTrigger Binding="{Binding DetailsVisibility, RelativeSource={RelativeSource AncestorType=DataGridRow}}" Value="Visible"><Setter Property="Content" Value="&#x25B4;"/></DataTrigger></Style.Triggers></Style></Button.Style>
                  </Button>
                      <TextBlock Grid.Column="1" Text="{Binding Name}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" ToolTip="{Binding Name}"/>
                    </Grid>
                  </DataTemplate></DataGridTemplateColumn.CellTemplate>
                </DataGridTemplateColumn>
                <DataGridTextColumn Header="Version" Binding="{Binding Version}" Width="*"/>
                <DataGridTextColumn Header="Descripcion" Binding="{Binding Description}" Width="2*"/>
                <DataGridTextColumn Header="Fabricante" Binding="{Binding Publisher}" Width="*"/>
                <DataGridTextColumn Header="Peso" Binding="{Binding SizeText}" SortMemberPath="SizeMB" Width="100">
                  <DataGridTextColumn.ElementStyle>
                    <Style TargetType="TextBlock">
                      <Setter Property="Foreground" Value="{Binding SizeColor}"/>
                      <Setter Property="FontWeight" Value="SemiBold"/>
                      <Setter Property="Padding" Value="4,2"/>
                    </Style>
                  </DataGridTextColumn.ElementStyle>
                </DataGridTextColumn>
                <DataGridTextColumn Header="Origen" Binding="{Binding SizeOrigin}" Width="100"/><DataGridTemplateColumn Header="Fecha" SortMemberPath="DateSort" Width="125"><DataGridTemplateColumn.CellTemplate><DataTemplate><StackPanel Margin="4,3"><TextBlock Text="{Binding Date}"/><TextBlock Text="{Binding DateOrigin}" FontSize="10" Opacity="0.72"/></StackPanel></DataTemplate></DataGridTemplateColumn.CellTemplate></DataGridTemplateColumn>
              </DataGrid.Columns>
            </DataGrid>
            <StackPanel Grid.Row="3" Margin="0,8,0,0">
              <Border x:Name="CWPathPanel" Visibility="Collapsed" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="8" Margin="0,0,0,8"><StackPanel>
                <TextBlock x:Name="CWPathTitle" Text="LOCALIZADOR DE APLICACIONES" Foreground="#D4AF37" FontWeight="Bold"/>
                <TextBlock x:Name="CWPathValue" Text="Selecciona un programa para ver su ubicacion." TextWrapping="Wrap" Margin="0,4,0,6"/>
                <WrapPanel><Button x:Name="CWPathPick" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathOpen" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathCalc" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathSave" Padding="8,4" Margin="0,0,6,0"/><Button x:Name="CWPathCopy" Padding="8,4"/></WrapPanel>
              </StackPanel></Border>
              <StackPanel Orientation="Horizontal">
              <Button x:Name="BtnOpenInstalledApps" Background="#222222" Foreground="#D4AF37" BorderBrush="#80651D" Content="Desinstalar seleccionados" Padding="12,8"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="B" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
              <Button x:Name="BtnProgramHistory" Background="#222222" Foreground="#D4AF37" BorderBrush="#80651D" Content="Historial de desinstalaciones" Padding="12,8" Margin="8,0,0,0"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="B" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.7"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template></Button>
              <TextBlock x:Name="ProgramsCount" Margin="12,0,0,0" VerticalAlignment="Center"/>
            </StackPanel></StackPanel>
          </Grid>
        </TabItem>
        <TabItem x:Name="CWDisksTab" Header="Discos" Tag="&#xE7F1;">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><Border Margin="16" Padding="14" Background="#111111" BorderBrush="#393939" BorderThickness="1" CornerRadius="10"><StackPanel>
            <DockPanel Margin="0,0,0,12">
              <Button x:Name="BtnCWScanDisks" DockPanel.Dock="Right" Width="175" Height="38" BorderBrush="#D4AF37" Foreground="#D4AF37" Background="#191919"><Button.Template><ControlTemplate TargetType="Button"><Border x:Name="RefreshBorder" CornerRadius="6" BorderThickness="1" BorderBrush="{TemplateBinding BorderBrush}" Background="{TemplateBinding Background}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="RefreshBorder" Property="Background" Value="#292315"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template><StackPanel Orientation="Horizontal"><Grid Width="20" Height="20" VerticalAlignment="Center"><Canvas x:Name="CWRefreshVector" Width="20" Height="20" HorizontalAlignment="Center" VerticalAlignment="Center"><Path x:Name="CWRefreshPath" Data="M 4,10 A 6,6 0 1 1 7,15.196 M 4,5 L 4,10 L 9,10" Stretch="None" Stroke="#D4AF37" StrokeThickness="1.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"><Path.RenderTransform><RotateTransform CenterX="10" CenterY="10"/></Path.RenderTransform></Path></Canvas><TextBlock x:Name="CWRefreshIcon" Visibility="Collapsed" FontSize="16" TextAlignment="Center" VerticalAlignment="Center"/></Grid><TextBlock x:Name="CWRefreshLabel" Text="ACTUALIZAR" Margin="6,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" Margin="0,0,14,0" VerticalAlignment="Center"><Ellipse Width="8" Height="8" Fill="#54C98B" Margin="0,0,6,0"><Ellipse.Triggers><EventTrigger RoutedEvent="FrameworkElement.Loaded"><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetProperty="Opacity" From="1" To="0.3" Duration="0:0:0.8" AutoReverse="True" RepeatBehavior="Forever"/></Storyboard></BeginStoryboard></EventTrigger></Ellipse.Triggers></Ellipse><TextBlock Text="LIVE" Foreground="#54C98B"/></StackPanel>
              <StackPanel><TextBlock x:Name="CWDisksHeading" Text="DISCOS" Foreground="#D4AF37" FontSize="20" FontWeight="Bold"/><TextBlock Text="SMART MONITORING" FontSize="10" Foreground="#999999"/></StackPanel>
            </DockPanel>
            <Border BorderBrush="#393939" BorderThickness="0,1,0,0" Padding="0,10,0,10" Margin="0,0,0,4">
              <DockPanel LastChildFill="True">
                <Border DockPanel.Dock="Right" Background="#193B2C" CornerRadius="8" Padding="8,3" VerticalAlignment="Center" Visibility="Collapsed">
                  <TextBlock x:Name="CWDisksLiveBadge" Text="&#x25CF; LIVE" Foreground="#54C98B" FontSize="11" FontWeight="SemiBold"/>
                </Border>
                <TextBlock x:Name="CWDisksStatus" DockPanel.Dock="Right" Foreground="#AAAAAA" FontSize="10" TextWrapping="Wrap" VerticalAlignment="Center"/>
                <TextBlock x:Name="CWDisksLiveTitle" Text="MONITOREO EN TIEMPO REAL" Foreground="#AAAAAA" FontSize="11" VerticalAlignment="Center"/>
              </DockPanel>
            </Border>
            <UniformGrid x:Name="CWDisksCards" Columns="1" HorizontalAlignment="Stretch"/>
          </StackPanel></Border></ScrollViewer>
        </TabItem>
        <TabItem Header="Info" Tag="&#xE946;">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="12">
              <TextBlock Foreground="#DDDDDD" FontSize="13" TextWrapping="Wrap" LineHeight="22"
                Text="USO:&#10;1. Marca las casillas que quieras (pestanas Privacidad / Desbloat / Gaming / Servicios).&#10;2. Pulsa APLICAR SELECCION.&#10;3. Para revertir: marca las mismas casillas y pulsa DESHACER SELECCION.&#10;&#10;Antes de aplicar cambios se exige crear un punto de restauracion. Si falla, la operacion se cancela.&#10;Las apps UWP desinstaladas pueden reinstalarse desde Microsoft Store.&#10;&#10;Marcar todo / Desmarcar todo afecta a las cuatro pestanas a la vez."/>
            </StackPanel>
          </ScrollViewer>
        </TabItem>
        <TabItem x:Name="CWSubscriptionTab" Header="PRO" Tag="&#xE735;">
<ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel MaxWidth="920" Margin="24">
<TextBlock Text="&#x265B;" FontSize="36" Foreground="#D4AF37" HorizontalAlignment="Center"/>
<TextBlock Text="CW TECH PREMIUM" FontSize="28" FontWeight="Bold" Foreground="#D4AF37" HorizontalAlignment="Center"/>
<TextBlock x:Name="CWSubscriptionStatus" Text="PLAN / $($script:CWVerifiedPlan)" HorizontalAlignment="Center" Margin="0,12,0,20"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Border Grid.Column="0" BorderBrush="#555555" BorderThickness="1" CornerRadius="12" Padding="22" Margin="8"><StackPanel><TextBlock Text="FREE" Foreground="#EEEEEE" FontSize="24" FontWeight="Bold" HorizontalAlignment="Center"/><TextBlock Text="USD 0" FontSize="28" Foreground="#D4AF37" HorizontalAlignment="Center" Margin="0,12"/><Separator Margin="0,8"/><TextBlock Text="&#x2713; Inicio&#10;&#x2713; Privacidad&#10;&#xE72E; Debloat avanzado&#10;&#xE72E; Gaming&#10;&#xE72E; Diagnostico&#10;&#xE72E; Servicios" FontFamily="Segoe UI, Segoe MDL2 Assets" FontSize="16" LineHeight="30" Foreground="#D4AF37"/><TextBlock Text="Acceso gratuito" HorizontalAlignment="Center" Margin="0,16,0,0"/></StackPanel></Border>
<Border Grid.Column="1" BorderBrush="#D4AF37" BorderThickness="2" CornerRadius="12" Padding="22" Margin="8"><StackPanel><TextBlock Text="&#x265B; PRO" Foreground="#D4AF37" FontSize="24" FontWeight="Bold" HorizontalAlignment="Center"/><TextBlock Text="USD 4.99 / mes" FontSize="28" Foreground="#D4AF37" HorizontalAlignment="Center" Margin="0,12"/><Separator Margin="0,8"/><TextBlock Text="&#x2713; Inicio&#10;&#x2713; Privacidad&#10;&#x2713; Debloat avanzado&#10;&#x2713; Gaming&#10;&#x2713; Diagnostico&#10;&#x2713; Servicios" FontFamily="Segoe UI, Segoe MDL2 Assets" FontSize="16" LineHeight="30" Foreground="#D4AF37"/><TextBlock Text="Acceso completo" HorizontalAlignment="Center" Margin="0,16,0,0"/></StackPanel></Border></Grid>
<TextBlock Text="ELEGIR SUSCRIPCION / CHOOSE PLAN" Foreground="#D4AF37" FontSize="18" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,20,0,8"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Border Grid.Column="0" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="16" Margin="8"><RadioButton GroupName="CWPlans" IsChecked="False" Foreground="#D4AF37" HorizontalAlignment="Center"><StackPanel><TextBlock Text="MENSUAL" FontWeight="Bold" FontSize="16"/><TextBlock Text="USD 4.99" FontSize="23" Margin="0,8"/></StackPanel></RadioButton></Border>
<Border Grid.Column="1" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="16" Margin="8"><RadioButton GroupName="CWPlans" IsChecked="True" Foreground="#D4AF37" HorizontalAlignment="Center"><StackPanel><TextBlock Text="ANUAL" FontWeight="Bold" FontSize="16"/><TextBlock Text="USD 39.99" FontSize="23" Margin="0,8"/></StackPanel></RadioButton></Border>
<Border Grid.Column="2" BorderBrush="#80651D" BorderThickness="1" CornerRadius="8" Padding="16" Margin="8"><RadioButton GroupName="CWPlans" IsChecked="False" Foreground="#D4AF37" HorizontalAlignment="Center"><StackPanel><TextBlock Text="LIFETIME" FontWeight="Bold" FontSize="16"/><TextBlock Text="USD 79.99" FontSize="23" Margin="0,8"/></StackPanel></RadioButton></Border></Grid>
<Button x:Name="CWCheckoutButton" Background="#D4AF37" Foreground="#151515" FontWeight="Bold" Padding="14" Margin="8,12" Content="CONTINUAR AL PAGO / CHECKOUT"/>
<TextBlock Text="Precios de ejemplo. Pagos no habilitados / Sample prices. Payments disabled." TextWrapping="Wrap" HorizontalAlignment="Center"/>
</StackPanel></ScrollViewer></TabItem>
      </TabControl>
    </Grid>

    <Grid Grid.Row="2" Margin="0,8,0,0">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
      </Grid.RowDefinitions>
      <WrapPanel x:Name="ActionBar" Grid.Row="0" Margin="0,0,0,6" Visibility="Collapsed">
        <Button x:Name="BtnSelectAll" Content="Marcar todo" Width="130" Height="30" Margin="0,0,8,0" Background="#2D2F3A" Foreground="White" BorderBrush="#D4AF37"/>
        <Button x:Name="BtnUnselectAll" Content="Desmarcar todo" Width="130" Height="30" Margin="0,0,8,0" Background="#2D2F3A" Foreground="White" BorderBrush="#D4AF37"/>
        <Button x:Name="BtnApply" Content="APLICAR SELECCION" Width="170" Height="30" Margin="0,0,8,0" Background="#8A6A12" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnUndo" Content="DESHACER SELECCION" Width="170" Height="30" Margin="0,0,8,0" Background="#8E24AA" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnUndoAll" Content="Deshacer todo (registro)" Width="170" Height="30" Margin="0,0,8,0" Background="#5F6B7A" Foreground="White"/>
        <Button x:Name="BtnBloatAll" Content="Desinstalar TODO bloat" Width="160" Height="30" Background="#B71C1C" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnCleanTemp" Content="LIMPIAR TEMPORALES" Width="170" Height="30" Margin="8,0,0,0" Background="#6F5410" Foreground="White" FontWeight="Bold"/>
      </WrapPanel>
      <TextBox x:Name="LogBox" Grid.Row="1" Background="#12131A" Foreground="#9FE8FF" FontFamily="Consolas" FontSize="12"
               IsReadOnly="True" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
    </Grid>
  </Grid>
</Window>
"@

    $reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
    $window = [Windows.Markup.XamlReader]::Load($reader)
    Set-CWStartupStage 50 'Ventana base preparada...' 'Base window ready...'
    if (Test-Path -LiteralPath $script:IconPath) {
        try {
            $window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([Uri]$script:IconPath)
        } catch { Write-Log "No se pudo cargar el icono: $($_.Exception.Message)" 'Yellow' }
    }
    if (Test-Path -LiteralPath $script:LogoPath) {
        try {
            $logoControl = $window.FindName('LogoImage')
            $bitmap = New-Object System.Windows.Media.Imaging.BitmapImage
            $bitmap.BeginInit(); $bitmap.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bitmap.UriSource = [Uri]$script:LogoPath; $bitmap.EndInit()
            $logoControl.Source = $bitmap
        } catch { Write-Log "No se pudo cargar el logo: $($_.Exception.Message)" 'Yellow' }
    }
    foreach ($name in @('CpuName','CpuLoad','CpuLoadBar','RamInfo','RamInfoBar','GpuName','GpuTemp','CpuTemp','CpuSensorStatus','Motherboard','WindowsInfo','TempChart','TemperatureList')) {
        $script:DashboardControls[$name] = $window.FindName($name)
    }

    $script:TemperatureResizeList = $window.FindName('TemperatureList')
    $window.FindName('TemperatureResize').Add_DragDelta({
        param($sender,$e)
        $list = $script:TemperatureResizeList
        $list.Height = [Math]::Max($list.MinHeight, [Math]::Min($list.MaxHeight, $list.Height + $e.VerticalChange))
    })
    $script:LogBox = $window.FindName('LogBox')
    $script:MainWindow = $window
    $script:ActionBar = $window.FindName('ActionBar')
    $script:MainTabsControl = $window.FindName('MainTabs')
    $window.FindName('CWCheckoutButton').Add_Click({
        $d = New-Object Windows.Window
        $d.Title = 'CW TECH - Checkout'
        $d.Width = 480
        $d.SizeToContent = 'Height'
        $d.WindowStartupLocation = 'CenterOwner'
        $d.Owner = $script:MainWindow
        $d.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#1C1C1C')
        $p = New-Object Windows.Controls.StackPanel
        $p.Margin = '24'
        $h = New-Object Windows.Controls.TextBlock
        $h.Text = 'FINALIZAR COMPRA / CHECKOUT'
        $h.FontSize = 22
        $h.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
        $h.HorizontalAlignment = 'Center'
        [void]$p.Children.Add($h)
        foreach ($method in @('Mercado Pago','PayPal','Tarjeta de credito o debito / Card')) {
            $radio = New-Object Windows.Controls.RadioButton
            $radio.GroupName = 'CWPaymentMethod'
            $radio.Content = $method
            $radio.Foreground = [Windows.Media.Brushes]::White
            $radio.FontSize = 16
            $radio.Margin = '0,16,0,8'
            [void]$p.Children.Add($radio)
        }
        $notice = New-Object Windows.Controls.TextBlock
        $notice.Text = 'Vista previa: pagos no habilitados. / Preview: payments disabled.'
        $notice.Foreground = $h.Foreground
        $notice.TextWrapping = 'Wrap'
        $notice.Margin = '0,16,0,12'
        [void]$p.Children.Add($notice)
        $back = New-Object Windows.Controls.Button
        $back.Content = 'Volver / Back'
        $back.Padding = '10'
        $back.Background = $h.Foreground
        $back.Add_Click({ param($sender,$eventArgs) [Windows.Window]::GetWindow($sender).Close() })
        [void]$p.Children.Add($back)
        $d.Content = $p
        [void]$d.ShowDialog()
    })

    if ($script:CWVerifiedPlan -ne 'PRO') {
        foreach ($index in @(1,3,4,5)) {
            $lockedTab = $script:MainTabsControl.Items[$index]
            $lockedTab.ToolTip = 'PRO'
            $lockedTab.Content.IsEnabled = $false
        }
        $script:MainTabsControl.Add_SelectionChanged({
            param($sender,$e)
            if ($e.Source -ne $sender -or $sender.SelectedIndex -notin @(1,3,4,5)) { return }
            $sender.SelectedIndex = 0
            $en = $script:Language -eq 'en'
            $dialog = New-Object Windows.Window
            $dialog.Owner = $script:MainWindow
            $dialog.Title = 'CW TECH | PRO'
            $dialog.Width = 520
            $dialog.SizeToContent = 'Height'
            $dialog.WindowStartupLocation = 'CenterOwner'
            $dialog.ResizeMode = 'NoResize'
            $dialog.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#171717')
            $panel = New-Object Windows.Controls.StackPanel
            $panel.Margin = '24'
            $heading = New-Object Windows.Controls.TextBlock
            $heading.Text = if ($en) { 'PRO EXCLUSIVE FEATURE' } else { 'FUNCION EXCLUSIVA PRO' }
            $heading.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
            $heading.FontSize = 22
            $heading.TextAlignment = 'Center'
            $heading.FontWeight = 'Bold'
            $heading.TextWrapping = 'Wrap'
            $lockIcon = New-Object Windows.Controls.TextBlock
            $lockIcon.FontFamily = 'Segoe MDL2 Assets'
            $lockIcon.Text = [string][char]0xE72E
            $lockIcon.Foreground = $heading.Foreground
            $lockIcon.FontSize = 28
            $lockIcon.HorizontalAlignment = 'Center'
            $lockIcon.Margin = '0,0,0,12'
            [void]$panel.Children.Add($lockIcon)
            [void]$panel.Children.Add($heading)
            $message = New-Object Windows.Controls.TextBlock
            $message.Text = if ($en) { 'Debloat, Gaming, Diagnostics and Services require a PRO license.' } else { 'Debloat, Gaming, Diagnostico y Servicios requieren una licencia PRO.' }
            $message.Foreground = [Windows.Media.Brushes]::White
            $message.TextWrapping = 'Wrap'
            $message.Margin = '0,16,0,16'
            $message.TextAlignment = 'Center'
            [void]$panel.Children.Add($message)
            $benefits = if ($en) { @('Advanced Debloat','Gaming optimization','System diagnostics','Service management') } else { @('Debloat avanzado','Optimizacion Gaming','Diagnostico del sistema','Gestion de servicios') }
            foreach ($benefit in $benefits) {
                $line = New-Object Windows.Controls.TextBlock
                $line.Text = ([string][char]0x2713) + '  ' + $benefit
                $line.Foreground = $heading.Foreground
                $line.Margin = '0,5,0,5'
                [void]$panel.Children.Add($line)
            }
            $close = New-Object Windows.Controls.Button
            $close.Content = if ($en) { 'Back' } else { 'Volver' }
            $close.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
            $close.Foreground = [Windows.Media.Brushes]::Black
            $close.Padding = '12'
            $close.Add_Click({ param($sender,$eventArgs) [Windows.Window]::GetWindow($sender).Close() })
            $plans = New-Object Windows.Controls.Button
            $plans.Content = if ($en) { 'View PRO plans' } else { 'Ver planes PRO' }
            $plans.Background = $heading.Foreground
            $plans.Foreground = [Windows.Media.Brushes]::Black
            $plans.Padding = '12'
            $plans.Margin = '0,12,0,8'
            $plans.Add_Click({
                param($sender,$eventArgs)
                [Windows.Window]::GetWindow($sender).Close()
                $script:MainTabsControl.SelectedItem = $script:MainWindow.FindName('CWSubscriptionTab')
            })
            [void]$panel.Children.Add($plans)
            [void]$panel.Children.Add($close)
            $dialog.Content = $panel
            [void]$dialog.ShowDialog()
        })
    }
    $script:MainTabsControl.Add_SelectionChanged({
        param($sender,$e)
        if ($e.Source -ne $sender) { return }
        $script:ActionBar.Visibility = 'Collapsed'
    })
    $script:ActionBar.Visibility = 'Collapsed'
    $script:Language = Resolve-CWLanguage
    $script:DiagControls = @(0..2 | ForEach-Object { $window.FindName("Diag$_") })
    function script:Get-CWDisplayModes {
        if (-not ('CWDisplayMode' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CWDisplayMode {
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplaySettings(string device, int mode, IntPtr data);
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
 struct DISPLAY_DEVICE {
  public int cb;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string DeviceName;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceString;
  public int StateFlags;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceID;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceKey;
 }
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplayDevices(string device, uint index, ref DISPLAY_DEVICE info, uint flags);
 public static string MonitorId(string device) {
  for(uint i=0;i<32;i++) {
   DISPLAY_DEVICE d=new DISPLAY_DEVICE(); d.cb=Marshal.SizeOf(typeof(DISPLAY_DEVICE));
   if(!EnumDisplayDevices(device,i,ref d,1)) break;
   if((d.StateFlags & 1)!=0) return d.DeviceID;
  }
  return null;
 }
 public static int[] Current(string device) {
  IntPtr p=Marshal.AllocHGlobal(220);
  try {
   for(int i=0;i<220;i++) Marshal.WriteByte(p,i,0);
   Marshal.WriteInt16(p,68,220);
   if(!EnumDisplaySettings(device,-1,p)) return null;
   return new int[]{Marshal.ReadInt32(p,172),Marshal.ReadInt32(p,176),Marshal.ReadInt32(p,184)};
  } finally { Marshal.FreeHGlobal(p); }
 }
}
'@
        }
        Add-Type -AssemblyName System.Windows.Forms
        $monitorIds = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue | Where-Object Active)
        foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
            $name = $screen.DeviceName
            $mode = $null
            try {
                $id = [CWDisplayMode]::MonitorId($screen.DeviceName)
                if ($id) {
                    $parts = $id -split '#'
                    if ($parts.Count -ge 3) {
                        $instance = 'DISPLAY\' + $parts[1] + '\' + $parts[2]
                        $matched = @($monitorIds | Where-Object { ($_.InstanceName -replace '_\d+$','') -eq $instance })
                        if ($matched.Count -eq 1) {
                            $friendly = -join @($matched[0].UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
                            if ($friendly) { $name = $friendly }
                        }
                    }
                }
            } catch {}
            try { $mode = [CWDisplayMode]::Current($screen.DeviceName) } catch {}
            if ($mode -and $mode[2] -gt 1) { "$($name): $($mode[0])x$($mode[1]) | $($mode[2]) Hz" }
            else { "$($name): $($screen.Bounds.Width)x$($screen.Bounds.Height) | N/D" }
        }
    }
    function script:Get-CWHagsStatus {
        try {
            if (-not ('CWHagsNative' -as [type])) {
                Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CWHagsNative {
 [StructLayout(LayoutKind.Sequential)]
 struct Luid { public uint Low; public int High; }
 [StructLayout(LayoutKind.Sequential)]
 struct Adapter { public uint Handle; public Luid Id; public uint Sources; public uint Precise; }
 [StructLayout(LayoutKind.Sequential)]
 struct EnumArgs { public uint Count; public IntPtr Adapters; }
 [StructLayout(LayoutKind.Sequential)]
 struct Query { public uint Handle; public uint Type; public IntPtr Data; public uint Size; }
 [DllImport("gdi32.dll")] static extern int D3DKMTEnumAdapters2(ref EnumArgs args);
 [DllImport("gdi32.dll")] static extern int D3DKMTQueryAdapterInfo(ref Query args);
 [DllImport("gdi32.dll")] static extern int D3DKMTCloseAdapter(ref uint handle);
 public static string Read() {
  EnumArgs e = new EnumArgs();
  D3DKMTEnumAdapters2(ref e);
  if(e.Count==0 || e.Count>256) return "Unknown";
  int stride=Marshal.SizeOf(typeof(Adapter)); uint capacity=e.Count;
  e.Adapters=Marshal.AllocHGlobal(stride*(int)capacity);
  IntPtr data=IntPtr.Zero;
  try {
   data=Marshal.AllocHGlobal(4);
   if(D3DKMTEnumAdapters2(ref e)!=0 || e.Count>capacity) return "Unknown";
   bool enabled=false,supported=false,failed=false,seen=false;
   for(int i=0;i<(int)e.Count;i++) {
    Adapter a=(Adapter)Marshal.PtrToStructure(IntPtr.Add(e.Adapters,i*stride),typeof(Adapter));
    try {
     Marshal.WriteInt32(data,0);
     Query q=new Query {Handle=a.Handle,Type=70,Data=data,Size=4};
     if(D3DKMTQueryAdapterInfo(ref q)!=0) {failed=true;continue;}
     seen=true; int flags=Marshal.ReadInt32(data);
     enabled |= (flags&2)!=0; supported |= (flags&1)!=0;
    } finally {D3DKMTCloseAdapter(ref a.Handle);}
   }
   if(enabled) return "Enabled";
   if(failed || !seen) return "Unknown";
   return supported ? "Disabled" : "Unsupported";
  } finally {if(data!=IntPtr.Zero) Marshal.FreeHGlobal(data); Marshal.FreeHGlobal(e.Adapters);}
 }
}
'@ -ErrorAction Stop
            }
            return [CWHagsNative]::Read()
        } catch { return 'Unknown' }
    }
    $script:CWOptimized = $true
    $script:CWStaticDiag = $null
    $script:CWDiagWorkerCode = '    function script:Get-CWDisplayModes {
        if (-not (''CWDisplayMode'' -as [type])) {
            Add-Type -TypeDefinition @''
using System;
using System.Runtime.InteropServices;
public static class CWDisplayMode {
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplaySettings(string device, int mode, IntPtr data);
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
 struct DISPLAY_DEVICE {
  public int cb;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string DeviceName;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceString;
  public int StateFlags;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceID;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceKey;
 }
 [DllImport("user32.dll", CharSet=CharSet.Unicode)]
 static extern bool EnumDisplayDevices(string device, uint index, ref DISPLAY_DEVICE info, uint flags);
 public static string MonitorId(string device) {
  for(uint i=0;i<32;i++) {
   DISPLAY_DEVICE d=new DISPLAY_DEVICE(); d.cb=Marshal.SizeOf(typeof(DISPLAY_DEVICE));
   if(!EnumDisplayDevices(device,i,ref d,1)) break;
   if((d.StateFlags & 1)!=0) return d.DeviceID;
  }
  return null;
 }
 public static int[] Current(string device) {
  IntPtr p=Marshal.AllocHGlobal(220);
  try {
   for(int i=0;i<220;i++) Marshal.WriteByte(p,i,0);
   Marshal.WriteInt16(p,68,220);
   if(!EnumDisplaySettings(device,-1,p)) return null;
   return new int[]{Marshal.ReadInt32(p,172),Marshal.ReadInt32(p,176),Marshal.ReadInt32(p,184)};
  } finally { Marshal.FreeHGlobal(p); }
 }
}
''@
        }
        Add-Type -AssemblyName System.Windows.Forms
        $monitorIds = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue | Where-Object Active)
        foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
            $name = $screen.DeviceName
            $mode = $null
            try {
                $id = [CWDisplayMode]::MonitorId($screen.DeviceName)
                if ($id) {
                    $parts = $id -split ''#''
                    if ($parts.Count -ge 3) {
                        $instance = ''DISPLAY\'' + $parts[1] + ''\'' + $parts[2]
                        $matched = @($monitorIds | Where-Object { ($_.InstanceName -replace ''_\d+$'','''') -eq $instance })
                        if ($matched.Count -eq 1) {
                            $friendly = -join @($matched[0].UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
                            if ($friendly) { $name = $friendly }
                        }
                    }
                }
            } catch {}
            try { $mode = [CWDisplayMode]::Current($screen.DeviceName) } catch {}
            if ($mode -and $mode[2] -gt 1) { "$($name): $($mode[0])x$($mode[1]) | $($mode[2]) Hz" }
            else { "$($name): $($screen.Bounds.Width)x$($screen.Bounds.Height) | N/D" }
        }
    }
    function script:Get-CWHagsStatus {
        try {
            if (-not (''CWHagsNative'' -as [type])) {
                Add-Type -TypeDefinition @''
using System;
using System.Runtime.InteropServices;
public static class CWHagsNative {
 [StructLayout(LayoutKind.Sequential)]
 struct Luid { public uint Low; public int High; }
 [StructLayout(LayoutKind.Sequential)]
 struct Adapter { public uint Handle; public Luid Id; public uint Sources; public uint Precise; }
 [StructLayout(LayoutKind.Sequential)]
 struct EnumArgs { public uint Count; public IntPtr Adapters; }
 [StructLayout(LayoutKind.Sequential)]
 struct Query { public uint Handle; public uint Type; public IntPtr Data; public uint Size; }
 [DllImport("gdi32.dll")] static extern int D3DKMTEnumAdapters2(ref EnumArgs args);
 [DllImport("gdi32.dll")] static extern int D3DKMTQueryAdapterInfo(ref Query args);
 [DllImport("gdi32.dll")] static extern int D3DKMTCloseAdapter(ref uint handle);
 public static string Read() {
  EnumArgs e = new EnumArgs();
  D3DKMTEnumAdapters2(ref e);
  if(e.Count==0 || e.Count>256) return "Unknown";
  int stride=Marshal.SizeOf(typeof(Adapter)); uint capacity=e.Count;
  e.Adapters=Marshal.AllocHGlobal(stride*(int)capacity);
  IntPtr data=IntPtr.Zero;
  try {
   data=Marshal.AllocHGlobal(4);
   if(D3DKMTEnumAdapters2(ref e)!=0 || e.Count>capacity) return "Unknown";
   bool enabled=false,supported=false,failed=false,seen=false;
   for(int i=0;i<(int)e.Count;i++) {
    Adapter a=(Adapter)Marshal.PtrToStructure(IntPtr.Add(e.Adapters,i*stride),typeof(Adapter));
    try {
     Marshal.WriteInt32(data,0);
     Query q=new Query {Handle=a.Handle,Type=70,Data=data,Size=4};
     if(D3DKMTQueryAdapterInfo(ref q)!=0) {failed=true;continue;}
     seen=true; int flags=Marshal.ReadInt32(data);
     enabled |= (flags&2)!=0; supported |= (flags&1)!=0;
    } finally {D3DKMTCloseAdapter(ref a.Handle);}
   }
   if(enabled) return "Enabled";
   if(failed || !seen) return "Unknown";
   return supported ? "Disabled" : "Unsupported";
  } finally {if(data!=IntPtr.Zero) Marshal.FreeHGlobal(data); Marshal.FreeHGlobal(e.Adapters);}
 }
}
''@ -ErrorAction Stop
            }
            return [CWHagsNative]::Read()
        } catch { return ''Unknown'' }
    }
    function Get-CWDiagnosticData {
        $data = @('''','''','''')
        $unknown = ''N/D''
        if ($script:CWOptimized -and $null -ne $script:CWStaticDiag) {
            $data[0] = $script:CWStaticDiag
        } else {
        $biosCim = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
        $bios = Get-ItemProperty ''HKLM:\HARDWARE\DESCRIPTION\System\BIOS'' -ErrorAction SilentlyContinue
        $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        $fw = 0
        try {
            if (-not (''CWFirmwareNative'' -as [type])) {
                Add-Type -TypeDefinition @''
using System.Runtime.InteropServices;
public static class CWFirmwareNative {
    [DllImport("kernel32.dll", SetLastError=true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetFirmwareType(out uint firmwareType);
}
''@ -ErrorAction Stop
            }
            [uint32]$nativeFirmware = 0
            if ([CWFirmwareNative]::GetFirmwareType([ref]$nativeFirmware)) { $fw = $nativeFirmware }
        } catch {}
        if ($fw -notin 1,2) {
            $fw = (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Control'' -ErrorAction SilentlyContinue).PEFirmwareType
        }
        $mode = switch ($fw) { 1 {''Legacy''} 2 {''UEFI''} default {''N/D''} }
        $virt = if ($null -eq $cpu.VirtualizationFirmwareEnabled) { $unknown } else { [string]$cpu.VirtualizationFirmwareEnabled }
        $data[0] = "BIOS: $(if ($biosCim.SMBIOSBIOSVersion) { $biosCim.SMBIOSBIOSVersion } elseif ($bios.BIOSVersion) { $bios.BIOSVersion } else { ''N/D'' })`nBIOS Mode: $mode`nResizable BAR: N/D (driver confirmation required)`nVirtualization firmware: $virt"
            if ($script:CWOptimized) { $script:CWStaticDiag = $data[0] }
        }
        $hags = (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'' -ErrorAction SilentlyContinue).HwSchMode
        $hs = Get-CWHagsStatus
        if ($hs -eq ''Unknown'') {
            $hs = switch ($hags) { 2 {''Unknown (configured: on)''} 1 {''Unknown (configured: off)''} default {''Unknown''} }
        }
        $gm = (Get-ItemProperty ''HKCU:\Software\Microsoft\GameBar'' -ErrorAction SilentlyContinue).AutoGameModeEnabled
        $gs = switch ($gm) { 1 {''Enabled (configured)''} 0 {''Disabled (configured)''} default {''Default / N/D''} }
        $data[1] = "Hardware-accelerated GPU scheduling: $hs`nWindows Game Mode: $gs"
        $sb = $unknown
        try { $sb = [string](Confirm-SecureBootUEFI -ErrorAction Stop) } catch {}
        $dg = Get-CimInstance -Namespace root/Microsoft/Windows/DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
        $vbs = switch ($dg.VirtualizationBasedSecurityStatus) { 0 {''Disabled''} 1 {''Enabled, not running''} 2 {''Running''} default {''N/D''} }
        $mi = if ($null -eq $dg) { $unknown } elseif ($dg.SecurityServicesRunning -contains 2) { ''Running'' } elseif ($dg.SecurityServicesConfigured -contains 2) { ''Configured, not running'' } else { ''Not running'' }
        $ts = $unknown
        try {
            $bcd = & "$env:SystemRoot\System32\bcdedit.exe" /enum ''{current}'' 2>$null
            if ($LASTEXITCODE -eq 0) { $line = $bcd | Where-Object { $_ -match ''^\s*testsigning\s+'' } | Select-Object -First 1; if ($line) { $ts = ($line -replace ''^\s*testsigning\s+'','''').Trim() } else { $ts = ''Not explicitly configured'' } }
        } catch {}
        $data[2] = "Secure Boot: $sb`nTest signing: $ts`nVirtualization-based security: $vbs`nMemory integrity: $mi"
        try {
            $gpuDevices = @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass=''Display''" -ErrorAction Stop)
            foreach ($gpuDevice in $gpuDevices) {
                $resources = @(Get-CimAssociatedInstance -InputObject $gpuDevice -Association Win32_PnPAllocatedResource -ErrorAction SilentlyContinue | Where-Object { $_.CimClass.CimClassName -eq ''Win32_DeviceMemoryAddress'' })
                $large = @($resources | Where-Object { $_.EndingAddress -ge $_.StartingAddress -and ([decimal]$_.EndingAddress - [decimal]$_.StartingAddress + 1) -gt 256MB })
                if ($large.Count) { $data[0] += "`nPCIe large memory ($($gpuDevice.Name)): Detected (ReBAR not confirmed)" }
            }
        } catch {}
        try {
            $displays = @(Get-CWDisplayModes)
            if ($displays.Count -eq 0) { $data[0] += "`nMonitor: N/D" }
            foreach ($display in $displays) { $data[0] += "`nMonitor $display" }
        } catch {
            $data[0] += "`nMonitor: N/D"
        }
        if ($data[0] -match ''Detected \(ReBAR not confirmed\)'') {
            $data[0] = $data[0].Replace(''Resizable BAR: N/D (driver confirmation required)'',''Resizable BAR: Partial (driver confirmation required)'')
        }
        $tpm = $null
        try { $tpm = Get-CimInstance -Namespace root/cimv2/Security/MicrosoftTpm -ClassName Win32_Tpm -ErrorAction Stop } catch {}
        $data[2] += "`nTPM: $(if ($tpm.SpecVersion) { ($tpm.SpecVersion -split '','')[0] } else { ''N/D'' })"
        return $data
    }

$script:CWOptimized = $false
Get-CWDiagnosticData'
    function script:Show-CWDiagFallback {
        param([string]$Message)
        for ($i=0; $i -lt 3; $i++) {
            $control = $script:DiagControls[$i]
            if (-not $control) { continue }
            if (-not $control.Text) {
                $control.Text = @((@('BIOS: N/D','BIOS Mode: N/D','Resizable BAR: N/D','Virtualization firmware: N/D','Monitor: N/D') -join [Environment]::NewLine),(@('Hardware-accelerated GPU scheduling: N/D','Windows Game Mode: N/D') -join [Environment]::NewLine),(@('Secure Boot: N/D','Test signing: N/D','Virtualization-based security: N/D','Memory integrity: N/D','TPM: N/D') -join [Environment]::NewLine))[$i]
            }
            $control.Visibility = 'Visible'
            $control.TextWrapping = 'Wrap'
            $panel = $script:MainWindow.FindName("DiagRows$i")
            if ($panel) { $panel.Visibility = 'Collapsed' }
        }
        if ($Message) { Write-Log $Message 'Yellow' }
    }
    function script:Update-CWDiagnostics {
    if ($script:CWVerifiedPlan -ne 'PRO') { return }
        if ($script:CWDiagJob) { return }
        if ($script:CWDiagLastSuccess -and ([datetime]::UtcNow - $script:CWDiagLastSuccess).TotalSeconds -lt 5) { return }
        try {
            $script:CWDiagJob = [PowerShell]::Create()
            [void]$script:CWDiagJob.AddScript($script:CWDiagWorkerCode)
            $script:CWDiagAsync = $script:CWDiagJob.BeginInvoke()
            $script:CWDiagPoll.Start()
        } catch {
            if ($script:CWDiagJob) { $script:CWDiagJob.Dispose(); $script:CWDiagJob = $null }
            Write-Log "Diagnostic refresh failed: $($_.Exception.Message)" 'Yellow'
        }
    }
    function script:Render-CWDiagnostics {
        param($data)
        for ($i=0; $i -lt 3; $i++) { $script:DiagControls[$i].Text = [string]$data[$i] }
        if ($script:Language -eq 'es') {
            $dict = [ordered]@{'Hardware-accelerated GPU scheduling'='Programacion GPU por hardware';'Windows Game Mode'='Modo Juego de Windows';'Virtualization-based security'='Seguridad basada en virtualizacion';'Memory integrity'='Integridad de memoria';'Virtualization firmware'='Virtualizacion de firmware';'BIOS Mode'='Modo BIOS';'Secure Boot'='Arranque seguro';'Test signing'='Firma de prueba';'PCIe large memory'='Memoria PCIe ampliada';'Display ' = 'Pantalla ';'Unknown (configured: on)'='No detectado (configurado: si)';'Unknown (configured: off)'='No detectado (configurado: no)';'Unknown'='No detectado';'Unsupported'='No compatible';'Partial'='Parcial';'driver confirmation required'='requiere confirmacion del controlador';'Detected (ReBAR not confirmed)'='Detectada (ReBAR no confirmado)';'Not explicitly configured'='Sin configuracion explicita';'Enabled, not running'='Activado, no ejecutandose';'Configured, not running'='Configurado, no ejecutandose';'Not running'='No ejecutandose';'Enabled (configured)'='Activado (configurado)';'Disabled (configured)'='Desactivado (configurado)';'Default / N/D'='Predeterminado / N/D';'Enabled'='Activado';'Disabled'='Desactivado';'Running'='En ejecucion';'True'='Si';'False'='No'}
            foreach ($control in $script:DiagControls) { foreach ($key in $dict.Keys) { $control.Text = $control.Text.Replace($key,$dict[$key]) } }
        }
        for ($i = 0; $i -lt 3; $i++) {
            $panel = $script:MainWindow.FindName("DiagRows$i")
            $panel.Children.Clear()
            $panel.Visibility = 'Visible'
            foreach ($line in ($script:DiagControls[$i].Text -split '`n|\r?\n')) {
                $parts = $line -split ': ',2
                if ($parts.Count -ne 2) { continue }
                $row = New-Object Windows.Controls.DockPanel
                $row.Margin = '0,5,0,5'
                $value = New-Object Windows.Controls.TextBlock
                $value.Text = $parts[1]
                $value.FontWeight = 'SemiBold'
                $value.Foreground = if ($parts[0] -like 'Monitor *' -and $parts[1] -match ' Hz$') { [Windows.Media.Brushes]::Goldenrod } elseif ($parts[1] -match 'N/D|Unknown|No detectado|Partial|Parcial|Default|not running|not explicitly|Predeterminado|no ejecutandose|Sin configuracion') { [Windows.Media.Brushes]::Goldenrod } elseif ($parts[1] -match '^(Enabled|Running|True|Activado|En ejecucion|Si)$') { [Windows.Media.Brushes]::SeaGreen } elseif ($parts[1] -match '^(Disabled|Desactivado)$') { [Windows.Media.Brushes]::IndianRed } else { [Windows.Media.Brushes]::Gray }
                [Windows.Controls.DockPanel]::SetDock($value,'Right')
                [void]$row.Children.Add($value)
                $label = New-Object Windows.Controls.TextBlock
                $label.Text = $parts[0]
                $label.TextWrapping = 'Wrap'
                $label.SetBinding([Windows.Controls.TextBlock]::ForegroundProperty,(New-Object Windows.Data.Binding -Property @{Source=$script:DiagControls[$i];Path='Foreground'})) | Out-Null
                [void]$row.Children.Add($label)
                $row.Margin = '8,5,8,5'
                $frame = New-Object Windows.Controls.Border
                $frame.Background = [Windows.Media.Brushes]::Transparent
                $frame.BorderBrush = [Windows.Media.Brushes]::Transparent
                $frame.BorderThickness = '1'
                $frame.CornerRadius = '4'
                $layout = New-Object Windows.Controls.Grid
                [void]$layout.Children.Add($row)
                $led = New-Object Windows.Controls.Border
                $led.Width = 3
                $led.HorizontalAlignment = 'Left'
                $led.Margin = '1,4,0,4'
                $led.CornerRadius = '2'
                $led.Background = [Windows.Media.Brushes]::Gold
                $led.Visibility = 'Collapsed'
                $led.IsHitTestVisible = $false
                [void]$layout.Children.Add($led)
                $frame.Child = $layout
                $frame.Tag = $led
                $frame.Add_MouseEnter({
                    param($sender,$eventArgs)
                    $sender.Background = if ($script:IsDarkTheme) { [Windows.Media.BrushConverter]::new().ConvertFromString('#39301C') } else { [Windows.Media.BrushConverter]::new().ConvertFromString('#FFF3D1') }
                    $sender.BorderBrush = [Windows.Media.Brushes]::Goldenrod
                    $sender.Tag.Visibility = 'Visible'
                    $glow = New-Object Windows.Media.Effects.DropShadowEffect
                    $glow.Color = [Windows.Media.Colors]::Gold
                    $glow.BlurRadius = 7
                    $glow.ShadowDepth = 0
                    $glow.Opacity = 0.65
                    $sender.Tag.Effect = $glow
                })
                $frame.Add_MouseLeave({
                    param($sender,$eventArgs)
                    $sender.Background = [Windows.Media.Brushes]::Transparent
                    $sender.BorderBrush = [Windows.Media.Brushes]::Transparent
                    $sender.Tag.Visibility = 'Collapsed'
                    $sender.Tag.Effect = $null
                })
                [void]$panel.Children.Add($frame)
                $sep = New-Object Windows.Controls.Separator
                $sep.Opacity = 0.3
                [void]$panel.Children.Add($sep)
            }
            if ($panel.Children.Count -gt 0) { $script:DiagControls[$i].Visibility = 'Collapsed' }
        }

    }
    $script:DiagAutoCombo = $window.FindName('DiagAutoInterval')
    $script:DiagAutoCountdown = $window.FindName('DiagAutoCountdown')
    $script:DiagAutoDot = $window.FindName('DiagAutoDot')
    $script:DiagAutoProgress = $window.FindName('DiagAutoProgress')
    $script:CWDiagPoll = New-Object System.Windows.Threading.DispatcherTimer
    $script:CWDiagPoll.Interval = [TimeSpan]::FromMilliseconds(200)
    $script:CWDiagPoll.Add_Tick({
        if ($script:CWDiagJob -and $script:CWDiagAsync.IsCompleted) {
            $script:CWDiagPoll.Stop()
            try {
                $result = @($script:CWDiagJob.EndInvoke($script:CWDiagAsync))
                $groups = @($result | Where-Object { ([string]$_) -match ':' })
                if ($groups.Count -ge 3) {
                    $script:CWDiagCachedGroups = @($groups | Select-Object -Last 3 | ForEach-Object { [string]$_ })
                    Render-CWDiagnostics $script:CWDiagCachedGroups
                    $script:CWDiagLastSuccess = [datetime]::UtcNow
                    $script:DiagAutoFlashUntil = [datetime]::UtcNow.AddSeconds(1)
                } else {
                    $details = ($script:CWDiagJob.Streams.Error | ForEach-Object { $_.ToString() }) -join '; '
                    Write-Log ("Diagnostic worker returned " + $groups.Count + " groups: " + $details) 'Yellow'
                    if (-not $script:CWDiagCachedGroups) {
                        Render-CWDiagnostics @("BIOS: N/D`nBIOS Mode: N/D`nResizable BAR: N/D`nVirtualization firmware: N/D`nMonitor: N/D","Hardware-accelerated GPU scheduling: N/D`nWindows Game Mode: N/D","Secure Boot: N/D`nTest signing: N/D`nVirtualization-based security: N/D`nMemory integrity: N/D`nTPM: N/D")
                    }
                }
            } catch { if (-not $script:CWDiagCachedGroups) { Show-CWDiagFallback ("Diagnostic refresh failed: " + $_.Exception.Message) } else { Write-Log ('Diagnostic refresh failed: ' + $_.Exception.Message) 'Yellow' } }
            finally { $script:CWDiagJob.Dispose(); $script:CWDiagJob = $null; Sync-CWDiagAutoTimer }
        }
    })
    $window.Add_Closed({ $script:CWDiagPoll.Stop(); if ($script:CWDiagJob) { $script:CWDiagJob.Dispose() } })
    $script:DiagAutoTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:DiagAutoTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:CWOptimizedButton = $window.FindName('BtnOptimized')
    function script:Update-CWOptimizedButton {
        $script:CWOptimizedButton.Foreground = if ($script:CWOptimized) { [Windows.Media.Brushes]::Goldenrod } else { [Windows.Media.Brushes]::Gray }
        $script:CWOptimizedButton.ToolTip = if ($script:Language -eq 'en') {
            if ($script:CWOptimized) { 'Optimized mode: ON' } else { 'Optimized mode: OFF' }
        } else {
            if ($script:CWOptimized) { 'Modo optimizado: Activado' } else { 'Modo optimizado: Desactivado' }
        }
    }
    $script:CWOptimizedButton.Add_Click({
        $script:CWOptimized = -not $script:CWOptimized
        $script:CWStaticDiag = $null
        $script:DiagAutoTimer.Interval = if ($script:CWOptimized) { [TimeSpan]::FromSeconds(1) } else { [TimeSpan]::FromMilliseconds(250) }
        Update-CWOptimizedButton
    })
    Update-CWOptimizedButton
    $script:DiagAutoClock = New-Object System.Diagnostics.Stopwatch
    $script:DiagAutoFlashUntil = [datetime]::MinValue
    function script:Paint-CWDiagAuto {
        $seconds = [int]$script:DiagAutoCombo.SelectedItem.Tag
        $active = $seconds -gt 0 -and $script:MainTabsControl.SelectedIndex -eq 1
        $flash = [datetime]::UtcNow -lt $script:DiagAutoFlashUntil
        $color = if ($flash) { '#22A65A' } elseif ($active) { '#B89527' } else { '#888888' }
        $brush = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
        $script:DiagAutoDot.Fill = $brush
        $script:DiagAutoCountdown.Foreground = $brush
        $script:DiagAutoProgress.Foreground = $brush
        if ($active) {
            $left = [Math]::Max(0, [Math]::Ceiling($seconds - $script:DiagAutoClock.Elapsed.TotalSeconds))
            $script:DiagAutoCountdown.Text = '{0:00}:{1:00}' -f [Math]::Floor($left / 60), ($left % 60)
            $script:DiagAutoProgress.Value = [Math]::Min(100,100 * $left / $seconds)
        } else {
            $script:DiagAutoCountdown.Text = 'OFF'
            $script:DiagAutoProgress.Value = 0
        }
    }
    function script:Sync-CWDiagAutoTimer {
        $script:DiagAutoTimer.Stop()
        $script:DiagAutoClock.Restart()
        Paint-CWDiagAuto
        if ($script:MainTabsControl.SelectedIndex -eq 1 -and ([int]$script:DiagAutoCombo.SelectedItem.Tag -gt 0 -or [datetime]::UtcNow -lt $script:DiagAutoFlashUntil)) {
            $script:DiagAutoTimer.Start()
        }
    }
    function script:Invoke-CWDiagRefresh {
        $script:DiagAutoTimer.Stop()
        try {
            Update-CWDiagnostics
            $script:DiagAutoFlashUntil = [datetime]::UtcNow.AddSeconds(1)
        } catch {
            $script:DiagAutoFlashUntil = [datetime]::MinValue
        } finally { Sync-CWDiagAutoTimer }
    }
    $script:DiagAutoTimer.Add_Tick({
        if ($script:MainTabsControl.SelectedIndex -ne 1) { $script:DiagAutoTimer.Stop(); return }
        $seconds = [int]$script:DiagAutoCombo.SelectedItem.Tag
        if ($seconds -gt 0 -and $script:DiagAutoClock.Elapsed.TotalSeconds -ge $seconds) {
            Invoke-CWDiagRefresh
        } else {
            Paint-CWDiagAuto
            if ($seconds -eq 0 -and [datetime]::UtcNow -ge $script:DiagAutoFlashUntil) { $script:DiagAutoTimer.Stop() }
        }
    })
    $script:DiagAutoCombo.Add_SelectionChanged({ $script:DiagAutoFlashUntil = [datetime]::MinValue; Sync-CWDiagAutoTimer })
    $script:MainTabsControl.Add_SelectionChanged({ param($sender,$e) if ($e.Source -eq $sender) { $script:DiagAutoFlashUntil = [datetime]::MinValue; Sync-CWDiagAutoTimer } })
    $window.Add_Closed({ $script:DiagAutoTimer.Stop() })
    Show-CWDiagFallback
    $window.FindName('BtnDiagRefresh').Add_Click({ $script:CWStaticDiag = $null; $script:CWDiagLastSuccess = $null; Invoke-CWDiagRefresh })
    $window.FindName('BtnDiagCopy').Add_Click({ [System.Windows.Clipboard]::SetText(($script:DiagControls | ForEach-Object Text) -join [Environment]::NewLine) })
    $script:MainTabsControl.Add_SelectionChanged({ param($sender,$e) if ($e.Source -eq $sender -and $sender.SelectedIndex -eq 1 -and -not $script:CWDiagCachedGroups) { Update-CWDiagnostics } })
    $script:WindowsActivationStatus = $window.FindName('WindowsActivationStatus')
    $script:WindowsLicenseChannel = $window.FindName('WindowsLicenseChannel')
    $script:WindowsDisplayVersion = $window.FindName('WindowsDisplayVersion')
    $script:WindowsArchitecture = $window.FindName('WindowsArchitecture')
    function script:Update-CWActivationStatus {
        $script:WindowsActivationStatus.Foreground = [Windows.Media.Brushes]::Gray
        $script:WindowsLicenseChannel.Text = '-'
        try {
            $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
            $script:WindowsDisplayVersion.Text = [string]$cv.DisplayVersion
            $script:WindowsArchitecture.Text = if ([Environment]::Is64BitOperatingSystem) { '64 bits' } else { '32 bits' }
        } catch { }
        try {
            $products = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction Stop)
            $product = $products | Sort-Object -Property @{Expression={ $_.LicenseStatus -eq 1 }; Descending=$true} | Select-Object -First 1
            if ($null -eq $product) {
                $script:WindowsActivationStatus.Text = 'Sin licencia detectada / No license detected'
                return
            }
            $status = switch ([int]$product.LicenseStatus) {
                0 { 'No activado / Not activated' }
                1 { 'Activado / Activated' }
                2 { 'Periodo de gracia inicial / Initial grace period' }
                3 { 'Periodo de gracia adicional / Additional grace period' }
                4 { 'Periodo de gracia no genuino / Non-genuine grace period' }
                5 { 'Requiere activacion / Notification' }
                6 { 'Periodo de gracia extendido / Extended grace period' }
                default { 'Estado desconocido / Unknown status' }
            }
            $script:WindowsActivationStatus.Text = $status
            $script:WindowsActivationStatus.Foreground = if ($product.LicenseStatus -eq 1) { [Windows.Media.Brushes]::LimeGreen } else { [Windows.Media.Brushes]::OrangeRed }
            $script:WindowsLicenseChannel.Text = if ($product.Description -match 'RETAIL') { 'Retail' } elseif ($product.Description -match 'OEM') { 'OEM' } elseif ($product.Description -match 'VOLUME') { 'Volume' } else { 'Desconocida / Unknown' }
        } catch {
            $script:WindowsActivationStatus.Text = 'No se pudo consultar / Unable to query'
        }
    }
    $window.FindName('BtnRefreshActivation').Add_Click({ Update-CWActivationStatus })
    Update-CWActivationStatus
    $btnSelectAll   = $window.FindName('BtnSelectAll')
    $btnUnselectAll = $window.FindName('BtnUnselectAll')
    $btnApply       = $window.FindName('BtnApply')
    $btnUndo        = $window.FindName('BtnUndo')
    $btnUndoAll     = $window.FindName('BtnUndoAll')
    $btnBloatAll    = $window.FindName('BtnBloatAll')
    $btnCleanTemp   = $window.FindName('BtnCleanTemp')
    $script:CWDisksLiveTitle = $window.FindName('CWDisksLiveTitle')
    $script:CWDisksLiveBadge = $window.FindName('CWDisksLiveBadge')
    $script:CWDisksLiveTitle.Tag = 'CWDebloatDynamic'
    $script:CWDisksLiveBadge.Tag = 'CWDebloatDynamic'
    $script:CWDisksLiveBadge.Text = '...'
    $script:CWDisksCards = $window.FindName('CWDisksCards')
    $script:CWDisksCards.Add_SizeChanged({
        param($sender,$e)
        $columns = if ($sender.ActualWidth -ge 720) { 2 } else { 1 }
        if ($sender.Columns -ne $columns) { $sender.Columns = $columns }
    })
    Set-CWStartupStage 60 'Preparando monitoreo de discos...' 'Preparing drive monitoring...'
    $script:CWDisksStatus = $window.FindName('CWDisksStatus')
    $script:CWDisksHeading = $window.FindName('CWDisksHeading')
    $script:CWDisksHeading.Tag = 'CWDebloatDynamic'
    $script:CWDisksButton = $window.FindName('BtnCWScanDisks')
    $script:CWRefreshIcon = $window.FindName('CWRefreshIcon')
    $script:CWRefreshVector = $window.FindName('CWRefreshVector')
    $script:CWRefreshPath = $window.FindName('CWRefreshPath')
    $script:CWRefreshLabel = $window.FindName('CWRefreshLabel')
    $script:CWRefreshIcon.Tag = 'CWDebloatDynamic'
    $script:CWRefreshLabel.Tag = 'CWDebloatDynamic'
    $script:CWRefreshState = 'idle'
    $script:CWRefreshManual = $false
    $script:CWRefreshReset = New-Object Windows.Threading.DispatcherTimer
    $script:CWRefreshReset.Interval = [TimeSpan]::FromSeconds(2)
    $script:CWRefreshReset.Add_Tick({ $script:CWRefreshReset.Stop(); Set-CWRefreshVisual 'idle' })
    function script:Set-CWRefreshVisual {
        param([string]$State)
        $script:CWRefreshState = $State
        $en = $script:Language -eq 'en'
        $icon = $script:CWRefreshIcon
        $label = $script:CWRefreshLabel
        $brush = if ($State -eq 'done') { [Windows.Media.Brushes]::MediumSeaGreen } elseif ($State -eq 'error') { [Windows.Media.Brushes]::IndianRed } else { [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37') }
        $script:CWDisksButton.BorderBrush = $brush
        $icon.Foreground = $brush; $label.Foreground = $brush
        $script:CWRefreshPath.Stroke = $brush
        $script:CWRefreshPath.Data = [Windows.Media.Geometry]::Parse($(if ($State -eq 'busy') {'M 10,4 A 6,6 0 0 1 16,10 A 6,6 0 0 1 10,16 A 6,6 0 0 1 4,10'} else {'M 4,10 A 6,6 0 1 1 7,15.196 M 4,5 L 4,10 L 9,10'}))
        $icon.Visibility = if ($State -in @("done","error")) {"Visible"} else {"Collapsed"}
        $script:CWRefreshVector.Visibility = if ($State -in @("done","error")) {"Collapsed"} else {"Visible"}
        $script:CWRefreshPath.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty,$null)
        $script:CWRefreshPath.RenderTransform.Angle = 0
        switch ($State) {
            'busy' {
                $icon.Text = [string][char]0x27F2
                $label.Text = if ($en) {'REFRESHING...'} else {'ACTUALIZANDO...'}
                $animation = [Windows.Media.Animation.DoubleAnimation]::new(0,-360,[Windows.Duration]::new([TimeSpan]::FromMilliseconds(750)))
                $animation.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
                $script:CWRefreshPath.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty,$animation)
            }
            'done' { $icon.Text = [string][char]0x2713; $label.Text = if ($en) {'UPDATED'} else {'ACTUALIZADO'} }
            'error' { $icon.Text = '!'; $label.Text = if ($en) {'FAILED'} else {'ERROR'} }
            default { $icon.Text = [string][char]0x27F2; $label.Text = if ($en) {'REFRESH'} else {'ACTUALIZAR'} }
        }
    }
    $script:CWDisksButton.Add_Click({
        if (-not $script:CWRefreshAutomatic) {
            $script:CWRefreshReset.Stop()
            $script:CWRefreshManual = $true
            Set-CWRefreshVisual 'busy'
        }
        if ($script:CWDisksWorker) { return }
        if ($null -eq $script:CWDisksLastRows) { $script:CWDisksStatus.Text = if ($script:Language -eq 'en') {'Scanning...'} else {'Analizando...'} }
        $script:CWDisksWorker = [PowerShell]::Create()
        [void]$script:CWDisksWorker.AddScript({
            $physicalDisks = @()
            try { $physicalDisks = @(Get-PhysicalDisk -ErrorAction Stop) } catch {}
            if (-not $physicalDisks.Count) {
                foreach ($d in @(Get-CimInstance Win32_DiskDrive -ErrorAction Stop)) {
                    [pscustomobject]@{Name=[string]$d.Model; Media=[string]$d.MediaType; Bus=[string]$d.InterfaceType; Size=[math]::Round($d.Size/1GB,1); Health='Unknown'; Temperature=$null; Wear=$null; Hours=$null; Source='Windows CIM'}
                }
                return
            }
            foreach ($disk in $physicalDisks) {
                $smart = $null
                try { $smart = Get-StorageReliabilityCounter -PhysicalDisk $disk -ErrorAction Stop } catch {}
                if ($null -eq $smart) { try { $smart = $disk | Get-StorageReliabilityCounter -ErrorAction Stop } catch {} }
                $hours = $smart.PowerOnHours
                if ($null -eq $hours) { try { $counter = Get-CimAssociatedInstance -InputObject $disk -ResultClassName MSFT_StorageReliabilityCounter -ErrorAction Stop | Select-Object -First 1; $hours = $counter.PowerOnHours } catch {} }
                $temperature = $smart.Temperature
                $wear = $smart.Wear
                $healthStatus = [string]$disk.HealthStatus
                $source = 'Windows'
                if ([string]$disk.BusType -eq 'NVMe') {
                    try {
                        if (-not ('CWNativeNvme' -as [type])) {
                            Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class CWNativeNvme {
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
 static extern SafeFileHandle CreateFile(string path,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
 [DllImport("kernel32.dll", SetLastError=true)]
 static extern bool DeviceIoControl(SafeFileHandle h,uint code,byte[] input,uint inSize,byte[] output,uint outSize,out uint returned,IntPtr overlapped);
 static void Put(byte[] b,int o,uint v){Buffer.BlockCopy(BitConverter.GetBytes(v),0,b,o,4);}
 public static byte[] Read(int number) {
  using(var h=CreateFile(@"\\.\PhysicalDrive"+number,0,3,IntPtr.Zero,3,0,IntPtr.Zero)){
   if(h.IsInvalid)return null;
   foreach(uint property in new uint[]{50,49}){
    byte[] input=new byte[560], output=new byte[560]; uint n;
    Put(input,0,property); Put(input,8,3); Put(input,12,2); Put(input,16,2); Put(input,24,40); Put(input,28,512);
    if(!DeviceIoControl(h,0x2D1400,input,560,output,560,out n,IntPtr.Zero)||n<48)continue;
    uint offset=BitConverter.ToUInt32(output,24), len=BitConverter.ToUInt32(output,28);
    if(offset<40||offset>552||len<512||8UL+offset+512>n||8UL+offset+512>560)continue;
    byte[] log=new byte[512]; Buffer.BlockCopy(output,8+(int)offset,log,0,512); return log;
   }
   return null;
  }
 }
}
'@
                        }
                        $matchesDisk = @(Get-Disk -ErrorAction Stop | Where-Object { $_.SerialNumber -and $disk.SerialNumber -and $_.SerialNumber.Trim() -eq $disk.SerialNumber.Trim() })
                        if ($matchesDisk.Count -eq 1) {
                            $log = [CWNativeNvme]::Read([int]$matchesDisk[0].Number)
                            if ($log -and $log.Length -eq 512) {
                                $kelvin = [BitConverter]::ToUInt16($log,1)
                                if ($kelvin -gt 273 -and $kelvin -lt 403) { $temperature = $kelvin - 273; $source = 'NVMe SMART' }
                                if (-not @($log[136..143] | Where-Object {$_ -ne 0}).Count) { $hours = [BitConverter]::ToUInt64($log,128) }
                                $wear = [int]$log[5]
                            }
                        }
                    } catch {}
                }

                $tool = Get-Command smartctl.exe -CommandType Application -ErrorAction SilentlyContinue
                $exe = if ($tool) { $tool.Source } else { Join-Path $env:ProgramFiles 'smartmontools\bin\smartctl.exe' }
                if (Test-Path -LiteralPath $exe) {
                    try {
                        $physical = @(Get-Disk -ErrorAction Stop | Where-Object { $_.SerialNumber -and $disk.SerialNumber -and $_.SerialNumber.Trim() -eq $disk.SerialNumber.Trim() })
                        if ($physical.Count -eq 1) {
                            $json = (& $exe -a -j ("/dev/pd"+$physical[0].Number) 2>$null | Out-String) | ConvertFrom-Json -ErrorAction Stop
                            if ($json.serial_number -and $json.serial_number.Trim() -eq $disk.SerialNumber.Trim()) {
                                if ($null -ne $json.power_on_time.hours) { $hours = $json.power_on_time.hours; $source = 'SMART' }
                                if ($json.temperature.current -gt 0 -and $json.temperature.current -lt 130) { $temperature = $json.temperature.current; $source = 'SMART' }
                                if ($null -ne $json.nvme_smart_health_information_log.percentage_used) { $wear = $json.nvme_smart_health_information_log.percentage_used }
                                if ($json.smart_status.passed -eq $false) { $healthStatus = "Unhealthy" }
                            }
                        }
                    } catch {}
                }
                [pscustomobject]@{Name=$disk.FriendlyName; Media=$disk.MediaType; Bus=$disk.BusType; Size=[math]::Round($disk.Size/1GB,1); Health=$healthStatus; Temperature=$temperature; Wear=$wear; Hours=$hours; Source=$source}
            }
        })
        try {
            $script:CWDisksAsync = $script:CWDisksWorker.BeginInvoke()
            $script:CWDisksTimer.Start()
        } catch {
            $script:CWDisksWorker.Dispose(); $script:CWDisksWorker = $null
            $script:CWDisksStatus.Text = "SMART: $($_.Exception.Message)"
            if ($script:CWRefreshManual) {
                $script:CWRefreshManual = $false
                Set-CWRefreshVisual 'error'
                $script:CWRefreshReset.Start()
            }
        }
    })
    $script:CWDisksTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWDisksTimer.Interval = [TimeSpan]::FromMilliseconds(200)
    $script:CWDisksTimer.Add_Tick({
        if (-not $script:CWDisksAsync.IsCompleted) { return }
        $script:CWDisksTimer.Stop()
        $refreshSucceeded = $false
        try {
            $rows = @($script:CWDisksWorker.EndInvoke($script:CWDisksAsync) | Where-Object { $_.Name -and $_.PSObject.Properties['Size'] })
            if ($rows.Count -gt 0 -or $null -eq $script:CWDisksLastRows) { $script:CWDisksLastRows = $rows; $script:CWDisksReadAt = Get-Date }
            $script:CWDisksLiveBadge.Text = ([string][char]0x25CF) + " LIVE"
            $script:CWDisksLiveBadge.Foreground = [Windows.Media.Brushes]::MediumSeaGreen
            Render-CWDisks
            $refreshSucceeded = $rows.Count -gt 0
            if ($script:CWDisksWorker.HadErrors) {
                foreach ($readError in $script:CWDisksWorker.Streams.Error) { Write-Log ("SMART provider: " + $readError.ToString()) 'Yellow' }
            }
            if (-not $refreshSucceeded) { $script:CWDisksStatus.Text = if ($script:Language -eq 'en') {'No fresh drive data'} else {'Sin datos nuevos de discos'} }
        } catch { foreach ($view in $script:CWDisksViews) { $view.LiveBadge.Text = "OFF"; $view.LiveBadge.Foreground = [Windows.Media.Brushes]::IndianRed }; $script:CWDisksLiveBadge.Text = "OFF"; $script:CWDisksLiveBadge.Foreground = [Windows.Media.Brushes]::IndianRed; $script:CWDisksStatus.Text = "Error: $($_.Exception.Message)"; Write-Log ("SMART: " + $_.Exception.Message) 'Yellow' }
        finally {
            $script:CWDisksWorker.Dispose(); $script:CWDisksWorker=$null
            if ($script:CWRefreshManual) {
                $script:CWRefreshManual = $false
                Set-CWRefreshVisual $(if ($refreshSucceeded) {'done'} else {'error'})
                $script:CWRefreshReset.Start()
            }
        }
    })
    function script:Render-CWDisks {
        param([string]$DiskLanguage = $script:Language)
        $en = $DiskLanguage -eq 'en'
        $script:CWDisksLiveTitle.Text = $(if ($en) {'  REAL-TIME MONITORING'} else {'  MONITOREO EN TIEMPO REAL'})
        $script:CWDisksTab.Header = if ($en) {'Drives'} else {'Discos'}
        $script:CWDisksHeading.Text = if ($en) {'DRIVES'} else {'DISCOS'}
        if ($null -eq $script:CWDisksLastRows) {
            $script:CWDisksStatus.Text = if ($en) {'Scanning...'} else {'Analizando...'}
            return
        }
        $rows = @($script:CWDisksLastRows)
        if ($rows.Count -eq 0) {
            $script:CWDisksCards.Children.Clear()
            $script:CWDisksViews = @()
            $script:CWDisksSignature = $null
            $script:CWDisksStatus.Text = if ($en) {'No drives detected. Click Refresh to retry.'} else {'No se detectaron discos. Pulsa Actualizar para reintentar.'}
            return
        }
        $signature = ($rows | ForEach-Object { "$($_.Name)|$($_.Bus)|$($_.Size)" }) -join ';'
        if ($script:CWDisksSignature -ne $signature -or $script:CWDisksViews.Count -ne $rows.Count) {
            $script:CWDisksCards.Children.Clear()
            $script:CWDisksViews = @()
            $script:CWDisksSignature = $signature
        }
        $index = 0
            foreach ($disk in $rows) {
                if ($index -lt $script:CWDisksViews.Count) {
                    $view = $script:CWDisksViews[$index]
                } else { $view = $null }
                $temp = if ($null -ne $disk.Temperature -and $disk.Temperature -gt 0 -and $disk.Temperature -lt 130) {"$($disk.Temperature) $([char]0x00B0)C"} else {'N/D'}
                $hasWear = $null -ne $disk.Wear -and $disk.Wear -ge 0 -and $disk.Wear -le 255
                $life = if ($hasWear) { [math]::Max(0,100-[double]$disk.Wear) } else { 0 }
                $wear = if ($hasWear) {"$($disk.Wear)%"} else {'N/D'}
                $hours = if ($null -ne $disk.Hours -and $disk.Hours -ge 0 -and $disk.Hours -lt 4294967295) {"$($disk.Hours) h"} else {'N/D'}
                $state = if ($disk.Health -eq 'Unhealthy' -or ($hasWear -and $disk.Wear -ge 100)) {'bad'} elseif ($disk.Health -eq 'Warning' -or ($hasWear -and $disk.Wear -ge 80)) {'warning'} elseif ($disk.Health -eq 'Healthy') {'good'} else {'unknown'}
                $color = switch ($state) { 'good' {'#45CF83'} 'warning' {'#E5C04B'} 'bad' {'#F06464'} default {'#999999'} }
                $health = switch ($state) { 'good' {if ($en) {'Good health'} else {'Estado bueno'}} 'warning' {if ($en) {'Caution'} else {'Estado de alerta'}} 'bad' {if ($en) {'Bad health'} else {'Estado malo'}} default {if ($en) {'Unknown health'} else {'Estado desconocido'}} }
                $brush = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
                if (-not $view) {
                    $card = New-Object Windows.Controls.Border
                    $card.CornerRadius = [Windows.CornerRadius]::new(7)
                    $card.BorderThickness = [Windows.Thickness]::new(1)
                    $card.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString('#353535')
                    $card.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#191919')
                    $card.Padding = [Windows.Thickness]::new(14)
                    $card.Margin = [Windows.Thickness]::new(0,0,10,10)
                    $stack = New-Object Windows.Controls.StackPanel
                    $parts = @{}
                    foreach ($key in @('Title','Temp','Health','Life','Meta','Stamp','LiveTitle','LiveBadge')) {
                        $t = New-Object Windows.Controls.TextBlock
                        $t.FontFamily = 'Segoe UI'
                        $t.Tag = 'CWDebloatDynamic'
                        $t.TextWrapping = 'Wrap'
                        $t.FontSize = 12
                        $t.Foreground = [Windows.Media.Brushes]::LightGray
                        $t.Margin = [Windows.Thickness]::new(0,0,0,5)
                        $parts[$key] = $t
                    }
                    $parts.Title.FontWeight = 'SemiBold'
                    $parts.Title.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
                    $parts.Temp.FontSize = 24
                    $parts.Temp.Foreground = [Windows.Media.Brushes]::WhiteSmoke
                    foreach ($key in @('Title','Temp','Health','Life')) { [void]$stack.Children.Add($parts[$key]) }
                    $bar = New-Object Windows.Controls.ProgressBar
                    $bar.Minimum=0; $bar.Maximum=100; $bar.Height=5
                    $bar.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#303030')
                    [void]$stack.Children.Add($bar)
                    $details = New-Object Windows.Controls.Expander
                    $details.Foreground = [Windows.Media.Brushes]::LightGray
                    $details.Margin = [Windows.Thickness]::new(0,8,0,0)
                    $detailStack = New-Object Windows.Controls.StackPanel
                    [void]$detailStack.Children.Add($parts.Meta)
                    [void]$detailStack.Children.Add($parts.Stamp)
                    $details.Content = $detailStack
                    [void]$stack.Children.Add($details)
                    $card.Child = $stack
                    [void]$script:CWDisksCards.Children.Add($card)
                    $view = @{Title=$parts.Title; Temp=$parts.Temp; Health=$parts.Health; Life=$parts.Life; Meta=$parts.Meta; Stamp=$parts.Stamp; LiveTitle=$parts.LiveTitle; LiveBadge=$parts.LiveBadge; Bar=$bar; Details=$details}
                    $script:CWDisksViews += $view
                }
                $view.Title.Text = ([string][char]0x25A3) + " " + $disk.Name
                $view.Temp.Text = $temp
                $view.Health.Text = ([string][char]0x25CF) + " " + $health
                $view.Health.Foreground = $brush
                $view.Life.Text = $(if ($en) {'Remaining life: '} else {'Vida ' + [char]0x00FA + 'til: '}) + $(if ($hasWear) {"$life%"} else {'N/D'})
                $view.Life.Foreground = $brush
                $view.Bar.Value = $life
                $view.Bar.Foreground = $brush
                $view.Bar.Visibility = if ($hasWear) {'Visible'} else {'Collapsed'}
                $view.Details.Header = if ($en) {'SMART details'} else {'Detalles SMART'}
                $view.Meta.Text = "$($disk.Media) / $($disk.Bus) | $($disk.Size) GB | $($disk.Source)" + [Environment]::NewLine + $(if ($en) {"Power-on hours: $hours | Wear: $wear"} else {"Horas: $hours | Desgaste: $wear"})
                $view.Stamp.Text = $script:CWDisksReadAt.ToString('HH:mm:ss')
                $index++
            }
            $script:CWDisksStatus.Tag = "CWDebloatDynamic"
            $script:CWDisksStatus.Foreground = [Windows.Media.Brushes]::SeaGreen
            $script:CWDisksStatus.Text = $(if ($en) {"Automatic refresh"} else {("Actualizaci" + [char]0x00F3 + "n autom" + [char]0x00E1 + "tica")}) + " | $($rows.Count) SSD / HDD | SMART LIVE | " + $script:CWDisksReadAt.ToString("HH:mm:ss")
    }
    $script:CWDisksTab = $window.FindName('CWDisksTab')
    $script:CWDisksViews = @()
    $script:CWDisksSignature = $null
    $script:CWDisksLastRows = $null
    try {
        $inventory = @(Get-CimInstance -ClassName Win32_DiskDrive -OperationTimeoutSec 5 -ErrorAction Stop | ForEach-Object {
            [pscustomobject]@{Name=[string]$_.Model; Media=[string]$_.MediaType; Bus=[string]$_.InterfaceType; Size=[math]::Round($_.Size/1GB,1); Health='Unknown'; Temperature=$null; Wear=$null; Hours=$null; Source='Windows CIM'}
        })
        if ($inventory.Count) {
            $script:CWDisksLastRows = $inventory
            $script:CWDisksReadAt = Get-Date
        }
    } catch { Write-Warning ('Disk inventory: ' + $_.Exception.Message) }
    $script:CWDisksButton.Tag='CWDebloatDynamic'
    $script:CWDisksStatus.Tag='CWDebloatDynamic'
    $script:CWDisksTab.Tag=[string][char]0xE7F1
    $script:CWDisksAuto = New-Object Windows.Threading.DispatcherTimer
    $script:CWDisksAuto.Interval = [TimeSpan]::FromSeconds(3)
    $script:CWDisksAuto.Add_Tick({
        $active = $script:CWDisksTab.IsSelected -and $script:MainWindow.WindowState -ne 'Minimized'
        $script:CWDisksAuto.Interval = if ($active) { [TimeSpan]::FromSeconds(3) } else { [TimeSpan]::FromSeconds(10) }
        if ($active -and -not $script:CWDisksWorker) {
            $script:CWRefreshAutomatic = $true; try { $script:CWDisksButton.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) } finally { $script:CWRefreshAutomatic = $false }
        }
    })
    $script:CWDisksAuto.Start()
    $script:MainTabsControl.Add_SelectionChanged({
        param($sender,$e)
        if ($script:CWDisksTab.IsSelected -and -not $script:CWDisksWorker) {
            $script:CWRefreshAutomatic = $true; try { $script:CWDisksButton.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) } finally { $script:CWRefreshAutomatic = $false }
        }
    })
    try { Render-CWDisks } catch { $script:CWDisksStatus.Text = 'SMART UI: ' + $_.Exception.Message; Write-Warning $script:CWDisksStatus.Text }
    $window.Add_Loaded({
        if (-not $script:CWDisksWorker) {
            $script:CWRefreshAutomatic = $true; try { $script:CWDisksButton.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) } finally { $script:CWRefreshAutomatic = $false }
        }
    })
    $copySystemInfo = $window.FindName('BtnCopySystemInfo')
    Set-CWStartupStage 68 'Configurando herramientas...' 'Configuring tools...'
    $copySystemInfo.Add_Click({
        try {
            $lines = New-Object 'System.Collections.Generic.List[string]'
            $lines.Add('CW-WinOptimizer | System Info')
            foreach ($cpu in @(Get-CimInstance Win32_Processor -ErrorAction Stop)) { $lines.Add("CPU: $($cpu.Name)") }
            foreach ($gpu in @(Get-CimInstance Win32_VideoController -ErrorAction Stop)) {
                $lines.Add("GPU: $($gpu.Name) | Driver: $($gpu.DriverVersion)")

            }
            try {
                $monitors = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction Stop | Where-Object Active)
                $modes = @(Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorListedSupportedSourceModes -ErrorAction SilentlyContinue)
                foreach ($monitor in $monitors) {
                    $name = -join @($monitor.UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
                    if (-not $name) { $name = 'Unknown monitor' }
                    $mode = $modes | Where-Object { $_.InstanceName -eq $monitor.InstanceName } | Select-Object -First 1
                    $rates = @($mode.MonitorSourceModes | ForEach-Object { if ($_.VerticalRefreshRateDenominator) { [math]::Round($_.VerticalRefreshRateNumerator / $_.VerticalRefreshRateDenominator, 1) } })
                    $maxRate = ($rates | Measure-Object -Maximum).Maximum
                    $lines.Add("Monitor: $name | EDID maximum refresh: $(if ($maxRate) { "$maxRate Hz" } else { 'Unavailable' })")
                }
                Add-Type -AssemblyName System.Windows.Forms
                foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
                    $role = if ($screen.Primary) { 'Primary' } else { 'Secondary' }
                    $lines.Add("Display: $($screen.DeviceName) | $role | $($screen.Bounds.Width)x$($screen.Bounds.Height)")
                }
            } catch { $lines.Add('Monitor details unavailable') }
            $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
            $total = ($ram | Measure-Object Capacity -Sum).Sum
            $speeds = ($ram | ForEach-Object { if ($_.ConfiguredClockSpeed) { $_.ConfiguredClockSpeed } else { $_.Speed } } | Sort-Object -Unique) -join ', '
            $lines.Add("RAM: $([math]::Round($total / 1GB, 1)) GB | $speeds MT/s")
            $board = Get-CimInstance Win32_BaseBoard -ErrorAction Stop | Select-Object -First 1
            $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
            $biosReg = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS' -ErrorAction SilentlyContinue
            $biosVersion = @($bios.SMBIOSBIOSVersion; $biosReg.BIOSVersion; $bios.Version) | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | Select-Object -First 1
            if (-not $biosVersion) { $biosVersion = 'Unavailable' }
            $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
            $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
            $lines.Add("Motherboard: $($board.Manufacturer) $($board.Product)")
            $lines.Add("BIOS: $biosVersion")
            $lines.Add("OS: $($os.Caption) | $($cv.DisplayVersion) | Build $($os.BuildNumber) | $($os.OSArchitecture)")
            Update-CWDiagnostics
            foreach ($diag in $script:DiagControls) { $lines.Add($diag.Text) }
            [System.Windows.Clipboard]::SetText(($lines -join [Environment]::NewLine))
            Write-Log 'System info copied / Informacion del sistema copiada.' 'Green'
        } catch { Write-Log "System info: $($_.Exception.Message)" 'Yellow' }
    })
    $btnExportReport = $window.FindName('BtnExportReport')
    $script:CWPerfMetrics = $window.FindName('CWPerfMetrics')
    $script:CWPerfStatus = $window.FindName('CWPerfStatus')
    $script:CWPerfTitle = $window.FindName('CWPerfTitle')
    $script:CWPerfModules = $window.FindName('CWPerfModules')
    function script:Update-CWPerfLanguage {
        $en = $script:Language -eq 'en'
        $script:CWPerfTitle.Text = if ($en) {'SMART PERFORMANCE'} else {'RENDIMIENTO INTELIGENTE'}
        $script:CWPerfStatus.Text = if ($en) {'Automatic | FREE / PRO'} else {'Automatico | FREE / PRO'}
        $script:CWPerfModules.Children.Clear()
        $names = if ($en) {@('Smart Cache','Lazy Loading','Fast Diagnostics','Smart Refresh','Adaptive Monitoring','Smart Shutdown')} else {@('Cache inteligente','Carga bajo demanda','Diagnostico rapido','Actualizacion inteligente','Monitoreo adaptativo','Cierre inteligente')}
        for ($i=0; $i -lt $names.Count; $i++) {
            $row = New-Object Windows.Controls.StackPanel
            $row.Orientation = 'Horizontal'
            $row.Margin = '0,4,0,4'
            $led = New-Object Windows.Shapes.Ellipse
            $led.Width = 8; $led.Height = 8; $led.Margin = '0,0,9,0'
            $enabled = ($i -ne 2 -or $script:CWVerifiedPlan -eq 'PRO')
            $led.Fill = if ($enabled) {[Windows.Media.Brushes]::Goldenrod} else {[Windows.Media.Brushes]::Gray}
            if ($enabled) {
                $glow = New-Object Windows.Media.Effects.DropShadowEffect
                $glow.Color = [Windows.Media.Colors]::Goldenrod
                $glow.BlurRadius = 9; $glow.ShadowDepth = 0; $glow.Opacity = 0.65
                $led.Effect = $glow
            }
            $label = New-Object Windows.Controls.TextBlock
            $label.Tag = 'CWDebloatDynamic'
            $label.Text = $names[$i] + $(if ($i -eq 2) {' (PRO)'} else {''})
            [void]$row.Children.Add($led)
            [void]$row.Children.Add($label)
            [void]$script:CWPerfModules.Children.Add($row)
        }
    }
    Update-CWPerfLanguage
    $script:CWPerfLastCpu = $null
    $script:CWPerfLastAt = [datetime]::UtcNow
    $script:CWPerfTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWPerfTimer.Interval = [TimeSpan]::FromSeconds(3)
    $script:CWPerfTimer.Add_Tick({
        if ($script:MainWindow.WindowState -eq 'Minimized' -or -not $script:CWPerfMetrics.IsVisible) { $script:CWPerfLastCpu = $null; return }
        try {
            $p = [Diagnostics.Process]::GetCurrentProcess()
            try {
                $now = [datetime]::UtcNow
                $cpu = $p.TotalProcessorTime.TotalSeconds
                $ram = [math]::Round($p.WorkingSet64 / 1MB,1)
                $usage = '--'
                if ($null -ne $script:CWPerfLastCpu) {
                    $elapsed = ($now - $script:CWPerfLastAt).TotalSeconds
                    if ($elapsed -gt 0) { $usage = [math]::Round(100 * ($cpu - $script:CWPerfLastCpu) / ($elapsed * [Environment]::ProcessorCount),1) }
                }
                $script:CWPerfLastCpu = $cpu
                $script:CWPerfLastAt = $now
                $script:CWPerfMetrics.Text = "CPU: $usage% | RAM: $ram MB"
                $script:CWPerfStatus.Text = if ($script:Language -eq 'en') {'Automatic | FREE / PRO | Adaptive refresh'} else {'Automatico | FREE / PRO | Actualizacion adaptativa'}
            } finally { $p.Dispose() }
        } catch {}
    })
    $script:CWPerfTimer.Start()
    $window.Add_Closed({ $script:CWPerfTimer.Stop() })
    $btnExportSettings = $window.FindName('BtnExportSettings')
    $btnImportSettings = $window.FindName('BtnImportSettings')
    $script:ClockText = $window.FindName('ClockText')
    $script:DateText = $window.FindName('DateText')
    Update-CWClock
    $languageToggle = $window.FindName('BtnLanguageToggle')
    $script:MainWindow = $window
    $btnCheckUpdates = $window.FindName('BtnCheckUpdates')
    if ($btnCheckUpdates) {
        $btnCheckUpdates.Add_Click({
            $en = $script:Language -eq 'en'
            $installed = 'v' + $script:Version
            $remote = '-'
            $offer = $false
            $url = 'https://github.com/chrisforj/CW-WinOptimizer/releases'
            $accent = '#D4AF37'
            try {
                $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/chrisforj/CW-WinOptimizer/releases/latest' -Headers @{'User-Agent'='CW-WinOptimizer'; 'Accept'='application/vnd.github+json'} -TimeoutSec 8 -ErrorAction Stop
                $tag = [string]$release.tag_name
                if ($tag -notmatch '^v?(\d+\.\d+(\.\d+){0,2})$') { throw 'Invalid release version' }
                $remote = $tag
                $latest = [version]$Matches[1]
                $current = [version]$script:Version
                if ($latest -gt $current) {
                    $headline = if ($en) { 'Update available' } else { 'Actualizacion disponible' }
                    $detail = if ($en) { 'Open GitHub to download the new release.' } else { 'Abre GitHub para descargar la nueva version.' }
                    $offer = $true
                    $url += '/latest'
                } else {
                    $headline = if ($en) { 'You are up to date!' } else { 'Tu programa esta actualizado!' }
                    $detail = if ($en) { 'No newer stable release is available.' } else { 'No hay una version estable mas reciente.' }
                    $accent = '#65C99A'
                }
            } catch {
                $notFound = $false
                try { $notFound = ([int]$_.Exception.Response.StatusCode -eq 404) } catch {}
                $headline = if ($notFound) { if ($en) { 'No stable release yet' } else { 'Sin version estable publicada' } } else { if ($en) { 'Unable to check updates' } else { 'No se pudo consultar GitHub' } }
                $detail = if ($en) { 'Visit GitHub Releases for more information.' } else { 'Consulta GitHub Releases para mas informacion.' }
                $offer = $true
            }
            [xml]$updateXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CW-WinOptimizer Update" Width="460" SizeToContent="Height" ResizeMode="NoResize" WindowStartupLocation="CenterOwner" ShowInTaskbar="False" Background="#141414" Foreground="#F4F4F4" FontFamily="Segoe UI">
  <Border BorderBrush="#80651D" BorderThickness="1" Padding="24">
    <StackPanel>
      <TextBlock Text="CW-WinOptimizer  /  UPDATE" Foreground="#D4AF37" FontWeight="Bold" FontSize="14"/>
      <Separator Background="#80651D" Margin="0,14,0,18"/>
      <TextBlock x:Name="UpdateHeadline" FontSize="22" FontWeight="SemiBold" TextWrapping="Wrap"/>
      <TextBlock x:Name="UpdateDetail" Foreground="#C8C8C8" TextWrapping="Wrap" Margin="0,8,0,18"/>
      <Border Background="#202020" CornerRadius="6" Padding="14">
        <StackPanel>
          <TextBlock x:Name="InstalledLabel" Margin="0,0,0,6"/>
          <TextBlock x:Name="LatestLabel"/>
          <TextBlock Text="GitHub / Stable" Foreground="#D4AF37" Margin="0,10,0,0"/>
        </StackPanel>
      </Border>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,22,0,0">
        <Button x:Name="OpenRelease" Background="#D4AF37" Foreground="#141414" BorderBrush="#D4AF37" Padding="14,8" Margin="0,0,8,0"/>
        <Button x:Name="CloseUpdate" Background="#292929" Foreground="#F4F4F4" BorderBrush="#80651D" Padding="14,8" IsCancel="True"/>
      </StackPanel>
    </StackPanel>
  </Border>
</Window>
'@
            $reader = New-Object System.Xml.XmlNodeReader $updateXaml
            $dialog = [Windows.Markup.XamlReader]::Load($reader)
            $dialog.Owner = $script:MainWindow
            $dialog.FindName('UpdateHeadline').Text = $headline
            $dialog.FindName('UpdateHeadline').Foreground = $accent
            $dialog.FindName('UpdateDetail').Text = $detail
            $dialog.FindName('InstalledLabel').Text = if ($en) { "Installed: $installed" } else { "Version instalada: $installed" }
            $dialog.FindName('LatestLabel').Text = if ($en) { "Latest: $remote" } else { "Ultima version: $remote" }
            $open = $dialog.FindName('OpenRelease')
            $open.Content = if ($en) { 'Open GitHub' } else { 'Abrir GitHub' }
            $open.Tag = $url
            $open.Add_Click({ param($sender,$e) Start-Process ([string]$sender.Tag) })
            if (-not $offer) { $open.Visibility = 'Collapsed' }
            $close = $dialog.FindName('CloseUpdate')
            $close.Content = if ($en) { 'OK' } else { 'Aceptar' }
            $close.Add_Click({ param($sender,$e) [System.Windows.Window]::GetWindow($sender).Close() })
            $dialog.ShowDialog() | Out-Null
        })
    }
    $btnThemeToggle = $window.FindName('BtnThemeToggle')
    if ($btnThemeToggle) {
        $btnThemeToggle.Add_Click({ Set-CWTheme -Window $script:MainWindow -Dark (-not $script:IsDarkTheme); if (Get-Command Update-CWDebloatRows -ErrorAction SilentlyContinue) { Update-CWDebloatRows } })
    }
    $initialDark = $true
    try {
        $personalize = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop
        $initialDark = ($personalize.AppsUseLightTheme -eq 0)
    } catch {}
    Set-CWTheme -Window $window -Dark $initialDark

    $panelMap = @{
        'Privacidad' = $window.FindName('PanelPrivacidad')
        'Desbloat'   = $window.FindName('PanelDesbloat')
        'Gaming'     = $window.FindName('PanelGaming')
        'Servicios'  = $window.FindName('PanelServicios')
    }
    foreach ($tabName in @('Privacidad','Desbloat','Gaming','Servicios')) {
        $panel = $panelMap[$tabName]
        $items = $script:Catalog | Where-Object Tab -eq $tabName
        if ($tabName -ne 'Desbloat') {
            $CWSectionActions = New-Object Windows.Controls.WrapPanel
            $CWSectionActions.Margin = '8,8,8,12'
            foreach ($action in @('Marcar todo','Desmarcar todo','APLICAR SELECCION','DESHACER SELECCION')) {
                $sectionButton = New-Object Windows.Controls.Button
                $sectionButton.Content = $action
                $sectionButton.Tag = @{Section=$tabName; Action=$action}
                $sectionButton.Margin = '0,0,8,6'
                $sectionButton.Padding = '12,8,12,8'
                $sectionButton.BorderBrush = [Windows.Media.Brushes]::Goldenrod
                $sectionButton.Add_Click({
                    param($sender,$eventArgs)
                    $section = $sender.Tag.Section
                    switch ($sender.Tag.Action) {
                        'Marcar todo' { foreach ($item in $script:Catalog) { if ($item.Tab -eq $section) { $script:CheckBoxes[$item.Id].IsChecked = $true } } }
                        'Desmarcar todo' { foreach ($item in $script:Catalog) { if ($item.Tab -eq $section) { $script:CheckBoxes[$item.Id].IsChecked = $false } } }
                        'APLICAR SELECCION' { Invoke-Apply -Section $section }
                        'DESHACER SELECCION' { Invoke-UndoSelected -Section $section }
                    }
                })
                [void]$CWSectionActions.Children.Add($sectionButton)
            }
            [void]$panel.Children.Add($CWSectionActions)
        }
        if ($tabName -eq 'Desbloat') {
            $debloatGroups = @{}
            $heading = New-Object System.Windows.Controls.TextBlock
            $heading.Text = 'Debloat de Windows'
            $heading.FontSize = 26
            $heading.FontWeight = 'Bold'
            $heading.Margin = New-Object System.Windows.Thickness 8,8,8,4
            $panel.Children.Add($heading) | Out-Null
            $subtitle = New-Object System.Windows.Controls.TextBlock
            $subtitle.Text = 'Selecciona las aplicaciones que deseas gestionar.'
            $subtitle.Margin = New-Object System.Windows.Thickness 8,0,8,12
            $panel.Children.Add($subtitle) | Out-Null
            $optCard = New-Object Windows.Controls.Border
            $optCard.Tag = 'CWDebloatCard'
            $optCard.CornerRadius = '14'
            $optCard.Padding = '14'
            $optCard.Margin = '8,0,8,12'
            $optCard.BorderThickness = '1'
            $optLayout = New-Object Windows.Controls.DockPanel
            $optActive = New-Object Windows.Controls.TextBlock
            $optActive.FontWeight = 'SemiBold'
            $optActive.VerticalAlignment = 'Center'
            [Windows.Controls.DockPanel]::SetDock($optActive,'Right')
            [void]$optLayout.Children.Add($optActive)
            $optIcon = New-Object Windows.Controls.TextBlock
            $optIcon.Text = [string][char]0x26A1
            $optIcon.FontSize = 23
            $optIcon.Margin = '0,0,12,0'
            $optIcon.VerticalAlignment = 'Center'
            [Windows.Controls.DockPanel]::SetDock($optIcon,'Left')
            [void]$optLayout.Children.Add($optIcon)
            $optText = New-Object Windows.Controls.StackPanel
            $optTitle = New-Object Windows.Controls.TextBlock
            $optTitle.FontWeight = 'Bold'
            $optTitle.FontSize = 15
            $optSubtitle = New-Object Windows.Controls.TextBlock
            $optSubtitle.Margin = '0,4,0,0'
            [void]$optText.Children.Add($optTitle)
            [void]$optText.Children.Add($optSubtitle)
            [void]$optLayout.Children.Add($optText)
            $optCard.Child = $optLayout
            [void]$panel.Children.Add($optCard)
            $script:CWDebloatOpt = @{Title=$optTitle; Subtitle=$optSubtitle; Active=$optActive; Icon=$optIcon; Layout=$optLayout; Text=$optText}
            $summary = New-Object Windows.Controls.StackPanel
            $summary.Margin = '8,0,8,12'
            $summaryGrid = New-Object Windows.Controls.Primitives.UniformGrid
            $summaryGrid.Columns = 3
            $summaryLabels = @()
            $summaryValues = @()
            foreach ($color in @('#D4AF37','#4ADE80','#F87171')) {
                $tile = New-Object Windows.Controls.Border
                $tile.Tag = 'CWDebloatCard'
                $tile.CornerRadius = '10'
                $tile.BorderThickness = '1'
                $tile.BorderBrush = [Windows.Media.Brushes]::Goldenrod
                $tile.Margin = '0,0,6,6'
                $tile.Padding = '12'
                $tileStack = New-Object Windows.Controls.StackPanel
                $tileLabel = New-Object Windows.Controls.TextBlock
                $tileValue = New-Object Windows.Controls.TextBlock
                $tileValue.Tag = 'CWDebloatDynamic'
                $tileValue.FontSize = 28
                $tileValue.FontWeight = 'Bold'
                $tileValue.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
                $tileValue.Text = '-'
                [void]$tileStack.Children.Add($tileLabel)
                [void]$tileStack.Children.Add($tileValue)
                $tile.Child = $tileStack
                [void]$summaryGrid.Children.Add($tile)
                $summaryLabels += $tileLabel
                $summaryValues += $tileValue
            }
            [void]$summary.Children.Add($summaryGrid)
            $summaryBar = New-Object Windows.Controls.ProgressBar
            $summaryBar.Tag = 'CWDebloatDynamic'
            $summaryBar.Height = 8
            $summaryBar.Maximum = 100
            $summaryBar.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#4ADE80')
            $summaryBar.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#F87171')
            [void]$summary.Children.Add($summaryBar)
            [void]$panel.Children.Add($summary)
            $script:CWDebloatSummary = @{Labels=$summaryLabels; Values=$summaryValues; Bar=$summaryBar}
            $toolbar = New-Object System.Windows.Controls.WrapPanel
            foreach ($action in @('Predeterminado','Seleccionar instaladas','Seleccionar todo','Limpiar seleccion')) {
                $button = New-Object System.Windows.Controls.Button
                $button.Content = $action
                $button.Tag = $action
                $button.Padding = New-Object System.Windows.Thickness 12,8,12,8
                $button.Margin = New-Object System.Windows.Thickness 4
                $button.Add_Click({
                    param($sender,$eventArgs)
                    $installed = @()
                    if ($sender.Tag -eq 'Seleccionar instaladas') {
                        $installed = @(Get-AppxPackage -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
                    }
                    foreach ($entry in $script:CheckBoxes.GetEnumerator()) {
                        if ($entry.Key -notlike 'Appx:*') { continue }
                        $entry.Value.IsChecked = ($sender.Tag -eq 'Seleccionar todo' -or ($sender.Tag -eq 'Seleccionar instaladas' -and $installed -contains $entry.Key.Substring(5)))
                    }
                })
                $toolbar.Children.Add($button) | Out-Null
            }
            $queueButton = New-Object Windows.Controls.Button
            $queueButton.Content = 'Instalar seleccionadas / Install selected'
            $queueButton.Padding='12,8'; $queueButton.Margin='4'
            $script:CWQueueStatus = New-Object Windows.Controls.TextBlock
            $script:CWQueueStatus.Margin='8,4,8,8'
            $script:CWQueueStatus.Tag='CWDebloatDynamic'
            $script:CWQueue = New-Object System.Collections.Queue
            $queueButton.Add_Click({
                if ($script:CWVerifiedPlan -ne 'PRO') { return }
                if ($script:CWQueue.Count -or @($script:CWDebloatRows | Where-Object Busy).Count) { return }
                Update-CWDebloatRows
                $selected = @($script:CWDebloatRows | Where-Object { -not $_.Installed -and $_.Mode -eq 'install' -and $script:CheckBoxes["Appx:$($_.Package)"].IsChecked })
                if (-not $selected.Count) { return }
                if ([Windows.MessageBox]::Show("Instalar / Install $($selected.Count) apps?",'CW-WinOptimizer','YesNo','Question') -ne 'Yes') { return }
                foreach ($row in $selected) { $script:CWQueue.Enqueue($row) }
                $script:CWQueueTotal=$selected.Count
                $script:CWQueueStatus.Text="Cola / Queue: $($selected.Count)"
            })
            [void]$toolbar.Children.Add($queueButton)
            $panel.Children.Add($toolbar) | Out-Null
            [void]$panel.Children.Add($script:CWQueueStatus)
            $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
            $grid.Columns = 2
            $left = New-Object System.Windows.Controls.StackPanel
            $right = New-Object System.Windows.Controls.StackPanel
            $grid.Children.Add($left) | Out-Null
            $grid.Children.Add($right) | Out-Null
            $index = 0
            foreach ($group in @('Aplicaciones Microsoft','Bing y servicios web','Ecosistema Microsoft','Herramientas de desarrollo','Utilidades y productividad','Xbox y Gaming')) {
                $card = New-Object System.Windows.Controls.Border
                $card.Tag = 'CWDebloatCard'
                $card.CornerRadius = New-Object System.Windows.CornerRadius 10
                $card.BorderThickness = New-Object System.Windows.Thickness 1
                $card.Margin = New-Object System.Windows.Thickness 5
                $card.Padding = New-Object System.Windows.Thickness 14
                $stack = New-Object System.Windows.Controls.StackPanel
                $title = New-Object System.Windows.Controls.TextBlock
                $title.Text = $group
                $title.Tag = 'CWDebloatTitle'
                $title.FontSize = 17
                $title.FontWeight = 'SemiBold'
                $title.Margin = New-Object System.Windows.Thickness 0,0,0,10
                $stack.Children.Add($title) | Out-Null
                $card.Child = $stack
                $debloatGroups[$group] = $stack
                if ($index % 2 -eq 0) { $left.Children.Add($card) | Out-Null } else { $right.Children.Add($card) | Out-Null }
                $index++
            }
            $panel.Children.Add($grid) | Out-Null
        }
        foreach ($item in $items) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Content    = "$($item.Name)  -  $($item.Desc)"
            $cb.Foreground = [System.Windows.Media.Brushes]::LightGray
            $cb.Margin     = New-Object System.Windows.Thickness 0,3,0,3
            $cb.ToolTip    = $item.Desc
            if ($tabName -eq 'Desbloat') {
                $cb.Content = $item.Name
                $group = if ($item.Appx -match 'Xbox|GamingApp|Solitaire') { 'Xbox y Gaming' }
                    elseif ($item.Appx -match 'Bing|Copilot') { 'Bing y servicios web' }
                    elseif ($item.Appx -match 'DevHome|PowerAutomate') { 'Herramientas de desarrollo' }
                    elseif ($item.Appx -match 'YourPhone|CrossDevice') { 'Ecosistema Microsoft' }
                    elseif ($item.Appx -match 'Calculator|Alarms|Notepad|Paint|Photos|QuickAssist|ScreenSketch|SoundRecorder|Camera|Clipchamp|Zune|StickyNotes|Todos') { 'Utilidades y productividad' }
                    else { 'Aplicaciones Microsoft' }
                $appRow = New-Object Windows.Controls.Border
                $appRow.BorderThickness = '0,0,0,1'
                $appRow.CornerRadius = '0'
                $appRow.Margin = '0'
                $appRow.Tag = 'CWDebloatRow'
                $appRow.MinHeight = 76
                $appRow.BorderBrush = [Windows.Media.Brushes]::DimGray
                $appRow.Padding = '14,12,14,12'
                $appRow.Background = [Windows.Media.Brushes]::Transparent
                $layout = New-Object Windows.Controls.DockPanel
                $installButton = New-Object Windows.Controls.Button
                $installButton.Tag = 'CWDebloatDynamic'
                $installButton.MinWidth = 90
                $installButton.Padding = '10,6'
                $installButton.Margin = '10,0,0,0'
                $installButton.VerticalAlignment = 'Center'
                $installButton.FontSize = 12
                $installButton.Template = [Windows.Markup.XamlReader]::Parse('<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button"><Border x:Name="ActionBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="7" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><MultiTrigger><MultiTrigger.Conditions><Condition Property="IsMouseOver" Value="True"/><Condition Property="IsEnabled" Value="True"/></MultiTrigger.Conditions><Setter TargetName="ActionBorder" Property="BorderBrush" Value="#D4AF37"/><Setter TargetName="ActionBorder" Property="BorderThickness" Value="2"/><Setter Property="Cursor" Value="Hand"/></MultiTrigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.55"/></Trigger></ControlTemplate.Triggers></ControlTemplate>')
                [Windows.Controls.DockPanel]::SetDock($installButton,'Right')
                [void]$layout.Children.Add($installButton)
                $icon = New-Object Windows.Controls.TextBlock
                $icon.FontFamily = 'Segoe MDL2 Assets'
                $glyph = switch ([string]$item.Appx) {
                    'MicrosoftWindows.CrossDevice' { 0xE8EA; break }
                    'Microsoft.Copilot' { 0xE945; break }
                    'Microsoft.Windows.DevHome' { 0xE943; break }
                    'Microsoft.WindowsCalculator' { 0xE8EF; break }
                    'Microsoft.WindowsAlarms' { 0xE916; break }
                    'Microsoft.WindowsNotepad' { 0xE70B; break }
                    'Microsoft.Paint' { 0xE790; break }
                    'Microsoft.Windows.Photos' { 0xEB9F; break }
                    'MicrosoftCorporationII.QuickAssist' { 0xE897; break }
                    'Microsoft.ScreenSketch' { 0xE8C6; break }
                    'Microsoft.WindowsSoundRecorder' { 0xE720; break }
                    'Microsoft.GamingApp' { 0xE7FC; break }
                    'Microsoft.XboxGamingOverlay' { 0xE7FC; break }
                    'Microsoft.XboxIdentityProvider' { 0xE77B; break }
                    'Microsoft.XboxSpeechToTextOverlay' { 0xE720; break }
                    'Microsoft.Xbox.TCUI' { 0xE8D7; break }
                    'MSTeams' { 0xE902; break }
                    'Microsoft.549981C3F5F10' { 0xE91C; break }
                    'Microsoft.BingNews' { 0xE900; break }
                    'Microsoft.BingWeather' { 0xE9C9; break }
                    'Microsoft.GetHelp' { 0xE897; break }
                    'Microsoft.Getstarted' { 0xE82F; break }
                    'Microsoft.MicrosoftOfficeHub' { 0xE8A5; break }
                    'Microsoft.MicrosoftSolitaireCollection' { 0xE7FC; break }
                    'Microsoft.MixedReality.Portal' { 0xE7B8; break }
                    'Microsoft.People' { 0xE77B; break }
                    'Microsoft.SkypeApp' { 0xE8BD; break }
                    'Microsoft.Todos' { 0xE73A; break }
                    'Microsoft.WindowsFeedbackHub' { 0xE939; break }
                    'Microsoft.WindowsMaps' { 0xE707; break }
                    'Microsoft.YourPhone' { 0xE8EA; break }
                    'Microsoft.ZuneMusic' { 0xE8D6; break }
                    'Microsoft.ZuneVideo' { 0xE714; break }
                    'Microsoft.PowerAutomateDesktop' { 0xE8AB; break }
                    'MicrosoftTeams' { 0xE902; break }
                    'Clipchamp.Clipchamp' { 0xE714; break }
                    'Microsoft.OutlookForWindows' { 0xE715; break }
                    'Microsoft.MicrosoftStickyNotes' { 0xE70B; break }
                    'microsoft.windowscommunicationsapps' { 0xE715; break }
                    'Microsoft.WindowsCamera' { 0xE722; break }
                    default { 0xE7B8 }
                }
                $icon.Text = [string][char]$glyph
                $icon.FontSize = 19
                $icon.Width = 25
                $icon.Margin = '0,0,10,0'
                $icon.VerticalAlignment = 'Center'
                [Windows.Controls.DockPanel]::SetDock($icon,'Left')
                [void]$layout.Children.Add($icon)
                $details = New-Object Windows.Controls.StackPanel
                $cb.FontWeight = 'SemiBold'
                $cb.FontSize = 14
                [void]$details.Children.Add($cb)
                $status = New-Object Windows.Controls.TextBlock
                $status.FontSize = 12
                $status.Margin = '0,3,0,4'
                $status.Tag = 'CWDebloatDynamic'
                $statusLine = New-Object Windows.Controls.DockPanel
                $percent = New-Object Windows.Controls.TextBlock
                $percent.FontSize = 12
                $percent.FontWeight = 'SemiBold'
                $percent.Margin = '8,3,0,4'
                $percent.Foreground = [Windows.Media.Brushes]::Goldenrod
                [Windows.Controls.DockPanel]::SetDock($percent,'Right')
                [void]$statusLine.Children.Add($percent)
                [void]$statusLine.Children.Add($status)
                [void]$details.Children.Add($statusLine)
                $bar = New-Object Windows.Controls.ProgressBar
                $bar.Height = 5
                $bar.Minimum = 0
                $bar.Maximum = 100
                $bar.Foreground = [Windows.Media.Brushes]::Goldenrod
                $bar.Visibility = 'Collapsed'
                [void]$details.Children.Add($bar)
                $optNote = New-Object Windows.Controls.TextBlock
                $optNote.FontSize = 12
                $optNote.Margin = '0,6,0,0'
                $optNote.Visibility = 'Collapsed'
                [void]$details.Children.Add($optNote)
                [void]$layout.Children.Add($details)
                $appRow.Child = $layout
                    $ids = @{
                        'Microsoft.WindowsCalculator'='9WZDNCRFHVN5'
                        'Microsoft.Windows.Photos'='9WZDNCRFJBH4'
                        'Microsoft.WindowsAlarms'='9WZDNCRFJ3PR'
                        'Microsoft.WindowsNotepad'='9MSMLRH6LZF3'
                        'Microsoft.Paint'='9PCFS5B6T72H'
                        'Microsoft.ScreenSketch'='9MZ95KL8MR0L'
                        'Microsoft.WindowsCamera'='9WZDNCRFJBBG'
                        'Clipchamp.Clipchamp'='9P1J8S7CCWWT'
                        'Microsoft.WindowsSoundRecorder'='9WZDNCRFHWKN'
                        'Microsoft.MicrosoftStickyNotes'='9NBLGGH4QGHW'
                        'Microsoft.GamingApp'='9MV0B5HZVK9Z'
                        'Microsoft.XboxGamingOverlay'='9NZKPSTSNW4P'
                        'Microsoft.YourPhone'='9NMPJ99VJBWV'
                        'Microsoft.WindowsFeedbackHub'='9NBLGGH4R32N'
                        'MSTeams'='Microsoft.Teams'
                        'Microsoft.OutlookForWindows'='9NRX63209R7B'
                        'Microsoft.GetHelp'='9PKDZBMV1H3T'
                        'Microsoft.MicrosoftOfficeHub'='9WZDNCRD29V9'
                        'Microsoft.Copilot'='9NHT9RB2F4HD'
                        'MicrosoftCorporationII.QuickAssist'='9P7BP5VNWKX5'
                        'Microsoft.XboxIdentityProvider'='9WZDNCRD1HKW'
                        'Microsoft.BingNews'='9WZDNCRFHVFW'
                        'Microsoft.BingWeather'='9WZDNCRFJ3Q2'
                        'Microsoft.MicrosoftSolitaireCollection'='9WZDNCRFHWD2'
                        'Microsoft.Todos'='9NBLGGH5R558'
                        'Microsoft.ZuneMusic'='9WZDNCRFJ3PT'
                        'Microsoft.ZuneVideo'='9WZDNCRFJ3P2'
                        'Microsoft.PowerAutomateDesktop'='Microsoft.PowerAutomateDesktop'
                    }

                $entry = [pscustomobject]@{Package=[string]$item.Appx; Id=$ids[[string]$item.Appx]; Button=$installButton; Status=$status; Percent=$percent; Bar=$bar; OptNote=$optNote; Busy=$false; Installed=$false; Manifest=$null; Replacement=$null; Mode='none'; ErrorText=$null; WorkerMode=$false; OutputPath=$null; ErrorPath=$null; CompletedUntil=$null; OutputLength=-1; StartedAt=$null; Stage='prepare'}
                $installButton.Tag = $entry
                $appRow.Tag = 'CWDebloatRow'
                
                if (-not (Get-Variable CWDebloatRows -Scope Script -ErrorAction SilentlyContinue)) { $script:CWDebloatRows = @() }
                $script:CWDebloatRows += $entry
                $installButton.Add_Click({
                    param($sender,$e)
                    if ($script:CWVerifiedPlan -ne 'PRO') { return }
                    $entry = $sender.Tag
                    if ($entry.Busy -or @($script:CWDebloatRows | Where-Object Busy).Count) { return }
                    if ($script:CWQueue.Count -and -not $script:CWQueueDispatch) { return }
                    $en = $script:Language -eq 'en'
                    $remove = $entry.Installed
                    if (-not $remove -and $entry.Mode -eq 'none') { return }
                    $entry.ErrorText = $null
                    $verb = if ($remove) { if ($en) {'Uninstall'} else {'Desinstalar'} } else { if ($en) {'Install'} else {'Instalar'} }
                    if ($entry.Mode -eq 'recover') { $verb = if ($en) {'Recover'} else {'Recuperar'} }
                    $target = if ($entry.Mode -eq 'replacement') { $entry.Replacement } else { $entry.Package }
                    if (-not $script:CWQueueDispatch -and [Windows.MessageBox]::Show(($verb+' '+$target+'?'),'CW-WinOptimizer','YesNo','Question') -ne 'Yes') { return }
                    try {
                        $entry.WorkerMode = $remove -or $entry.Mode -eq 'recover'
                        if ($entry.WorkerMode) {
                            $worker = [PowerShell]::Create()
                            if ($remove) { [void]$worker.AddScript({param($name) Get-AppxPackage -Name $name -ErrorAction Stop | Remove-AppxPackage -ErrorAction Stop}).AddArgument($entry.Package) } else { [void]$worker.AddScript({param($manifest) Add-AppxPackage -Register $manifest -DisableDevelopmentMode -ErrorAction Stop}).AddArgument($entry.Manifest) }
                            $entry | Add-Member -NotePropertyName Worker -NotePropertyValue $worker -Force
                            $entry | Add-Member -NotePropertyName Async -NotePropertyValue ($worker.BeginInvoke()) -Force
                        } else {
                            if (-not $script:CWDebloatWinget -or -not (Test-Path -LiteralPath $script:CWDebloatWinget.Source)) { $script:CWDebloatWinget = Get-Command winget.exe -CommandType Application -ErrorAction Stop }
                            $winget = $script:CWDebloatWinget
                            $installId = if ($entry.Mode -eq 'replacement') { if ($entry.Replacement -eq 'Outlook') {'9NRX63209R7B'} else {'Microsoft.Teams'} } else { $entry.Id }
                            $token = [guid]::NewGuid().ToString('N')
                            $entry.OutputPath = Join-Path $env:TEMP ('CW-Debloat-'+$token+'.out')
                            $entry.ErrorPath = Join-Path $env:TEMP ('CW-Debloat-'+$token+'.err')
                            $proc = Start-Process -FilePath $winget.Source -ArgumentList @('install','--id',$installId,'--exact','--source',$(if ($installId -in @('Microsoft.Teams','Microsoft.PowerAutomateDesktop')) {'winget'} else {'msstore'}),'--silent','--accept-source-agreements','--accept-package-agreements','--disable-interactivity') -WindowStyle Hidden -RedirectStandardOutput $entry.OutputPath -RedirectStandardError $entry.ErrorPath -PassThru -ErrorAction Stop
                            $entry | Add-Member -NotePropertyName Process -NotePropertyValue $proc -Force
                        }
                        $entry.Busy = $true
                        $entry | Add-Member -NotePropertyName Removing -NotePropertyValue $remove -Force
                        $entry.Button.IsEnabled = $false
                        $entry.CompletedUntil = $null
                        $entry.OutputLength = -1
                        $entry.Stage = 'prepare'
                        $entry.StartedAt = [datetime]::UtcNow
                        $entry.Percent.Text = '...'
                        $entry.Percent.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.Bar.Value = 0
                        $entry.Bar.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.Status.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.Status.Text = if ($remove) { if ($en) {'Removing...'} else {'Desinstalando...'} } else { if ($en) {'Preparing...'} else {'Preparando...'} }
                        $entry.OptNote.Text = ([string][char]0x26A1) + $(if ($en) {' Optimized background operation'} else {' Operacion optimizada en segundo plano'})
                        $entry.OptNote.Foreground = [Windows.Media.Brushes]::Goldenrod
                        $entry.OptNote.Visibility = 'Visible'
                        $entry.Bar.Visibility = 'Visible'
                        $entry.Bar.IsIndeterminate = $true
                    } catch { Write-Log ("Debloat: "+$_.Exception.Message) 'Red' }
                })
                [void]$debloatGroups[$group].Children.Add($appRow)
            } else { $panel.Children.Add($cb) | Out-Null }
            $script:CheckBoxes[$item.Id] = $cb
        }
    }
    function script:Update-CWDebloatRows {
        param([switch]$UseCache)
        if ($script:CWDebloatOpt) {
            $enOpt = $script:Language -eq 'en'
            $o = $script:CWDebloatOpt
            $o.Title.Text = if ($enOpt) {'OPTIMIZED INSTALLATION'} else {'INSTALACION OPTIMIZADA'}
            $o.Subtitle.Text = if ($enOpt) {'Background processing'} else {'Procesamiento en segundo plano'}
            $o.Active.Text = if ($enOpt) {'ACTIVE'} else {'ACTIVO'}
            $o.Title.Foreground = $o.Icon.Foreground = [Windows.Media.Brushes]::Goldenrod
            $o.Active.Foreground = [Windows.Media.Brushes]::SeaGreen
            $o.Layout.Background = $o.Text.Background = [Windows.Media.Brushes]::Transparent
        }
        if (-not $UseCache -or -not $script:CWDebloatCacheAt) {
            try {
                $snapshot = @(Get-AppxPackage -ErrorAction Stop | ForEach-Object Name | Sort-Object -Unique)
                $script:CWDebloatInstalledCache = $snapshot
                $script:CWDebloatCacheAt = [datetime]::UtcNow
            } catch {
                Write-Log ('AppX inventory: ' + $_.Exception.Message) 'Yellow'
                if (-not $script:CWDebloatCacheAt) {
                    if ($script:CWDebloatSummary) { foreach ($v in $script:CWDebloatSummary.Values) { $v.Text = 'N/D' } }
                    foreach ($entry in $script:CWDebloatRows) { $entry.Status.Text = 'N/D'; $entry.Button.IsEnabled = $false }
                    return
                }
            }
            try { $script:CWDebloatLocalCache = @(Get-AppxPackage -AllUsers -ErrorAction Stop) } catch { }
        }
        $installed = $script:CWDebloatInstalledCache
        $localPackages = $script:CWDebloatLocalCache
        if ($script:CWDebloatSummary) {
            $summaryRows = @($script:CWDebloatRows | Where-Object { $_.Package } | Sort-Object -Property Package -Unique)
            $totalCount = $summaryRows.Count
            $installedCount = @($summaryRows | Where-Object { $installed -contains $_.Package }).Count
            $missingCount = $totalCount - $installedCount
            $summaryNames = if ($script:Language -eq 'en') { @('Total','Installed','Not installed') } else { @('Total','Instaladas','No instaladas') }
            $summaryCounts = @($totalCount,$installedCount,$missingCount)
            for ($i=0; $i -lt 3; $i++) {
                $script:CWDebloatSummary.Labels[$i].Text = $summaryNames[$i]
                $script:CWDebloatSummary.Values[$i].Text = [string]$summaryCounts[$i]
            }
            $script:CWDebloatSummary.Bar.Value = if ($totalCount -gt 0) { 100.0 * $installedCount / $totalCount } else { 0 }
        }
        foreach ($entry in $script:CWDebloatRows) {
            if ($entry.Busy) { continue }
            $entry.Installed = $installed -contains $entry.Package
            $en = $script:Language -eq 'en'
            $entry.Status.Text = if ($entry.Installed) { if ($en) {'Installed'} else {'Instalado'} } else { if ($en) {'Not installed'} else {'No instalado'} }
            $entry.Status.Foreground = if ($entry.Installed) { [Windows.Media.Brushes]::SeaGreen } else { [Windows.Media.Brushes]::Gray }
            $entry.Button.Content = if ($entry.Installed) { if ($en) {'Uninstall'} else {'Desinstalar'} } else { ([string][char]0x2193) + $(if ($en) {' Install'} else {' Instalar'}) }
            $entry.Button.Foreground = if ($entry.Installed) { [Windows.Media.Brushes]::IndianRed } else { [Windows.Media.Brushes]::MediumSeaGreen }
            $entry.Button.Background = [Windows.Media.BrushConverter]::new().ConvertFromString($(if ($entry.Installed) { if ($script:IsDarkTheme) {'#202020'} else {'#FFFFFF'} } else { if ($script:IsDarkTheme) {'#193B2C'} else {'#DCFCE7'} }))
            $entry.Button.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString($(if ($entry.Installed) {'#555555'} else {'#286044'}))
            $entry.Button.IsEnabled = $entry.Installed -or [bool]$entry.Id
            if (-not $entry.Button.IsEnabled) {
                $entry.Button.Content = if ($en) {'Unavailable'} else {'No disponible'}
                $entry.Button.ToolTip = if ($en) {'No direct installation package configured.'} else {'Sin paquete de instalacion directa configurado.'}
                [Windows.Controls.ToolTipService]::SetShowOnDisabled($entry.Button,$true)
            } else { $entry.Button.ToolTip = $null }
            $entry.Mode = if ($entry.Installed) {'remove'} elseif ($entry.Id) {'install'} else {'none'}
            $entry.Manifest = $null
            $entry.Replacement = $null
            if ($entry.Mode -eq 'none') {
                foreach ($pkg in @($localPackages | Where-Object Name -eq $entry.Package)) {
                    if (-not $pkg.InstallLocation) { continue }
                    $manifest = Join-Path $pkg.InstallLocation 'AppxManifest.xml'
                    if (Test-Path -LiteralPath $manifest -PathType Leaf) { $entry.Manifest = $manifest; break }
                }
                if ($entry.Manifest) {
                    $entry.Mode = 'recover'
                    $entry.Button.Content = if ($en) {'Recover'} else {'Recuperar'}
                    $entry.Status.Text = if ($en) {'Local AppX available'} else {'AppX local disponible'}
                    $entry.Button.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#30291B')
                    $entry.Button.Foreground = [Windows.Media.Brushes]::Goldenrod
                    $entry.Button.IsEnabled = $true
                } elseif ($entry.Package -in @('microsoft.windowscommunicationsapps','MicrosoftTeams','Microsoft.SkypeApp')) {
                    $entry.Mode = 'replacement'
                    $entry.Replacement = if ($entry.Package -eq 'microsoft.windowscommunicationsapps') {'Outlook'} else {'Teams'}
                    $entry.Button.Content = $(if ($en) {'Install '} else {'Instalar '}) + $entry.Replacement
                    $entry.Status.Text = $(if ($en) {'Replaced by '} else {'Reemplazado por '}) + $entry.Replacement
                    $entry.Button.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#18334D')
                    $entry.Button.Foreground = [Windows.Media.Brushes]::LightSkyBlue
                    $entry.Button.IsEnabled = $true
                } elseif ($entry.Package -in @('Microsoft.549981C3F5F10','Microsoft.Windows.DevHome','Microsoft.WindowsMaps')) {
                    $entry.Button.Content = if ($en) {'Discontinued'} else {'Discontinuado'}
                    $entry.Status.Text = if ($en) {'Discontinued application'} else {'Aplicacion discontinuada'}
                }
            }
            if ($entry.Button.IsEnabled) { $entry.Button.ToolTip = $null }
            if ($entry.CompletedUntil -and -not $entry.ErrorText) { $entry.Status.Text = if ($en) {'Operation completed'} else {'Operacion completada'} }
            if ($entry.ErrorText) { $entry.Status.Text = $(if ($en) {'Error: '} else {'Error: '}) + $entry.ErrorText; $entry.Status.Foreground = [Windows.Media.Brushes]::IndianRed }
        }
    }
    $script:CWDebloatTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWDebloatTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:CWDebloatTimer.Add_Tick({
        $changed = $false
        $refreshOnly = $false
        foreach ($entry in $script:CWDebloatRows) {
            if (-not $entry.Busy) {
                if ($entry.CompletedUntil -and [datetime]::UtcNow -ge $entry.CompletedUntil) { $entry.CompletedUntil=$null; $entry.Percent.Text=''; $entry.OptNote.Visibility='Collapsed'; $entry.Bar.Visibility='Collapsed'; $refreshOnly=$true }
                continue
            }
            try {
                if ($entry.WorkerMode) {
                    if (-not $entry.Async.IsCompleted) { continue }
                    try { [void]$entry.Worker.EndInvoke($entry.Async) } finally { $entry.Worker.Dispose() }
                } else {
                    if (-not $entry.Process.HasExited) {
                        try {
                            if ($entry.OutputPath -and (Test-Path -LiteralPath $entry.OutputPath)) {
                                $length = (Get-Item -LiteralPath $entry.OutputPath -ErrorAction Stop).Length
                                if ($length -eq $entry.OutputLength) { continue }
                                $stream = [IO.File]::Open($entry.OutputPath,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
                                try {
                                    if ($stream.Length -gt 32768) { [void]$stream.Seek(-32768,[IO.SeekOrigin]::End) }
                                    $reader = New-Object IO.StreamReader($stream)
                                    try { $output = $reader.ReadToEnd() } finally { $reader.Dispose() }
                                } finally { $stream.Dispose() }
                                $entry.OutputLength = $length
                                $output = [regex]::Replace($output, '\x1b\[[0-?]*[ -/]*[@-~]', '')
                                $events = [regex]::Matches($output,'(?im)(?<install>Starting package install|Installing package|Iniciando instalaci[oó]n|Instalando paquete)|(?<download>Downloading\s+https?://|Descargando\s+https?://)|(?<bytes>(?<done>[0-9]+(?:[.,][0-9]+)?)\s*(?<du>KiB|MiB|GiB|TiB|KB|MB|GB|TB|B)\s*/\s*(?<total>[0-9]+(?:[.,][0-9]+)?)\s*(?<tu>KiB|MiB|GiB|TiB|KB|MB|GB|TB|B)\b)|(?<percent>^\s*[\p{So}\p{Pd}\u2580-\u259f\s]*(?<pct>\d{1,3})\s*%\s*$)')
                                if ($events.Count) {
                                    $m = $events[$events.Count-1]
                                    $en = $script:Language -eq 'en'
                                    $pct = $null
                                    if ($m.Groups['install'].Success) {
                                        $entry.Stage = 'install'
                                    } elseif ($m.Groups['download'].Success) {
                                        $entry.Stage = 'download'
                                    } elseif ($m.Groups['bytes'].Success) {
                                        $entry.Stage = 'download'
                                        $units = @{B=1;KB=1024;MB=1048576;GB=1073741824;TB=1099511627776;KiB=1024;MiB=1048576;GiB=1073741824;TiB=1099511627776}
                                        $done = [double]::Parse($m.Groups['done'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)*$units[$m.Groups['du'].Value]
                                        $total = [double]::Parse($m.Groups['total'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)*$units[$m.Groups['tu'].Value]
                                        if ($total -gt 0) { $pct = [math]::Min(100,[math]::Floor(100*$done/$total)) }
                                    } elseif ($m.Groups['percent'].Success -and $entry.Stage -in @('download','install')) {
                                        $n = [int]$m.Groups['pct'].Value
                                        if ($n -le 100) { $pct = $n }
                                    }
                                    $entry.Status.Text = if ($entry.Stage -eq 'install') { if ($en) {'Installing...'} else {'Instalando...'} } elseif ($entry.Stage -eq 'download') { if ($en) {'Downloading via WinGet...'} else {'Descargando mediante WinGet...'} } else { if ($en) {'WinGet running...'} else {'WinGet en ejecucion...'} }
                                    $entry.Bar.IsIndeterminate = $null -eq $pct
                                    $entry.Percent.Text = if ($null -eq $pct) {'...'} else {"$pct%"}
                                    if ($null -ne $pct) { $entry.Bar.Value = $pct }
                                } elseif ($entry.Stage -eq 'prepare') {
                                    $entry.Status.Text = if ($script:Language -eq 'en') {'WinGet running...'} else {'WinGet en ejecucion...'}
                                }
                            }
                        } catch { }
                        continue
                    }
                    $entry.Process.WaitForExit()
                    $code = $entry.Process.ExitCode
                    $targetPackage = if ($entry.Mode -eq 'replacement') { if ($entry.Replacement -eq 'Outlook') {'Microsoft.OutlookForWindows'} else {'MSTeams'} } else { $entry.Package }
                    $present = @(Get-AppxPackage -Name $targetPackage -ErrorAction SilentlyContinue).Count -gt 0
                    $detail = ''
                    if ($entry.ErrorPath -and (Test-Path -LiteralPath $entry.ErrorPath)) { $detail = (Get-Content -LiteralPath $entry.ErrorPath -Tail 4 -ErrorAction SilentlyContinue) -join ' ' }
                    if (-not $detail -and $entry.OutputPath -and (Test-Path -LiteralPath $entry.OutputPath)) { $detail = (Get-Content -LiteralPath $entry.OutputPath -Tail 4 -ErrorAction SilentlyContinue) -join ' ' }
                    $entry.Process.Dispose()
                    foreach ($path in @($entry.OutputPath,$entry.ErrorPath)) { if ($path) { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue } }
                    $entry.OutputPath=$null; $entry.ErrorPath=$null
                    if ($present) {
                        $entry.ErrorText = $null
                        if ($null -eq $code -or $code -ne 0) { Write-Log ("Debloat: package detected; WinGet exit code: "+$code+" "+$detail) 'Yellow' }
                    } elseif ($null -eq $code -or $code -ne 0) {
                        $codeText = if ($null -eq $code) {'N/D'} else {[string]$code}
                        $entry.ErrorText = "WinGet: $codeText"
                        if ($detail) { $entry.ErrorText += " - " + $detail.Trim() }
                        Write-Log ("Debloat: "+$entry.ErrorText) 'Yellow'
                    } else {
                        $entry.ErrorText = if ($script:Language -eq 'en') {'Installation not verified'} else {'Instalacion no verificada'}
                    }
                }
            } catch { $entry.ErrorText = $_.Exception.Message; Write-Log ("Debloat: "+$_.Exception.Message) 'Red' }
            $entry.Busy = $false
            $entry.Bar.IsIndeterminate = $false
            $entry.Bar.Visibility = 'Visible'
            $entry.Bar.Value = if ($entry.ErrorText) {0} else {100}
            $entry.Bar.Foreground = if ($entry.ErrorText) {[Windows.Media.Brushes]::IndianRed} else {[Windows.Media.Brushes]::MediumSeaGreen}
            $entry.Percent.Text = if ($entry.ErrorText) {''} else {'100%'}
            $entry.Percent.Foreground = $entry.Bar.Foreground
            $entry.CompletedUntil = [datetime]::UtcNow.AddSeconds(4)
            if ($entry.StartedAt) { Write-Log ('Debloat: '+$entry.Package+' - '+[math]::Round(([datetime]::UtcNow-$entry.StartedAt).TotalSeconds,1)+' s') 'Gray' }
            $changed = $true
        }
        if ($changed) { Update-CWDebloatRows } elseif ($refreshOnly) { Update-CWDebloatRows -UseCache }
        if ($script:CWQueue -and $script:CWQueue.Count -gt 0 -and -not @($script:CWDebloatRows | Where-Object Busy).Count) {
            $next = $script:CWQueue.Dequeue()
            if (-not $next.Installed -and $next.Mode -eq 'install') {
                $script:CWQueueDispatch=$true
                try { $next.Button.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)) }
                finally { $script:CWQueueDispatch=$false }
            }
            $script:CWQueueStatus.Text = "Cola / Queue: $($script:CWQueue.Count) pendientes / pending"
        }
    })
    $script:CWDebloatTimer.Start()
    $window.Add_Closed({ $script:CWDebloatTimer.Stop() })
    $script:MainTabsControl.Add_SelectionChanged({param($sender,$e) if ($e.Source -eq $sender -and $sender.SelectedIndex -eq 3) { Update-CWDebloatRows -UseCache } })
    Update-CWDebloatRows
    # Los controles dinamicos se crean despues de la primera aplicacion del tema.
    # Volvemos a aplicar el tema para que sus textos no queden con LightGray fijo.
    Set-CWTheme -Window $window -Dark $script:IsDarkTheme
    Update-CWDebloatRows

    $btnSelectAll.Add_Click({
        $tab = $script:MainWindow.FindName('MainTabs').SelectedIndex
        $target = @{2='Privacidad';3='Desbloat';4='Gaming';5='Servicios'}[$tab]
        foreach ($item in $script:Catalog) { if ($item.Tab -eq $target) { $script:CheckBoxes[$item.Id].IsChecked = $true } }
        Write-Log 'Todas las casillas marcadas.' 'Gray'
    })
    $btnUnselectAll.Add_Click({
        $tab = $script:MainWindow.FindName('MainTabs').SelectedIndex
        $target = @{2='Privacidad';3='Desbloat';4='Gaming';5='Servicios'}[$tab]
        foreach ($item in $script:Catalog) { if ($item.Tab -eq $target) { $script:CheckBoxes[$item.Id].IsChecked = $false } }
        Write-Log 'Todas las casillas desmarcadas.' 'Gray'
    })

    $script:ProgramsGrid = $window.FindName('ProgramsGrid')
    $script:CWManualPaths=@{}
    $script:CWManualPathFile=Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\program-paths.json'
    try { if (Test-Path -LiteralPath $script:CWManualPathFile) { foreach ($prop in (Get-Content -LiteralPath $script:CWManualPathFile -Raw | ConvertFrom-Json).PSObject.Properties) { $script:CWManualPaths[$prop.Name]=[string]$prop.Value } } } catch {}
    $script:ProgramsGrid.Add_SelectionChanged({ Update-CWPathPanel })
    $script:ProgramsGrid.Tag=$script:Language
    $script:ProgramsGrid.RowDetailsVisibilityMode=[System.Windows.Controls.DataGridRowDetailsVisibilityMode]::Collapsed
    $script:ProgramsGrid.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,[System.Windows.RoutedEventHandler]{
        param($sender,$e)
        $button=$e.Source
        if (-not ($button -is [System.Windows.Controls.Button])) { $button=$e.OriginalSource }
        if (-not ($button -is [System.Windows.Controls.Button])) { return }
        $tag=[string]$button.Tag
        if ($tag -notlike 'CWInline:*') { return }
        $row=$button.DataContext
        if (-not $row) { return }
        $container=$sender.ItemContainerGenerator.ContainerFromItem($row)
        if ($tag -eq 'CWInline:Toggle') {
            if (-not $container) { return }
            $opening=$container.DetailsVisibility -ne 'Visible'
            foreach ($item in $sender.Items) {
                $other=$sender.ItemContainerGenerator.ContainerFromItem($item)
                if ($other) { $other.DetailsVisibility='Collapsed' }
            }
            if ($opening) { $container.DetailsVisibility=[System.Windows.Visibility]::Visible }
            $container.InvalidateMeasure()
            $sender.InvalidateMeasure()
            $sender.UpdateLayout()
            $e.Handled=$true
            return
        }
        $sender.SelectedItems.Clear()
        $sender.SelectedItem=$row
        Update-CWPathPanel
        $target=$script:MainWindow.FindName($tag.Substring(9))
        if ($tag -eq 'CWInline:CWPathOpen' -and (-not $target -or -not $target.IsEnabled)) {
            $msg=if ($script:Language -eq 'en') {'Installation folder not found. Use Locate to select it.'} else {'No se encontró la carpeta de instalación. Usá Localizar para seleccionarla.'}
            [void][System.Windows.MessageBox]::Show($msg)
        }
        if ($target -and $target.IsEnabled) {
            $target.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
            $sender.Items.Refresh()
        }
        $e.Handled=$true
    },$true)
    $window.FindName('CWPathCopy').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if ($row -and $script:ProgramsGrid.SelectedItems.Count -eq 1 -and $row.InstallLocation) { try { [System.Windows.Clipboard]::SetText([string]$row.InstallLocation) } catch { [void][System.Windows.MessageBox]::Show($_.Exception.Message) } }
    })
    Update-CWPathPanel
    $window.FindName('CWPathPick').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if (-not $row) { return }
        Add-Type -AssemblyName System.Windows.Forms
        $dialog=New-Object System.Windows.Forms.FolderBrowserDialog
        try { if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $row.InstallLocation=$dialog.SelectedPath; Update-CWPathPanel } } finally { $dialog.Dispose() }
    })
    $window.FindName('CWPathOpen').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if ($row -and $row.InstallLocation -and (Test-Path -LiteralPath $row.InstallLocation -PathType Container)) { Invoke-Item -LiteralPath $row.InstallLocation }
    })
    $window.FindName('CWPathCalc').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if ($row -and -not $script:CWSizeWorker) { Start-CWSizeScan -OnlyRow $row; Update-CWPathPanel }
    })
    $window.FindName('CWPathSave').Add_Click({
        $row=$script:ProgramsGrid.SelectedItem
        if (-not $row -or -not $row.InstallLocation) { return }
        try {
            $script:CWManualPaths[$row.RegistryPath]=$row.InstallLocation
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:CWManualPathFile))
            $script:CWManualPaths | ConvertTo-Json | Set-Content -LiteralPath $script:CWManualPathFile -Encoding UTF8 -ErrorAction Stop
            $script:MainWindow.FindName('CWPathValue').Text=$row.InstallLocation+$(if ($script:Language -eq 'en') {' (saved)'} else {' (guardado)'})
        } catch { [void][System.Windows.MessageBox]::Show($_.Exception.Message) }
    })

    $script:ProgramsGrid.Add_Loaded({ Set-CWProgramsPalette $script:MainWindow $script:IsDarkTheme })
    Set-CWProgramsPalette $window $script:IsDarkTheme
    $script:ProgramSearch = $window.FindName('ProgramSearch')
    $script:ProgramsCount = $window.FindName('ProgramsCount')
    $script:InstalledPrograms = @()
    Update-CWProgramsLanguage
    $window.FindName('BtnScanPrograms').Add_Click({
        $paths = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')
        $script:InstalledPrograms = @(Get-ItemProperty -Path $paths -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and $_.SystemComponent -ne 1 } | ForEach-Object {
            $sizeMB = if ($_.EstimatedSize -gt 0) { [double]$_.EstimatedSize / 1024 } else { $null }
            $sizeText = if ($null -eq $sizeMB) { 'N/D' } else { Format-CWProgramSize $sizeMB }
            $dateValue = [datetime]::MinValue
            $dateText = if ([datetime]::TryParseExact([string]$_.InstallDate,'yyyyMMdd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$dateValue)) { $dateValue.ToString('dd/MM/yyyy',[Globalization.CultureInfo]::InvariantCulture) } else { 'N/D' }
            $description = [string]$_.Comments
            if ([string]::IsNullOrWhiteSpace($description)) { $description = [string]$_.DisplayName }
            [pscustomobject]@{Name=[string]$_.DisplayName; SizeText=$sizeText; SizeOrigin=if ($sizeMB -gt 0) {'Registro'} else {'N/D'}; Description=$description; DateSort=$dateValue; Version=[string]$_.DisplayVersion; Publisher=[string]$_.Publisher; SizeMB=if ($_.EstimatedSize) { [math]::Round($_.EstimatedSize / 1024,1) } else { $null }; SizeColor=if (-not $_.EstimatedSize) { '#888888' } elseif ($_.EstimatedSize -lt 102400) { '#15803D' } elseif ($_.EstimatedSize -lt 512000) { '#65A30D' } elseif ($_.EstimatedSize -lt 1024000) { '#A16207' } else { '#DC2626' }; Date=$dateText; DateOrigin=if ($dateValue -eq [datetime]::MinValue) {'No disponible'} else {'Registro'}; Uninstall=[string]$_.UninstallString; NoRemove=$_.NoRemove; RegistryPath=[string]$_.PSPath; InstallLocation=[string]$_.InstallLocation; DisplayIcon=[string]$_.DisplayIcon}
        } | Sort-Object Name,Version,Publisher -Unique)
        foreach ($row in $script:InstalledPrograms) { if ($script:CWManualPaths.ContainsKey($row.RegistryPath)) { $row.InstallLocation=$script:CWManualPaths[$row.RegistryPath] } }
        $script:ProgramSearch.Text = ''
        $script:ProgramsGrid.ItemsSource = $script:InstalledPrograms
        $script:ProgramsCount.Text = [string]$script:InstalledPrograms.Count
        Update-CWProgramsLanguage
        Start-CWSizeScan
    })
    $script:ProgramSearch.Add_TextChanged({
        $query = $script:ProgramSearch.Text
        $script:ProgramsGrid.ItemsSource = @($script:InstalledPrograms | Where-Object { $_.Name.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0 })
        $script:ProgramsCount.Text = [string]$script:ProgramsGrid.Items.Count
    })
    $script:ProgramHistoryPath = Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\uninstall-history.json'
    try {
        New-Item -ItemType Directory -Path (Split-Path -Parent $script:ProgramHistoryPath) -Force -ErrorAction Stop | Out-Null
        if (-not (Test-Path -LiteralPath $script:ProgramHistoryPath)) {
            Set-Content -LiteralPath $script:ProgramHistoryPath -Value '[]' -Encoding UTF8 -ErrorAction Stop
        }
        $rawHistory = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ })
        $validHistory = @($rawHistory | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) })
        if ($rawHistory.Count -ne $validHistory.Count) {
            Copy-Item -LiteralPath $script:ProgramHistoryPath -Destination ($script:ProgramHistoryPath + '.backup-' + [guid]::NewGuid().ToString()) -ErrorAction Stop
            ConvertTo-Json -InputObject $validHistory -Depth 4 | Set-Content -LiteralPath $script:ProgramHistoryPath -Encoding UTF8 -ErrorAction Stop
        }
        Write-Log "History path: $script:ProgramHistoryPath" 'Gray'
    } catch { Write-Log "History initialization: $($_.Exception.Message)" 'Yellow' }
    $window.FindName('BtnProgramHistory').Add_Click({
        $english = $script:Language -eq 'en'
        $history = @()
        if (Test-Path -LiteralPath $script:ProgramHistoryPath) {
            try { $history = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) }) } catch { Write-Log $_.Exception.Message 'Yellow'; return }
        }
        $dialog = New-Object System.Windows.Window
        $dialog.Title = if ($english) { 'Uninstall history' } else { 'Historial de desinstalaciones' }
        $dialog.Width = 780; $dialog.Height = 480
        $dialog.Owner = $script:MainWindow
        $dialog.WindowStartupLocation = 'CenterOwner'
        $dialog.Background = '#101722'
        $panel = New-Object System.Windows.Controls.DockPanel
        $panel.Margin = '18'
        $heading = New-Object System.Windows.Controls.TextBlock
        $heading.Text = if ($english) { 'Uninstall history' } else { 'Historial de desinstalaciones' }
        $heading.FontSize = 24; $heading.FontWeight = 'Bold'; $heading.Foreground = '#D4AF37'; $heading.Margin = '0,0,0,12'
        [System.Windows.Controls.DockPanel]::SetDock($heading,'Top')
        [void]$panel.Children.Add($heading)
        $search = New-Object System.Windows.Controls.TextBox
        $search.Margin = '0,0,0,12'; $search.Padding = '8'
        $search.ToolTip = if ($english) { 'Search' } else { 'Buscar programa' }
        [System.Windows.Controls.DockPanel]::SetDock($search,'Top')
        [void]$panel.Children.Add($search)
        $scroll = New-Object System.Windows.Controls.ScrollViewer
        $scroll.VerticalScrollBarVisibility = 'Auto'
        $cards = New-Object System.Windows.Controls.StackPanel
        $scroll.Content = $cards
        [void]$panel.Children.Add($scroll)
        $render = {
            $cards.Children.Clear()
            if (@($history).Count -eq 0) {
                $empty = New-Object System.Windows.Controls.TextBlock
                $empty.Text = if ($english) { 'No recorded uninstallations yet.' } else { 'Todavia no hay desinstalaciones registradas.' }
                $empty.Foreground = '#AAB7C8'; $empty.Margin = '0,12,0,0'
                [void]$cards.Children.Add($empty)
            }
            foreach ($item in $history) {
                if ([string]$item.Name -notlike ('*'+$search.Text+'*')) { continue }
                $card = New-Object System.Windows.Controls.Border
                $card.Background = '#192536'; $card.CornerRadius = '8'; $card.Padding = '12'; $card.Margin = '0,0,0,8'
                $row = New-Object System.Windows.Controls.DockPanel
                $button = New-Object System.Windows.Controls.Button
                $button.Content = if ($english) { 'Reinstall' } else { 'Reinstalar' }
                $button.Foreground = '#4ADE80'; $button.Background = '#26354A'; $button.Padding = '12,8'; $button.Tag = $item
                [System.Windows.Controls.DockPanel]::SetDock($button,'Right')
                [void]$row.Children.Add($button)
                $button.Add_Click({
                    param($sender,$eventArgs)
                    $item = $sender.Tag
                    $name = ([string]$item.Name -replace '\s+(?:version|v)\s*\d[\d.]*\s*$','').Trim()
                    if (-not $name -or $name -match '[\x00-\x1F"]') { return }
                    $knownPackages = @{
                        'Discord'='Discord.Discord'
                        'OBS Studio'='OBSProject.OBSStudio'
                        'Steam'='Valve.Steam'
                        'Google Chrome'='Google.Chrome'
                        'Spotify'='Spotify.Spotify'
                        'WinRAR'='RARLab.WinRAR'
                        'Git'='Git.Git'
                    }
                    if ($name -match '^WinRAR(?:\s+(?:(?:\d+(?:[.,]\d+)*|x64|x86|32-bit|64-bit|beta|final|version|v|\([^)]*\))))*$' -or $name -match '^WinRAR\s+\([^)]*\)(?:\s+\d+(?:[.,]\d+)*)?$') {
                        $name = 'WinRAR'
                    }
                    if ($knownPackages.ContainsKey($name)) {
                        $id = $knownPackages[$name]
                        $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
                        if ($winget) {
                            $prompt = if ($script:Language -eq 'en') { "Install $name from WinGet ($id)? Review installer prompts." } else { "Reinstalar $name desde WinGet ($id)? Revisa los avisos del instalador." }
                            if ([System.Windows.MessageBox]::Show($prompt,'CW-WinOptimizer','YesNo','Question','No') -eq 'Yes') {
                                try {
                                    $result = & $winget.Source install --id $id --exact --source winget 2>&1 | Out-String
                                    $exit = $LASTEXITCODE
                                    $installed = $exit -eq 0
                                    if (-not $installed) {
                                        $check = & $winget.Source list --id $id --exact --source winget --disable-interactivity 2>&1 | Out-String
                                        $checkExit = $LASTEXITCODE
                                        $installed = ($checkExit -eq 0 -and $check -match [regex]::Escape($id))
                                    }
                                    if ($installed) { Write-Log "WinGet ($name): installed or already present" 'Green' }
                                    else { Write-Log "WinGet ($name): exit code $exit" 'Red' }
                                    if ($installed) {
                                        $historyPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CW-WinOptimizer\uninstall-history.json'
                                        if (-not (Test-Path -LiteralPath $historyPath -PathType Leaf)) {
                                            throw 'Reinstall completed, but uninstall history file was not found.'
                                        }
                                        $remaining = @(Get-Content -LiteralPath $historyPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object {
                                            $entryName = ([string]$_.Name -replace '\s+(?:version|v)\s*\d[\d.]*\s*$','').Trim()
                                            if ($entryName -match '^WinRAR(?:\s+(?:(?:\d+(?:[.,]\d+)*|x64|x86|32-bit|64-bit|beta|final|version|v|\([^)]*\))))*$' -or $entryName -match '^WinRAR\s+\([^)]*\)(?:\s+\d+(?:[.,]\d+)*)?$') { $entryName = 'WinRAR' }
                                            $entryName -ne $name
                                        })
                                        Copy-Item -LiteralPath $historyPath -Destination ($historyPath + '.reinstall-backup') -Force -ErrorAction Stop
                                        ConvertTo-Json -InputObject $remaining -Depth 4 | Set-Content -LiteralPath $historyPath -Encoding UTF8 -ErrorAction Stop
                                        $historyWindow = [System.Windows.Window]::GetWindow($sender)
                                        if ($historyWindow) { $historyWindow.Close() }
                                    }
                                    if ($installed) {
                                        $successText = if ($script:Language -eq 'en') { "$name is installed. History updated." } else { "$name instalado. Historial actualizado." }
                                        [void][System.Windows.MessageBox]::Show($successText,'WinGet')
                                    } else {
                                        [void][System.Windows.MessageBox]::Show(("Exit code: $exit" + [Environment]::NewLine + $result),'WinGet')
                                    }
                                } catch { Write-Log $_.Exception.Message 'Red'; [void][System.Windows.MessageBox]::Show($_.Exception.Message) }
                                return
                            }
                        }
                    }
                    $choice = New-Object System.Windows.Window
                    $choice.Title = 'Recovery / Recuperacion'
                    $choice.Width = 440; $choice.SizeToContent = 'Height'; $choice.WindowStartupLocation = 'CenterScreen'
                    $choice.Background = '#101722'
                    $stack = New-Object System.Windows.Controls.StackPanel
                    $stack.Margin = '16'
                    $english = $script:Language -eq 'en'
                    $title = New-Object System.Windows.Controls.TextBlock
                    $title.Text = $name; $title.Foreground = '#D4AF37'; $title.FontSize = 18; $title.TextWrapping = 'Wrap'; $title.Margin = '0,0,0,12'
                    [void]$stack.Children.Add($title)
                    foreach ($mode in @('winget','web','local')) {
                        $btn = New-Object System.Windows.Controls.Button
                        $btn.Tag = @{Mode=$mode;Name=$name}
                        $btn.Margin = '0,0,0,8'; $btn.Padding = '12,8'
                        $btn.Content = switch ($mode) {
                            'winget' { if ($english) { 'Search WinGet' } else { 'Buscar en WinGet' } }
                            'web' { if ($english) { 'Search for official website' } else { 'Buscar pagina oficial' } }
                            'local' { if ($english) { 'Locate local installer' } else { 'Seleccionar instalador local' } }
                        }
                        $btn.Add_Click({
                            param($sender,$eventArgs)
                            $data = $sender.Tag
                            try {
                                switch ($data.Mode) {
                                    'winget' {
                                        $winget = Get-Command winget.exe -CommandType Application -ErrorAction Stop
                                        $result = & $winget.Source search --name $data.Name --source winget --disable-interactivity 2>&1 | Out-String
                                        [void][System.Windows.MessageBox]::Show($result,'WinGet - verify package / verificar paquete')
                                    }
                                    'web' {
                                        $query = [uri]::EscapeDataString($data.Name + ' official website')
                                        Start-Process ('https://www.google.com/search?q=' + $query)
                                    }
                                    'local' {
                                        $picker = New-Object Microsoft.Win32.OpenFileDialog
                                        $picker.Filter = 'Installers (*.exe;*.msi)|*.exe;*.msi'
                                        if ($picker.ShowDialog() -eq $true) {
                                            $file = Get-Item -LiteralPath $picker.FileName -ErrorAction Stop
                                            if ($file.PSIsContainer -or $file.Extension -notin @('.exe','.msi')) { throw 'Invalid installer' }
                                            $signature = Get-AuthenticodeSignature -LiteralPath $file.FullName
                                            if ($signature.Status -ne 'Valid') {
                                                $english = $script:Language -eq 'en'
                                                $warning = New-Object System.Windows.Window
                                                $warning.Title = if ($english) { 'Installer verification' } else { 'Verificacion del instalador' }
                                                $warning.Width = 520; $warning.SizeToContent = 'Height'; $warning.WindowStartupLocation = 'CenterScreen'; $warning.Background = '#101722'
                                                $body = New-Object System.Windows.Controls.StackPanel
                                                $body.Margin = '20'
                                                $heading = New-Object System.Windows.Controls.TextBlock
                                                $heading.Text = ([string][char]0x26A0) + '  ' + $warning.Title
                                                $heading.Foreground = '#EAB308'; $heading.FontSize = 20; $heading.FontWeight = 'Bold'
                                                [void]$body.Children.Add($heading)
                                                $details = New-Object System.Windows.Controls.TextBlock
                                                $reason = switch ([string]$signature.Status) {
                                                    'NotSigned' { if ($english) { 'The file has no digital signature.' } else { 'El archivo no tiene firma digital.' } }
                                                    'HashMismatch' { if ($english) { 'The file does not match its signature.' } else { 'El archivo no coincide con su firma.' } }
                                                    'NotTrusted' { if ($english) { 'The signature is not trusted.' } else { 'La firma no es de confianza.' } }
                                                    default { if ($english) { 'Windows could not validate the signature.' } else { 'Windows no pudo validar la firma.' } }
                                                }
                                                $details.Text = $file.Name + [Environment]::NewLine + $reason + [Environment]::NewLine + $(if ($english) { 'Installation blocked. Obtain a trusted installer.' } else { 'Instalacion bloqueada. Obten un instalador de confianza.' })
                                                $details.Foreground = '#FFFFFF'; $details.TextWrapping = 'Wrap'; $details.Margin = '0,12,0,16'
                                                [void]$body.Children.Add($details)
                                                $info = New-Object System.Windows.Controls.Button
                                                $info.Content = if ($english) { 'Signature details' } else { 'Ver detalles de la firma' }
                                                $info.Padding = '12,8'; $info.Margin = '0,0,0,8'
                                                $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
                                                $hashBox = New-Object System.Windows.Controls.TextBox
                                                if ($signature.Status -eq 'NotSigned' -and $file.Name -eq 'FaceITDemoAutoManagerSetup.exe' -and $hash -eq 'D2AF909C7360BE4C7B23AE5D8A78CF58D6C4B1A4DE00E8B744A6EDD5F16088AA') {
                                                    $details.Text += [Environment]::NewLine + $(if ($english) { 'SHA-256 matches GitHub release v1.1.0. Signature remains unverified.' } else { 'SHA-256 coincide con la publicacion GitHub v1.1.0. Firma no verificada.' })
                                                }
                                                $hashBox.Text = $hash; $hashBox.IsReadOnly = $true; $hashBox.TextWrapping = 'Wrap'; $hashBox.Margin = '0,0,0,8'
                                                $hashBox.ToolTip = 'SHA-256'
                                                [void]$body.Children.Add($hashBox)
                                                $compare = New-Object System.Windows.Controls.TextBox
                                                $compare.Margin = '0,0,0,8'
                                                $compare.ToolTip = if ($english) { 'Paste SHA-256 published by the official developer' } else { 'Pega el SHA-256 publicado por el desarrollador oficial' }
                                                [void]$body.Children.Add($compare)
                                                $check = New-Object System.Windows.Controls.Button
                                                $check.Content = if ($english) { 'Compare SHA-256' } else { 'Comparar SHA-256' }
                                                $check.Tag = @{Input=$compare;Hash=$hash;English=$english}
                                                $check.Margin = '0,0,0,8'
                                                $check.Add_Click({
                                                    param($sender,$eventArgs)
                                                    $d = $sender.Tag
                                                    $expected = $d.Input.Text.Trim()
                                                    $msg = if ($expected -notmatch '^[0-9a-fA-F]{64}$') { 'SHA-256 invalido / Invalid SHA-256' } elseif ($expected -eq $d.Hash) { 'Hash coincide / Hash matches. Verify official source. Signature protection remains active.' } else { 'Hash no coincide / Hash mismatch' }
                                                    [void][System.Windows.MessageBox]::Show($msg,'SHA-256')
                                                })
                                                [void]$body.Children.Add($check)
                                                $info.Tag = "$($file.FullName)" + [Environment]::NewLine + "$($signature.Status)" + [Environment]::NewLine + "$($signature.StatusMessage)"
                                                $info.Add_Click({ param($sender,$eventArgs) [void][System.Windows.MessageBox]::Show([string]$sender.Tag,'Authenticode') })
                                                [void]$body.Children.Add($info)
                                                $close = New-Object System.Windows.Controls.Button
                                                $close.Content = if ($english) { 'Close' } else { 'Cerrar' }
                                                $close.IsCancel = $true; $close.Padding = '12,8'
                                                [void]$body.Children.Add($close)
                                                $warning.Content = $body
                                                [void]$warning.ShowDialog()
                                                return
                                            }
                                            $publisher = $signature.SignerCertificate.Subject
                                            $prompt = "Install / Instalar: $($file.FullName)" + [Environment]::NewLine + "Publisher / Fabricante: $publisher"
                                            $confirm = New-Object System.Windows.Window
                                            $confirm.Title = 'CW-WinOptimizer'
                                            $confirm.Width = 520; $confirm.SizeToContent = 'Height'; $confirm.WindowStartupLocation = 'CenterScreen'
                                            $confirm.Background = '#101722'
                                            $body = New-Object System.Windows.Controls.StackPanel
                                            $body.Margin = '20'
                                            $heading = New-Object System.Windows.Controls.TextBlock
                                            $heading.Text = if ($script:Language -eq 'en') { 'Confirm installation' } else { 'Confirmar instalacion' }
                                            $heading.Foreground = '#D4AF37'; $heading.FontSize = 22; $heading.FontWeight = 'Bold'
                                            [void]$body.Children.Add($heading)
                                            $details = New-Object System.Windows.Controls.TextBlock
                                            $details.Text = $prompt; $details.Foreground = '#FFFFFF'; $details.TextWrapping = 'Wrap'; $details.Margin = '0,12,0,16'
                                            [void]$body.Children.Add($details)
                                            $buttons = New-Object System.Windows.Controls.StackPanel
                                            $buttons.Orientation = 'Horizontal'; $buttons.HorizontalAlignment = 'Right'
                                            $cancel = New-Object System.Windows.Controls.Button
                                            $cancel.Content = if ($script:Language -eq 'en') { 'Cancel' } else { 'Cancelar' }
                                            $cancel.IsCancel = $true; $cancel.Padding = '16,10'; $cancel.Margin = '0,0,8,0'
                                            [void]$buttons.Children.Add($cancel)
                                            $install = New-Object System.Windows.Controls.Button
                                            $install.Content = ([string][char]0x2193) + '  ' + $(if ($script:Language -eq 'en') { 'Install' } else { 'Instalar' })
                                            $install.Background = '#163B29'; $install.Foreground = '#4ADE80'; $install.FontWeight = 'Bold'; $install.Padding = '20,10'
                                            $install.Tag = $confirm
                                            $install.Add_Click({ param($sender,$eventArgs) $sender.Tag.DialogResult = $true })
                                            [void]$buttons.Children.Add($install)
                                            [void]$body.Children.Add($buttons)
                                            $confirm.Content = $body
                                            if ($confirm.ShowDialog() -eq $true) {
                                                if ($file.Extension -eq '.msi') {
                                                    Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\msiexec.exe') -ArgumentList ('/i "' + $file.FullName + '"') -ErrorAction Stop
                                                } else {
                                                    Start-Process -FilePath $file.FullName -ErrorAction Stop
                                                }
                                            }
                                        }
                                    }
                                }
                            } catch { Write-Log $_.Exception.Message 'Red'; [void][System.Windows.MessageBox]::Show($_.Exception.Message) }
                        })
                        [void]$stack.Children.Add($btn)
                    }
                    $choice.Content = $stack
                    [void]$choice.ShowDialog()
                })
                $icon = New-Object System.Windows.Controls.TextBlock
                $icon.Text = [string][char]0x25A3; $icon.FontSize = 28; $icon.Foreground = '#94A3B8'; $icon.Margin = '0,0,12,0'
                [System.Windows.Controls.DockPanel]::SetDock($icon,'Left')
                [void]$row.Children.Add($icon)
                $details = New-Object System.Windows.Controls.StackPanel
                $name = New-Object System.Windows.Controls.TextBlock
                $name.Text = $item.Name; $name.Foreground = '#FFFFFF'; $name.FontWeight = 'Bold'; $name.FontSize = 15; $name.TextWrapping = 'Wrap'
                [void]$details.Children.Add($name)
                $meta = New-Object System.Windows.Controls.TextBlock
                $status = if ($item.Status -eq 'Pending verification') { if ($english) { 'Pending verification' } else { 'Pendiente de verificar' } } elseif ($english) { 'Uninstalled' } else { 'Desinstalado' }
                $meta.Text = "$($item.SizeText) | $status | $($item.RemovedAt)"; $meta.Foreground = '#AAB7C8'; $meta.TextWrapping = 'Wrap'
                [void]$details.Children.Add($meta)
                [void]$row.Children.Add($details)
                $card.Child = $row
                [void]$cards.Children.Add($card)
            }
        }.GetNewClosure()
        $search.Add_TextChanged({ & $render }.GetNewClosure())
        & $render
        $dialog.Content = $panel
        [void]$dialog.ShowDialog()
    })
    $window.FindName('BtnOpenInstalledApps').Add_Click({
        $selected = @($script:ProgramsGrid.SelectedItems)
        if ($selected.Count -eq 0) { return }
        $names = ($selected | ForEach-Object Name) -join [Environment]::NewLine
        if ([System.Windows.MessageBox]::Show($names,'Confirmar desinstalacion / Confirm uninstall','YesNo','Warning') -ne 'Yes') { return }
        try { New-RestorePointIfNeeded } catch { return }
        foreach ($app in $selected) {
            try {
                if ($app.NoRemove -eq 1 -or $app.Name -match 'Microsoft Visual C\+\+|Microsoft.*Runtime|Windows.*Update|Microsoft Edge WebView|Driver|Controlador|Security Update') { throw 'Protected component' }
                $command = [Environment]::ExpandEnvironmentVariables($app.Uninstall).Trim()
                if ($command -match '^"?msiexec(?:\.exe)?"?\s+[/\-][IX]\s*(\{[0-9A-Fa-f-]{36}\})\s*$') {
                    $exe = Join-Path $env:SystemRoot 'System32\msiexec.exe'
                    $arguments = '/x ' + $Matches[1]
                } elseif ($command -match '^"([^"]+\.exe)"(?:\s+(.*))?$' -or $command -match '^([A-Za-z]:\\[^"]*?\.exe)(?:\s+(.*))?$') {
                    $exe = $Matches[1]
                    $arguments = $Matches[2]
                    if ($exe -notmatch '^[A-Za-z]:\\' -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Uninstaller not found' }
                    if ($exe -match '\\(?:cmd|powershell|pwsh|rundll32|regsvr32|wscript|cscript|mshta|msiexec)\.exe$') { throw 'Unsupported uninstaller' }
                } else { throw 'Unsupported uninstall command' }
                $params = @{FilePath=$exe; Wait=$true; PassThru=$true; ErrorAction='Stop'}
                if ($arguments) { $params.ArgumentList = $arguments }
                $process = Start-Process @params
                Write-Log "Uninstall: $($app.Name) - Exit code: $($process.ExitCode)" 'Gray'
                if ($process.ExitCode -in @(0,1641,3010) -or ($app.RegistryPath -and -not (Test-Path -LiteralPath $app.RegistryPath))) {
                    try {
                        $history = @()
                        if (Test-Path -LiteralPath $script:ProgramHistoryPath) { $history = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) }) }
                        $history += [pscustomobject]@{Name=$app.Name;Version=$app.Version;Publisher=$app.Publisher;SizeText=$app.SizeText;RemovedAt=(Get-Date -Format 'dd/MM/yyyy HH:mm'); Status=if ($app.RegistryPath -and -not (Test-Path -LiteralPath $app.RegistryPath)) { 'Verified' } else { 'Pending verification' }}
                        New-Item -ItemType Directory -Path (Split-Path -Parent $script:ProgramHistoryPath) -Force -ErrorAction Stop | Out-Null
                        ConvertTo-Json -InputObject @($history) -Depth 4 | Set-Content -LiteralPath $script:ProgramHistoryPath -Encoding UTF8 -ErrorAction Stop
                        Write-Log "History saved: $($app.Name)" 'Gray'
                    } catch { Write-Log "History: $($_.Exception.Message)" 'Yellow' }
                }
                if ($process.ExitCode -eq 0 -and $app.RegistryPath -and (Test-Path -LiteralPath $app.RegistryPath)) {
                    $entry = Get-ItemProperty -LiteralPath $app.RegistryPath -ErrorAction Stop
                    $nativeKey = (Get-Item -LiteralPath $app.RegistryPath -ErrorAction Stop).Name
                    if ($nativeKey -match '^HKEY_(LOCAL_MACHINE|CURRENT_USER)\\SOFTWARE\\(?:WOW6432Node\\)?Microsoft\\Windows\\CurrentVersion\\Uninstall\\[^\\]+$' -and $entry.DisplayName -eq $app.Name -and $entry.UninstallString -eq $app.Uninstall -and $entry.SystemComponent -ne 1 -and $entry.NoRemove -ne 1 -and -not $entry.WindowsInstaller -and -not $entry.ParentKeyName) {
                        $prompt = if ($script:Language -eq 'en') { 'Possible leftover uninstall entry. Remove only if the program is fully uninstalled? A registry backup will be saved.' } else { 'Posible registro residual de desinstalacion. Eliminar solo si el programa ya no esta instalado? Se guardara una copia del registro.' }
                        if ([System.Windows.MessageBox]::Show(($prompt + [Environment]::NewLine + $nativeKey),'CW-WinOptimizer','YesNo','Warning') -eq 'Yes') {
                            $backupDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'CW-WinOptimizer-RegistryBackups'
                            New-Item -ItemType Directory -Path $backupDir -Force -ErrorAction Stop | Out-Null
                            $backup = Join-Path $backupDir ([guid]::NewGuid().ToString() + '.reg')
                            & (Join-Path $env:SystemRoot 'System32\reg.exe') export $nativeKey $backup /y | Out-Null
                            if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $backup -PathType Leaf)) { throw 'Registry backup failed; cleanup cancelled' }
                            $children = @(Get-ChildItem -LiteralPath $app.RegistryPath -ErrorAction Stop)
                            if ($children.Count -ne 0) { throw 'Registry entry contains subkeys; cleanup skipped' }
                            Remove-Item -LiteralPath $app.RegistryPath -ErrorAction Stop
                            Write-Log "Registry backup: $backup" 'Green'
                        }
                    }
                }
                if ($process.ExitCode -eq 0 -and $app.InstallLocation -and (Test-Path -LiteralPath $app.InstallLocation -PathType Container)) {
                    $folder = Get-Item -LiteralPath $app.InstallLocation -Force -ErrorAction Stop
                    $full = $folder.FullName.TrimEnd('\')
                    $roots = @($env:ProgramFiles, [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) | Where-Object { $_ }
                    $allowed = @($roots | Where-Object { [IO.Path]::GetDirectoryName($full) -eq $_.TrimEnd('\') }).Count -gt 0
                    $protected = $folder.Name -match '^(Common Files|Windows.*|Microsoft.*|Internet Explorer|ModifiableWindowsApps|Uninstall Information|dotnet|Reference Assemblies|MSBuild|NVIDIA.*|AMD.*|Intel.*)$'
                    $sameName = $folder.Name -eq $app.Name
                    if ($allowed -and -not $protected -and -not ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                        $others = @(Get-ItemProperty -Path @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') -ErrorAction SilentlyContinue | Where-Object { $_.InstallLocation -and $_.InstallLocation.TrimEnd('\').StartsWith($full,[StringComparison]::OrdinalIgnoreCase) })
                        if ($others.Count -eq 0) {
                            $items = @(Get-ChildItem -LiteralPath $full -Force -Recurse -ErrorAction Stop)
                            if (@($items | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count -eq 0) {
                                $prompt = if ($script:Language -eq 'en') { 'Remaining installation folder. Move to Recycle Bin? Review first; it may contain personal files.' } else { 'Carpeta residual. Mover a la Papelera? Revisa primero: puede contener archivos personales.' }
                                if (-not $sameName) {
                                    $prompt += [Environment]::NewLine + 'Registered program / Programa: ' + $app.Name + [Environment]::NewLine + 'Folder name differs. Verify ownership / Verifica que pertenezca al programa.'
                                }
                                if ([System.Windows.MessageBox]::Show(($prompt + [Environment]::NewLine + $full),'CW-WinOptimizer','YesNo','Warning','No') -eq 'Yes') {
                                    Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
                                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($full,[Microsoft.VisualBasic.FileIO.UIOption]::AllDialogs,[Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin,[Microsoft.VisualBasic.FileIO.UICancelOption]::ThrowException)
                                    if (Test-Path -LiteralPath $full) { Write-Log "Folder remains: $full" 'Yellow' } else { Write-Log "Moved to Recycle Bin: $full" 'Green' }
                                }
                            } else { Write-Log "Folder contains links; review only: $full" 'Yellow' }
                        } else { Write-Log "Folder still registered; review only: $full" 'Yellow' }
                    } else {
                        Write-Log "Folder review: $full | Registered name: $($app.Name) | Folder name: $($folder.Name) | Allowed root: $allowed | Protected: $protected | Exact name: $sameName | Reparse point: $([bool]($folder.Attributes -band [IO.FileAttributes]::ReparsePoint))" 'Yellow'
                        if ($allowed -and -not $protected -and -not ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                            if ([System.Windows.MessageBox]::Show("Abrir carpeta para revisar su contenido? / Open folder for review?"+[Environment]::NewLine+$full,'CW-WinOptimizer','YesNo','Question') -eq 'Yes') {
                                Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList ('"' + $full + '"')
                            }
                        }
                    }
                }
            } catch { Write-Log "$($app.Name): $($_.Exception.Message)" 'Red' }
        }
        $script:MainWindow.FindName('BtnScanPrograms').RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Button]::ClickEvent)))
    })

    $btnApply.Add_Click({ Invoke-Apply })
    # Registrar el boton antes de inicializar el idioma para que Set-CWLanguage lo actualice.
    $script:LanguageToggle = $languageToggle
    Set-CWLanguage -Language (Resolve-CWLanguage)
    $btnUndo.Add_Click({ Invoke-UndoSelected })
    $btnUndoAll.Add_Click({ Invoke-UndoAllFromLog })
    $btnBloatAll.Add_Click({
        $msg = 'Seguro que quieres desinstalar TODO el bloatware (pestana Desbloat)?'
        if ([System.Windows.MessageBox]::Show($msg, 'Confirmar', 'YesNo', 'Warning') -eq 'Yes') {
            Invoke-UninstallAllBloat
        }
    })

    if ($btnExportReport) { $btnExportReport.Add_Click({ Export-CWSystemReport }) }
    if ($btnExportSettings) { $btnExportSettings.Add_Click({ Export-CWAppSettings }) }
    if ($btnImportSettings) { $btnImportSettings.Add_Click({ Import-CWAppSettings }) }
    if ($languageToggle) {
        Register-CWLanguageGesture $languageToggle $false
    }

    $btnCleanTemp.Add_Click({
        $msg = 'Se eliminaran archivos de las carpetas temporales de Windows y del usuario. Los archivos en uso se omitiran. Descargas, Documentos y Papelera no se tocaran. Continuar?'
        if ([System.Windows.MessageBox]::Show($msg, 'Confirmar limpieza', 'YesNo', 'Warning') -eq 'Yes') { Invoke-CleanTemporaryFiles }
    })

    $script:InventoryPath = Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\program-inventory.json'
    $script:InventoryCheck = {
        try {
            $roots = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
            $current = @(foreach ($root in $roots) {
                if (-not (Test-Path -LiteralPath $root)) { continue }
                foreach ($key in Get-ChildItem -LiteralPath $root -ErrorAction Stop) {
                    $p = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop
                    if (-not $p.DisplayName -or $p.SystemComponent -eq 1 -or $p.ParentKeyName) { continue }
                    $size = if ($p.EstimatedSize -gt 0) { '{0:N1} MB' -f ($p.EstimatedSize / 1024) } else { 'N/D' }
                    [pscustomobject]@{Name=[string]$p.DisplayName;Publisher=[string]$p.Publisher;Version=[string]$p.DisplayVersion;SizeText=$size}
                }
            })
            if ($current.Count -eq 0) { return }
            if (Test-Path -LiteralPath $script:InventoryPath) {
                $previous = @(Get-Content -LiteralPath $script:InventoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) })
                $history = @(Get-Content -LiteralPath $script:ProgramHistoryPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $_.Name -is [string] -and -not [string]::IsNullOrWhiteSpace($_.Name) })
                $names = @{}; foreach ($p in $current) { $names[$p.Name] = $true }
                $changed = $false
                foreach ($old in $previous) {
                    if (-not $old.Name -or $names.ContainsKey($old.Name)) { continue }
                    if (@($history | Where-Object { $_.Name -eq $old.Name -and $_.Version -eq $old.Version }).Count -gt 0) { continue }
                    $history += [pscustomobject]@{Name=$old.Name;Publisher=$old.Publisher;Version=$old.Version;SizeText=$old.SizeText;RemovedAt=(Get-Date -Format 'dd/MM/yyyy HH:mm');Status='Pending verification'}
                    $changed = $true
                    Write-Log "External removal candidate: $($old.Name)" 'Gray'
                }
                if ($changed) { ConvertTo-Json -InputObject @($history) -Depth 4 | Set-Content -LiteralPath $script:ProgramHistoryPath -Encoding UTF8 -ErrorAction Stop }
            }
            ConvertTo-Json -InputObject @($current) -Depth 4 | Set-Content -LiteralPath $script:InventoryPath -Encoding UTF8 -ErrorAction Stop
        } catch { Write-Log "Inventory: $($_.Exception.Message)" 'Yellow' }
    }
    & $script:InventoryCheck
    $script:InventoryTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:InventoryTimer.Interval = [TimeSpan]::FromSeconds(60)
    $script:InventoryTimer.Add_Tick({ & $script:InventoryCheck })
    $script:InventoryTimer.Start()

    Update-SystemDashboard
    Update-CpuLoad
    $script:CpuLoadTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:CpuLoadTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:CpuLoadTimer.Add_Tick({ if ($script:MainTabsControl.SelectedIndex -eq 0 -and $script:MainWindow.WindowState -ne 'Minimized') { Update-CpuLoad } })
    $script:CpuLoadTimer.Start()

    $script:DashboardTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:DashboardTimer.Interval = [TimeSpan]::FromSeconds(2)
    $script:DashboardTimer.Add_Tick({ if ($script:MainTabsControl.SelectedIndex -eq 0 -and $script:MainWindow.WindowState -ne 'Minimized') { Update-SystemDashboard } })
    $script:DashboardTimer.Start()

    $script:ClockTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:ClockTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:ClockTimer.Add_Tick({ Update-CWClock })
    $script:ClockTimer.Start()
    $script:ActivityLed = $window.FindName('ActivityLed')
    $pulse = New-Object System.Windows.Media.Animation.DoubleAnimation
    $pulse.From = 0.35
    $pulse.To = 1.0
    $pulse.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(850))
    $pulse.AutoReverse = $true
    $pulse.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $pulse.EasingFunction = New-Object System.Windows.Media.Animation.SineEase
    $pulse.EasingFunction.EasingMode = 'EaseInOut'
    $script:ActivityLed.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $pulse)
    $script:ActivityTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:ActivityTimer.Interval = [TimeSpan]::FromSeconds(1)
    $script:ShowActivityDiagnostics = {
        if (-not $script:ActivityLastError) { return }
        $en = $script:Language -eq 'en'
        $dialog = New-Object System.Windows.Window
        $dialog.Title = if ($en) { 'Error diagnostics' } else { 'Diagnostico de errores' }
        $dialog.Width = 650
        $dialog.Height = 420
        $dialog.Owner = $script:MainWindow
        $dialog.WindowStartupLocation = 'CenterOwner'
        $panel = New-Object System.Windows.Controls.DockPanel
        $panel.Margin = '16'
        $buttons = New-Object System.Windows.Controls.StackPanel
        $buttons.Orientation = 'Horizontal'
        [System.Windows.Controls.DockPanel]::SetDock($buttons, 'Bottom')
        $copy = New-Object System.Windows.Controls.Button
        $copy.Content = if ($en) { 'Copy errors' } else { 'Copiar errores' }
        $copy.Padding = '12,6'
        $close = New-Object System.Windows.Controls.Button
        $close.Content = if ($en) { 'Close' } else { 'Cerrar' }
        $close.Padding = '12,6'
        $close.IsCancel = $true
        [void]$buttons.Children.Add($copy)
        [void]$buttons.Children.Add($close)
        [void]$panel.Children.Add($buttons)
        $details = New-Object System.Windows.Controls.TextBox
        $details.IsReadOnly = $true
        $details.TextWrapping = 'Wrap'
        $details.VerticalScrollBarVisibility = 'Auto'
        $details.Margin = '0,0,0,12'
        $details.Text = (@($script:ActivityErrors | Sort-Object Date -Descending | ForEach-Object {
            $severity = if ($_.Severity -eq 'Red') { 'Error' } elseif ($en) { 'Warning' } else { 'Advertencia' }
            "$($_.Date) | $severity | $($_.Component)" + [Environment]::NewLine + $_.Message
        }) -join ([Environment]::NewLine + [Environment]::NewLine))
        $copy.Add_Click({ try { [System.Windows.Clipboard]::SetText($details.Text) } catch { [void][System.Windows.MessageBox]::Show($_.Exception.Message) } }.GetNewClosure())
        [void]$panel.Children.Add($details)
        $dialog.Content = $panel
        [void]$dialog.ShowDialog()
    }
    $script:ActivityLed.Add_MouseLeftButtonUp({ & $script:ShowActivityDiagnostics })
    $window.FindName('ActivityStatus').Add_MouseLeftButtonUp({ & $script:ShowActivityDiagnostics })
    $script:ActivityTipKey = ''
    $script:UpdateActivityTip = {
        param([bool]$failed)
        $en = $script:Language -eq 'en'
        $key = "$failed|$en|$($script:ActivityLastError)"
        if ($script:ActivityTipKey -eq $key) { return }
        $script:ActivityTipKey = $key
        foreach ($target in @($script:ActivityLed, $script:MainWindow.FindName('ActivityStatus'))) {
            $tip = New-Object System.Windows.Controls.ToolTip
            $tip.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#252525')
            $tip.Foreground = [System.Windows.Media.Brushes]::White
            $tip.Padding = '12'
            $stack = New-Object System.Windows.Controls.StackPanel
            $stack.MaxWidth = 360
            $heading = New-Object System.Windows.Controls.TextBlock
            $heading.FontWeight = 'Bold'
            $heading.Text = if ($en) { 'Optimizer status' } else { 'Estado del optimizador' }
            $body = New-Object System.Windows.Controls.TextBlock
            $body.TextWrapping = 'Wrap'
            $body.Margin = '0,6,0,6'
            $body.Text = if ($failed) { $script:ActivityLastError } elseif ($en) { 'No errors detected during the current session.' } else { 'No se han detectado errores durante la sesion actual.' }
            $foot = New-Object System.Windows.Controls.TextBlock
            $foot.TextWrapping = 'Wrap'
            $foot.Foreground = if ($failed) { [System.Windows.Media.Brushes]::Salmon } else { [System.Windows.Media.Brushes]::LightGreen }
            $foot.Text = if ($failed) { if ($en) { 'Click to view diagnostics' } else { 'Haz clic para consultar el diagnostico' } } else { if ($en) { 'Normal operation' } else { 'Funcionamiento normal' } }
            [void]$stack.Children.Add($heading)
            [void]$stack.Children.Add($body)
            [void]$stack.Children.Add($foot)
            $tip.Content = $stack
            $target.ToolTip = $tip
        }
    }
    $script:ActivityTimer.Add_Tick({
        $status = $script:MainWindow.FindName('ActivityStatus')
        if ($status) {
            if ($script:ActivityLastError) {
                $detail = $script:ActivityLastError
                $status.Text = if ($script:Language -eq 'en') { 'Error detected' } else { 'Error detectado' }
                $status.Foreground = if ($script:IsDarkTheme) { [System.Windows.Media.Brushes]::Salmon } else { [System.Windows.Media.Brushes]::DarkRed }
                $status.Cursor = [System.Windows.Input.Cursors]::Hand
                $script:ActivityLed.Cursor = [System.Windows.Input.Cursors]::Hand

                $script:ActivityLed.Fill = [System.Windows.Media.Brushes]::Red
                $script:ActivityLed.Effect.Color = [System.Windows.Media.Colors]::Red
                & $script:UpdateActivityTip $true
            } else {
                $script:ActivityLed.Fill = [System.Windows.Media.Brushes]::LimeGreen
                $script:ActivityLed.Effect.Color = [System.Windows.Media.Colors]::LimeGreen
                & $script:UpdateActivityTip $false
                $status.Cursor = [System.Windows.Input.Cursors]::Arrow
                $script:ActivityLed.Cursor = [System.Windows.Input.Cursors]::Arrow

                $status.Text = if ($script:Language -eq 'en') { 'Everything is working correctly' } else { 'Todo funciona correctamente' }
                $status.Foreground = if ($script:IsDarkTheme) { [System.Windows.Media.Brushes]::LightGreen } else { [System.Windows.Media.Brushes]::ForestGreen }
            }
        }
    })
    $script:ActivityTimer.Start()



    $script:CWMusicEnabled = $false # Temporary feature switch
    $window.FindName("CWMusicPanel").Visibility = if ($script:CWMusicEnabled) {"Visible"} else {"Collapsed"}
    if ($script:CWMusicEnabled) {
    # Native MCI waveaudio: no Windows Media Player dependency.
    $script:MusicPlaying = $false
    $script:MusicPath = $null
    $script:MusicName = 'Music'
    $script:CurrentTrack = 0
    $script:MusicTitle = $window.FindName('MusicTitle')
    $script:MusicPlay = $window.FindName('MusicPlay')
    $script:MusicMute = $window.FindName('MusicMute')
    $script:MusicPercent = $window.FindName('MusicPercent')
    $script:CWAudioReady = $false
    $script:CWAudioOpen = $false
    $script:CWAudioMuted = $false
    $script:CWAudioVolume = 20
    try {
        if (-not ('CWNativeAudio' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class CWNativeAudio {
    [DllImport("winmm.dll", CharSet=CharSet.Unicode)]
    public static extern int mciSendString(string command, StringBuilder result, int length, IntPtr callback);
    [DllImport("winmm.dll")]
    public static extern int waveOutSetVolume(IntPtr device, uint volume);
}
'@ -ErrorAction Stop
        }
        $script:CWAudioReady = $true
    } catch { $script:MusicTitle.Text = 'Audio unavailable' }
    function script:Invoke-CWAudioCommand([string]$Command) {
        if (-not $script:CWAudioReady) { return -1 }
        return [CWNativeAudio]::mciSendString($Command,$null,0,[IntPtr]::Zero)
    }
    function script:Stop-CWNativeAudio {
        if ($script:CWAudioOpen) { [void](Invoke-CWAudioCommand 'close cwmusic') }
        $script:CWAudioOpen = $false
        $script:MusicPlaying = $false
    }
    function script:Set-CWNativeVolume {
        if ($script:CWAudioOpen) {
            $level = if ($script:CWAudioMuted) { 0 } else { [int]($script:CWAudioVolume * 10) }
            [void](Invoke-CWAudioCommand "setaudio cwmusic volume to $level")
        }
    }
    $script:StartMusic = {
        if (-not $script:CWAudioReady -or -not $script:MusicPath -or -not (Test-Path -LiteralPath $script:MusicPath -PathType Leaf)) { return }
        Stop-CWNativeAudio
        $resolvedAudio = (Get-Item -LiteralPath $script:MusicPath).FullName
        $audioType = if ([IO.Path]::GetExtension($resolvedAudio) -eq '.mp3') { 'mpegvideo' } else { 'waveaudio' }
        $command = 'open "' + $resolvedAudio + '" type ' + $audioType + ' alias cwmusic'
        if ((Invoke-CWAudioCommand $command) -ne 0) { $script:MusicTitle.Text = 'Audio unavailable'; return }
        $script:CWAudioOpen = $true
        Set-CWNativeVolume
        if ((Invoke-CWAudioCommand 'play cwmusic from 0') -eq 0) {
            $script:MusicPlaying = $true
            if ($script:CWAudioMuted) { [void](Invoke-CWAudioCommand 'pause cwmusic') }
            $script:MusicPlay.Content = 'Pause'
            $script:MusicTitle.Text = $script:MusicName
        } else { Stop-CWNativeAudio; $script:MusicTitle.Text = 'Audio unavailable' }
    }
    $script:CWAudioTimer = New-Object Windows.Threading.DispatcherTimer
    $script:CWAudioTimer.Interval = [TimeSpan]::FromMilliseconds(500)
    $script:CWAudioTimer.Add_Tick({
        if ($script:MusicPlaying -and $script:CWAudioOpen -and -not $script:CWAudioMuted) {
            $result = New-Object Text.StringBuilder 64
            if ([CWNativeAudio]::mciSendString('status cwmusic mode',$result,64,[IntPtr]::Zero) -eq 0 -and $result.ToString() -eq 'stopped') {
                if ((Invoke-CWAudioCommand 'play cwmusic from 0') -ne 0) { Stop-CWNativeAudio; $script:MusicPlay.Content = 'Play' }
            }
        }
    })
    $script:CWAudioTimer.Start()
    $script:MusicPlay.Add_Click({
        if ($script:MusicPlaying) { [void](Invoke-CWAudioCommand 'pause cwmusic'); $script:MusicPlaying = $false; $script:MusicPlay.Content = 'Play' }
        elseif ($script:CWAudioOpen) {
            if ((Invoke-CWAudioCommand 'play cwmusic') -eq 0) { $script:MusicPlaying = $true; if ($script:CWAudioMuted) { [void](Invoke-CWAudioCommand 'pause cwmusic') }; $script:MusicPlay.Content = 'Pause' }
        } else { & $script:SelectBuiltInMusic $script:CurrentTrack }
    })
    $script:MusicMute.Add_Click({
        $script:CWAudioMuted = -not $script:CWAudioMuted
        if ($script:CWAudioOpen -and $script:MusicPlaying) {
            if ($script:CWAudioMuted) { [void](Invoke-CWAudioCommand 'pause cwmusic') }
            else { [void](Invoke-CWAudioCommand 'play cwmusic') }
        }
        $script:MusicMute.Content = if ($script:CWAudioMuted) { 'Unmute' } else { 'Mute' }
    })
    $window.FindName('MusicVolume').Add_ValueChanged({
        param($sender,$eventArgs)
        $script:CWAudioVolume = $sender.Value
        Set-CWNativeVolume
        $script:MusicPercent.Text = ('{0:0}%' -f $sender.Value)
    })
    $script:SelectBuiltInMusic = {
    param([int]$track = 4)
    $track = 4
    $script:CurrentTrack = $track
    $names = @('RKT - Cumbia')
    if ($track -eq 4) {
        $rktPath = Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\Rkt.mp3'
        try {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($rktPath))
            if (-not (Test-Path -LiteralPath $rktPath -PathType Leaf)) {
                $rktTemp = $rktPath + '.tmp'
                Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/chrisforj/CW-WinOptimizer/main/Rkt.mp3' -OutFile $rktTemp -TimeoutSec 30 -ErrorAction Stop
                Move-Item -LiteralPath $rktTemp -Destination $rktPath -Force
            }
            $script:MusicPath = $rktPath
            $script:MusicName = $names[0]
            & $script:StartMusic
            Set-Content -LiteralPath (Join-Path $env:LOCALAPPDATA 'CW-WinOptimizer\music-track-v9.13.9.txt') -Value $track -ErrorAction SilentlyContinue
        } catch { Write-Log ("RKT audio: " + $_.Exception.Message) 'Yellow' }
        return
    }
    }
    $trackIndex = 4
    $script:MusicPopup = $window.FindName('MusicPopup')
    $window.FindName('MusicOpen').Add_Click({ $script:MusicPopup.IsOpen = -not $script:MusicPopup.IsOpen })
    $window.FindName('MusicPrev').Add_Click({ & $script:SelectBuiltInMusic 4 })
    $window.FindName('MusicNext').Add_Click({ & $script:SelectBuiltInMusic 4 })
    $musicMenu = $window.FindName('MusicTracks')
    $musicMenu.Content = 'Elegir pista / Choose track'
    $musicMenu.Add_Click({
        param($sender,$e)
        $menu = New-Object System.Windows.Controls.ContextMenu
        $names = @('RKT - Cumbia')
        for ($j=0; $j -lt $names.Count; $j++) {
            $item = New-Object System.Windows.Controls.MenuItem
            $item.Header = $names[$j]
            $item.Tag = 4
            $item.Add_Click({ param($sender,$e) & $script:SelectBuiltInMusic ([int]$sender.Tag) })
            [void]$menu.Items.Add($item)
        }
        $menu.PlacementTarget = $sender
        $menu.IsOpen = $true
    })
    & $script:SelectBuiltInMusic $trackIndex
    }

    $window.Add_Closed({
        if ($script:CWAudioTimer) { $script:CWAudioTimer.Stop() }
        if ($script:CWMusicEnabled) { Stop-CWNativeAudio }
        if ($script:ActivityTimer) { $script:ActivityTimer.Stop() }
        if ($script:InventoryTimer) { $script:InventoryTimer.Stop() }
        if ($script:ClockTimer) { $script:ClockTimer.Stop() }
        if ($script:CWDisksAuto) { $script:CWDisksAuto.Stop() }
        if ($script:CWDisksTimer) { $script:CWDisksTimer.Stop() }
        if ($script:CWRefreshReset) { $script:CWRefreshReset.Stop() }
        if ($script:CWDisksWorker) { $script:CWDisksWorker.Dispose() }
        if ($script:DashboardTimer) { $script:DashboardTimer.Stop() }
        if ($script:CpuLoadTimer) { $script:CpuLoadTimer.Stop() }
        if ($script:CpuPerformanceCounter) { try { $script:CpuPerformanceCounter.Dispose() } catch { } }
        if ($script:SensorComputer) { try { $script:SensorComputer.Close() } catch { } }
    })

    Set-CWStartupStage 82 'Finalizando controles...' 'Finalizing controls...'
    return $window
}

# -----------------------------------------------------------------------------
# 6. MAIN
# -----------------------------------------------------------------------------
# Standalone authentication preview; does not unlock optimizer features.
Add-Type -AssemblyName PresentationFramework
$script:Base = 'https://hfjmylamcavlnqzyyudp.supabase.co'
$script:PublicKey = 'sb_publishable_Hg4IgBpBgVnTdhVENFg_lQ_A6tZ10O9'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CW-WinOptimizer - Login" Width="710" SizeToContent="Height" WindowStartupLocation="CenterScreen" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" Foreground="#EEEEEE" FontFamily="Segoe UI">
<Window.Resources>
<Style TargetType="Button">
<Setter Property="Background" Value="#1B1B1B"/><Setter Property="Foreground" Value="#EEEEEE"/><Setter Property="BorderBrush" Value="#444444"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Height" Value="44"/><Setter Property="FontSize" Value="14"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5"><Grid><Ellipse x:Name="HoverLed" Width="7" Height="7" Fill="#FFE18A" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="12,0,0,0" Opacity="0"><Ellipse.Effect><DropShadowEffect Color="#FFD700" BlurRadius="13" ShadowDepth="0" Opacity="0.95"/></Ellipse.Effect></Ellipse><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#D4AF37"/><Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="HoverLed" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.12"/></Storyboard></BeginStoryboard></Trigger.EnterActions><Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetName="HoverLed" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.18"/></Storyboard></BeginStoryboard></Trigger.ExitActions></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
</Style>
<Style TargetType="CheckBox"><Setter Property="Foreground" Value="#EEEEEE"/><Setter Property="FontSize" Value="14"/><Setter Property="Background" Value="Transparent"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox"><Border Background="Transparent" Padding="0,3"><StackPanel Orientation="Horizontal" Background="Transparent"><Border Width="15" Height="15" Background="Transparent" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="2" Margin="0,0,7,0" VerticalAlignment="Center"><TextBlock x:Name="Tick" Text="&#x2713;" Foreground="#D4AF37" FontSize="12" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/></Border><ContentPresenter VerticalAlignment="Center" RecognizesAccessKey="True" IsHitTestVisible="False"/></StackPanel></Border><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Tick" Property="Visibility" Value="Visible"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/><Setter Property="Cursor" Value="Arrow"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border Background="#1B1B1B" BorderBrush="#444444" BorderThickness="1" CornerRadius="14" Padding="14">
<StackPanel>
<StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,0,0,4">
<Button x:Name="LoginLanguage" Width="86" Height="28" Margin="0,0,8,0" BorderBrush="#806735" Foreground="#D4AF37" Cursor="Hand"/>
<Button x:Name="CloseLogin" Content="&#x2715;" Width="28" Height="28" BorderThickness="0" ToolTip="Cerrar / Close"/>
</StackPanel>
<Grid Width="180" Height="140" HorizontalAlignment="Center" Margin="0,5,0,0">
<Rectangle x:Name="CWLogoGlow" Width="80" Height="80" IsHitTestVisible="False" Panel.ZIndex="2"/>
<Image x:Name="CWLoginLogo" Width="80" Height="80" Stretch="Uniform" Panel.ZIndex="1"/>
</Grid>
<TextBlock x:Name="CWMetalTitle" Text="CW TECH" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,0">
<TextBlock.Foreground><LinearGradientBrush StartPoint="0,0.3" EndPoint="1,0.7"><GradientStop Color="#A17A32" Offset="0"/><GradientStop Color="#D4AF60" Offset="0.35"/><GradientStop Color="#FFF1B7" Offset="0.5"/><GradientStop Color="#D4AF60" Offset="0.65"/><GradientStop Color="#A17A32" Offset="1"/></LinearGradientBrush></TextBlock.Foreground>
<TextBlock.Triggers><EventTrigger RoutedEvent="FrameworkElement.Loaded"><BeginStoryboard><Storyboard RepeatBehavior="Forever"><DoubleAnimation Storyboard.TargetProperty="(TextBlock.Foreground).(LinearGradientBrush.GradientStops)[2].(GradientStop.Offset)" From="0" To="1" Duration="0:0:2.8"/></Storyboard></BeginStoryboard></EventTrigger></TextBlock.Triggers>
</TextBlock>
<Rectangle Width="220" Height="1" Margin="0,10,0,7" HorizontalAlignment="Center"><Rectangle.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="Transparent" Offset="0"/><GradientStop Color="#B9954B" Offset="0.5"/><GradientStop Color="Transparent" Offset="1"/></LinearGradientBrush></Rectangle.Fill></Rectangle>
<TextBlock Text="W I N O P T I M I Z E R" Foreground="#C9AC6B" FontSize="10" HorizontalAlignment="Center"/>
<Border Height="1" Margin="0,10,0,14" Background="Transparent"/>
<TextBlock x:Name="LoginEmailLabel" Text="Correo / Email" Foreground="#CCCCCC" FontWeight="SemiBold"/>
<Border Background="White" CornerRadius="5" Margin="0,10,0,12" Padding="7,0"><TextBox x:Name="Email" Height="38" Background="Transparent" BorderThickness="0" Foreground="#222222" FontSize="14" VerticalContentAlignment="Center"/></Border>
<TextBlock x:Name="LoginPasswordLabel" Text="Contraseña / Password" Foreground="#CCCCCC" FontWeight="SemiBold"/>
<Border Background="White" CornerRadius="5" Margin="0,10,0,14" Padding="7,0"><PasswordBox x:Name="Password" Height="38" Background="Transparent" BorderThickness="0" Foreground="#222222" FontSize="14" VerticalContentAlignment="Center"/></Border>
<CheckBox x:Name="RememberAccount" Content="Recordar mi cuenta" Margin="0,0,0,14"/>
<CheckBox x:Name="AutoLogin" Content="Iniciar sesión automáticamente" IsEnabled="False" Margin="0,0,0,14"/>
<Button x:Name="CWCaptcha" Content="Verificar / Verify" Foreground="#D4AF37" BorderBrush="#806735" Margin="0,0,0,10"/>
<Button x:Name="Login" Content="INICIAR SESIÓN / SIGN IN" Background="#D4AF37" Foreground="#151515" BorderBrush="#D4AF37" FontWeight="Bold" Margin="0,0,0,10" IsDefault="True"/>
<Button x:Name="Register" Content="CREAR CUENTA / SIGN UP" Margin="0,0,0,10"/>
<Button x:Name="Logout" Content="OLVIDAR CUENTA / FORGET ACCOUNT" Height="39"/>
<CheckBox x:Name="CWLoginSoundEnabled" Content="Efectos sonoros / Sound effects" IsChecked="True" Margin="0,12,0,0"/>
<TextBlock x:Name="Status" TextWrapping="Wrap" Margin="0,5,0,0" Foreground="#D4AF37"/>
<Border BorderBrush="#333333" BorderThickness="0,1,0,0" Margin="0,12,0,0" Padding="0,10,0,0">
<StackPanel>
<StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
<Path x:Name="CWConnectionShield" Data="M 8,1 L 15,4 L 15,9 Q 15,14 8,17 Q 1,14 1,9 L 1,4 Z M 4,9 L 7,12 L 12,6" Stroke="#D4AF37" StrokeThickness="1.5" Width="16" Height="18" Stretch="Uniform" Margin="0,0,7,0"/>
<TextBlock x:Name="CWConnectionText" Text="Verificando conexión..." Foreground="#D4AF37" VerticalAlignment="Center"/>
</StackPanel>
<TextBlock Text="CW TECH · Supabase · HTTPS/TLS" Foreground="#999999" FontSize="11" HorizontalAlignment="Center" Margin="0,5,0,0"/>
</StackPanel>
</Border>
</StackPanel>
</Border>
</Window>
'@
$w = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
$w.FindName('CloseLogin').Add_Click({ $w.Close() })

$script:CWLoginWindow = $w
function script:Update-CWLoginLanguage {
    $en = $script:Language -eq 'en'
    $labels = @{
        LoginEmailLabel = @('Correo electrónico','Email')
        LoginPasswordLabel = @('Contraseña','Password')
        RememberAccount = @('Recordar mi cuenta','Remember my account')
        AutoLogin = @('Iniciar sesión automáticamente','Sign in automatically')
        Login = @('INICIAR SESIÓN','SIGN IN')
        Register = @('CREAR CUENTA','SIGN UP')
        Logout = @('OLVIDAR CUENTA','FORGET ACCOUNT')
        CWLoginSoundEnabled = @('Efectos sonoros','Sound effects')
    }
    foreach ($name in $labels.Keys) {
        $control = $script:CWLoginWindow.FindName($name)
        $value = $labels[$name][[int]$en]
        if ($control -is [Windows.Controls.TextBlock]) { $control.Text = $value } else { $control.Content = $value }
    }
    $button = $script:CWLoginWindow.FindName('LoginLanguage')
    $button.Content = if ($en) { 'EN ▾' } else { 'ES ▾' }
    $button.ToolTip = if ($script:CWLanguageMode -eq 'auto') { 'Windows / Auto' } else { 'Manual' }
}
Register-CWLanguageGesture ($w.FindName('LoginLanguage')) $true
Update-CWLoginLanguage

try {
    $cwLogo = $w.FindName('CWLoginLogo')
    $cwGlow = $w.FindName('CWLogoGlow')
    if (Test-Path -LiteralPath $script:LogoPath) {
        $cwBitmap = [Windows.Media.Imaging.BitmapImage]::new()
        $cwBitmap.BeginInit()
        $cwBitmap.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $cwBitmap.UriSource = [Uri]$script:LogoPath
        $cwBitmap.EndInit()
        # Remove only dark background connected to the image edges.
        $cwConverted = [Windows.Media.Imaging.FormatConvertedBitmap]::new($cwBitmap,[Windows.Media.PixelFormats]::Bgra32,$null,0)
        $cwWidth = $cwConverted.PixelWidth
        $cwHeight = $cwConverted.PixelHeight
        $cwStride = $cwWidth * 4
        $cwPixels = New-Object byte[] ($cwStride * $cwHeight)
        $cwConverted.CopyPixels($cwPixels,$cwStride,0)
        $cwSeen = New-Object bool[] ($cwWidth * $cwHeight)
        $cwQueue = [System.Collections.Generic.Queue[int]]::new()
        for ($cx=0; $cx -lt $cwWidth; $cx++) { $cwQueue.Enqueue($cx); $cwQueue.Enqueue(($cwHeight-1)*$cwWidth+$cx) }
        for ($cy=0; $cy -lt $cwHeight; $cy++) { $cwQueue.Enqueue($cy*$cwWidth); $cwQueue.Enqueue($cy*$cwWidth+$cwWidth-1) }
        while ($cwQueue.Count -gt 0) {
            $cp = $cwQueue.Dequeue()
            if ($cwSeen[$cp]) { continue }
            $cwSeen[$cp] = $true
            $cb = $cp*4
            if ($cwPixels[$cb+3] -ne 0 -and [Math]::Max([int]$cwPixels[$cb],[Math]::Max([int]$cwPixels[$cb+1],[int]$cwPixels[$cb+2])) -gt 32) { continue }
            $cwPixels[$cb+3] = 0
            $cx = $cp % $cwWidth
            if ($cx -gt 0) { $cwQueue.Enqueue($cp-1) }
            if ($cx -lt ($cwWidth-1)) { $cwQueue.Enqueue($cp+1) }
            if ($cp -ge $cwWidth) { $cwQueue.Enqueue($cp-$cwWidth) }
            if ($cp -lt ($cwWidth*($cwHeight-1))) { $cwQueue.Enqueue($cp+$cwWidth) }
        }
        $cwLogo.Source = [Windows.Media.Imaging.BitmapSource]::Create($cwWidth,$cwHeight,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$cwPixels,$cwStride)
        $script:CWTransparentLogo = $cwLogo.Source
        $script:CWTransparentLogo.Freeze()
        # Mask the moving highlight to the gold pixels of the original logo.
        $cwMaskPixels = New-Object byte[] ($cwStride*$cwHeight)
        for ($m=0; $m -lt $cwPixels.Length; $m+=4) {
            $b=[int]$cwPixels[$m]; $g=[int]$cwPixels[$m+1]; $r=[int]$cwPixels[$m+2]
            if ($r -gt 85 -and $g -gt 45 -and $r -gt ($b+25) -and $g -gt ($b+10)) {
                $cwMaskPixels[$m]=255; $cwMaskPixels[$m+1]=255; $cwMaskPixels[$m+2]=255
                $cwMaskPixels[$m+3]=$cwPixels[$m+3]
            }
        }
        $cwMaskBitmap=[Windows.Media.Imaging.BitmapSource]::Create($cwWidth,$cwHeight,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$cwMaskPixels,$cwStride)
        $cwMask=[Windows.Media.ImageBrush]::new($cwMaskBitmap)
        $cwMask.Stretch='Uniform'
        $cwGlow.OpacityMask=$cwMask
        $cwShine=[Windows.Media.LinearGradientBrush]::new()
        $cwShine.StartPoint=[Windows.Point]::new(0,0.25)
        $cwShine.EndPoint=[Windows.Point]::new(1,0.75)
        $cwShine.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Colors]::Transparent,0.32))
        $cwShine.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Color]::FromArgb(220,255,249,213),0.5))
        $cwShine.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Colors]::Transparent,0.68))
        $cwShift=[Windows.Media.TranslateTransform]::new(-1.0,0)
        $cwShine.RelativeTransform=$cwShift
        $cwGlow.Fill=$cwShine
        $cwSweep=[Windows.Media.Animation.DoubleAnimation]::new()
        $cwSweep.From=-1.0; $cwSweep.To=1.0
        $cwSweep.Duration=[Windows.Duration]::new([TimeSpan]::FromSeconds(2.8))
        $cwSweep.RepeatBehavior=[Windows.Media.Animation.RepeatBehavior]::Forever
        $w.Add_ContentRendered({ $cwShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty,$cwSweep) })
        $w.Add_Closed({ $cwShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty,$null) })
    } else { $cwLogo.Parent.Visibility = 'Collapsed' }
} catch { if ($cwLogo) { $cwLogo.Parent.Visibility = 'Collapsed' } }

$email = $w.FindName('Email')
$password = $w.FindName('Password')
$status = $w.FindName('Status')
$script:CWLoginSoundToggle = $w.FindName('CWLoginSoundEnabled')
$script:CWLoginSoundPlayers = @{}
$script:CWLoginSoundStreams = @{}
$script:CWLoginSoundLast = [DateTime]::MinValue
function New-CWLoginTone([double]$frequency,[int]$milliseconds,[double]$endFrequency) {
    $rate = 22050
    $count = [int]($rate*$milliseconds/1000)
    $stream = [IO.MemoryStream]::new()
    $writer = [IO.BinaryWriter]::new($stream,[Text.Encoding]::ASCII,$true)
    $writer.Write([Text.Encoding]::ASCII.GetBytes('RIFF'))
    $writer.Write([int](36+$count*2))
    $writer.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt '))
    $writer.Write([int]16); $writer.Write([int16]1); $writer.Write([int16]1)
    $writer.Write([int]$rate); $writer.Write([int]($rate*2))
    $writer.Write([int16]2); $writer.Write([int16]16)
    $writer.Write([Text.Encoding]::ASCII.GetBytes('data')); $writer.Write([int]($count*2))
    $phase = 0.0
    for ($n=0; $n -lt $count; $n++) {
        $t = $n/[double]$count
        $phase += 2*[Math]::PI*($frequency+($endFrequency-$frequency)*$t)/$rate
        $env = [Math]::Min(1.0,$t*20)*[Math]::Pow(1-$t,2)
        $writer.Write([int16]([Math]::Sin($phase)*$env*6553))
    }
    $writer.Flush(); $writer.Dispose(); $stream.Position=0
    return ,$stream
}
function Play-CWLoginSound([string]$kind) {
    if (-not $script:CWLoginSoundToggle.IsChecked) { return }
    if ($kind -eq 'hover' -and ([DateTime]::UtcNow-$script:CWLoginSoundLast).TotalMilliseconds -lt 90) { return }
    $script:CWLoginSoundLast = [DateTime]::UtcNow
    try { if ($script:CWLoginSoundPlayers.ContainsKey($kind)) { $script:CWLoginSoundPlayers[$kind].Play() } } catch {}
}
try {
    $specs = @{hover=@(780,75,420);click=@(550,85,850);success=@(520,180,1040);error=@(360,150,190)}
    foreach ($kind in $specs.Keys) {
        $spec = $specs[$kind]
        $stream = New-CWLoginTone $spec[0] $spec[1] $spec[2]
        $player = [System.Media.SoundPlayer]::new($stream)
        $player.Load()
        $script:CWLoginSoundStreams[$kind] = $stream
        $script:CWLoginSoundPlayers[$kind] = $player
    }
    foreach ($name in @('Login','Register','Logout','CloseLogin')) {
        $control = $w.FindName($name)
        $control.Add_MouseEnter({ Play-CWLoginSound 'hover' })
        $control.Add_PreviewMouseLeftButtonDown({ Play-CWLoginSound 'click' })
    }
    $w.Add_Closed({
        foreach ($kind in @('hover','click','error')) {
            if ($script:CWLoginSoundPlayers.ContainsKey($kind)) { $script:CWLoginSoundPlayers[$kind].Dispose(); $script:CWLoginSoundStreams[$kind].Dispose() }
        }
    })
} catch {}

$login = $w.FindName('Login')
$register = $w.FindName('Register')
$logout = $w.FindName('Logout')
$script:Token = $null
$script:CWVerifiedPlan = $null
$script:CWAccountEmail = ''
$script:CWExpires = $null
$remember = $w.FindName('RememberAccount')
$auto = $w.FindName('AutoLogin')
$remember.Add_Checked({ $auto.IsEnabled = $true })
$remember.Add_Unchecked({ $auto.IsChecked = $false; $auto.IsEnabled = $false })
$script:CWSessionPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CW-WinOptimizer\session.dat'
Add-Type -AssemblyName System.Security
function Clear-CWSession {
    Remove-Item -LiteralPath $script:CWSessionPath -Force -ErrorAction SilentlyContinue
}
function Save-CWSession($response) {
    if (-not $remember.IsChecked) { Clear-CWSession; return }
    try {
        $data = @{email=$script:CWAccountEmail; auto=[bool]$auto.IsChecked; refresh= $(if ($auto.IsChecked) { $response.refresh_token } else { '' })} | ConvertTo-Json -Compress
        $bytes = [Text.Encoding]::UTF8.GetBytes($data)
        $protected = [Security.Cryptography.ProtectedData]::Protect($bytes,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:CWSessionPath))
        [IO.File]::WriteAllBytes($script:CWSessionPath,$protected)
    } catch { Clear-CWSession; Write-Warning 'No se pudo guardar la sesión.' }
}
function Confirm-CWSession($response) {
    if (-not $response.access_token) { throw 'No session' }
    $headers = @{apikey=$script:PublicKey; Authorization=('Bearer '+$response.access_token)}
    $license = @(Invoke-RestMethod -Uri ($script:Base+'/rest/v1/licenses?select=plan,active,expires_at') -Headers $headers -TimeoutSec 15 -ErrorAction Stop)
    if ($license.Count -ne 1) { throw 'No license' }
    $l = $license[0]
    if (-not $l.active -or $l.plan -notin @('free','pro') -or ($null -ne $l.expires_at -and [DateTimeOffset]::Parse($l.expires_at) -le [DateTimeOffset]::UtcNow)) { throw 'Licencia inactiva o vencida' }
    $script:Token = $response.access_token
    $script:CWAccountEmail = [string]$response.user.email
    $script:CWExpires = $l.expires_at
    $script:CWVerifiedPlan = $l.plan.ToUpperInvariant()
    Save-CWSession $response
}

$script:CWCaptchaButton = $w.FindName('CWCaptcha')
$script:CWCaptchaButton.Tag = @{ Token = $null; At = [DateTime]::MinValue; Phase = 'idle' }
$global:CWWinOptimizerCaptchaState = $script:CWCaptchaButton.Tag
function script:Stop-CWCaptcha {
    if ($script:CWCaptchaTimer) { $script:CWCaptchaTimer.Stop() }
    if ($script:CWCaptchaListener) { try { $script:CWCaptchaListener.Close() } catch {} }
    $script:CWCaptchaListener = $null
}
function script:Reset-CWCaptcha {
    param([string]$reason = 'initial or new challenge')
    Write-Host ('[CW CAPTCHA] Reset: ' + $reason)
    $global:CWWinOptimizerCaptchaState.Phase = 'idle'
    $script:CWCaptchaButton.IsEnabled = $true
    $global:CWWinOptimizerCaptchaState.Token = $null
    $global:CWWinOptimizerCaptchaState.At = [DateTime]::MinValue
    $script:CWCaptchaButton.Content = if ($script:Language -eq 'en') { 'Verify human / hCaptcha' } else { 'Verificar con imagenes' }
    $script:CWCaptchaButton.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#D4AF37')
}
$script:CWCaptchaButton.Add_Click({
    Stop-CWCaptcha
    if ($global:CWWinOptimizerCaptchaState.Phase -eq 'verified') { return }
    Reset-CWCaptcha 'new challenge'
    $global:CWWinOptimizerCaptchaState.Phase = 'waiting'
    try {
        $probe = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0)
        $probe.Start()
        $port = $probe.LocalEndpoint.Port
        $probe.Stop()
        $bytes = New-Object byte[] 32
        $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
        try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
        $script:CWCaptchaState = [BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant()
        $script:CWCaptchaListener = [Net.HttpListener]::new()
        $script:CWCaptchaListener.Prefixes.Add("http://127.0.0.1:$port/")
        $script:CWCaptchaListener.Start()
        $script:CWCaptchaPending = $script:CWCaptchaListener.GetContextAsync()
        $script:CWCaptchaDeadline = [DateTime]::UtcNow.AddMinutes(5)
        $script:CWCaptchaTimer = [Windows.Threading.DispatcherTimer]::new()
        $script:CWCaptchaTimer.Interval = [TimeSpan]::FromMilliseconds(200)
        $script:CWCaptchaTimer.Add_Tick({
            param($timerSender,$timerEvent)
            if ($global:CWWinOptimizerCaptchaState.Phase -ne 'waiting') { if ($timerSender) { $timerSender.Stop() }; return }
            try {
                if ([DateTime]::UtcNow -gt $script:CWCaptchaDeadline) { Stop-CWCaptcha; Reset-CWCaptcha 'challenge timeout'; return }
                if (-not $script:CWCaptchaPending.IsCompleted) { return }
                $ctx = $script:CWCaptchaPending.GetAwaiter().GetResult()
                $token = $null
                if ($ctx.Request.HttpMethod -eq 'POST' -and $ctx.Request.Url.AbsolutePath -eq '/captcha' -and $ctx.Request.QueryString['state'] -ceq $script:CWCaptchaState -and $ctx.Request.ContentLength64 -gt 0 -and $ctx.Request.ContentLength64 -le 16384 -and $ctx.Request.ContentType -like 'application/x-www-form-urlencoded*') {
                    $reader = [IO.StreamReader]::new($ctx.Request.InputStream, [Text.Encoding]::UTF8)
                    try { $formBody = $reader.ReadToEnd() } finally { $reader.Dispose() }
                    if ($formBody -match '^token=([^&]+)$') { $token = [Net.WebUtility]::UrlDecode($Matches[1]) }
                }
                $valid = $ctx.Request.HttpMethod -eq 'POST' -and $ctx.Request.Url.AbsolutePath -eq '/captcha' -and $ctx.Request.QueryString['state'] -ceq $script:CWCaptchaState -and $token -and $token.Length -le 8192
                if ($valid) {
                    $global:CWWinOptimizerCaptchaState.Phase = 'verified'
                    $global:CWWinOptimizerCaptchaState.Token = [string]$token
                    $global:CWWinOptimizerCaptchaState.At = [DateTime]::UtcNow
                }
                $ctx.Response.StatusCode = if ($valid) { 200 } else { 400 }
                $ctx.Response.Headers.Add('Cache-Control','no-store')
                $ctx.Response.ContentType = 'text/plain; charset=utf-8'
                $msg = if ($valid) { 'Return to CW-WinOptimizer / Volve a CW-WinOptimizer.' } else { 'Invalid request.' }
                $out = [Text.Encoding]::UTF8.GetBytes($msg)
                $ctx.Response.OutputStream.Write($out,0,$out.Length)
                $ctx.Response.Close()
                if ($valid) {
                    $global:CWWinOptimizerCaptchaState.Token = $token
                    $global:CWWinOptimizerCaptchaState.At = [DateTime]::UtcNow
                    Write-Host '[CW CAPTCHA] Callback accepted; token stored.'
                    $script:CWCaptchaButton.IsEnabled = $false
                    $script:CWCaptchaButton.Content = if ($script:Language -eq 'en') { 'Challenge completed' } else { 'Desafio completado' }
                    $script:CWCaptchaButton.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#22C55E')
                    Stop-CWCaptcha
                } else { $script:CWCaptchaPending = $script:CWCaptchaListener.GetContextAsync() }
            } catch { Stop-CWCaptcha; if (-not $global:CWWinOptimizerCaptchaState.Token) { Reset-CWCaptcha }; Write-Warning ('CAPTCHA callback: ' + $_.Exception.Message) }
        })
        $script:CWCaptchaTimer.Start()
        Start-Process ("https://chrisforj.github.io/CW-WinOptimizer/hcaptcha-login.html?port=$port&state="+$script:CWCaptchaState)
    } catch {
        Stop-CWCaptcha
        $script:CWCaptchaButton.Content = 'CAPTCHA unavailable / no disponible'
    }
})
$w.Add_Closed({ Stop-CWCaptcha })
Reset-CWCaptcha

function Invoke-CWAuth([bool]$signup) {
    if (-not $email.Text.Trim() -or -not $password.Password) { $status.Text = if ($script:Language -eq 'en') { 'Enter your email and password.' } else { 'Ingresá correo y contraseña.' }; return }
    if (-not $global:CWWinOptimizerCaptchaState.Token -or ([DateTime]::UtcNow - $global:CWWinOptimizerCaptchaState.At).TotalSeconds -gt 100) {
        Reset-CWCaptcha 'missing or expired token at sign-in'
        $status.Text = if ($script:Language -eq 'en') { 'Complete CAPTCHA first.' } else { 'Completa primero el CAPTCHA.' }
        return
    }
    $body = @{email=$email.Text.Trim();password=$password.Password;gotrue_meta_security=@{captcha_token=$global:CWWinOptimizerCaptchaState.Token}} | ConvertTo-Json -Depth 4 -Compress
    Write-Host '[CW CAPTCHA] Sending token to authentication.'
    $global:CWWinOptimizerCaptchaState.Phase = 'submitted'
    Stop-CWCaptcha
    $global:CWWinOptimizerCaptchaState.Token = $null
    $password.Clear()
    try {
        $endpoint = if ($signup) { '/auth/v1/signup' } else { '/auth/v1/token?grant_type=password' }
        $response = Invoke-RestMethod -Uri ($script:Base+$endpoint) -Method Post -Headers @{apikey=$script:PublicKey} -ContentType 'application/json' -Body $body -TimeoutSec 15 -ErrorAction Stop
        if ($signup) { Reset-CWCaptcha 'signup response'; $status.Text = if ($script:Language -eq 'en') { 'Check your email to confirm registration.' } else { 'Revisá tu correo para confirmar el registro.' }; return }
        Confirm-CWSession $response
        Play-CWLoginSound 'success'
        $w.Close()
    } catch { Write-Host '[CW CAPTCHA] Authentication failed.'; Reset-CWCaptcha 'authentication failed'; $script:Token = $null; $status.Text = if ($script:Language -eq 'en') { 'Could not sign in or validate the license.' } else { 'No se pudo iniciar sesión o validar la licencia.' }; Play-CWLoginSound 'error' }
}
$login.Add_Click({ Invoke-CWAuth $false })
$register.Add_Click({ Invoke-CWAuth $true })
Update-CWLoginLanguage
$logout.IsEnabled = $true
$logout.Add_Click({ Clear-CWSession; $email.Clear(); $password.Clear(); $remember.IsChecked = $false; $status.Text = if ($script:Language -eq 'en') { 'Saved account removed.' } else { 'Cuenta olvidada.' } })
if (Test-Path -LiteralPath $script:CWSessionPath) {
    try {
        $bytes = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($script:CWSessionPath),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
        $saved = [Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
        $email.Text = [string]$saved.email
        $remember.IsChecked = $true
        $auto.IsChecked = [bool]$saved.auto
        if ($saved.auto -and $saved.refresh) {
            $response = Invoke-RestMethod -Uri ($script:Base+'/auth/v1/token?grant_type=refresh_token') -Method Post -Headers @{apikey=$script:PublicKey} -ContentType 'application/json' -Body (@{refresh_token=$saved.refresh}|ConvertTo-Json -Compress) -TimeoutSec 15 -ErrorAction Stop
            Confirm-CWSession $response
        }
    } catch { Clear-CWSession; $auto.IsChecked = $false; $status.Text = if ($script:Language -eq 'en') { 'Please sign in again.' } else { 'Iniciá sesión nuevamente.' } }
}
if (-not $script:CWVerifiedPlan) {
    $script:CWHealthClient = $null
    $script:CWHealthTask = $null
    $script:CWHealthTimer = $null
    $script:CWHealthNext = [DateTime]::MinValue
    $script:CWHealthText = $w.FindName('CWConnectionText')
    $script:CWHealthShield = $w.FindName('CWConnectionShield')
    function Set-CWHealthState([string]$message,[string]$color) {
        $brush = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
        $script:CWHealthText.Text = $message
        $script:CWHealthText.Foreground = $brush
        $script:CWHealthShield.Stroke = $brush
    }
    try {
        Add-Type -AssemblyName System.Net.Http -ErrorAction Stop
        $handler = [System.Net.Http.HttpClientHandler]::new()
        $handler.AllowAutoRedirect = $false
        $script:CWHealthClient = [System.Net.Http.HttpClient]::new($handler)
        $script:CWHealthClient.Timeout = [TimeSpan]::FromSeconds(8)
        $script:CWHealthClient.DefaultRequestHeaders.Add('apikey',$script:PublicKey)
        $script:CWHealthTimer = [Windows.Threading.DispatcherTimer]::new()
        $script:CWHealthTimer.Interval = [TimeSpan]::FromMilliseconds(300)
        $script:CWHealthTimer.Add_Tick({
            try {
                if ($null -ne $script:CWHealthTask) {
                    if (-not $script:CWHealthTask.IsCompleted) { return }
                    $reply = $script:CWHealthTask.GetAwaiter().GetResult()
                    try {
                        if ($reply.IsSuccessStatusCode) { Set-CWHealthState 'Conexión segura' '#22C55E' }
                        else { Set-CWHealthState 'Servidor no disponible' '#EF4444' }
                    } finally { $reply.Dispose() }
                    $script:CWHealthTask = $null
                    $script:CWHealthNext = [DateTime]::UtcNow.AddSeconds(30)
                } elseif ([DateTime]::UtcNow -ge $script:CWHealthNext) {
                    Set-CWHealthState 'Verificando conexión...' '#D4AF37'
                    $script:CWHealthTask = $script:CWHealthClient.GetAsync($script:Base+'/auth/v1/health')
                }
            } catch {
                $script:CWHealthTask = $null
                $script:CWHealthNext = [DateTime]::UtcNow.AddSeconds(30)
                Set-CWHealthState 'Servidor no disponible' '#EF4444'
            }
        })
        $script:CWHealthTimer.Start()
    } catch { Set-CWHealthState 'No se pudo verificar la conexión' '#EF4444' }
    try { [void]$w.ShowDialog() }
    finally {
        if ($script:CWHealthTimer) { $script:CWHealthTimer.Stop() }
        if ($script:CWHealthClient) { $script:CWHealthClient.Dispose() }
    }
}
if (-not $script:CWVerifiedPlan) { return }

# Welcome transition after successful authentication.
[xml]$cwWelcomeXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="700" Height="300" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterScreen" ShowInTaskbar="False" Topmost="True">
  <Border Background="#1B1B1B" BorderBrush="#444444" BorderThickness="1" CornerRadius="14" Padding="22">
    <StackPanel>
      <TextBlock Text="&#xE77B;" FontFamily="Segoe MDL2 Assets" FontSize="28" Foreground="#D4AF37" HorizontalAlignment="Center"/>
      <TextBlock Text="¡Bienvenido a CW TECH!" FontSize="19" FontWeight="SemiBold" Foreground="#D4AF37" HorizontalAlignment="Center" Margin="0,8,0,12"/>
      <Border x:Name="WelcomePlanBadge" Background="#292013" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="5" Padding="14,3" HorizontalAlignment="Center"><TextBlock x:Name="WelcomePlan" Foreground="#EFCA70" FontSize="14" FontWeight="Bold" HorizontalAlignment="Center"/></Border>
      <TextBlock Text="Autenticación exitosa" Foreground="#22C55E" HorizontalAlignment="Center" Margin="0,5,0,0"/>
      <TextBlock Text="SMART STARTUP ENGINE" Foreground="#D4AF37" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,8,0,4"/>
      <TextBlock TextWrapping="Wrap" TextAlignment="Center" x:Name="WelcomeStage" Text="Iniciando CW-WinOptimizer..." Foreground="#DDDDDD" HorizontalAlignment="Center" Margin="0,5,0,8"/>
      <ProgressBar x:Name="WelcomeProgress" Height="6" Margin="0,4,0,0" Minimum="0" Maximum="100" Foreground="#D4AF37" Background="#353535" BorderThickness="0"/>
    </StackPanel>
  </Border>
</Window>
'@
try {
    $cwWelcome = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($cwWelcomeXaml))
    $cwPlanText = $cwWelcome.FindName('WelcomePlan')
    $cwPlanBadge = $cwWelcome.FindName('WelcomePlanBadge')
    $cwPlanText.Text = $script:CWVerifiedPlan
    if ($script:CWVerifiedPlan -eq 'PRO') {
        $cwPlanText.Text = ([string][char]0x265B) + ' PRO'
    } elseif ($script:CWVerifiedPlan -eq 'FREE') {
        $cwBrush = [Windows.Media.BrushConverter]::new()
        $cwPlanBadge.Background = $cwBrush.ConvertFromString('#191919')
        $cwPlanBadge.BorderBrush = $cwBrush.ConvertFromString('#777777')
        $cwPlanText.Foreground = $cwBrush.ConvertFromString('#CCCCCC')
    }
    $cwProgress = $cwWelcome.FindName('WelcomeProgress')
    $script:CWStartupWindow = $cwWelcome
    $script:CWStartupProgress = $cwProgress
    $script:CWStartupStage = $cwWelcome.FindName('WelcomeStage')
    $cwWelcome.Show()
} catch {
    Write-Warning 'Welcome window unavailable; continuing startup.'
}
function script:Set-CWStartupStage {
    param([int]$Percent,[string]$Spanish,[string]$English)
    if ($script:CWStartupProgress -and $script:CWStartupStage) {
        $script:CWStartupProgress.Value = $Percent
        $script:CWStartupStage.Text = if ($script:Language -eq 'en') { $English } else { $Spanish }
        $script:CWStartupWindow.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::Render)
    }
}
Set-CWStartupStage 20 'Autenticacion verificada' 'Authentication verified'
try {
    $script:Catalog = Get-Catalog
    Set-CWStartupStage 45 'Catalogo preparado; construyendo interfaz...' 'Catalog ready; building interface...'
    $window = Build-GUI
    Set-CWStartupStage 85 'Interfaz preparada; finalizando inicio...' 'Interface ready; finalizing startup...'
} catch {
    if ($script:CWStartupWindow) { $script:CWStartupWindow.Close() }
    throw
}
$window.Title = $window.Title + ' | ' + $script:CWVerifiedPlan
$badge = $window.FindName('CWLicenseBadge')
$badgeText = $window.FindName('CWLicenseBadgeText')
if ($badge -and $badgeText -and $script:CWVerifiedPlan -eq 'FREE') {
    $badge.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#D1D5DB')
    $badge.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString('#9CA3AF')
}

Write-Log "CW-WinOptimizer v$script:Version iniciado como Administrador." 'Green'
Write-Log "Version $script:Version : correcciones visuales y sensores." 'Gray'
Write-Log 'Panel de hardware: CPU cada 500 ms; RAM y sensores termicos cada 1 segundo.' 'Gray'
Write-Log 'Antes de aplicar cambios se exige crear un punto de restauracion. Si falla, la operacion se cancela.' 'Gray'
Write-Log 'Selecciona casillas y pulsa APLICAR SELECCION.' 'Gray'
$cwAccountButton = $window.FindName('CWAccountButton')
if ($cwAccountButton) {
    $cwAccountButton.Add_Click({
        $expiry = 'Sin vencimiento / No expiry'
        if ($script:CWExpires) {
            try {
                $cwDate = [DateTimeOffset]::Parse([string]$script:CWExpires)
                $cwZone = [TimeZoneInfo]::FindSystemTimeZoneById('Argentina Standard Time')
                $expiry = [TimeZoneInfo]::ConvertTime($cwDate,$cwZone).ToString('dd/MM/yyyy - HH:mm') + ' ART'
            } catch { $expiry = [string]$script:CWExpires }
        }
        [xml]$cwAccountXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CW TECH - Mi cuenta" Width="440" SizeToContent="Height" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterOwner" ShowInTaskbar="False" FontFamily="Segoe UI">
<Window.Resources>
<Style TargetType="Button"><Setter Property="Height" Value="40"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="ButtonFrame" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ButtonFrame" Property="BorderBrush" Value="#FFD66B"/><Setter TargetName="ButtonFrame" Property="Effect"><Setter.Value><DropShadowEffect Color="#D4AF37" BlurRadius="12" ShadowDepth="0" Opacity="0.65"/></Setter.Value></Setter></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border x:Name="AccountFrame" Background="#1B1B1B" BorderBrush="#806735" BorderThickness="1" CornerRadius="14" Padding="20">
<StackPanel x:Name="AccountBody" TextBlock.Foreground="#EEEEEE">
<DockPanel><Button x:Name="AccountClose" DockPanel.Dock="Right" Content="&#x2715;" Width="28" Height="26" Background="Transparent" Foreground="#AAAAAA" BorderBrush="Transparent" IsCancel="True"/><TextBlock Text="CW TECH - Mi cuenta" Foreground="#D4AF37" FontWeight="Bold" VerticalAlignment="Center"/></DockPanel>
<Image x:Name="AccountLogo" Width="72" Height="72" Stretch="Uniform" Margin="0,12,0,8"/>
<TextBlock Text="Mi cuenta / My account" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center"/>
<Border x:Name="AccountPlanBadge" Background="#292013" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="5" Padding="15,4" HorizontalAlignment="Center" Margin="0,10,0,14"><TextBlock x:Name="AccountPlan" Foreground="#EFCA70" FontWeight="Bold"/></Border>
<Border x:Name="AccountInfo" Background="#111111" CornerRadius="8" Padding="14"><StackPanel>
<TextBlock Text="Correo / Email" Opacity="0.75" FontSize="12"/><TextBlock x:Name="AccountEmail" TextWrapping="Wrap" Margin="0,4,0,12"/>
<TextBlock Text="Vencimiento / Expiry" Opacity="0.75" FontSize="12"/><TextBlock x:Name="AccountExpiry" TextWrapping="Wrap" Margin="0,4,0,10"/>
<TextBlock x:Name="AccountStatus" Foreground="#22C55E" FontWeight="SemiBold"/>
</StackPanel></Border>
<TextBlock Text="Cerrar sesi&#xF3;n y salir? / Sign out and exit?" TextWrapping="Wrap" TextAlignment="Center" Margin="0,18,0,14"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Button x:Name="AccountConfirm" Content="Cerrar sesi&#xF3;n / Sign out" Background="#D4AF37" Foreground="#151515" BorderBrush="#D4AF37" FontWeight="Bold" Margin="0,0,5,0"/><Button x:Name="AccountCancel" Grid.Column="1" Content="Cancelar / Cancel" Background="#252525" Foreground="#EEEEEE" BorderBrush="#555555" Margin="5,0,0,0" IsCancel="True"/></Grid>
</StackPanel></Border></Window>
'@
        $cwDialog = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($cwAccountXaml))
        $cwDialog.Owner = $window
        $cwBrush = [Windows.Media.BrushConverter]::new()
        $cwDialog.FindName('AccountEmail').Text = [string]$script:CWAccountEmail
        $cwDialog.FindName('AccountExpiry').Text = $expiry
        $cwDialog.FindName('AccountStatus').Text = 'Licencia verificada / Verified license'
        $cwPlan = $cwDialog.FindName('AccountPlan')
        $cwPlan.Text = $script:CWVerifiedPlan
        if ($script:CWVerifiedPlan -eq 'PRO') { $cwPlan.Text = ([string][char]0x265B) + ' PRO' }
        else {
            $cwDialog.FindName('AccountPlanBadge').Background = $cwBrush.ConvertFromString('#303030')
            $cwDialog.FindName('AccountPlanBadge').BorderBrush = $cwBrush.ConvertFromString('#999999')
            $cwPlan.Foreground = $cwBrush.ConvertFromString('#DDDDDD')
        }
        try {
            if ($cwLogo -and $cwLogo.Source) { $cwDialog.FindName('AccountLogo').Source = $cwLogo.Source }
            elseif (Test-Path -LiteralPath $script:LogoPath) { $cwDialog.FindName('AccountLogo').Source = [Windows.Media.Imaging.BitmapImage]::new([Uri]$script:LogoPath) }
        } catch {}
        if (-not $script:IsDarkTheme) {
            $cwDialog.FindName('AccountFrame').Background = $cwBrush.ConvertFromString('#FAFAFA')
            $cwDialog.FindName('AccountInfo').Background = $cwBrush.ConvertFromString('#EEEEEE')
            $cwDialog.FindName('AccountBody').SetValue([Windows.Controls.TextBlock]::ForegroundProperty,$cwBrush.ConvertFromString('#222222'))
            $cwDialog.FindName('AccountStatus').Foreground = $cwBrush.ConvertFromString('#166534')
        }
        foreach ($cwName in @('AccountConfirm','AccountCancel','AccountClose')) {
            $cwControl = $cwDialog.FindName($cwName)
            $cwControl.Add_MouseEnter({ if ($script:CWLoginSoundToggle -and $script:CWLoginSoundToggle.IsChecked) { [System.Media.SystemSounds]::Asterisk.Play() } })
        }
        $cwDialog.FindName('AccountConfirm').Add_Click({ $cwDialog.DialogResult = $true }.GetNewClosure())
        $cwDialog.FindName('AccountCancel').Add_Click({ $cwDialog.DialogResult = $false }.GetNewClosure())
        $cwDialog.FindName('AccountClose').Add_Click({ $cwDialog.DialogResult = $false }.GetNewClosure())
        if ($cwDialog.ShowDialog() -eq $true) {
            Clear-CWSession
            $cwRemoteEnded = $false
            try { Invoke-RestMethod -Uri ($script:Base+'/auth/v1/logout?scope=local') -Method Post -Headers @{apikey=$script:PublicKey;Authorization=('Bearer '+$script:Token)} -TimeoutSec 10 -ErrorAction Stop | Out-Null; $cwRemoteEnded = $true } catch { Write-Warning 'Remote logout unavailable; local session removed.' }
            $script:Token = $null
            Show-CWBye -Owner $window -Detail $(if ($cwRemoteEnded) {'Hasta pronto!'} else {'No se pudo confirmar el cierre remoto.'}) -Logo ($cwDialog.FindName('AccountLogo').Source)
            $script:CWExitApproved = $true
            $window.Close()
        }
    })
}

function script:Show-CWBye {
    param($Owner,[string]$Detail,$Logo)
            try {
                [xml]$cwByeXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="440" SizeToContent="Height" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterOwner" ShowInTaskbar="False">
<Border Background="#111111" BorderBrush="#806735" BorderThickness="1" CornerRadius="14" Padding="26">
<StackPanel>
<Image x:Name="ByeLogo" Width="72" Height="72" Stretch="Uniform" Margin="0,0,0,8"><Image.Effect><DropShadowEffect Color="#D4AF37" BlurRadius="18" ShadowDepth="0" Opacity="0.55"/></Image.Effect></Image>
<TextBlock Text="CW TECH" FontSize="34" FontWeight="Bold" HorizontalAlignment="Center"><TextBlock.Foreground><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#A47B2E" Offset="0"/><GradientStop Color="#FFF0B2" Offset="0.5"/><GradientStop Color="#A47B2E" Offset="1"/></LinearGradientBrush></TextBlock.Foreground></TextBlock>
<TextBlock Text="W I N O P T I M I Z E R" Foreground="#C9AA65" FontSize="10" HorizontalAlignment="Center" Margin="0,4,0,20"/>
<TextBlock Text="&#x2713;" Foreground="#D4AF37" FontSize="34" HorizontalAlignment="Center"/>
<TextBlock x:Name="ByeStatus" Foreground="#EEEEEE" FontSize="19" FontWeight="SemiBold" TextWrapping="Wrap" TextAlignment="Center" Margin="0,8,0,8"/>
<TextBlock x:Name="ByeDetail" Foreground="#AAAAAA" TextWrapping="Wrap" TextAlignment="Center" Margin="0,0,0,14"/>
<ProgressBar x:Name="ByeProgress" Height="5" Minimum="0" Maximum="100" Foreground="#D4AF37" Background="#333333" BorderThickness="0"/>
<TextBlock x:Name="ByeThanks" Foreground="#C7A85E" HorizontalAlignment="Center" Margin="0,18,0,0"/>
</StackPanel></Border></Window>
'@
                $cwBye = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($cwByeXaml))
                $cwBye.Owner = $Owner
                $cwBye.FindName('ByeStatus').Text = $(if ($script:Language -eq 'en') {'Thank you for using CW TECH'} else {'Gracias por utilizar CW TECH'})
                $cwBye.FindName('ByeDetail').Text = $Detail
                $cwBye.FindName('ByeThanks').Text = if ($script:Language -eq 'en') {'Thank you for using CW-WinOptimizer'} else {'Gracias por utilizar CW-WinOptimizer'}
                try { $cwBye.FindName('ByeLogo').Source = $script:CWTransparentLogo; if (-not $script:CWTransparentLogo) { $cwBye.FindName('ByeLogo').Visibility = 'Collapsed' } } catch {}
                $cwByeProgress = $cwBye.FindName('ByeProgress')
                $cwByeAnimation = [Windows.Media.Animation.DoubleAnimation]::new()
                $cwByeAnimation.From = 0
                $cwByeAnimation.To = 100
                $cwByeAnimation.Duration = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(2800))
                $cwByeTimer = [Windows.Threading.DispatcherTimer]::new()
                $cwByeTimer.Interval = [TimeSpan]::FromMilliseconds(3000)
                $cwByeTimer.Add_Tick({ $cwByeTimer.Stop(); $cwBye.Close() }.GetNewClosure())
                $cwBye.Add_Closed({ $cwByeTimer.Stop() }.GetNewClosure())
                $cwBye.Add_ContentRendered({
                    $cwByeProgress.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty,$cwByeAnimation)
                    $cwByeTimer.Start()
                }.GetNewClosure())
                if ($script:CWLoginSoundToggle -and $script:CWLoginSoundToggle.IsChecked) { [System.Media.SystemSounds]::Asterisk.Play() }
                [void]$cwBye.ShowDialog()
            } catch { Write-Warning ('Farewell: ' + $_.Exception.Message) }

}
$script:CWExitApproved = $false
$window.Add_Closing({
    param($sender,$e)
    if ($script:CWExitApproved) { return }
    $e.Cancel = $true
    try {
        [xml]$exitXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="460" SizeToContent="Height" WindowStyle="None" ResizeMode="NoResize" AllowsTransparency="True" Background="Transparent" WindowStartupLocation="CenterOwner" ShowInTaskbar="False">
<Window.Resources><Style TargetType="Button"><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="14,10"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="#806735" BorderThickness="1" CornerRadius="7" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="#FFF0B2"/><Setter TargetName="B" Property="Effect"><Setter.Value><DropShadowEffect Color="#D4AF37" BlurRadius="15" ShadowDepth="0"/></Setter.Value></Setter></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style></Window.Resources>
<Border Background="#111111" BorderBrush="#D4AF37" BorderThickness="1" CornerRadius="14" Margin="12" Padding="24"><Border.Effect><DropShadowEffect x:Name="ExitGlow" Color="#D4AF37" ShadowDepth="0" BlurRadius="18" Opacity="0.55"/></Border.Effect>
<StackPanel><DockPanel><Button x:Name="ExitX" DockPanel.Dock="Right" Content="&#x2715;" Background="#222222" Foreground="#EEEEEE" Padding="8,3"/><TextBlock Text="C W  T E C H" Foreground="#D4AF37" FontWeight="Bold" FontSize="17" VerticalAlignment="Center"/></DockPanel>
<Separator Background="#685528" Margin="0,12"/>
<Border Width="64" Height="64" CornerRadius="32" BorderBrush="#D4AF37" BorderThickness="1" Margin="0,12"><TextBlock Text="&#x23FB;" Foreground="#D4AF37" FontSize="36" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
<TextBlock x:Name="ExitTitle" Foreground="#FFFFFF" FontSize="22" FontWeight="Bold" TextAlignment="Center" TextWrapping="Wrap"/>
<TextBlock x:Name="ExitThanks" Foreground="#AAAAAA" TextAlignment="Center" Margin="0,10"/>
<TextBlock x:Name="ExitDetail" Foreground="#CCCCCC" TextAlignment="Center" TextWrapping="Wrap" Margin="0,0,0,22"/>
<Grid><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Button x:Name="ExitCancel" Background="#222222" Foreground="#FFFFFF" Margin="0,0,6,0" IsCancel="True"/><Button x:Name="ExitConfirm" Grid.Column="1" Background="#D4AF37" Foreground="#111111" FontWeight="Bold" Margin="6,0,0,0"/></Grid>
<TextBlock Text="CW TECH &#xB7; PREMIUM EXPERIENCE" Foreground="#C7A85E" FontSize="10" HorizontalAlignment="Center" Margin="0,20,0,0"/>
</StackPanel></Border></Window>
'@
        $exitDialog = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($exitXaml))
        $exitDialog.Owner = $sender
        $en = $script:Language -eq 'en'
        $exitDialog.FindName('ExitTitle').Text = if ($en) { 'Close CW-WinOptimizer?' } else { 'Cerrar CW-WinOptimizer?' }
        $exitDialog.FindName('ExitThanks').Text = if ($en) { 'Thank you for using CW TECH.' } else { 'Gracias por utilizar CW TECH.' }
        $exitDialog.FindName('ExitDetail').Text = if ($en) { 'Your saved session will remain available.' } else { 'Tu sesion guardada se conservara.' }
        $exitDialog.FindName('ExitCancel').Content = if ($en) { 'Cancel' } else { 'Cancelar' }
        $exitDialog.FindName('ExitConfirm').Content = if ($en) { 'Close application' } else { 'Cerrar aplicacion' }
        $exitDialog.FindName('ExitX').Add_Click({ $exitDialog.DialogResult = $false }.GetNewClosure())
        $exitDialog.FindName('ExitConfirm').Add_Click({ $exitDialog.DialogResult = $true }.GetNewClosure())
        $pulse = [Windows.Media.Animation.DoubleAnimation]::new(0.25,0.9,[Windows.Duration]::new([TimeSpan]::FromMilliseconds(850)))
        $pulse.AutoReverse = $true
        $pulse.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $glow = $exitDialog.FindName('ExitGlow')
        if ($glow) { $glow.BeginAnimation([Windows.Media.Effects.DropShadowEffect]::OpacityProperty,$pulse) }
        if ($exitDialog.ShowDialog() -ne $true) { return }
        $script:CWExitApproved = $true
        if ($script:CWLoginSoundToggle -and $script:CWLoginSoundToggle.IsChecked) { [System.Media.SystemSounds]::Asterisk.Play() }
        $script:CWExitWindow = $sender
        [void]$sender.Dispatcher.BeginInvoke([Action]{
            $logo = $null
            $logo = $script:CWTransparentLogo
            if ($script:CWDisksAuto) { $script:CWDisksAuto.Stop() }
            if ($script:DashboardTimer) { $script:DashboardTimer.Stop() }
            if ($script:CpuLoadTimer) { $script:CpuLoadTimer.Stop() }
            foreach ($timer in @($script:CWPerfTimer,$script:ActivityTimer,$script:InventoryTimer,$script:ClockTimer,$script:DiagAutoTimer)) {
                if ($timer) { $timer.Stop() }
            }
            # Request cancellation asynchronously while the farewell animation is visible.
            foreach ($worker in @($script:CWDisksWorker,$script:CWDiagJob)) {
                if ($worker -and $worker.InvocationStateInfo.State -eq 'Running') {
                    try { [void]$worker.BeginStop($null,$null) } catch { Write-Warning ('Shutdown cancellation: ' + $_.Exception.Message) }
                }
            }
            Show-CWBye -Owner $script:CWExitWindow -Detail $(if ($script:Language -eq 'en') {'See you soon!'} else {'Hasta pronto!'}) -Logo $logo
            $script:CWExitWindow.Close()
        })

    } catch {
        $script:CWExitApproved = $false
        $sender.IsEnabled = $true
        $sender.Opacity = 1
        Write-Warning ('Exit dialog: ' + $_.Exception.Message)
        if ([Windows.MessageBox]::Show('Cerrar CW-WinOptimizer?','CW TECH','YesNo','Question') -eq 'Yes') { $e.Cancel = $false }
    }
})
$window.Add_ContentRendered({
    if ($script:CWStartupWindow) {
        Set-CWStartupStage 100 'Inicio completado' 'Startup complete'
        $script:CWStartupWindow.Close()
        $script:CWStartupWindow = $null
        $script:CWStartupProgress = $null
        $script:CWStartupStage = $null
    }
    if ($script:CWVerifiedPlan -eq 'PRO' -and (Get-Command Update-CWDiagnostics -ErrorAction SilentlyContinue)) {
        [void]$window.Dispatcher.BeginInvoke([Action]{ Update-CWDiagnostics },[Windows.Threading.DispatcherPriority]::Background)
    }
})
try { $window.ShowDialog() | Out-Null } finally {
    if ($script:CWStartupWindow) { $script:CWStartupWindow.Close(); $script:CWStartupWindow = $null }
}
