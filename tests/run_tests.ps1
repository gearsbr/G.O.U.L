# G.O.U.L. Automated Regression, Edge-Case & Determinism Suite (100% Native .gu)
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

$pass = 0
$total = 25

function Run-DirectTest($name, $src, $expected) {
    & .\bin\goul.exe $src
    if ($LASTEXITCODE -eq $expected) {
        Write-Host "[PASS] $name -> exit code $LASTEXITCODE (direct .gu, no .exe)"
        return 1
    } else {
        Write-Host "[FAIL] $name -> got $LASTEXITCODE, expected $expected"
        return 0
    }
}

function Run-NegativeTest($name, $code, $expectedPattern) {
    $tmpSrc = "tests\_neg_tmp.gu"
    $tmpExe = "tests\_neg_tmp.exe"
    Set-Content -Path $tmpSrc -Value $code -Encoding Ascii
    $out = (& .\bin\goul.exe $tmpSrc $tmpExe 2>&1) -join "`n"
    $ec = $LASTEXITCODE
    Remove-Item $tmpSrc, $tmpExe -Force -ErrorAction SilentlyContinue
    if ($ec -ne 0 -and $out -match "\[G\.O\.U\.L\. ERROR\]" -and $out -match $expectedPattern) {
        Write-Host "[PASS] $name -> rejected cleanly (exit=$ec)"
        return 1
    } else {
        Write-Host "[FAIL] $name -> exit=$ec, output=$out"
        return 0
    }
}

# Core & Regression Suite (Tests 1-7)
$pass += Run-DirectTest "Core0 (VirtualAlloc + while + if/else + load/store)" "stage0\test_core0.gu" 47
$pass += Run-DirectTest "Geometria v1.1 (struct Vec3 + arr[i] + f64 SSE2)" "stage1\test_geom.gu" 32
$pass += Run-DirectTest "v1.3 (Recursao + Escopo Lexico + 45 Locais)" "tests\test_v13_scope_frame.gu" 49
$pass += Run-DirectTest "goul_std v2.1 (Arena + Paths + Strings + RNG + Units)" "std\goul_std.gu" 42

# Test 5: Hangman direct .gu execution (multi-char line draining "escola")
$hangOut = ("escola`n1`nA`na`nm`ni`ng`no`ns`n" | .\bin\goul.exe examples\hangman.gu) -join "`n"
if ($LASTEXITCODE -eq 0 -and $hangOut -match "Digite apenas UMA letra" -and $hangOut -match "Parabens, voce venceu! Palavra: amigos") {
    Write-Output "[PASS] Hangman (Direct .gu + Line-drain 'escola' + Arena) -> exit code 0"
    $pass += 1
} else {
    Write-Output "[FAIL] Hangman test failed (exit=$LASTEXITCODE)"
}

# Test 6: Bit-for-bit SHA-256 self-hosting determinism (stage2 == stage3)
Remove-Item tests\stage2_det.exe, tests\stage3_det.exe -Force -ErrorAction SilentlyContinue
& .\bin\goul.exe stage1\stage1.gu tests\stage2_det.exe
$ec2 = $LASTEXITCODE
$ec3 = -1
if ($ec2 -eq 0 -and (Test-Path tests\stage2_det.exe)) {
    & .\tests\stage2_det.exe stage1\stage1.gu tests\stage3_det.exe
    $ec3 = $LASTEXITCODE
}
if ($ec2 -eq 0 -and $ec3 -eq 0 -and (Test-Path tests\stage2_det.exe) -and (Test-Path tests\stage3_det.exe)) {
    $h2 = (Get-FileHash tests\stage2_det.exe -Algorithm SHA256).Hash
    $h3 = (Get-FileHash tests\stage3_det.exe -Algorithm SHA256).Hash
    Remove-Item tests\stage2_det.exe, tests\stage3_det.exe -Force -ErrorAction SilentlyContinue
    if ($h2 -eq $h3) {
        Write-Output "[PASS] Determinism SHA-256 (stage2 == stage3: $($h2.Substring(0,16))...)"
        $pass += 1
    } else {
        Write-Output "[FAIL] Determinism mismatch: $h2 vs $h3"
    }
} else {
    Remove-Item tests\stage2_det.exe, tests\stage3_det.exe -Force -ErrorAction SilentlyContinue
    Write-Output "[FAIL] Determinism build failed (stage2_exit=$ec2, stage3_exit=$ec3)"
}

# Test 7: Edge cases (arithmetic, null-ptr guard, strings, 64KB mem, recursion depth)
$pass += Run-DirectTest "Edge Cases (Null-Ptr + 64KB Mem + Recursion + Arithmetic)" "tests\test_edge_cases.gu" 42

# Test 8: Multi-file relative import + goul_std deduplication
Set-Content -Path "tests\_mod_h.gu" -Value "fn mod_add(a: i64, b: i64) -> i64 { return a + b; }" -Encoding Ascii
Set-Content -Path "tests\_mod_m.gu" -Value "import _mod_h;`nimport _mod_h;`nimport goul_std;`nimport goul_std;`nfn main() -> i64 { return mod_add(20, 22); }" -Encoding Ascii
$pass += Run-DirectTest "Modules (Relative .gu + Dedup Include Guard)" "tests\_mod_m.gu" 42
Remove-Item "tests\_mod_h.gu", "tests\_mod_m.gu" -Force -ErrorAction SilentlyContinue

# Negative Tests (Tests 9-11): Invalid code MUST be rejected with file:line:col
$pass += Run-NegativeTest "Negative: Missing semicolon" "fn main() -> i64 {`n    let x: i64 = 10`n    return x;`n}" "Expected ';'"
$pass += Run-NegativeTest "Negative: Unterminated string" "fn main() -> i64 {`n    let s: *u8 = `"unterminated;`n    return 0;`n}" "Unterminated string literal"
$pass += Run-NegativeTest "Negative: Duplicate function symbol" "fn f() -> i64 { return 1; }`nfn f() -> i64 { return 2; }`nfn main() -> i64 { return f(); }" "Duplicate function definition"

# Test 12: CLI --version and --help flags
$verOut = (& .\bin\goul.exe --version) -join "`n"
$hlpOut = (& .\bin\goul.exe --help) -join "`n"
if ($LASTEXITCODE -eq 0 -and $verOut -match "G\.O\.U\.L\. v1\.2\.0" -and $hlpOut -match "Usage:") {
    Write-Host "[PASS] CLI Flags (--version & --help) -> exit code 0"
    $pass += 1
} else {
    Write-Host "[FAIL] CLI Flags test failed"
}

# Test 13: Examples (hello_world with \r\n escapes + recursive fibonacci)
$hwOut = (& .\bin\goul.exe examples\hello_world.gu) -join "`n"
$hwEc = $LASTEXITCODE
& .\bin\goul.exe examples\fibonacci.gu
$fibEc = $LASTEXITCODE
if ($hwEc -eq 0 -and $hwOut -match "Hello from G\.O\.U\.L\. v1\.2\.0!" -and $fibEc -eq 55) {
    Write-Host "[PASS] Examples (hello_world \\r\\n escapes + fib(10)=55) -> ok"
    $pass += 1
} else {
    Write-Host "[FAIL] Examples test failed (hw=$hwEc, fib=$fibEc)"
}

# Test 14: v1.2.0 operators (unary -, !, &&, ||) + Alib math (trig/isqrt/atan2/hash2)
$t14 = @"
Alib import math

fn main() -> i64 {
    let a: i64 = -10;
    let b: i64 = -a;
    if !(b == 10) { return 1; }
    if b != 10 || a != -10 { return 2; }
    if math_sin_deg(90) != 1000 || math_cos_deg(0) != 1000 { return 3; }
    if math_sin_deg(-90) != -1000 || math_cos_deg(180) != -1000 { return 4; }
    if math_isqrt(144) != 12 { return 5; }
    let ang: i64 = math_atan2_deg(100, 100);
    if ang < 42 || ang > 48 { return 6; }
    let h: i64 = math_hash2(7, 13);
    if h <= 0 { return 7; }
    if b == 10 && a < 0 && !0 { return 42; }
    return 8;
}
"@
Set-Content -Path "tests\_t14_v12.gu" -Value $t14 -Encoding Ascii
$pass += Run-DirectTest "v1.2.0 Ops (unary -/!, &&/||) + Alib math (trig/isqrt/atan2/hash2)" "tests\_t14_v12.gu" 42
Remove-Item "tests\_t14_v12.gu" -Force -ErrorAction SilentlyContinue

# Test 15: Alib term + log + mem integration
$t15 = @"
Alib import mem
Alib import term
Alib import log
Alib import io

fn main() -> i64 {
    let buf: *u8 = mem_alloc(1024);
    if buf == 0 { return 1; }
    mem_zero(buf, 1024);
    mem_store_u32(buf + 512, 0x12345678);
    if mem_load_u32(buf + 512) != 0x12345678 { return 2; }
    let mut p: i64 = 0;
    p = term_buf_fg256(buf, p, 205);
    p = term_buf_str(buf, p, "OK");
    p = term_buf_reset(buf, p);
    store_u8(buf + p, 0);
    if load_u8(buf) != 27 || load_u8(buf + 1) != 91 { return 3; }
    let h: i64 = log_open("tests\_t15_tmp.log");
    if h == -1 || h == 0 { return 4; }
    let w: i64 = log_writeln(h, buf);
    log_close(h);
    if w <= 6 { return 5; }
    if !io_file_exists("tests\_t15_tmp.log") { return 6; }
    mem_free(buf);
    return 42;
}
"@
Set-Content -Path "tests\_t15_alib.gu" -Value $t15 -Encoding Ascii
$pass += Run-DirectTest "Alib term + log + mem integration" "tests\_t15_alib.gu" 42
Remove-Item "tests\_t15_alib.gu", "tests\_t15_tmp.log" -Force -ErrorAction SilentlyContinue

# Test 16: Short-circuit &&/|| (null-ptr guard) + unary precedence
$t16 = @"
fn main() -> i64 {
    let p: *u8 = 0;
    if p != 0 && load_u8(p) == 65 { return 1; }
    if !(1 || load_u8(p) == 65) { return 2; }
    let x: i64 = 5;
    if --x != 5 { return 3; }
    if -(3 + 4) != -7 { return 4; }
    if !(x == 6) && (p == 0 || load_u8(p) == 99) { return 42; }
    return 5;
}
"@
Set-Content -Path "tests\_t16_sc.gu" -Value $t16 -Encoding Ascii
$pass += Run-DirectTest "Short-circuit &&/|| (null-ptr guard) + unary precedence" "tests\_t16_sc.gu" 42
Remove-Item "tests\_t16_sc.gu" -Force -ErrorAction SilentlyContinue

# Test 17: 8-parameter Win64 ABI function call (stack args 5..8)
$t17 = @"
fn sum8(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64) -> i64 {
    return a + b + c + d + e + f + g + h;
}
fn main() -> i64 {
    return sum8(1, 2, 3, 4, 5, 6, 7, 14);
}
"@
Set-Content -Path "tests\_t17_abi8.gu" -Value $t17 -Encoding Ascii
$pass += Run-DirectTest "8-param Win64 ABI (register + stack args)" "tests\_t17_abi8.gu" 42
Remove-Item "tests\_t17_abi8.gu" -Force -ErrorAction SilentlyContinue

# Test 18: Quoted CLI paths with spaces (in_path & out_path)
$spDir = "tests\_sp dir"
New-Item -ItemType Directory -Path $spDir -Force | Out-Null
$spGu = "$spDir\app.gu"
$spExe = "$spDir\app.exe"
Set-Content -Path $spGu -Value "fn main() -> i64 { return 42; }" -Encoding Ascii
& .\bin\goul.exe $spGu $spExe
$cEc = $LASTEXITCODE
$rEc = -1
if ($cEc -eq 0 -and (Test-Path $spExe)) {
    & .\$spExe
    $rEc = $LASTEXITCODE
}
Remove-Item $spDir -Recurse -Force -ErrorAction SilentlyContinue
if ($cEc -eq 0 -and $rEc -eq 42) {
    Write-Host "[PASS] Quoted CLI paths with spaces -> exit code 42"
    $pass += 1
} else {
    Write-Host "[FAIL] Quoted CLI paths failed (compile=$cEc, run=$rEc)"
}

# Test 19: Alib import test + goul_std + alib/mem coexistence (no mem_zero collision, real VirtualFree)
$passAlib = 0
& .\bin\goul.exe tests\test_alib_import.gu
$alibEc = $LASTEXITCODE
$t19 = @"
import goul_std;
Alib import mem

fn main() -> i64 {
    let p: *u8 = mem_alloc(256);
    if p == 0 { return 1; }
    mem_zero(p, 256);
    std_mem_zero(p, 256);
    mem_free(p);
    let h: *u8 = heap_alloc(128);
    if h == 0 { return 2; }
    heap_free(h);
    return 42;
}
"@
Set-Content -Path "tests\_t19_coexist.gu" -Value $t19 -Encoding Ascii
& .\bin\goul.exe tests\_t19_coexist.gu
$coexEc = $LASTEXITCODE
Remove-Item "tests\_t19_coexist.gu" -Force -ErrorAction SilentlyContinue
if ($alibEc -eq 42 -and $coexEc -eq 42) {
    Write-Host "[PASS] Alib import + goul_std/mem coexistence (no mem_zero clash) -> exit 42"
    $pass += 1
} else {
    Write-Host "[FAIL] Alib/std coexistence failed (alib=$alibEc, coex=$coexEc)"
}

# Test 20: Remaining examples (cli_args.gu & bambu_a1_calc.gu)
& .\bin\goul.exe examples\cli_args.gu
$cliEc = $LASTEXITCODE
& .\bin\goul.exe examples\bambu_a1_calc.gu
$bambuEc = $LASTEXITCODE
if ($cliEc -eq 0 -and $bambuEc -eq 0) {
    Write-Host "[PASS] Examples (cli_args + bambu_a1_calc) -> exit code 0"
    $pass += 1
} else {
    Write-Host "[FAIL] Examples (cli_args=$cliEc, bambu=$bambuEc)"
}

# Test 21 (Negative): Undeclared variable must be rejected
$pass += Run-NegativeTest "Negative: Undeclared variable" "fn main() -> i64 {`n    return nope;`n}" "Undeclared variable"

# Test 22 (Negative): Unresolved function symbol must be rejected
$pass += Run-NegativeTest "Negative: Unresolved function symbol" "fn main() -> i64 {`n    return missing_fn();`n}" "Unresolved function symbol"

# Test 23: Nested 8-param Win64 ABI calls + local frame preservation
$t23 = @"
fn sum8(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64) -> i64 {
    let keep: i64 = a + h;
    return keep + b + c + d + e + f + g;
}
fn nested8(x: i64) -> i64 {
    let save1: i64 = x * 2;
    let r1: i64 = sum8(1, 2, 3, 4, 5, 6, 7, save1);
    let save2: i64 = r1 - 28;
    let r2: i64 = sum8(save2, 1, 1, 1, 1, 1, 1, 1);
    if save1 != 14 { return 1; }
    if r2 != 21 { return 2; }
    return r1;
}
fn main() -> i64 {
    return nested8(7);
}
"@
Set-Content -Path "tests\_t23_nested8.gu" -Value $t23 -Encoding Ascii
$pass += Run-DirectTest "Nested 8-param Win64 ABI + frame preservation" "tests\_t23_nested8.gu" 42
Remove-Item "tests\_t23_nested8.gu" -Force -ErrorAction SilentlyContinue

# Test 24 (Negative): Missing imported module must be rejected cleanly
$pass += Run-NegativeTest "Negative: Missing imported module" "import modulo_inexistente;`nfn main() -> i64 { return 0; }" "Imported module not found"

# Test 25: Installer payload audit + isolated distribution smoke test
$t25Ok = $true
$instTmp = "tests\_inst_ci_tmp.exe"
& .\bin\goul.exe installer\goul_install.gu $instTmp
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $instTmp)) { $t25Ok = $false }
Remove-Item $instTmp -Force -ErrorAction SilentlyContinue

$instSrc = [IO.File]::ReadAllText((Join-Path $root "installer\goul_install.gu"))
if ($instSrc -notmatch 'let payload: \*u8 = "([A-Za-z0-9+/=]+)";') {
    $t25Ok = $false
} else {
    $decoded = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Matches[1]))
    if ($decoded -notmatch 'GOUL_v1\.2\.0_win64\.zip' -or
        $decoded -notmatch 'GOUL_v1\.2\.0_win64\.sha256' -or
        $decoded -match 'Invoke-Expression' -or
        $decoded -match '1\.0\.1') {
        $t25Ok = $false
    }
}
if ($instSrc -match 'Invoke-Expression') { $t25Ok = $false }

$isoDir = Join-Path $env:TEMP "goul_iso_pkg_test"
if (Test-Path $isoDir) { Remove-Item $isoDir -Recurse -Force }
New-Item -ItemType Directory -Path "$isoDir\std", "$isoDir\alib" -Force | Out-Null
Copy-Item "bin\goul.exe" "$isoDir\goul.exe" -Force
Copy-Item "std\goul_std.gu" "$isoDir\std\goul_std.gu" -Force
Copy-Item "alib\*" "$isoDir\alib\" -Recurse -Force
$isoSrc = Join-Path $isoDir "smoke.gu"
Set-Content -Path $isoSrc -Value "Alib import math`nfn main() -> i64 { return math_clamp(math_lerp(10, 50, 80), 0, 100); }" -Encoding Ascii
Push-Location $isoDir
$isoVer = (& .\goul.exe --version) -join "`n"
& .\goul.exe .\smoke.gu
$isoEc = $LASTEXITCODE
Pop-Location
Remove-Item $isoDir -Recurse -Force -ErrorAction SilentlyContinue
if ($isoVer -notmatch "G\.O\.U\.L\. v1\.2\.0" -or $isoEc -ne 42) { $t25Ok = $false }

if ($t25Ok) {
    Write-Host "[PASS] Installer payload v1.2.0 (SHA-256, no IEX) + isolated package smoke -> exit 42"
    $pass += 1
} else {
    Write-Host "[FAIL] Installer payload or isolated package test failed"
}

Pop-Location
Write-Output ""
Write-Output "=== SUITE G.O.U.L. v1.2.0 (.gu): $pass/$total TESTES PASSARAM ==="
if ($pass -ne $total) { exit 1 }
