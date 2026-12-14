$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $PSScriptRoot 'build'
[void][IO.Directory]::CreateDirectory($build)
$sourcePath = Join-Path $root 'CW-WinOptimizer-2.4.ps1'
$utf8 = [Text.UTF8Encoding]::new($false,$true)
$source = $utf8.GetString([IO.File]::ReadAllBytes($sourcePath)).TrimStart([char]0xFEFF)
$tokens = $null; $errors = $null
[void][Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errors)
if ($errors.Count) { $errors | ForEach-Object { Write-Host $_.Message }; throw 'PowerShell syntax validation failed' }
# Avoid expansion of PowerShell variable syntax in the version pattern.
$versionMatch = [regex]::Match($source, '(?m)^\s*\$script:Version\s*=\s*''([0-9.]+)''')
if (-not $versionMatch.Success) { throw 'Application version not found' }
$version = $versionMatch.Groups[1].Value
[IO.File]::WriteAllText((Join-Path $build 'CW-WinOptimizer-2.4.ps1'),$source,[Text.UTF8Encoding]::new($true))
$icon = [regex]::Match($source, '(?m)^\s*\$iconBase64\s*=\s*@''\r?\n([A-Za-z0-9+/=\r\n]+)\r?\n''@')
if (-not $icon.Success) { throw 'Embedded CW icon not found' }
$iconPath = Join-Path $build 'CW-WinOptimizer.ico'
# Generate an alpha-transparent multi-resolution gold CW icon for Setup and launcher.
Add-Type -AssemblyName System.Drawing
Add-Type -Path (Join-Path $PSScriptRoot 'TransparentIcon.cs') -ReferencedAssemblies System.Drawing -ErrorAction Stop
[CWInstallerIcon]::ConvertIcon([Convert]::FromBase64String($icon.Groups[1].Value),$iconPath)
Write-Host 'Transparent CW icon generated and alpha-validated.'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) { throw '.NET Framework C# compiler not found' }
$exe = Join-Path $build 'CW-WinOptimizer.exe'
& $csc /nologo /target:winexe /platform:x64 /optimize+ "/out:$exe" "/win32icon:$iconPath" "/win32manifest:$(Join-Path $PSScriptRoot 'launcher.manifest')" /reference:System.Windows.Forms.dll "/reference:$([System.Management.Automation.PowerShell].Assembly.Location)" (Join-Path $PSScriptRoot 'Launcher.cs')
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $exe)) { throw 'Launcher compilation failed' }
[CWInstallerIcon]::ValidateExecutable($exe)
$updater = Join-Path $build 'CW-BetaUpdater.exe'
& $csc /nologo /target:winexe /platform:x64 /optimize+ "/out:$updater" "/win32manifest:$(Join-Path $PSScriptRoot 'launcher.manifest')" /reference:System.Windows.Forms.dll /reference:System.Web.Extensions.dll /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll (Join-Path $PSScriptRoot 'BetaUpdater.cs')
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $updater)) { throw 'Beta updater compilation failed' }
$test = Start-Process -FilePath $updater -ArgumentList '--self-test' -PassThru
if (-not $test.WaitForExit(30000)) { $test.Kill(); throw 'Beta updater self-test timeout' }
if ($test.ExitCode -ne 0) { throw 'Beta updater self-test failed' }
$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) {
    $candidates = @((Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),(Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe'))
    $iscc = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
if (-not $iscc) { throw 'Inno Setup 6 compiler not found' }
& $iscc "/DAppVersion=$version" (Join-Path $PSScriptRoot 'CW-WinOptimizer.iss')
if ($LASTEXITCODE -ne 0) { throw 'Setup compilation failed' }
$setup = Join-Path $PSScriptRoot 'output\CW-WinOptimizer-Native-Engine-3.0-Beta-Setup.exe'
if (-not (Test-Path $setup)) { throw 'Setup executable missing' }
[CWInstallerIcon]::ValidateExecutable($setup)
$hash = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'output\SHA256.txt'),"$hash  CW-WinOptimizer-Native-Engine-3.0-Beta-Setup.exe")
# Record internal build integrity for independent review; not a signature or release approval.
$reviewFiles = @(
    (Join-Path $build 'CW-WinOptimizer-2.4.ps1'),
    $exe,
    $updater,
    $setup
)
$reviewHashes = foreach ($file in $reviewFiles) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw 'Required build file missing' }
    $item = Get-Item -LiteralPath $file
    [ordered]@{
        name = $item.Name
        bytes = $item.Length
        sha256 = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    }
}
$reviewManifest = [ordered]@{ version = $version; releaseApproved = $false; files = @($reviewHashes) }
$reviewManifest | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'output\BUILD-INTEGRITY-REVIEW.json') -Encoding UTF8
Write-Host 'Build integrity manifest generated for review; release approval remains pending.'
Write-Host "Setup built: $setup"
