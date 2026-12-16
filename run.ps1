# =============================================================================
# AsmOS Run Script (PowerShell)
# Boots build/asmos.img in QEMU with PC Speaker audio enabled
# =============================================================================

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$ImgPath = Join-Path $Root "build\asmos.img"

if (-not (Test-Path $ImgPath)) {
    Write-Host "Image not found, building first..." -ForegroundColor Yellow
    & (Join-Path $Root "build.ps1")
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$Qemu = Get-Command qemu-system-i386 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $Qemu) {
    $candidates = @(
        "C:\Program Files\qemu\qemu-system-i386.exe",
        "C:\Program Files (x86)\qemu\qemu-system-i386.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { $Qemu = $c; break }
    }
}
if (-not $Qemu) {
    Write-Error "qemu-system-i386 not found. Please install QEMU."
    exit 1
}

Write-Host "Booting AsmOS in QEMU ($Qemu)..." -ForegroundColor Cyan
& $Qemu -drive "file=$ImgPath,format=raw,if=floppy" -boot a -m 16 -audiodev dsound,id=snd0 -machine pcspk-audiodev=snd0
