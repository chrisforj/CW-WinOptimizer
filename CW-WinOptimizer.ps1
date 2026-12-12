# =============================================================================
#  ASHNA WINOPTIMIZER - Optimizador y Desinstalador para Windows 11 (25H2)
#  Version 1.0 | GUI WPF | Auto-elevacion | Undo integrado
#
#  EJECUCION LOCAL (PowerShell normal - se auto-eleva a Admin):
#     powershell -ExecutionPolicy Bypass -File .\Ashna-WinOptimizer.ps1
#
#  PARA EJECUTARLO CON UNA LINEA (estilo Chris Titus WinUtil):
#     1) Sube este .ps1 a GitHub (raw) o a tu servidor web.
#     2) En PowerShell:   irm https://TU-USUARIO.github.io/winopt/Ashna-WinOptimizer.ps1 | iex
# =============================================================================

# -----------------------------------------------------------------------------
# 0. AUTO-ELEVACION
# -----------------------------------------------------------------------------
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

# -----------------------------------------------------------------------------
# 1. SETUP
# -----------------------------------------------------------------------------
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$ErrorActionPreference = 'Continue'
$script:Version     = '1.0'
$script:LogBox      = $null
$script:ConfigDir   = "$env:ProgramData\AshnaWinOptimizer"
$script:UndoLogPath = Join-Path $script:ConfigDir 'undo-log.json'
$script:RestorePointCreated = $false
$script:CheckBoxes  = @{}
$script:Catalog     = $null

if (-not (Test-Path $script:ConfigDir)) {
    New-Item $script:ConfigDir -ItemType Directory -Force | Out-Null
}

# -----------------------------------------------------------------------------
# 2. HELPERS
# -----------------------------------------------------------------------------
function Write-Log {
    param([string]$Message, [string]$Color = 'White')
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
    Write-Log 'Creando punto de restauracion del sistema...' 'Cyan'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        Checkpoint-Computer -Description 'Ashna WinOptimizer - antes de cambios' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        $script:RestorePointCreated = $true
        Write-Log 'OK: punto de restauracion creado.' 'Green'
    } catch {
        Write-Log "WARN: punto de restauracion fallido ($($_.Exception.Message)). Continuando." 'Yellow'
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
# 4. ACCIONES
# -----------------------------------------------------------------------------
function Invoke-Apply {
    $selected = @($script:CheckBoxes.GetEnumerator() | Where-Object { $_.Value.IsChecked })
    if ($selected.Count -eq 0) {
        Write-Log 'No hay elementos seleccionados.' 'Yellow'
        return
    }
    New-RestorePointIfNeeded
    $ok = 0; $fail = 0
    foreach ($kv in $selected) {
        $item = $script:Catalog | Where-Object Id -eq $kv.Key
        if (-not $item) { continue }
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
    $selected = @($script:CheckBoxes.GetEnumerator() | Where-Object { $_.Value.IsChecked })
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
    New-RestorePointIfNeeded
    Write-Log 'Desinstalando TODO el bloatware de la pestana Desbloat...' 'Cyan'
    $appxItems = $script:Catalog | Where-Object Tab -eq 'Desbloat'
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

# -----------------------------------------------------------------------------
# 5. GUI (WPF)
# -----------------------------------------------------------------------------
function Build-GUI {
    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Ashna WinOptimizer v$($script:Version) - Windows 11"
        Height="720" Width="980" WindowStartupLocation="CenterScreen"
        Background="#1E1F26">
  <Grid Margin="10">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="220"/>
    </Grid.RowDefinitions>

    <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,8">
      <TextBlock Text="ASHNA WINOPTIMIZER" FontSize="22" FontWeight="Bold" Foreground="#4FC3F7" VerticalAlignment="Center"/>
      <TextBlock Text="  v$($script:Version)  |  Optimizador para Windows 11" FontSize="12" Foreground="#AAAAAA" VerticalAlignment="Center"/>
    </StackPanel>

    <Grid Grid.Row="1">
      <TabControl Background="#25262E" BorderBrush="#3A3B45">
        <TabItem Header="Privacidad">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelPrivacidad" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Desbloat">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelDesbloat" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Gaming">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelGaming" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Servicios">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="PanelServicios" Margin="8"/>
          </ScrollViewer>
        </TabItem>
        <TabItem Header="Info">
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="12">
              <TextBlock Foreground="#DDDDDD" FontSize="13" TextWrapping="Wrap" LineHeight="22"
                Text="USO:&#10;1. Marca las casillas que quieras (pestanas Privacidad / Desbloat / Gaming / Servicios).&#10;2. Pulsa APLICAR SELECCION.&#10;3. Para revertir: marca las mismas casillas y pulsa DESHACER SELECCION.&#10;&#10;Al aplicar el primer cambio se crea un punto de restauracion automaticamente.&#10;Las apps UWP desinstaladas pueden reinstalarse desde Microsoft Store.&#10;&#10;Marcar todo / Desmarcar todo afecta a las cuatro pestanas a la vez."/>
            </StackPanel>
          </ScrollViewer>
        </TabItem>
      </TabControl>
    </Grid>

    <Grid Grid.Row="2" Margin="0,8,0,0">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
      </Grid.RowDefinitions>
      <WrapPanel Grid.Row="0" Margin="0,0,0,6">
        <Button x:Name="BtnSelectAll" Content="Marcar todo" Width="130" Height="30" Margin="0,0,8,0" Background="#2D2F3A" Foreground="White" BorderBrush="#4FC3F7"/>
        <Button x:Name="BtnUnselectAll" Content="Desmarcar todo" Width="130" Height="30" Margin="0,0,8,0" Background="#2D2F3A" Foreground="White" BorderBrush="#4FC3F7"/>
        <Button x:Name="BtnApply" Content="APLICAR SELECCION" Width="170" Height="30" Margin="0,0,8,0" Background="#1565C0" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnUndo" Content="DESHACER SELECCION" Width="170" Height="30" Margin="0,0,8,0" Background="#8E24AA" Foreground="White" FontWeight="Bold"/>
        <Button x:Name="BtnUndoAll" Content="Deshacer todo (registro)" Width="170" Height="30" Margin="0,0,8,0" Background="#5F6B7A" Foreground="White"/>
        <Button x:Name="BtnBloatAll" Content="Desinstalar TODO bloat" Width="160" Height="30" Background="#B71C1C" Foreground="White" FontWeight="Bold"/>
      </WrapPanel>
      <TextBox x:Name="LogBox" Grid.Row="1" Background="#12131A" Foreground="#9FE8FF" FontFamily="Consolas" FontSize="12"
               IsReadOnly="True" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"/>
    </Grid>
  </Grid>
</Window>
"@

    $reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
    $window = [Windows.Markup.XamlReader]::Load($reader)

    $script:LogBox = $window.FindName('LogBox')
    $btnSelectAll   = $window.FindName('BtnSelectAll')
    $btnUnselectAll = $window.FindName('BtnUnselectAll')
    $btnApply       = $window.FindName('BtnApply')
    $btnUndo        = $window.FindName('BtnUndo')
    $btnUndoAll     = $window.FindName('BtnUndoAll')
    $btnBloatAll    = $window.FindName('BtnBloatAll')

    $panelMap = @{
        'Privacidad' = $window.FindName('PanelPrivacidad')
        'Desbloat'   = $window.FindName('PanelDesbloat')
        'Gaming'     = $window.FindName('PanelGaming')
        'Servicios'  = $window.FindName('PanelServicios')
    }
    foreach ($tabName in @('Privacidad','Desbloat','Gaming','Servicios')) {
        $panel = $panelMap[$tabName]
        $items = $script:Catalog | Where-Object Tab -eq $tabName
        foreach ($item in $items) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Content    = "$($item.Name)  -  $($item.Desc)"
            $cb.Foreground = [System.Windows.Media.Brushes]::LightGray
            $cb.Margin     = New-Object System.Windows.Thickness 0,3,0,3
            $cb.ToolTip    = $item.Desc
            $panel.Children.Add($cb) | Out-Null
            $script:CheckBoxes[$item.Id] = $cb
        }
    }

    $btnSelectAll.Add_Click({
        foreach ($cb in $script:CheckBoxes.Values) { $cb.IsChecked = $true }
        Write-Log 'Todas las casillas marcadas.' 'Gray'
    })
    $btnUnselectAll.Add_Click({
        foreach ($cb in $script:CheckBoxes.Values) { $cb.IsChecked = $false }
        Write-Log 'Todas las casillas desmarcadas.' 'Gray'
    })
    $btnApply.Add_Click({ Invoke-Apply })
    $btnUndo.Add_Click({ Invoke-UndoSelected })
    $btnUndoAll.Add_Click({ Invoke-UndoAllFromLog })
    $btnBloatAll.Add_Click({
        $msg = 'Seguro que quieres desinstalar TODO el bloatware (pestana Desbloat)?'
        if ([System.Windows.MessageBox]::Show($msg, 'Confirmar', 'YesNo', 'Warning') -eq 'Yes') {
            Invoke-UninstallAllBloat
        }
    })

    return $window
}

# -----------------------------------------------------------------------------
# 6. MAIN
# -----------------------------------------------------------------------------
$script:Catalog = Get-Catalog
$window = Build-GUI
Write-Log "Ashna WinOptimizer v$Version iniciado como Administrador." 'Green'
Write-Log 'Al aplicar el primer cambio se crea un punto de restauracion automaticamente.' 'Gray'
Write-Log 'Selecciona casillas y pulsa APLICAR SELECCION.' 'Gray'
$window.ShowDialog() | Out-Null
