# G.O.U.L. (GEARS. Operational & Universal Language)
# Ecossistema: GEARS. Corporation | GEARS. Atom (Light Atom OS) | G. Studio
# Copyright (c) 2026 Gabriel Rossi Pereira / GEARS. Corporation. Todos os direitos reservados.

# =============================================================================
# G.O.U.L. Stage 0 (Fase 1B — Core0) — Micro-Assembler x86-64 Puro -> stage0.hex + stage0.exe
# Zero Python, Zero C, Zero compiladores externos.
# =============================================================================
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Pack-U16([uint16]$v) { return ,[BitConverter]::GetBytes($v) }
function Pack-U32([uint32]$v) { return ,[BitConverter]::GetBytes($v) }
function Pack-I32([int32]$v)  { return ,[BitConverter]::GetBytes($v) }
function Pack-U64([uint64]$v) { return ,[BitConverter]::GetBytes($v) }
function Pad-To([byte[]]$b, [int]$sz) {
    $out = New-Object byte[] $sz
    [Array]::Copy($b, $out, [Math]::Min($b.Length, $sz))
    return ,$out
}

# Hash FNV-1a 64-bit determinístico (mesmo algoritmo usado em x86-64 dentro do stage0.exe)
function Hash-Ident([string]$s) {
    [uint64]$mask32 = [uint64]"4294967295"
    [uint64]$h = [uint64]"14695981039346656037"
    foreach ($ch in $s.ToCharArray()) {
        $h = $h -bxor [uint64][byte]$ch
        $lo = $h -band $mask32
        $hi = $h -shr 32
        $p1 = $lo * [uint64]435
        $p2 = ($hi * [uint64]435 + ($p1 -shr 32) + ($lo * [uint64]256)) -band $mask32
        $h = ($p2 -shl 32) -bor ($p1 -band $mask32)
    }
    return $h
}

function Build-Imports([string[]]$funcs, [uint32]$rdataRva) {
    $buf = New-Object System.Collections.Generic.List[byte]
    for ($i=0; $i -lt 40; $i++) { $buf.Add(0) }
    $iltOff = $buf.Count
    for ($i=0; $i -lt (($funcs.Length + 1) * 8); $i++) { $buf.Add(0) }
    $iatOff = $buf.Count
    for ($i=0; $i -lt (($funcs.Length + 1) * 8); $i++) { $buf.Add(0) }
    $dllOff = $buf.Count
    foreach ($b in [Text.Encoding]::ASCII.GetBytes("kernel32.dll`0")) { $buf.Add($b) }
    if ($buf.Count % 2 -ne 0) { $buf.Add(0) }

    $iatMap = @{}
    for ($idx=0; $idx -lt $funcs.Length; $idx++) {
        $hnOff = $buf.Count
        $buf.Add(0); $buf.Add(0)
        foreach ($b in [Text.Encoding]::ASCII.GetBytes($funcs[$idx] + "`0")) { $buf.Add($b) }
        if ($buf.Count % 2 -ne 0) { $buf.Add(0) }
        $hnRva = [uint64]($rdataRva + $hnOff)
        $b64 = Pack-U64 $hnRva
        for ($k=0; $k -lt 8; $k++) { $buf[$iltOff + $idx*8 + $k] = $b64[$k]; $buf[$iatOff + $idx*8 + $k] = $b64[$k] }
        $iatMap[$funcs[$idx]] = [uint32]($rdataRva + $iatOff + $idx*8)
    }
    $d1 = Pack-U32 ($rdataRva + $iltOff); $d2 = Pack-U32 0; $d3 = Pack-U32 0
    $d4 = Pack-U32 ($rdataRva + $dllOff); $d5 = Pack-U32 ($rdataRva + $iatOff)
    $desc = [byte[]]($d1 + $d2 + $d3 + $d4 + $d5)
    for ($k=0; $k -lt 20; $k++) { $buf[$k] = $desc[$k] }
    return @{ Bytes = $buf.ToArray(); IAT = $iatMap }
}

function Build-PE64([byte[]]$text, [byte[]]$rdata, [byte[]]$data, [uint32]$textRva, [uint32]$rdataRva, [uint32]$dataRva, [uint32]$impRva, [uint32]$impSize) {
    $hasData = ($null -ne $data -and $data.Length -gt 0)
    $nsec = if ($hasData) { 3 } else { 2 }
    $hdrSz = 0x200
    $tRaw = [Math]::Max(0x200, (($text.Length + 0x1FF) -band -bnot 0x1FF))
    $rRaw = [Math]::Max(0x200, (($rdata.Length + 0x1FF) -band -bnot 0x1FF))
    $dRaw = if ($hasData) { [Math]::Max(0x200, (($data.Length + 0x1FF) -band -bnot 0x1FF)) } else { 0 }
    $imgSz = if ($hasData) { $dataRva + (($data.Length + 0xFFF) -band -bnot 0xFFF) } else { $rdataRva + (($rdata.Length + 0xFFF) -band -bnot 0xFFF) }

    $ms = New-Object System.IO.MemoryStream
    $dos = New-Object byte[] 64
    $dos[0]=0x4D; $dos[1]=0x5A; [Array]::Copy((Pack-U32 0x40), 0, $dos, 0x3C, 4)
    $ms.Write($dos, 0, 64)
    $ms.Write([byte[]]@(0x50,0x45,0x00,0x00), 0, 4)
    $ms.Write((Pack-U16 0x8664),0,2); $ms.Write((Pack-U16 $nsec),0,2)
    $ms.Write((Pack-U32 0),0,4); $ms.Write((Pack-U32 0),0,4); $ms.Write((Pack-U32 0),0,4)
    $ms.Write((Pack-U16 240),0,2); $ms.Write((Pack-U16 0x0022),0,2)

    $ms.Write((Pack-U16 0x020B),0,2); $ms.Write([byte[]]@(1,0),0,2)
    $ms.Write((Pack-U32 $tRaw),0,4); $ms.Write((Pack-U32 ($rRaw + $dRaw)),0,4); $ms.Write((Pack-U32 0),0,4)
    $ms.Write((Pack-U32 $textRva),0,4); $ms.Write((Pack-U32 $textRva),0,4)
    $ms.Write((Pack-U64 0x140000000),0,8); $ms.Write((Pack-U32 0x1000),0,4); $ms.Write((Pack-U32 0x200),0,4)
    $ms.Write((Pack-U16 6),0,2); $ms.Write((Pack-U16 0),0,2); $ms.Write((Pack-U16 0),0,2); $ms.Write((Pack-U16 0),0,2)
    $ms.Write((Pack-U16 6),0,2); $ms.Write((Pack-U16 0),0,2); $ms.Write((Pack-U32 0),0,4)
    $ms.Write((Pack-U32 $imgSz),0,4); $ms.Write((Pack-U32 $hdrSz),0,4); $ms.Write((Pack-U32 0),0,4)
    $ms.Write((Pack-U16 3),0,2); $ms.Write((Pack-U16 0x8160),0,2)
    $ms.Write((Pack-U64 0x100000),0,8); $ms.Write((Pack-U64 0x1000),0,8)
    $ms.Write((Pack-U64 0x100000),0,8); $ms.Write((Pack-U64 0x1000),0,8)
    $ms.Write((Pack-U32 0),0,4); $ms.Write((Pack-U32 16),0,4)
    for ($i=0; $i -lt 16; $i++) {
        if ($i -eq 1) { $ms.Write((Pack-U32 $impRva),0,4); $ms.Write((Pack-U32 $impSize),0,4) }
        else { $ms.Write((Pack-U32 0),0,4); $ms.Write((Pack-U32 0),0,4) }
    }

    function Write-Sec([string]$name, [uint32]$vsz, [uint32]$vrva, [uint32]$rsz, [uint32]$rptr, [int32]$chr) {
        $nb = Pad-To ([Text.Encoding]::ASCII.GetBytes($name)) 8
        $ms.Write($nb,0,8); $ms.Write((Pack-U32 $vsz),0,4); $ms.Write((Pack-U32 $vrva),0,4)
        $ms.Write((Pack-U32 $rsz),0,4); $ms.Write((Pack-U32 $rptr),0,4)
        $ms.Write((Pack-U32 0),0,4); $ms.Write((Pack-U32 0),0,4); $ms.Write((Pack-U16 0),0,2); $ms.Write((Pack-U16 0),0,2)
        $ms.Write((Pack-I32 $chr),0,4)
    }
    Write-Sec ".text"  $text.Length  $textRva  $tRaw $hdrSz 0x60000020
    Write-Sec ".rdata" $rdata.Length $rdataRva $rRaw ($hdrSz + $tRaw) 0xC0000040
    if ($hasData) { Write-Sec ".data" $data.Length $dataRva $dRaw ($hdrSz + $tRaw + $rRaw) 0xC0000040 }

    $hdr = Pad-To ($ms.ToArray()) $hdrSz
    $out = New-Object System.IO.MemoryStream
    $out.Write($hdr, 0, $hdrSz)
    $tp = Pad-To $text $tRaw; $out.Write($tp, 0, $tRaw)
    $rp = Pad-To $rdata $rRaw; $out.Write($rp, 0, $rRaw)
    if ($hasData) { $dp = Pad-To $data $dRaw; $out.Write($dp, 0, $dRaw) }
    return ,$out.ToArray()
}

Write-Output "[assemble_stage0] Helpers carregados. Hash('main') = 0x$((Hash-Ident 'main').ToString('X16'))"

# =============================================================================
# Micro-Assembler x86-64 com Labels & Backpatching
# =============================================================================
$script:code = New-Object System.Collections.Generic.List[byte]
$script:labels = @{}
$script:fixups = New-Object System.Collections.Generic.List[object]
$script:ripFixups = New-Object System.Collections.Generic.List[object]

function Lbl([string]$name) { $script:labels[$name] = $script:code.Count }
function Emit([byte[]]$b) { $script:code.AddRange($b) }
function Emit-Call([string]$lbl) {
    Emit ([byte[]]@(0xE8))
    $script:fixups.Add(@{ Off = $script:code.Count; Lbl = $lbl })
    Emit ([byte[]]@(0,0,0,0))
}
function Emit-Jmp([string]$lbl) {
    Emit ([byte[]]@(0xE9))
    $script:fixups.Add(@{ Off = $script:code.Count; Lbl = $lbl })
    Emit ([byte[]]@(0,0,0,0))
}
function Emit-Jcc([byte]$cc2, [string]$lbl) {
    Emit ([byte[]]@(0x0F, $cc2))
    $script:fixups.Add(@{ Off = $script:code.Count; Lbl = $lbl })
    Emit ([byte[]]@(0,0,0,0))
}
function Emit-RipLea([byte]$rex, [byte]$modrm, [uint32]$rva) {
    Emit ([byte[]]@($rex, 0x8D, $modrm))
    $script:ripFixups.Add(@{ Off = $script:code.Count; Rva = $rva })
    Emit ([byte[]]@(0,0,0,0))
}
function Emit-RipMovR([byte]$rex, [byte]$modrm, [uint32]$rva) {
    Emit ([byte[]]@($rex, 0x8B, $modrm))
    $script:ripFixups.Add(@{ Off = $script:code.Count; Rva = $rva })
    Emit ([byte[]]@(0,0,0,0))
}
function Emit-RipMovM([byte]$rex, [byte]$modrm, [uint32]$rva) {
    Emit ([byte[]]@($rex, 0x89, $modrm))
    $script:ripFixups.Add(@{ Off = $script:code.Count; Rva = $rva })
    Emit ([byte[]]@(0,0,0,0))
}
function Emit-RipCall([uint32]$iatRva) {
    Emit ([byte[]]@(0xFF, 0x15))
    $script:ripFixups.Add(@{ Off = $script:code.Count; Rva = $iatRva })
    Emit ([byte[]]@(0,0,0,0))
}
function Emit-MovR64([byte]$rex, [byte]$op, [uint64]$imm) {
    Emit ([byte[]]@($rex, $op))
    Emit ([byte[]](Pack-U64 $imm))
}

# =============================================================================
# Layout do stage0.exe:
#   .text  RVA 0x1000 (até 0x4000 = 12 KB)
#   .rdata RVA 0x4000 (IAT kernel32 + strings padrão)
#   .data  RVA 0x5000 (templates PE64 de saída + variáveis globais do compilador)
# =============================================================================
$S0_TEXT_RVA  = [uint32]0x1000
$S0_RDATA_RVA = [uint32]0x3000
$S0_DATA_RVA  = [uint32]0x4000

$OUT_RDATA_RVA = [uint32]0x10000
$OUT_WIN64_FUNCS = @("ExitProcess","CreateFileA","GetFileSizeEx","VirtualAlloc","ReadFile","WriteFile","CloseHandle","GetCommandLineA")
$outImp = Build-Imports $OUT_WIN64_FUNCS $OUT_RDATA_RVA
$outBasePe = Build-PE64 ([byte[]]@(0x90)) $outImp.Bytes $null 0x1000 $OUT_RDATA_RVA 0 $OUT_RDATA_RVA 40
# Reserva VirtualSize = 0xF000 (60 KB contíguos) para .text -> .rdata em 0x10000 sempre contíguo!
$v60k = Pack-U32 0xF000
for ($k=0; $k -lt 4; $k++) { $outBasePe[0x150 + $k] = $v60k[$k] }
$outHdrBase = New-Object byte[] 512; [Array]::Copy($outBasePe, 0, $outHdrBase, 0, 512)
$outRdataBase = New-Object byte[] 512; [Array]::Copy($outBasePe, 1024, $outRdataBase, 0, 512)

$s0Imp = Build-Imports $OUT_WIN64_FUNCS $S0_RDATA_RVA
$s0Rdata = Pad-To $s0Imp.Bytes 0x400
$defIn  = [Text.Encoding]::ASCII.GetBytes("input.goul`0")
$defOut = [Text.Encoding]::ASCII.GetBytes("output.exe`0")
[Array]::Copy($defIn,  0, $s0Rdata, 0x200, $defIn.Length)
[Array]::Copy($defOut, 0, $s0Rdata, 0x220, $defOut.Length)

# Tabela de hashes de extern "win64" -> IAT RVA no output.exe (em .rdata + 0x240, 8 entradas * 16B)
$extTableOff = 0x240
for ($i=0; $i -lt $OUT_WIN64_FUNCS.Length; $i++) {
    $hBytes = Pack-U64 (Hash-Ident $OUT_WIN64_FUNCS[$i])
    $rBytes = Pack-U64 ([uint64]$outImp.IAT[$OUT_WIN64_FUNCS[$i]])
    [Array]::Copy($hBytes, 0, $s0Rdata, $extTableOff + $i*16, 8)
    [Array]::Copy($rBytes, 0, $s0Rdata, $extTableOff + $i*16 + 8, 8)
}

# .data do stage0.exe (2048 bytes: 0x000=outHdrBase, 0x200=outRdataBase, 0x400=globais)
$s0Data = New-Object byte[] 2048
[Array]::Copy($outHdrBase,   0, $s0Data, 0,   512)
[Array]::Copy($outRdataBase, 0, $s0Data, 512, 512)

$G_FILE_SIZE  = $S0_DATA_RVA + 0x400
$G_IO_COUNT   = $S0_DATA_RVA + 0x408
$G_IN_PATH    = $S0_DATA_RVA + 0x410
$G_OUT_PATH   = $S0_DATA_RVA + 0x418
$G_TOK_KIND   = $S0_DATA_RVA + 0x420 # 0=EOF, 1=IDENT, 2=INT, 3=STR, 4=SYM
$G_TOK_VAL    = $S0_DATA_RVA + 0x428
$G_RDATA_LEN  = $S0_DATA_RVA + 0x430
$G_FN_COUNT   = $S0_DATA_RVA + 0x438
$G_FIX_COUNT  = $S0_DATA_RVA + 0x440
$G_LOC_COUNT  = $S0_DATA_RVA + 0x448
$G_RET_PATCH  = $S0_DATA_RVA + 0x450 # até 32 returns por função em 0x450..0x54F
$G_RET_COUNT  = $S0_DATA_RVA + 0x550
$G_CMD_BUF    = $S0_DATA_RVA + 0x560 # 256 bytes cópia da linha de comando

# Hashes das palavras-chave e intrínsecas
$H_FN         = Hash-Ident "fn"
$H_LET        = Hash-Ident "let"
$H_MUT        = Hash-Ident "mut"
$H_IF         = Hash-Ident "if"
$H_ELSE       = Hash-Ident "else"
$H_WHILE      = Hash-Ident "while"
$H_RETURN     = Hash-Ident "return"
$H_EXTERN     = Hash-Ident "extern"
$H_MAIN       = Hash-Ident "main"
$H_LOAD_U8    = Hash-Ident "load_u8"
$H_STORE_U8   = Hash-Ident "store_u8"
$H_LOAD_I64   = Hash-Ident "load_i64"
$H_STORE_I64  = Hash-Ident "store_i64"

# =============================================================================
# _start: parse GetCommandLineA, lê arquivo .goul, compila Core0, grava .exe
# =============================================================================
Lbl "_start"
Emit ([byte[]]@(0x48,0x83,0xEC,0x48)) # sub rsp, 0x48

# Defaults: input.goul / output.exe
Emit-RipLea 0x48 0x05 ($S0_RDATA_RVA + 0x200)
Emit-RipMovM 0x48 0x05 $G_IN_PATH
Emit-RipLea 0x48 0x05 ($S0_RDATA_RVA + 0x220)
Emit-RipMovM 0x48 0x05 $G_OUT_PATH

# Parse GetCommandLineA() -> copia para G_CMD_BUF e extrai argv[1] e argv[2]
Emit-RipCall $s0Imp.IAT["GetCommandLineA"]
Emit ([byte[]]@(0x48,0x89,0xC6)) # rsi = cmdline
Emit-RipLea 0x48 0x3D $G_CMD_BUF # rdi = G_CMD_BUF
Emit ([byte[]]@(0xB9,0xFF,0x00,0x00,0x00)) # ecx = 255
Lbl "cmd_copy"
Emit ([byte[]]@(0x0F,0xB6,0x06, 0x88,0x07, 0x84,0xC0)) # movzx eax,[rsi]; mov [rdi],al; test al,al
Emit-Jcc 0x84 "cmd_copy_done"
Emit ([byte[]]@(0x48,0xFF,0xC6, 0x48,0xFF,0xC7, 0xFF,0xC9))
Emit-Jcc 0x85 "cmd_copy"
Lbl "cmd_copy_done"
Emit ([byte[]]@(0xC6,0x07,0x00))

# Pula argv[0] (respeitando aspas se houver)
Emit-RipLea 0x48 0x35 $G_CMD_BUF
Emit ([byte[]]@(0x80,0x3E,0x22)) # cmp byte [rsi], '"'
Emit-Jcc 0x85 "skip_arg0_noq"
Emit ([byte[]]@(0x48,0xFF,0xC6))
Lbl "skip_arg0_q"
Emit ([byte[]]@(0x0F,0xB6,0x06, 0x84,0xC0))
Emit-Jcc 0x84 "args_done"
Emit ([byte[]]@(0x48,0xFF,0xC6, 0x3C,0x22))
Emit-Jcc 0x85 "skip_arg0_q"
Emit-Jmp "skip_sp1"
Lbl "skip_arg0_noq"
Emit ([byte[]]@(0x0F,0xB6,0x06, 0x84,0xC0))
Emit-Jcc 0x84 "args_done"
Emit ([byte[]]@(0x3C,0x20))
Emit-Jcc 0x84 "skip_sp1"
Emit ([byte[]]@(0x48,0xFF,0xC6))
Emit-Jmp "skip_arg0_noq"

Lbl "skip_sp1"
Emit ([byte[]]@(0x0F,0xB6,0x06, 0x84,0xC0))
Emit-Jcc 0x84 "args_done"
Emit ([byte[]]@(0x3C,0x20))
Emit-Jcc 0x85 "got_arg1"
Emit ([byte[]]@(0x48,0xFF,0xC6))
Emit-Jmp "skip_sp1"

Lbl "got_arg1"
Emit-RipMovM 0x48 0x35 $G_IN_PATH # G_IN_PATH = rsi
Lbl "scan_arg1"
Emit ([byte[]]@(0x0F,0xB6,0x06, 0x84,0xC0))
Emit-Jcc 0x84 "args_done"
Emit ([byte[]]@(0x3C,0x20))
Emit-Jcc 0x84 "end_arg1"
Emit ([byte[]]@(0x48,0xFF,0xC6))
Emit-Jmp "scan_arg1"
Lbl "end_arg1"
Emit ([byte[]]@(0xC6,0x06,0x00, 0x48,0xFF,0xC6)) # *rsi=0; rsi++

Lbl "skip_sp2"
Emit ([byte[]]@(0x0F,0xB6,0x06, 0x84,0xC0))
Emit-Jcc 0x84 "args_done"
Emit ([byte[]]@(0x3C,0x20))
Emit-Jcc 0x85 "got_arg2"
Emit ([byte[]]@(0x48,0xFF,0xC6))
Emit-Jmp "skip_sp2"

Lbl "got_arg2"
Emit-RipMovM 0x48 0x35 $G_OUT_PATH # G_OUT_PATH = rsi
Lbl "scan_arg2"
Emit ([byte[]]@(0x0F,0xB6,0x06, 0x84,0xC0))
Emit-Jcc 0x84 "args_done"
Emit ([byte[]]@(0x3C,0x20))
Emit-Jcc 0x84 "end_arg2"
Emit ([byte[]]@(0x48,0xFF,0xC6))
Emit-Jmp "scan_arg2"
Lbl "end_arg2"
Emit ([byte[]]@(0xC6,0x06,0x00))

Lbl "args_done"

# 1. Abre arquivo de entrada
Emit-RipMovR 0x48 0x0D $G_IN_PATH
Emit ([byte[]](@(0xBA) + (Pack-I32 0x80000000)))
Emit ([byte[]](@(0x41,0xB8) + (Pack-U32 1)))
Emit ([byte[]]@(0x45,0x31,0xC9))
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x20, 0x03,0x00,0x00,0x00))
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x28, 0x80,0x00,0x00,0x00))
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x30, 0x00,0x00,0x00,0x00))
Emit-RipCall $s0Imp.IAT["CreateFileA"]
Emit ([byte[]]@(0x48,0x89,0xC3)) # rbx = hIn

# 2. GetFileSizeEx + VirtualAlloc(src_buf) + ReadFile + CloseHandle
Emit ([byte[]]@(0x48,0x89,0xD9))
Emit-RipLea 0x48 0x15 $G_FILE_SIZE
Emit-RipCall $s0Imp.IAT["GetFileSizeEx"]

Emit ([byte[]]@(0x31,0xC9))
Emit-RipMovR 0x48 0x15 $G_FILE_SIZE
Emit ([byte[]]@(0x48,0xFF,0xC2))
Emit ([byte[]](@(0x41,0xB8) + (Pack-U32 0x3000)))
Emit ([byte[]](@(0x41,0xB9) + (Pack-U32 4)))
Emit-RipCall $s0Imp.IAT["VirtualAlloc"]
Emit ([byte[]]@(0x48,0x89,0xC6)) # rsi = src_buf

Emit ([byte[]]@(0x48,0x89,0xD9))
Emit ([byte[]]@(0x48,0x89,0xF2))
Emit-RipMovR 0x4C 0x05 $G_FILE_SIZE
Emit-RipLea 0x4C 0x0D $G_IO_COUNT
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x20, 0x00,0x00,0x00,0x00))
Emit-RipCall $s0Imp.IAT["ReadFile"]

Emit ([byte[]]@(0x48,0x89,0xD9))
Emit-RipCall $s0Imp.IAT["CloseHandle"]
Emit ([byte[]]@(0x48,0x89,0xF3)) # rbx = src_ptr (cursor global do lexer!)

# 3. Aloca out_text (256 KB -> r12), out_rdata (64 KB -> r14), sym_buf (64 KB -> r15)
Emit ([byte[]]@(0x31,0xC9))
Emit ([byte[]](@(0xBA) + (Pack-U32 262144)))
Emit ([byte[]](@(0x41,0xB8) + (Pack-U32 0x3000)))
Emit ([byte[]](@(0x41,0xB9) + (Pack-U32 4)))
Emit-RipCall $s0Imp.IAT["VirtualAlloc"]
Emit ([byte[]]@(0x49,0x89,0xC4)) # r12 = out_text
Emit ([byte[]]@(0x4D,0x31,0xED)) # r13 = 0 (text_len)

Emit ([byte[]]@(0x31,0xC9))
Emit ([byte[]](@(0xBA) + (Pack-U32 65536)))
Emit ([byte[]](@(0x41,0xB8) + (Pack-U32 0x3000)))
Emit ([byte[]](@(0x41,0xB9) + (Pack-U32 4)))
Emit-RipCall $s0Imp.IAT["VirtualAlloc"]
Emit ([byte[]]@(0x49,0x89,0xC6)) # r14 = out_rdata

# Copia outRdataBase (512B) para r14 e inicia G_RDATA_LEN = 512
Emit-RipLea 0x48 0x35 ($S0_DATA_RVA + 0x200)
Emit ([byte[]]@(0x4C,0x89,0xF7, 0xB9,0x00,0x02,0x00,0x00, 0xF3,0xA4))
Emit ([byte[]]@(0x48,0xC7,0xC0,0x00,0x02,0x00,0x00))
Emit-RipMovM 0x48 0x05 $G_RDATA_LEN

Emit ([byte[]]@(0x31,0xC9))
Emit ([byte[]](@(0xBA) + (Pack-U32 65536)))
Emit ([byte[]](@(0x41,0xB8) + (Pack-U32 0x3000)))
Emit ([byte[]](@(0x41,0xB9) + (Pack-U32 4)))
Emit-RipCall $s0Imp.IAT["VirtualAlloc"]
Emit ([byte[]]@(0x49,0x89,0xC7)) # r15 = sym_buf

# 4. Emite stub _start no início de out_text (RVA 0x1000):
#    sub rsp, 0x28; call fn_main (patch depois); mov rcx, rax; call [rip + IAT_ExitProcess]
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x83)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xEC)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x28)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xE8)); Emit-Call "emit_b"
# Registra fixup para 'main' no offset 5
Emit ([byte[]]@(0x4C,0x89,0xE9)) # rcx = r13 (5)
Emit-MovR64 0x48 0xBA $H_MAIN    # rdx = Hash("main")
Emit-Call "add_fixup"
Emit ([byte[]]@(0x31,0xC9)); Emit-Call "emit_d" # 4 bytes placeholder
# mov rcx, rax (48 89 C1)
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC1)); Emit-Call "emit_b"
# call [rip + (IAT_ExitProcess - (0x1000 + r13 + 6))]
Emit ([byte[]]@(0xB0,0xFF)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x15)); Emit-Call "emit_b"
Emit ([byte[]](@(0xB8) + (Pack-U32 $outImp.IAT["ExitProcess"])))
Emit ([byte[]]@(0x2D,0x00,0x10,0x00,0x00)) # sub eax, 0x1000
Emit ([byte[]]@(0x44,0x29,0xE8))           # sub eax, r13d
Emit ([byte[]]@(0x83,0xE8,0x04))           # sub eax, 4
Emit ([byte[]]@(0x89,0xC1)); Emit-Call "emit_d"

# 5. Compila o programa Core0!
Emit-Call "next_tok"
Emit-Call "parse_program"

# 6. Resolve todos os fixups de chamadas (fn_name -> rel32)
Emit-Call "resolve_fixups"

# 7. Monta PE64 final em um buffer temporário via VirtualAlloc e grava em G_OUT_PATH
#    text_raw = (r13 + 0x1FF) & ~0x1FF; rdata_raw = (G_RDATA_LEN + 0x1FF) & ~0x1FF
Emit ([byte[]]@(0x4D,0x8D,0x85,0xFF,0x01,0x00,0x00)) # lea r8, [r13 + 0x1FF]
Emit ([byte[]]@(0x49,0x81,0xE0,0x00,0xFE,0xFF,0xFF)) # and r8, ~0x1FF (r8 = text_raw)
Emit ([byte[]]@(0x4C,0x89,0xC3))                     # rbx = text_raw

Emit-RipMovR 0x48 0x05 $G_RDATA_LEN
Emit ([byte[]]@(0x48,0x05,0xFF,0x01,0x00,0x00))
Emit ([byte[]]@(0x48,0x25,0x00,0xFE,0xFF,0xFF))      # rax = rdata_raw
Emit ([byte[]]@(0x48,0x89,0xC6))                     # rsi = rdata_raw

# Atualiza outHdrBase (em S0_DATA_RVA + 0x000):
#   0x5C = SizeOfCode (text_raw)
#   0x150 = .text VirtualSize (r13d)
#   0x158 = .text SizeOfRawData (text_raw)
#   0x178 = .rdata VirtualSize (G_RDATA_LEN)
#   0x180 = .rdata SizeOfRawData (rdata_raw)
#   0x184 = .rdata PointerToRawData (0x200 + text_raw)
Emit-RipLea 0x48 0x3D $S0_DATA_RVA
Emit ([byte[]]@(0x89,0x5F,0x5C))                     # [rdi+0x5C] = ebx
Emit ([byte[]]@(0x89,0x9F,0x58,0x01,0x00,0x00))      # [rdi+0x158] = ebx (.text SizeOfRawData)
Emit-RipMovR 0x48 0x05 $G_RDATA_LEN
Emit ([byte[]]@(0x89,0x87,0x78,0x01,0x00,0x00))      # [rdi+0x178] = eax
Emit ([byte[]]@(0x89,0xB7,0x80,0x01,0x00,0x00))      # [rdi+0x180] = esi
Emit ([byte[]]@(0x8D,0x83,0x00,0x02,0x00,0x00))      # eax = ebx + 0x200
Emit ([byte[]]@(0x89,0x87,0x84,0x01,0x00,0x00))      # [rdi+0x184] = eax

# Abre arquivo de saída e grava Header (512B) + .text (rbx) + .rdata (rsi)
Emit-RipMovR 0x48 0x0D $G_OUT_PATH
Emit ([byte[]](@(0xBA) + (Pack-U32 0x40000000)))
Emit ([byte[]]@(0x45,0x31,0xC0, 0x45,0x31,0xC9))
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x20, 0x02,0x00,0x00,0x00))
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x28, 0x80,0x00,0x00,0x00))
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x30, 0x00,0x00,0x00,0x00))
Emit-RipCall $s0Imp.IAT["CreateFileA"]
Emit ([byte[]]@(0x48,0x89,0xC5)) # rbp = hOut

# WriteFile(hOut, outHdrBase, 512)
Emit ([byte[]]@(0x48,0x89,0xE9))
Emit-RipLea 0x48 0x15 $S0_DATA_RVA
Emit ([byte[]](@(0x41,0xB8) + (Pack-U32 512)))
Emit-RipLea 0x4C 0x0D $G_IO_COUNT
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x20, 0x00,0x00,0x00,0x00))
Emit-RipCall $s0Imp.IAT["WriteFile"]

# WriteFile(hOut, out_text=r12, text_raw=rbx)
Emit ([byte[]]@(0x48,0x89,0xE9, 0x4C,0x89,0xE2, 0x49,0x89,0xD8))
Emit-RipLea 0x4C 0x0D $G_IO_COUNT
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x20, 0x00,0x00,0x00,0x00))
Emit-RipCall $s0Imp.IAT["WriteFile"]

# WriteFile(hOut, out_rdata=r14, rdata_raw=rsi)
Emit ([byte[]]@(0x48,0x89,0xE9, 0x4C,0x89,0xF2, 0x49,0x89,0xF0))
Emit-RipLea 0x4C 0x0D $G_IO_COUNT
Emit ([byte[]]@(0x48,0xC7,0x44,0x24,0x20, 0x00,0x00,0x00,0x00))
Emit-RipCall $s0Imp.IAT["WriteFile"]

Emit ([byte[]]@(0x48,0x89,0xE9))
Emit-RipCall $s0Imp.IAT["CloseHandle"]
Emit ([byte[]]@(0x31,0xC9))
Emit-RipCall $s0Imp.IAT["ExitProcess"]

# =============================================================================
# Helpers de Emissão em out_text (r12 + r13)
# =============================================================================
Lbl "emit_b" # al -> [r12 + r13]; r13++
Emit ([byte[]]@(0x43,0x88,0x04,0x2C, 0x49,0xFF,0xC5, 0xC3))

Lbl "emit_d" # ecx -> [r12 + r13]; r13 += 4
Emit ([byte[]]@(0x43,0x89,0x0C,0x2C, 0x49,0x83,0xC5,0x04, 0xC3))

Lbl "emit_q" # rcx -> [r12 + r13]; r13 += 8
Emit ([byte[]]@(0x4B,0x89,0x0C,0x2C, 0x49,0x83,0xC5,0x08, 0xC3))

# add_fn(rcx=hash, rdx=offset)
Lbl "add_fn"
Emit-RipMovR 0x48 0x05 $G_FN_COUNT
Emit ([byte[]]@(0x48,0xC1,0xE0,0x04))         # rax *= 16
Emit ([byte[]]@(0x49,0x89,0x0C,0x07))         # [r15 + rax] = rcx
Emit ([byte[]]@(0x49,0x89,0x54,0x07,0x08))    # [r15 + rax + 8] = rdx
Emit-RipMovR 0x48 0x05 $G_FN_COUNT
Emit ([byte[]]@(0x48,0xFF,0xC0))
Emit-RipMovM 0x48 0x05 $G_FN_COUNT
Emit ([byte[]]@(0xC3))

# add_fixup(rcx=patch_off, rdx=fn_hash)
Lbl "add_fixup"
Emit-RipMovR 0x48 0x05 $G_FIX_COUNT
Emit ([byte[]]@(0x48,0xC1,0xE0,0x04))
Emit ([byte[]]@(0x48,0x05,0x00,0x40,0x00,0x00)) # +0x4000
Emit ([byte[]]@(0x49,0x89,0x0C,0x07))
Emit ([byte[]]@(0x49,0x89,0x54,0x07,0x08))
Emit-RipMovR 0x48 0x05 $G_FIX_COUNT
Emit ([byte[]]@(0x48,0xFF,0xC0))
Emit-RipMovM 0x48 0x05 $G_FIX_COUNT
Emit ([byte[]]@(0xC3))

# add_local(rcx=hash) -> rax = rbp_disp (-8, -16, ...)
Lbl "add_local"
Emit-RipMovR 0x48 0x05 $G_LOC_COUNT
Emit ([byte[]]@(0x48,0x89,0xC2))               # rdx = idx
Emit ([byte[]]@(0x48,0xFF,0xC2))               # idx + 1
Emit-RipMovM 0x48 0x15 $G_LOC_COUNT
Emit ([byte[]]@(0x48,0xC1,0xE0,0x04))          # rax = idx * 16
Emit ([byte[]]@(0x48,0x05,0x00,0x80,0x00,0x00))# +0x8000
Emit ([byte[]]@(0x49,0x89,0x0C,0x07))          # [r15 + rax] = hash
Emit ([byte[]]@(0x48,0xC1,0xE2,0x03))          # rdx = (idx+1)*8
Emit ([byte[]]@(0x48,0xF7,0xDA))               # neg rdx -> -8, -16...
Emit ([byte[]]@(0x49,0x89,0x54,0x07,0x08))     # [r15 + rax + 8] = disp
Emit ([byte[]]@(0x48,0x89,0xD0, 0xC3))         # return disp

# find_local(rcx=hash) -> rax = rbp_disp (ou 0 se não achar)
Lbl "find_local"
Emit-RipMovR 0x48 0x15 $G_LOC_COUNT
Emit ([byte[]]@(0x31,0xC0))
Lbl "fl_loop"
Emit ([byte[]]@(0x48,0x39,0xD0))
Emit-Jcc 0x8D "fl_notfound" # jge
Emit ([byte[]]@(0x49,0x89,0xC1, 0x49,0xC1,0xE1,0x04)) # r9 = i*16
Emit ([byte[]]@(0x49,0x81,0xC1,0x00,0x80,0x00,0x00))
Emit ([byte[]]@(0x4B,0x39,0x0C,0x0F))          # cmp [r15 + r9], rcx
Emit-Jcc 0x84 "fl_found"
Emit ([byte[]]@(0x48,0xFF,0xC0))
Emit-Jmp "fl_loop"
Lbl "fl_found"
Emit ([byte[]]@(0x4B,0x8B,0x44,0x0F,0x08, 0xC3))
Lbl "fl_notfound"
Emit ([byte[]]@(0x31,0xC0, 0xC3))

# find_extern(rcx=hash) -> rax = IAT RVA no output.exe (ou 0)
Lbl "find_extern"
Emit-RipLea 0x48 0x15 ($S0_RDATA_RVA + $extTableOff)
Emit ([byte[]]@(0xB8,0x08,0x00,0x00,0x00)) # 8 funções
Lbl "fe_loop"
Emit ([byte[]]@(0x48,0x39,0x0A)) # cmp [rdx], rcx
Emit-Jcc 0x84 "fe_found"
Emit ([byte[]]@(0x48,0x83,0xC2,0x10, 0xFF,0xC8))
Emit-Jcc 0x85 "fe_loop"
Emit ([byte[]]@(0x31,0xC0, 0xC3))
Lbl "fe_found"
Emit ([byte[]]@(0x48,0x8B,0x42,0x08, 0xC3))

# resolve_fixups: para cada fixup em 0x4000, acha fn em 0x0000 e grava rel32 em out_text
Lbl "resolve_fixups"
Emit-RipMovR 0x48 0x15 $G_FIX_COUNT
Emit ([byte[]]@(0x31,0xC9)) # rcx = i
Lbl "rf_outer"
Emit ([byte[]]@(0x48,0x39,0xD1))
Emit-Jcc 0x8D "rf_done"
Emit ([byte[]]@(0x48,0x89,0xC8, 0x48,0xC1,0xE0,0x04, 0x48,0x05,0x00,0x40,0x00,0x00))
Emit ([byte[]]@(0x4D,0x8B,0x04,0x07))          # r8 = patch_off
Emit ([byte[]]@(0x4D,0x8B,0x4C,0x07,0x08))     # r9 = fn_hash
# Busca r9 na tabela de funções (0x0000)
Emit-RipMovR 0x4C 0x15 $G_FN_COUNT             # r10 = fn_count
Emit ([byte[]]@(0x45,0x31,0xDB))               # r11 = j
Lbl "rf_inner"
Emit ([byte[]]@(0x4D,0x39,0xD3))
Emit-Jcc 0x8D "rf_next"
Emit ([byte[]]@(0x4C,0x89,0xD8, 0x48,0xC1,0xE0,0x04))
Emit ([byte[]]@(0x4D,0x39,0x0C,0x07))          # cmp [r15+rax], r9
Emit-Jcc 0x84 "rf_match"
Emit ([byte[]]@(0x49,0xFF,0xC3))
Emit-Jmp "rf_inner"
Lbl "rf_match"
Emit ([byte[]]@(0x49,0x8B,0x44,0x07,0x08))     # rax = target_off
Emit ([byte[]]@(0x4C,0x29,0xC0, 0x48,0x83,0xE8,0x04)) # rel32 = target - (patch + 4)
Emit ([byte[]]@(0x43,0x89,0x04,0x04))          # mov dword [r12 + r8], eax
Lbl "rf_next"
Emit ([byte[]]@(0x48,0xFF,0xC1))
Emit-Jmp "rf_outer"
Lbl "rf_done"
Emit ([byte[]]@(0xC3))

# =============================================================================
# LEXER (next_tok): usa RBX como cursor, grava G_TOK_KIND e G_TOK_VAL
# =============================================================================
Lbl "next_tok"
Lbl "lex_skip"
Emit ([byte[]]@(0x0F,0xB6,0x03)) # movzx eax, byte [rbx]
Emit ([byte[]]@(0x84,0xC0))
Emit-Jcc 0x84 "lex_eof"
Emit ([byte[]]@(0x3C,0x20)) # <= ' ' (espaço, tab, \r, \n)
Emit-Jcc 0x86 "lex_ws"
# Comentário //
Emit ([byte[]]@(0x3C,0x2F))
Emit-Jcc 0x85 "lex_start"
Emit ([byte[]]@(0x80,0x7B,0x01,0x2F))
Emit-Jcc 0x85 "lex_start"
Lbl "lex_cmt"
Emit ([byte[]]@(0x48,0xFF,0xC3, 0x0F,0xB6,0x03, 0x84,0xC0))
Emit-Jcc 0x84 "lex_eof"
Emit ([byte[]]@(0x3C,0x0A))
Emit-Jcc 0x85 "lex_cmt"
Lbl "lex_ws"
Emit ([byte[]]@(0x48,0xFF,0xC3))
Emit-Jmp "lex_skip"

Lbl "lex_eof"
Emit ([byte[]]@(0x31,0xC0))
Emit-RipMovM 0x48 0x05 $G_TOK_KIND
Emit-RipMovM 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0xC3))

Lbl "lex_start"
# String literal "..." -> grava em out_rdata (r14 + G_RDATA_LEN) e retorna RVA
Emit ([byte[]]@(0x3C,0x22))
Emit-Jcc 0x85 "lex_not_str"
Emit ([byte[]]@(0x48,0xFF,0xC3)) # pula '"'
Emit-RipMovR 0x48 0x0D $G_RDATA_LEN
Emit ([byte[]]@(0x48,0x8D,0x81,0x00,0x00,0x01,0x00)) # rva = 0x10000 + len
Emit-RipMovM 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0xC7,0xC0,0x03,0x00,0x00,0x00))
Emit-RipMovM 0x48 0x05 $G_TOK_KIND
Lbl "lex_str_loop"
Emit ([byte[]]@(0x0F,0xB6,0x03, 0x84,0xC0))
Emit-Jcc 0x84 "lex_str_end"
Emit ([byte[]]@(0x48,0xFF,0xC3, 0x3C,0x22))
Emit-Jcc 0x84 "lex_str_end"
Emit ([byte[]]@(0x41,0x88,0x04,0x0E, 0x48,0xFF,0xC1)) # [r14+rcx]=al; rcx++
Emit-Jmp "lex_str_loop"
Lbl "lex_str_end"
Emit ([byte[]]@(0x41,0xC6,0x04,0x0E,0x00, 0x48,0xFF,0xC1))
Emit-RipMovM 0x48 0x0D $G_RDATA_LEN
Emit ([byte[]]@(0xC3))

Lbl "lex_not_str"
# Inteiro (decimal ou 0x... hexadecimal)
Emit ([byte[]]@(0x3C,0x30))
Emit-Jcc 0x82 "lex_not_num"
Emit ([byte[]]@(0x3C,0x39))
Emit-Jcc 0x87 "lex_not_num"
Emit ([byte[]]@(0x31,0xC9)) # rcx = acc
# Verifica 0x
Emit ([byte[]]@(0x3C,0x30))
Emit-Jcc 0x85 "lex_dec"
Emit ([byte[]]@(0x80,0x7B,0x01,0x78)) # 'x'
Emit-Jcc 0x85 "lex_dec"
Emit ([byte[]]@(0x48,0x83,0xC3,0x02)) # pula "0x"
Lbl "lex_hex"
Emit ([byte[]]@(0x0F,0xB6,0x03))
Emit ([byte[]]@(0x3C,0x30)); Emit-Jcc 0x82 "lex_num_done"
Emit ([byte[]]@(0x3C,0x39)); Emit-Jcc 0x86 "lex_hex_d"
Emit ([byte[]]@(0x0C,0x20)) # lowercase
Emit ([byte[]]@(0x3C,0x61)); Emit-Jcc 0x82 "lex_num_done"
Emit ([byte[]]@(0x3C,0x66)); Emit-Jcc 0x87 "lex_num_done"
Emit ([byte[]]@(0x2C,0x57)) # 'a' -> 10
Emit-Jmp "lex_hex_add"
Lbl "lex_hex_d"
Emit ([byte[]]@(0x2C,0x30))
Lbl "lex_hex_add"
Emit ([byte[]]@(0x48,0xC1,0xE1,0x04, 0x48,0x01,0xC1, 0x48,0xFF,0xC3))
Emit-Jmp "lex_hex"

Lbl "lex_dec"
Emit ([byte[]]@(0x0F,0xB6,0x03))
Emit ([byte[]]@(0x3C,0x30)); Emit-Jcc 0x82 "lex_num_done"
Emit ([byte[]]@(0x3C,0x39)); Emit-Jcc 0x87 "lex_num_done"
Emit ([byte[]]@(0x48,0x6B,0xC9,0x0A, 0x2C,0x30, 0x48,0x01,0xC1, 0x48,0xFF,0xC3))
Emit-Jmp "lex_dec"
Lbl "lex_num_done"
Emit-RipMovM 0x48 0x0D $G_TOK_VAL
Emit ([byte[]]@(0x48,0xC7,0xC0,0x02,0x00,0x00,0x00))
Emit-RipMovM 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0xC3))

Lbl "lex_not_num"
# Identificador [A-Za-z_][A-Za-z0-9_]* -> FNV-1a 64-bit
Emit ([byte[]]@(0x3C,0x5F)); Emit-Jcc 0x84 "lex_ident"
Emit ([byte[]]@(0x0C,0x20, 0x3C,0x61)); Emit-Jcc 0x82 "lex_sym"
Emit ([byte[]]@(0x3C,0x7A)); Emit-Jcc 0x87 "lex_sym"
Lbl "lex_ident"
Emit-MovR64 0x48 0xB9 ([uint64]"14695981039346656037") # rcx = FNV offset
Emit-MovR64 0x48 0xBA ([uint64]"1099511628211")        # rdx = FNV prime
Lbl "lex_id_loop"
Emit ([byte[]]@(0x0F,0xB6,0x03))
Emit ([byte[]]@(0x3C,0x5F)); Emit-Jcc 0x84 "lex_id_ok"
Emit ([byte[]]@(0x3C,0x30)); Emit-Jcc 0x82 "lex_id_done"
Emit ([byte[]]@(0x3C,0x39)); Emit-Jcc 0x86 "lex_id_ok"
Emit ([byte[]]@(0x0C,0x20, 0x3C,0x61)); Emit-Jcc 0x82 "lex_id_done"
Emit ([byte[]]@(0x3C,0x7A)); Emit-Jcc 0x87 "lex_id_done"
Lbl "lex_id_ok"
Emit ([byte[]]@(0x0F,0xB6,0x03, 0x48,0x31,0xC1, 0x48,0x0F,0xAF,0xCA, 0x48,0xFF,0xC3))
Emit-Jmp "lex_id_loop"
Lbl "lex_id_done"
Emit-RipMovM 0x48 0x0D $G_TOK_VAL
Emit ([byte[]]@(0x48,0xC7,0xC0,0x01,0x00,0x00,0x00))
Emit-RipMovM 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0xC3))

Lbl "lex_sym"
Emit ([byte[]]@(0x0F,0xB6,0x03, 0x0F,0xB6,0x4B,0x01, 0x48,0xFF,0xC3)) # al=ch1, cl=ch2
# Verifica operadores de 2 chars: == != <= >= && || ->
Emit ([byte[]]@(0x80,0xF9,0x3D)) # ch2 == '='?
Emit-Jcc 0x85 "lex_sym_2"
Emit ([byte[]]@(0x3C,0x3D)); Emit-Jcc 0x84 "lex_two"
Emit ([byte[]]@(0x3C,0x21)); Emit-Jcc 0x84 "lex_two"
Emit ([byte[]]@(0x3C,0x3C)); Emit-Jcc 0x84 "lex_two"
Emit ([byte[]]@(0x3C,0x3E)); Emit-Jcc 0x84 "lex_two"
Lbl "lex_sym_2"
Emit ([byte[]]@(0x3C,0x26)); Emit-Jcc 0x85 "lex_sym_3"
Emit ([byte[]]@(0x80,0xF9,0x26)); Emit-Jcc 0x84 "lex_two"
Lbl "lex_sym_3"
Emit ([byte[]]@(0x3C,0x7C)); Emit-Jcc 0x85 "lex_sym_4"
Emit ([byte[]]@(0x80,0xF9,0x7C)); Emit-Jcc 0x84 "lex_two"
Lbl "lex_sym_4"
Emit ([byte[]]@(0x3C,0x2D)); Emit-Jcc 0x85 "lex_sym_one"
Emit ([byte[]]@(0x80,0xF9,0x3E)); Emit-Jcc 0x84 "lex_two"
Emit-Jmp "lex_sym_one"
Lbl "lex_two"
Emit ([byte[]]@(0x48,0xFF,0xC3)) # consome ch2
Emit ([byte[]]@(0xC1,0xE0,0x08, 0x09,0xC8)) # eax = (ch1<<8)|ch2
Lbl "lex_sym_one"
Emit-RipMovM 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0xC7,0xC0,0x04,0x00,0x00,0x00))
Emit-RipMovM 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0xC3))

# =============================================================================
# PARSER & CODEGEN CORE0 (1 passagem em x86-64 puro)
# =============================================================================
# skip_type: pula anotações como ": i64", ": *u8", "-> i64"
Lbl "skip_type"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x04))
Emit-Jcc 0x85 "st_id"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x2A)) # '*'
Emit-Jcc 0x85 "st_done"
Emit-Call "next_tok"
Lbl "st_id"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x01))
Emit-Jcc 0x85 "st_done"
Emit-Call "next_tok"
Lbl "st_done"
Emit ([byte[]]@(0xC3))

# parse_program: loop até EOF tratando 'extern' e 'fn'
Lbl "parse_program"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x20))
Lbl "pp_loop"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x85,0xC0))
Emit-Jcc 0x84 "pp_done"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit-MovR64 0x48 0xB9 $H_EXTERN
Emit ([byte[]]@(0x48,0x39,0xC8))
Emit-Jcc 0x85 "pp_not_ext"
# Pula declaração extern até ';'
Lbl "pp_skip_ext"
Emit-Call "next_tok"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x85,0xC0)); Emit-Jcc 0x84 "pp_done"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x3B)) # ';'
Emit-Jcc 0x85 "pp_skip_ext"
Emit-Call "next_tok"
Emit-Jmp "pp_loop"

Lbl "pp_not_ext"
Emit-MovR64 0x48 0xB9 $H_FN
Emit ([byte[]]@(0x48,0x39,0xC8))
Emit-Jcc 0x85 "pp_skip_other"
Emit-Call "parse_fn"
Emit-Jmp "pp_loop"
Lbl "pp_skip_other"
Emit-Call "next_tok"
Emit-Jmp "pp_loop"
Lbl "pp_done"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# parse_fn: fn nome(p0: T, p1: T, ...) [-> T] { stmts }
Lbl "parse_fn"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x30))
Emit-Call "next_tok" # nome
Emit-RipMovR 0x48 0x0D $G_TOK_VAL # rcx = fn_hash
Emit ([byte[]]@(0x4C,0x89,0xEA))   # rdx = r13 (text_offset)
Emit-Call "add_fn"

# Zera locais e ret_patches da função
Emit ([byte[]]@(0x31,0xC0))
Emit-RipMovM 0x48 0x05 $G_LOC_COUNT
Emit-RipMovM 0x48 0x05 $G_RET_COUNT

# Prólogo da função emitida: push rbp (55); mov rbp, rsp (48 89 E5); sub rsp, 0x100 (48 81 EC 00 01 00 00)
Emit ([byte[]]@(0xB0,0x55)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xE5)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x81)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xEC)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB9,0x00,0x01,0x00,0x00)); Emit-Call "emit_d"

Emit-Call "next_tok" # '('
Emit-Call "next_tok" # primeiro param ou ')'
Emit ([byte[]]@(0x48,0xC7,0x45,0xF8,0x00,0x00,0x00,0x00)) # [rbp-8] = param_idx = 0
Lbl "pf_params"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x29)) # ')'
Emit-Jcc 0x84 "pf_params_done"
Emit-RipMovR 0x48 0x0D $G_TOK_VAL
Emit-Call "add_local" # rax = disp
# Salva registrador de argumento Win64 (0->rcx, 1->rdx, 2->r8, 3->r9) em [rbp + disp]
Emit ([byte[]]@(0x48,0x89,0x45,0xF0)) # salva disp em [rbp-16]
Emit ([byte[]]@(0x48,0x8B,0x4D,0xF8)) # rcx = param_idx
Emit ([byte[]]@(0x48,0x83,0xF9,0x00)); Emit-Jcc 0x85 "pf_p1"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x8D)); Emit-Call "emit_b"; Emit-Jmp "pf_pdisp"
Lbl "pf_p1"
Emit ([byte[]]@(0x48,0x83,0xF9,0x01)); Emit-Jcc 0x85 "pf_p2"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x95)); Emit-Call "emit_b"; Emit-Jmp "pf_pdisp"
Lbl "pf_p2"
Emit ([byte[]]@(0x48,0x83,0xF9,0x02)); Emit-Jcc 0x85 "pf_p3"
Emit ([byte[]]@(0xB0,0x4C)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"; Emit-Jmp "pf_pdisp"
Lbl "pf_p3"
Emit ([byte[]]@(0xB0,0x4C)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x8D)); Emit-Call "emit_b"
Lbl "pf_pdisp"
Emit ([byte[]]@(0x8B,0x4D,0xF0)); Emit-Call "emit_d"
Emit ([byte[]]@(0x48,0xFF,0x45,0xF8)) # param_idx++

Emit-Call "next_tok" # ':' ou ',' ou ')'
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x3A)) # ':'
Emit-Jcc 0x85 "pf_comma"
Emit-Call "next_tok"
Emit-Call "skip_type"
Lbl "pf_comma"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x2C)) # ','
Emit-Jcc 0x85 "pf_params"
Emit-Call "next_tok"
Emit-Jmp "pf_params"

Lbl "pf_params_done"
Emit-Call "next_tok" # '->' ou '{'
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x3D,0x3E,0x2D,0x00,0x00)) # '->' = ('-'<<8)|'>' = 0x2D3E
Emit-Jcc 0x85 "pf_body"
Emit-Call "next_tok"
Emit-Call "skip_type"

Lbl "pf_body"
Emit-Call "parse_block"

# Epílogo: patch todos os 'return' para aqui (r13)
Emit-RipMovR 0x48 0x15 $G_RET_COUNT
Emit ([byte[]]@(0x31,0xC9))
Lbl "pf_ret_loop"
Emit ([byte[]]@(0x48,0x39,0xD1))
Emit-Jcc 0x8D "pf_epilogue"
Emit-RipLea 0x48 0x05 $G_RET_PATCH
Emit ([byte[]]@(0x4C,0x8B,0x04,0xC8)) # r8 = patch_off
Emit ([byte[]]@(0x4C,0x89,0xE8, 0x4C,0x29,0xC0, 0x48,0x83,0xE8,0x04)) # r13 - (patch+4)
Emit ([byte[]]@(0x43,0x89,0x04,0x04))
Emit ([byte[]]@(0x48,0xFF,0xC1))
Emit-Jmp "pf_ret_loop"

Lbl "pf_epilogue"
# mov rsp, rbp (48 89 EC); pop rbp (5D); ret (C3)
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xEC)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x5D)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC3)); Emit-Call "emit_b"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# parse_block: '{' stmts '}'
Lbl "parse_block"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x20))
Emit-Call "next_tok" # pula '{'
Lbl "pb_loop"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x85,0xC0)); Emit-Jcc 0x84 "pb_done"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x7D)) # '}'
Emit-Jcc 0x84 "pb_end"
Emit-Call "parse_stmt"
Emit-Jmp "pb_loop"
Lbl "pb_end"
Emit-Call "next_tok" # pula '}'
Lbl "pb_done"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# parse_stmt: let, if, while, return, assign, expr
Lbl "parse_stmt"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x30))
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x01))
Emit-Jcc 0x85 "ps_expr"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL

# --- LET ---
Emit-MovR64 0x48 0xB9 $H_LET
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "ps_not_let"
Emit-Call "next_tok"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit-MovR64 0x48 0xB9 $H_MUT
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "ps_let_name"
Emit-Call "next_tok"
Lbl "ps_let_name"
Emit-RipMovR 0x48 0x0D $G_TOK_VAL
Emit-Call "add_local"
Emit ([byte[]]@(0x48,0x89,0x45,0xF8)) # salva disp em [rbp-8]
Emit-Call "next_tok"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x3A)) # ':'
Emit-Jcc 0x85 "ps_let_eq"
Emit-Call "next_tok"
Emit-Call "skip_type"
Lbl "ps_let_eq"
Emit-Call "next_tok" # pula '='
Emit-Call "parse_expr"
# mov [rbp + disp], rax (48 89 85 <disp>)
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"
Emit ([byte[]]@(0x8B,0x4D,0xF8)); Emit-Call "emit_d"
Emit-Call "next_tok" # pula ';'
Emit-Jmp "ps_done"

# --- RETURN ---
Lbl "ps_not_let"
Emit-MovR64 0x48 0xB9 $H_RETURN
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "ps_not_ret"
Emit-Call "next_tok"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x3B)) # ';'
Emit-Jcc 0x84 "ps_ret_emit"
Emit-Call "parse_expr"
Lbl "ps_ret_emit"
Emit ([byte[]]@(0xB0,0xE9)); Emit-Call "emit_b"
# Registra patch de return
Emit-RipMovR 0x48 0x05 $G_RET_COUNT
Emit-RipLea 0x48 0x0D $G_RET_PATCH
Emit ([byte[]]@(0x4C,0x89,0x2C,0xC1)) # [G_RET_PATCH + count*8] = r13
Emit ([byte[]]@(0x48,0xFF,0xC0))
Emit-RipMovM 0x48 0x05 $G_RET_COUNT
Emit ([byte[]]@(0x31,0xC9)); Emit-Call "emit_d"
Emit-Call "next_tok" # pula ';'
Emit-Jmp "ps_done"

# --- IF / ELSE ---
Lbl "ps_not_ret"
Emit-MovR64 0x48 0xB9 $H_IF
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "ps_not_if"
Emit-Call "next_tok"
Emit-Call "parse_expr"
# test rax, rax (48 85 C0); jz else/end (0F 84 <rel32>)
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC0)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x0F)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x84)); Emit-Call "emit_b"
Emit ([byte[]]@(0x4C,0x89,0x6D,0xF8)) # [rbp-8] = jz_patch_off
Emit ([byte[]]@(0x31,0xC9)); Emit-Call "emit_d"
Emit-Call "parse_block"
# Verifica 'else'
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x01)); Emit-Jcc 0x85 "ps_if_noelse"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit-MovR64 0x48 0xB9 $H_ELSE
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "ps_if_noelse"
# Emite jmp end (E9 <rel32>)
Emit ([byte[]]@(0xB0,0xE9)); Emit-Call "emit_b"
Emit ([byte[]]@(0x4C,0x89,0x6D,0xF0)) # [rbp-16] = jmp_patch_off
Emit ([byte[]]@(0x31,0xC9)); Emit-Call "emit_d"
# Patch jz -> aqui (r13)
Emit ([byte[]]@(0x48,0x8B,0x4D,0xF8))
Emit ([byte[]]@(0x4C,0x89,0xE8, 0x48,0x29,0xC8, 0x48,0x83,0xE8,0x04))
Emit ([byte[]]@(0x41,0x89,0x04,0x0C)) # [r12 + rcx] = eax
Emit-Call "next_tok" # pula 'else'
Emit-Call "parse_block"
# Patch jmp -> aqui (r13)
Emit ([byte[]]@(0x48,0x8B,0x4D,0xF0))
Emit ([byte[]]@(0x4C,0x89,0xE8, 0x48,0x29,0xC8, 0x48,0x83,0xE8,0x04))
Emit ([byte[]]@(0x41,0x89,0x04,0x0C))
Emit-Jmp "ps_done"
Lbl "ps_if_noelse"
Emit ([byte[]]@(0x48,0x8B,0x4D,0xF8))
Emit ([byte[]]@(0x4C,0x89,0xE8, 0x48,0x29,0xC8, 0x48,0x83,0xE8,0x04))
Emit ([byte[]]@(0x41,0x89,0x04,0x0C))
Emit-Jmp "ps_done"

# --- WHILE ---
Lbl "ps_not_if"
Emit-MovR64 0x48 0xB9 $H_WHILE
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "ps_ident_or_assign"
Emit-Call "next_tok"
Emit ([byte[]]@(0x4C,0x89,0x6D,0xF8)) # [rbp-8] = loop_start (r13)
Emit-Call "parse_expr"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC0)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x0F)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x84)); Emit-Call "emit_b"
Emit ([byte[]]@(0x4C,0x89,0x6D,0xF0)) # [rbp-16] = jz_patch_off
Emit ([byte[]]@(0x31,0xC9)); Emit-Call "emit_d"
Emit-Call "parse_block"
# jmp loop_start
Emit ([byte[]]@(0xB0,0xE9)); Emit-Call "emit_b"
Emit ([byte[]]@(0x48,0x8B,0x4D,0xF8)) # loop_start
Emit ([byte[]]@(0x4C,0x29,0xE9, 0x48,0x83,0xE9,0x04)) # loop_start - (r13 + 4)
Emit-Call "emit_d"
# patch jz -> r13
Emit ([byte[]]@(0x48,0x8B,0x4D,0xF0))
Emit ([byte[]]@(0x4C,0x89,0xE8, 0x48,0x29,0xC8, 0x48,0x83,0xE8,0x04))
Emit ([byte[]]@(0x41,0x89,0x04,0x0C))
Emit-Jmp "ps_done"

# --- ASSIGN (ident = expr;) ou EXPR; ---
Lbl "ps_ident_or_assign"
# Olha se o próximo caractere não-espaço em RBX é '=' (e não '==')
Emit ([byte[]]@(0x48,0x89,0xDA)) # rdx = rbx
Lbl "ps_peek_eq"
Emit ([byte[]]@(0x0F,0xB6,0x02, 0x3C,0x20)); Emit-Jcc 0x87 "ps_peek_chk"
Emit ([byte[]]@(0x84,0xC0)); Emit-Jcc 0x84 "ps_expr"
Emit ([byte[]]@(0x48,0xFF,0xC2)); Emit-Jmp "ps_peek_eq"
Lbl "ps_peek_chk"
Emit ([byte[]]@(0x3C,0x3D)); Emit-Jcc 0x85 "ps_expr"
Emit ([byte[]]@(0x80,0x7A,0x01,0x3D)); Emit-Jcc 0x84 "ps_expr" # '==' não é atribuição
# É atribuição!
Emit-RipMovR 0x48 0x0D $G_TOK_VAL
Emit-Call "find_local"
Emit ([byte[]]@(0x48,0x89,0x45,0xF8))
Emit-Call "next_tok" # '='
Emit-Call "next_tok" # início da expr
Emit-Call "parse_expr"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"
Emit ([byte[]]@(0x8B,0x4D,0xF8)); Emit-Call "emit_d"
Emit-Call "next_tok" # ';'
Emit-Jmp "ps_done"

Lbl "ps_expr"
Emit-Call "parse_expr"
Emit-Call "next_tok" # ';'
Lbl "ps_done"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# =============================================================================
# EXPRESSÕES (resultado sempre em RAX do código emitido)
# =============================================================================
Lbl "parse_expr"
Emit-Jmp "parse_cmp"

# Comparações: == != < > <= >=
Lbl "parse_cmp"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x20))
Emit-Call "parse_add"
Lbl "pc_loop"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x04)); Emit-Jcc 0x85 "pc_done"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x89,0x45,0xF8)) # salva op
# Verifica se é um dos 6 operadores relacionais
Emit ([byte[]]@(0x48,0x3D,0x3D,0x3D,0x00,0x00)); Emit-Jcc 0x84 "pc_go" # ==
Emit ([byte[]]@(0x48,0x3D,0x3D,0x21,0x00,0x00)); Emit-Jcc 0x84 "pc_go" # !=
Emit ([byte[]]@(0x48,0x83,0xF8,0x3C));           Emit-Jcc 0x84 "pc_go" # <
Emit ([byte[]]@(0x48,0x83,0xF8,0x3E));           Emit-Jcc 0x84 "pc_go" # >
Emit ([byte[]]@(0x48,0x3D,0x3D,0x3C,0x00,0x00)); Emit-Jcc 0x84 "pc_go" # <=
Emit ([byte[]]@(0x48,0x3D,0x3D,0x3E,0x00,0x00)); Emit-Jcc 0x84 "pc_go" # >=
Emit-Jmp "pc_done"
Lbl "pc_go"
Emit ([byte[]]@(0xB0,0x50)); Emit-Call "emit_b" # push rax
Emit-Call "next_tok"
Emit-Call "parse_add"
# pop rcx (59); cmp rcx, rax (48 39 C1); setcc al (0F XX C0); movzx rax, al (48 0F B6 C0)
Emit ([byte[]]@(0xB0,0x59)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x39)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC1)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x0F)); Emit-Call "emit_b"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF8))
Emit ([byte[]]@(0x48,0x3D,0x3D,0x3D,0x00,0x00)); Emit-Jcc 0x85 "pc_c1"; Emit ([byte[]]@(0xB0,0x94)); Emit-Jmp "pc_cc"
Lbl "pc_c1"
Emit ([byte[]]@(0x48,0x3D,0x3D,0x21,0x00,0x00)); Emit-Jcc 0x85 "pc_c2"; Emit ([byte[]]@(0xB0,0x95)); Emit-Jmp "pc_cc"
Lbl "pc_c2"
Emit ([byte[]]@(0x48,0x83,0xF8,0x3C));           Emit-Jcc 0x85 "pc_c3"; Emit ([byte[]]@(0xB0,0x9C)); Emit-Jmp "pc_cc"
Lbl "pc_c3"
Emit ([byte[]]@(0x48,0x83,0xF8,0x3E));           Emit-Jcc 0x85 "pc_c4"; Emit ([byte[]]@(0xB0,0x9F)); Emit-Jmp "pc_cc"
Lbl "pc_c4"
Emit ([byte[]]@(0x48,0x3D,0x3D,0x3C,0x00,0x00)); Emit-Jcc 0x85 "pc_c5"; Emit ([byte[]]@(0xB0,0x9E)); Emit-Jmp "pc_cc"
Lbl "pc_c5"
Emit ([byte[]]@(0xB0,0x9D))
Lbl "pc_cc"
Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC0)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x0F)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xB6)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC0)); Emit-Call "emit_b"
Emit-Jmp "pc_loop"
Lbl "pc_done"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# Soma / Subtração: + -
Lbl "parse_add"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x20))
Emit-Call "parse_mul"
Lbl "pa_loop"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x04)); Emit-Jcc 0x85 "pa_done"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x89,0x45,0xF8))
Emit ([byte[]]@(0x48,0x83,0xF8,0x2B)); Emit-Jcc 0x84 "pa_go" # '+'
Emit ([byte[]]@(0x48,0x83,0xF8,0x2D)); Emit-Jcc 0x84 "pa_go" # '-'
Emit-Jmp "pa_done"
Lbl "pa_go"
Emit ([byte[]]@(0xB0,0x50)); Emit-Call "emit_b"
Emit-Call "next_tok"
Emit-Call "parse_mul"
# pop rcx (59); if '+': add rax, rcx (48 01 C8) else: sub rcx, rax (48 29 C1); mov rax, rcx (48 89 C8)
Emit ([byte[]]@(0xB0,0x59)); Emit-Call "emit_b"
Emit ([byte[]]@(0x48,0x83,0x7D,0xF8,0x2B)); Emit-Jcc 0x85 "pa_sub"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x01)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC8)); Emit-Call "emit_b"
Emit-Jmp "pa_loop"
Lbl "pa_sub"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x29)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC1)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xC8)); Emit-Call "emit_b"
Emit-Jmp "pa_loop"
Lbl "pa_done"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# Multiplicação / Divisão / Módulo: * / %
Lbl "parse_mul"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x20))
Emit-Call "parse_primary"
Lbl "pm_loop"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x04)); Emit-Jcc 0x85 "pm_done"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x89,0x45,0xF8))
Emit ([byte[]]@(0x48,0x83,0xF8,0x2A)); Emit-Jcc 0x84 "pm_go"
Emit ([byte[]]@(0x48,0x83,0xF8,0x2F)); Emit-Jcc 0x84 "pm_go"
Emit ([byte[]]@(0x48,0x83,0xF8,0x25)); Emit-Jcc 0x84 "pm_go"
Emit-Jmp "pm_done"
Lbl "pm_go"
Emit ([byte[]]@(0xB0,0x50)); Emit-Call "emit_b"
Emit-Call "next_tok"
Emit-Call "parse_primary"
Emit ([byte[]]@(0xB0,0x59)); Emit-Call "emit_b" # pop rcx (left)
Emit ([byte[]]@(0x48,0x83,0x7D,0xF8,0x2A)); Emit-Jcc 0x85 "pm_div"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x0F)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0xAF)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0xC1)); Emit-Call "emit_b"
Emit-Jmp "pm_loop"
Lbl "pm_div"
# xchg rax, rcx (48 91); cqo (48 99); idiv rcx (48 F7 F9)
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x91)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x99)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0xF7)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0xF9)); Emit-Call "emit_b"
Emit ([byte[]]@(0x48,0x83,0x7D,0xF8,0x25)); Emit-Jcc 0x85 "pm_loop"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0xD0)); Emit-Call "emit_b" # mov rax, rdx
Emit-Jmp "pm_loop"
Lbl "pm_done"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# Primário: INT, STR, (expr), IDENT, CALL (load_u8, store_u8, load_i64, store_i64, extern, fn)
Lbl "parse_primary"
Emit ([byte[]]@(0x55, 0x48,0x89,0xE5, 0x48,0x83,0xEC,0x30))
Emit-RipMovR 0x48 0x05 $G_TOK_KIND

# INT -> mov rax, imm64 (48 B8 <qword>)
Emit ([byte[]]@(0x48,0x83,0xF8,0x02)); Emit-Jcc 0x85 "pr_not_int"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0xB8)); Emit-Call "emit_b"
Emit-RipMovR 0x48 0x0D $G_TOK_VAL
Emit-Call "emit_q"
Emit-Call "next_tok"
Emit-Jmp "pr_done"

# STR -> lea rax, [rip + (str_rva - (0x1000 + r13 + 7))]
Lbl "pr_not_int"
Emit ([byte[]]@(0x48,0x83,0xF8,0x03)); Emit-Jcc 0x85 "pr_not_str"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x8D)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x05)); Emit-Call "emit_b"
Emit-RipMovR 0x48 0x0D $G_TOK_VAL
Emit ([byte[]]@(0x48,0x81,0xE9,0x00,0x10,0x00,0x00))
Emit ([byte[]]@(0x4C,0x29,0xE9, 0x48,0x83,0xE9,0x04))
Emit-Call "emit_d"
Emit-Call "next_tok"
Emit-Jmp "pr_done"

# '(' expr ')'
Lbl "pr_not_str"
Emit ([byte[]]@(0x48,0x83,0xF8,0x04)); Emit-Jcc 0x85 "pr_ident"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x28)); Emit-Jcc 0x85 "pr_done"
Emit-Call "next_tok"
Emit-Call "parse_expr"
Emit-Call "next_tok" # ')'
Emit-Jmp "pr_done"

# IDENT ou CALL
Lbl "pr_ident"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x89,0x45,0xF8)) # [rbp-8] = name_hash
Emit-Call "next_tok"
Emit-RipMovR 0x48 0x05 $G_TOK_KIND
Emit ([byte[]]@(0x48,0x83,0xF8,0x04)); Emit-Jcc 0x85 "pr_var"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x28)); Emit-Jcc 0x85 "pr_var" # '('

# --- CALL ---
Emit-Call "next_tok" # pula '('
Emit ([byte[]]@(0x48,0xC7,0x45,0xF0,0x00,0x00,0x00,0x00)) # [rbp-16] = argc
Lbl "pr_args"
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x29)); Emit-Jcc 0x84 "pr_args_done"
Emit-Call "parse_expr"
# Empilha argumento na stack (suporta chamadas aninhadas!)
Emit ([byte[]]@(0xB0,0x50)); Emit-Call "emit_b" # push rax
Emit ([byte[]]@(0x48,0xFF,0x45,0xF0))
Emit-RipMovR 0x48 0x05 $G_TOK_VAL
Emit ([byte[]]@(0x48,0x83,0xF8,0x2C)); Emit-Jcc 0x85 "pr_args"
Emit-Call "next_tok"
Emit-Jmp "pr_args"

Lbl "pr_args_done"
Emit-Call "next_tok" # pula ')'

# Desempilha args 7, 6, 5 para [rsp+0x30..0x20] (== [rbp-0xD0..-0xE0]) e 4..1 para r9, r8, rdx, rcx
Emit ([byte[]]@(0x48,0x8B,0x45,0xF0, 0x48,0x83,0xF8,0x07)); Emit-Jcc 0x8C "pr_pop6"
Emit ([byte[]]@(0xB0,0x58)); Emit-Call "emit_b" # pop rax
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"; Emit ([byte[]](@(0xB9)+(Pack-I32 (-0xD0)))); Emit-Call "emit_d"
Lbl "pr_pop6"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF0, 0x48,0x83,0xF8,0x06)); Emit-Jcc 0x8C "pr_pop5"
Emit ([byte[]]@(0xB0,0x58)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"; Emit ([byte[]](@(0xB9)+(Pack-I32 (-0xD8)))); Emit-Call "emit_d"
Lbl "pr_pop5"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF0, 0x48,0x83,0xF8,0x05)); Emit-Jcc 0x8C "pr_pop4"
Emit ([byte[]]@(0xB0,0x58)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"; Emit ([byte[]](@(0xB9)+(Pack-I32 (-0xE0)))); Emit-Call "emit_d"
Lbl "pr_pop4"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF0, 0x48,0x83,0xF8,0x04)); Emit-Jcc 0x8C "pr_pop3"
Emit ([byte[]]@(0xB0,0x41)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x59)); Emit-Call "emit_b" # pop r9
Lbl "pr_pop3"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF0, 0x48,0x83,0xF8,0x03)); Emit-Jcc 0x8C "pr_pop2"
Emit ([byte[]]@(0xB0,0x41)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x58)); Emit-Call "emit_b" # pop r8
Lbl "pr_pop2"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF0, 0x48,0x83,0xF8,0x02)); Emit-Jcc 0x8C "pr_pop1"
Emit ([byte[]]@(0xB0,0x5A)); Emit-Call "emit_b" # pop rdx
Lbl "pr_pop1"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF0, 0x48,0x83,0xF8,0x01)); Emit-Jcc 0x8C "pr_call_disp"
Emit ([byte[]]@(0xB0,0x59)); Emit-Call "emit_b" # pop rcx

Lbl "pr_call_disp"
Emit ([byte[]]@(0x48,0x8B,0x45,0xF8)) # name_hash

# Intrínseca load_u8(rcx) -> movzx rax, byte [rcx] (48 0F B6 01)
Emit-MovR64 0x48 0xB9 $H_LOAD_U8
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "pr_c_su8"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x0F)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0xB6)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x01)); Emit-Call "emit_b"
Emit-Jmp "pr_done"

# Intrínseca store_u8(rcx, rdx) -> mov byte [rcx], dl (88 11)
Lbl "pr_c_su8"
Emit-MovR64 0x48 0xB9 $H_STORE_U8
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "pr_c_li64"
Emit ([byte[]]@(0xB0,0x88)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x11)); Emit-Call "emit_b"
Emit-Jmp "pr_done"

# Intrínseca load_i64(rcx) -> mov rax, qword [rcx] (48 8B 01)
Lbl "pr_c_li64"
Emit-MovR64 0x48 0xB9 $H_LOAD_I64
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "pr_c_si64"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x8B)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x01)); Emit-Call "emit_b"
Emit-Jmp "pr_done"

# Intrínseca store_i64(rcx, rdx) -> mov qword [rcx], rdx (48 89 11)
Lbl "pr_c_si64"
Emit-MovR64 0x48 0xB9 $H_STORE_I64
Emit ([byte[]]@(0x48,0x39,0xC8)); Emit-Jcc 0x85 "pr_c_ext"
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x89)); Emit-Call "emit_b"; Emit ([byte[]]@(0xB0,0x11)); Emit-Call "emit_b"
Emit-Jmp "pr_done"

# Verifica extern "win64" (kernel32.dll)
Lbl "pr_c_ext"
Emit ([byte[]]@(0x48,0x89,0xC1))
Emit-Call "find_extern"
Emit ([byte[]]@(0x48,0x85,0xC0)); Emit-Jcc 0x84 "pr_c_local"
# call qword ptr [rip + (iat_rva - (0x1000 + r13 + 6))]
Emit ([byte[]]@(0x48,0x89,0x45,0xE8))
Emit ([byte[]]@(0xB0,0xFF)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x15)); Emit-Call "emit_b"
Emit ([byte[]]@(0x48,0x8B,0x4D,0xE8, 0x48,0x81,0xE9,0x00,0x10,0x00,0x00, 0x4C,0x29,0xE9, 0x48,0x83,0xE9,0x04))
Emit-Call "emit_d"
Emit-Jmp "pr_done"

# Chamada a função definida no mesmo arquivo .goul
Lbl "pr_c_local"
Emit ([byte[]]@(0xB0,0xE8)); Emit-Call "emit_b"
Emit ([byte[]]@(0x4C,0x89,0xE9))       # rcx = patch_off (r13)
Emit ([byte[]]@(0x48,0x8B,0x55,0xF8))  # rdx = fn_hash
Emit-Call "add_fixup"
Emit ([byte[]]@(0x31,0xC9)); Emit-Call "emit_d"
Emit-Jmp "pr_done"

# Variável local -> mov rax, [rbp + disp] (48 8B 85 <disp>)
Lbl "pr_var"
Emit ([byte[]]@(0x48,0x8B,0x4D,0xF8))
Emit-Call "find_local"
Emit ([byte[]]@(0x48,0x89,0x45,0xF0))
Emit ([byte[]]@(0xB0,0x48)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x8B)); Emit-Call "emit_b"
Emit ([byte[]]@(0xB0,0x85)); Emit-Call "emit_b"
Emit ([byte[]]@(0x8B,0x4D,0xF0)); Emit-Call "emit_d"

Lbl "pr_done"
Emit ([byte[]]@(0x48,0x89,0xEC, 0x5D, 0xC3))

# =============================================================================
# Finaliza fixups do próprio stage0.exe, gera stage0.hex e grava stage0.exe!
# =============================================================================
foreach ($f in $script:fixups) {
    $target = $script:labels[$f.Lbl]
    $rel = [int32]($target - ($f.Off + 4))
    $b = Pack-I32 $rel
    for ($k=0; $k -lt 4; $k++) { $script:code[$f.Off + $k] = $b[$k] }
}
foreach ($rf in $script:ripFixups) {
    $nextRip = $S0_TEXT_RVA + $rf.Off + 4
    $rel = [int32]($rf.Rva - $nextRip)
    $b = Pack-I32 $rel
    for ($k=0; $k -lt 4; $k++) { $script:code[$rf.Off + $k] = $b[$k] }
}

$stage0Exe = Build-PE64 ($script:code.ToArray()) $s0Rdata $s0Data $S0_TEXT_RVA $S0_RDATA_RVA $S0_DATA_RVA $S0_RDATA_RVA 40

$hexLines = New-Object System.Collections.Generic.List[string]
$hexLines.Add("# G.O.U.L. Stage 0 Fase 1B (Core0) Hex-Seed — x86-64 PE64 puro ($($stage0Exe.Length) bytes)")
for ($off=0; $off -lt $stage0Exe.Length; $off += 16) {
    $end = [Math]::Min($off + 16, $stage0Exe.Length)
    $hexLines.Add((($stage0Exe[$off..($end-1)] | ForEach-Object { $_.ToString("X2") }) -join " "))
}
[System.IO.File]::WriteAllLines((Join-Path $PSScriptRoot "stage0.hex"), $hexLines)
[System.IO.File]::WriteAllBytes((Join-Path $PSScriptRoot "stage0.exe"), $stage0Exe)
Write-Output "[Fase 1B] stage0.hex e stage0.exe gerados com sucesso ($($stage0Exe.Length) bytes)!"
