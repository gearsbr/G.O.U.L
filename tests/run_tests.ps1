# G.O.U.L. Automated Regression & Determinism Suite (100% Native .gl Direct Runner)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

$pass = 0
$total = 6

function Run-DirectTest($name, $src, $expected) {
    & .\bin\goul.exe $src
    if ($LASTEXITCODE -eq $expected) {
        Write-Host "[PASS] $name -> exit code $LASTEXITCODE (direct .gl, no .exe)"
        return 1
    } else {
        Write-Host "[FAIL] $name -> got $LASTEXITCODE, expected $expected"
        return 0
    }
}

$pass += Run-DirectTest "Core0 (VirtualAlloc + while + if/else + load/store)" "stage0\test_core0.gl" 47
$pass += Run-DirectTest "Geometria v1.1 (struct Vec3 + arr[i] + f64 SSE2)" "stage1\test_geom.gl" 32
$pass += Run-DirectTest "v1.3 (Recursao + Escopo Lexico + 45 Locais)" "tests\test_v13_scope_frame.gl" 49
$pass += Run-DirectTest "goul_std v2.1 (Arena + Paths + Strings + RNG + Units)" "std\goul_std.gl" 42

# Test 5: Hangman direct .gl execution (multi-char line draining "escola")
$hangOut = ("escola`n1`nA`na`nm`ni`ng`no`ns`n" | .\bin\goul.exe examples\hangman.gl) -join "`n"
if ($LASTEXITCODE -eq 0 -and $hangOut -match "Digite apenas UMA letra" -and $hangOut -match "Parabens, voce venceu! Palavra: amigos") {
    Write-Output "[PASS] Hangman (Direct .gl + Line-drain 'escola' + Arena) -> exit code 0"
    $pass += 1
} else {
    Write-Output "[FAIL] Hangman test failed (exit=$LASTEXITCODE)"
}

# Test 6: Bit-for-bit SHA-256 self-hosting determinism (stage2 == stage3)
.\bin\goul.exe stage1\stage1.gl tests\stage2_det.exe
.\tests\stage2_det.exe stage1\stage1.gl tests\stage3_det.exe
$h2 = (Get-FileHash tests\stage2_det.exe -Algorithm SHA256).Hash
$h3 = (Get-FileHash tests\stage3_det.exe -Algorithm SHA256).Hash
Remove-Item tests\stage2_det.exe, tests\stage3_det.exe -Force -ErrorAction SilentlyContinue
if ($h2 -eq $h3) {
    Write-Output "[PASS] Determinism SHA-256 (stage2 == stage3: $($h2.Substring(0,16))...)"
    $pass += 1
} else {
    Write-Output "[FAIL] Determinism mismatch: $h2 vs $h3"
}

Pop-Location
Write-Output ""
Write-Output "=== SUITE G.O.U.L. v2.2 (.gl): $pass/$total TESTES PASSARAM ==="
if ($pass -ne $total) { exit 1 }
