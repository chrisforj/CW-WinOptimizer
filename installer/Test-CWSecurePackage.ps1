[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Package,
    [Parameter(Mandatory=$true)][ValidatePattern('^[A-Fa-f0-9]{64}$')][string]$TrustedSha256,
    [Parameter(Mandatory=$true)][ValidatePattern('^[A-Fa-f0-9]{40}$')][string]$TrustedSignerThumbprint,
    [Parameter(Mandatory=$true)][ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+$')][string]$ExpectedVersion
)
$ErrorActionPreference = 'Stop'
# The reference hash and publisher pin must come from an independently trusted source.
# This checks an existing candidate; it never runs its contents or publishes it.
$pkg = Get-Item -LiteralPath $Package
if ($pkg.PSIsContainer -or $pkg.Length -le 0 -or $pkg.Length -gt 67108864) { throw 'Invalid package size.' }
$hash = (Get-FileHash -LiteralPath $pkg.FullName -Algorithm SHA256).Hash
if ($hash -ne $TrustedSha256) { throw 'Package SHA256 mismatch.' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$names = @('CW-WinOptimizer.exe','CW-WinOptimizer-2.4.ps1','CW-WinOptimizer-Taskbar.ico')
$stage = Join-Path ([IO.Path]::GetTempPath()) ('cw-package-review-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($stage)
try {
    $zip = [IO.Compression.ZipFile]::OpenRead($pkg.FullName)
    try {
        $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach ($entry in $zip.Entries) {
            if ($names -cnotcontains $entry.FullName -or -not $seen.Add($entry.FullName) -or $entry.Length -le 0 -or $entry.Length -gt 16777216) { throw 'Unexpected or oversized package entry.' }
            $inputStream = $entry.Open()
            try {
                $dest = [IO.File]::Open((Join-Path $stage $entry.FullName),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                try {
                    $buf = New-Object byte[] 65536
                    $total = 0L
                    while (($n = $inputStream.Read($buf,0,$buf.Length)) -gt 0) {
                        $total += $n
                        if ($total -gt $entry.Length -or $total -gt 16777216) { throw 'Entry size mismatch.' }
                        $dest.Write($buf,0,$n)
                    }
                    if ($total -ne $entry.Length) { throw 'Incomplete package entry.' }
                } finally { $dest.Dispose() }
            } finally { $inputStream.Dispose() }
        }
        if ($seen.Count -ne $names.Count) { throw 'Missing package entries.' }
    } finally { $zip.Dispose() }
    $engine = Join-Path $stage 'CW-WinOptimizer-2.4.ps1'
    $source = [IO.File]::ReadAllText($engine,[Text.UTF8Encoding]::new($false,$true))
    $versionPattern = '(?m)^\s*\$script:Version\s*=\s*''' + [regex]::Escape($ExpectedVersion) + '''\s*$'
    if ($source -cnotmatch $versionPattern -or $source -cnotmatch '(?m)^\s*\$script:CWNativeBeta\s*=\s*\$true\s*$') { throw 'Unexpected version or channel.' }
    $tokens = $null; $errors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($engine,[ref]$tokens,[ref]$errors)
    if ($errors.Count) { throw 'Engine syntax validation failed.' }
    foreach ($name in @('CW-WinOptimizer.exe','CW-WinOptimizer-2.4.ps1')) {
        $sig = Get-AuthenticodeSignature -LiteralPath (Join-Path $stage $name)
        if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate -or $sig.SignerCertificate.Thumbprint -ne $TrustedSignerThumbprint) { throw ('Untrusted signature: ' + $name) }
    }
    foreach ($name in $names) {
        $file = Join-Path $stage $name
        Write-Host ("SHA256 {0} {1}" -f $name,(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash)
    }
    Write-Host 'Package integrity and publisher checks passed. Malware review and runtime tests remain required.'
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
}
