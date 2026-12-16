# =============================================================================
# AsmOS Build Script (PowerShell)
# Assembles bootloader, kernel, and all 4 loadable apps into build/asmos.img
# =============================================================================

$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$BuildDir = Join-Path $Root "build"
if (-not (Test-Path $BuildDir)) { New-Item -ItemType Directory -Path $BuildDir | Out-Null }

# Locate NASM
$Nasm = Get-Command nasm -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $Nasm) {
    $candidates = @(
        "C:\Program Files\NASM\nasm.exe",
        "C:\Program Files (x86)\NASM\nasm.exe",
        "$env:LOCALAPPDATA\bin\NASM\nasm.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { $Nasm = $c; break }
    }
}
if (-not $Nasm) {
    Write-Error "NASM not found. Please install NASM and ensure it is in PATH."
    exit 1
}

Write-Host "Using NASM: $Nasm" -ForegroundColor Cyan

# Sector layout (must match kernel/shell/shell.asm app table!)
$Components = @(
    @{ Name = "Bootloader";  Src = "boot\boot.asm";      Out = "build\boot.bin";      Lba = 0;  MaxSectors = 1  },
    @{ Name = "Kernel";      Src = "kernel\kernel.asm";  Out = "build\kernel.bin";    Lba = 1;  MaxSectors = 32 },
    @{ Name = "Snake";       Src = "apps\snake.asm";     Out = "build\snake.bin";     Lba = 33; MaxSectors = 16 },
    @{ Name = "Bricks";      Src = "apps\bricks.asm";    Out = "build\bricks.bin";    Lba = 49; MaxSectors = 16 },
    @{ Name = "SortViz";     Src = "apps\sortviz.asm";   Out = "build\sortviz.bin";   Lba = 65; MaxSectors = 16 },
    @{ Name = "Ray3D";       Src = "apps\ray3d.asm";     Out = "build\ray3d.bin";     Lba = 81; MaxSectors = 32 }
)

# Create empty 1.44 MB floppy image (2880 sectors * 512 bytes)
$ImgSize = 1474560
$Image = New-Object byte[] $ImgSize

foreach ($comp in $Components) {
    $srcPath = Join-Path $Root $comp.Src
    $outPath = Join-Path $Root $comp.Out
    $maxBytes = $comp.MaxSectors * 512

    Write-Host ("Assembling {0,-12} ({1})..." -f $comp.Name, $comp.Src) -NoNewline
    & $Nasm -f bin -I "$Root\" "$srcPath" -o "$outPath"
    if ($LASTEXITCODE -ne 0) {
        Write-Host " FAILED" -ForegroundColor Red
        exit $LASTEXITCODE
    }

    $bytes = [System.IO.File]::ReadAllBytes($outPath)
    if ($bytes.Length -gt $maxBytes) {
        Write-Host " OVERFLOW ($($bytes.Length) > $maxBytes bytes)" -ForegroundColor Red
        exit 1
    }
    if ($comp.Name -eq "Bootloader" -and $bytes.Length -ne 512) {
        Write-Host " INVALID SIZE ($($bytes.Length) != 512)" -ForegroundColor Red
        exit 1
    }

    $offset = $comp.Lba * 512
    [System.Array]::Copy($bytes, 0, $Image, $offset, $bytes.Length)

    $pct = [math]::Round(($bytes.Length / $maxBytes) * 100, 1)
    Write-Host (" OK ({0,5} / {1,5} B, {2,4}% | LBA {3})" -f $bytes.Length, $maxBytes, $pct, $comp.Lba) -ForegroundColor Green
}

$ImgPath = Join-Path $BuildDir "asmos.img"
[System.IO.File]::WriteAllBytes($ImgPath, $Image)
Write-Host "`nBuilt bootable image: $ImgPath (1.44 MB)" -ForegroundColor Yellow
