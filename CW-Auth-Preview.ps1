# Standalone authentication preview; does not unlock optimizer features.
Add-Type -AssemblyName PresentationFramework
$script:Base = 'https://hfjmyIamcavlnqzyyudp.supabase.co'.ToLowerInvariant()
$script:PublicKey = 'sb_publishable_Hg4IgBpBgVnTdhVENFg_lQ_A6tZ10O9'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CW-WinOptimizer - Auth Preview" Width="420" Height="490" WindowStartupLocation="CenterScreen" Background="#151515" Foreground="#EEEEEE">
<StackPanel Margin="30">
<TextBlock Text="CW TECH" Foreground="#D4AF37" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center"/>
<TextBlock Text="CW-WinOptimizer | FREE / PRO" HorizontalAlignment="Center" Margin="0,8,0,24"/>
<TextBlock Text="Correo / Email"/>
<TextBox x:Name="Email" Height="32" Margin="0,5,0,12"/>
<TextBlock Text="Contraseña / Password"/>
<PasswordBox x:Name="Password" Height="32" Margin="0,5,0,15"/>
<Button x:Name="Login" Content="INICIAR SESIÓN / SIGN IN" Background="#D4AF37" Height="36" Margin="0,0,0,8"/>
<Button x:Name="Register" Content="CREAR CUENTA / SIGN UP" Height="32" Margin="0,0,0,8"/>
<Button x:Name="Logout" Content="CERRAR SESIÓN / SIGN OUT" Height="32" IsEnabled="False"/>
<TextBlock x:Name="Status" TextWrapping="Wrap" Margin="0,15,0,0" Foreground="#D4AF37"/>
</StackPanel>
</Window>
'@
$w = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
$email = $w.FindName('Email')
$password = $w.FindName('Password')
$status = $w.FindName('Status')
$login = $w.FindName('Login')
$register = $w.FindName('Register')
$logout = $w.FindName('Logout')
$script:Token = $null
function Invoke-CWAuth([bool]$signup) {
    if (-not $email.Text.Trim() -or -not $password.Password) { $status.Text = 'Ingresá correo y contraseña.'; return }
    $body = @{email=$email.Text.Trim();password=$password.Password} | ConvertTo-Json -Compress
    $password.Clear()
    $headers = @{apikey=$script:PublicKey}
    $stage = 'Autenticación'
    try {
        $endpoint = if ($signup) { '/auth/v1/signup' } else { '/auth/v1/token?grant_type=password' }
        $response = Invoke-RestMethod -Uri ($script:Base+$endpoint) -Method Post -Headers $headers -ContentType 'application/json' -Body $body -TimeoutSec 15 -ErrorAction Stop
        if ($signup) { $status.Text = 'Si corresponde, revisá tu correo para confirmar el registro.'; return }
        $script:Token = $response.access_token
        if (-not $script:Token) { throw 'No session' }
        $stage = 'Consulta de licencia'
        $headers.Authorization = 'Bearer '+$script:Token
        $rawLicense = Invoke-RestMethod -Uri ($script:Base+'/rest/v1/licenses?select=plan,active,expires_at') -Headers $headers -TimeoutSec 15 -ErrorAction Stop
        $license = @($rawLicense)
        if ($license.Count -ne 1) { throw 'No license' }
        $l = $license[0]
        $valid = $l.active -and ($null -eq $l.expires_at -or [DateTimeOffset]::Parse($l.expires_at) -gt [DateTimeOffset]::UtcNow)
        $status.Text = if ($valid) { 'Sesión iniciada | '+$l.plan.ToUpperInvariant() } else { 'Licencia inactiva o vencida.' }
        $login.IsEnabled = $false
        $register.IsEnabled = $false
        $logout.IsEnabled = $true
    } catch { $script:Token = $null; $code = ''
        if ($_.Exception.Response) { $code = ' HTTP ' + [int]$_.Exception.Response.StatusCode }
        $status.Text = $stage + ': ' + $code + ' - ' + $_.Exception.Message }
}
$login.Add_Click({ Invoke-CWAuth $false })
$register.Add_Click({ Invoke-CWAuth $true })
$logout.Add_Click({
    try { Invoke-RestMethod -Uri ($script:Base+'/auth/v1/logout') -Method Post -Headers @{apikey=$script:PublicKey;Authorization=('Bearer '+$script:Token)} -TimeoutSec 10 -ErrorAction Stop | Out-Null } catch {}
    $script:Token = $null
    $status.Text = 'Sesión cerrada.'
    $login.IsEnabled = $true
    $register.IsEnabled = $true
    $logout.IsEnabled = $false
})
$w.Add_Closed({ $script:Token = $null })
[void]$w.ShowDialog()
