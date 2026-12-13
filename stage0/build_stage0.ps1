# Grava stage0.exe a partir do hex-seed verificável stage0.hex (PowerShell nativo, zero Python/C)
$hexPath = Join-Path $PSScriptRoot "stage0.hex"
$exePath = Join-Path $PSScriptRoot "stage0.exe"

$lines = Get-Content $hexPath
$bytes = New-Object System.Collections.Generic.List[byte]

foreach ($line in $lines) {
    $clean = ($line -split '#')[0].Trim()
    if ([string]::IsNullOrWhiteSpace($clean)) { continue }
    foreach ($tok in ($clean -split '\s+')) {
        $bytes.Add([Convert]::ToByte($tok, 16))
    }
}

[System.IO.File]::WriteAllBytes($exePath, $bytes.ToArray())
Write-Output "[stage0] Gravado $exePath ($($bytes.Count) bytes)"
