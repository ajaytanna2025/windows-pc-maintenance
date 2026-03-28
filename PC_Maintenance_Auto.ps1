# ================================
# PC Maintenance Script v2.0
# ================================

# --- CONFIG ---
$logDir = "D:\Scripts\PC_Maintenance\Logs"
$driveLetter = "C"
# --------------

$timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$logPath = "$logDir\PC_Maintenance_Log_$timestamp.txt"

if (!(Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}

Start-Transcript -Path $logPath -Force

Write-Host "`n==== PC Maintenance Started ====" -ForegroundColor Cyan
Write-Host "Time: $(Get-Date)" -ForegroundColor Gray

# --- Summary tracking ---
$sfcRepaired  = $false
$dismOk       = $false
$chkdskOk     = $false
$driveType    = "Unknown"
$warnings     = @()

# ================================
# 1. Close common apps
# ================================
$appsToClose = @("chrome", "notepad", "wordpad", "mspaint", "photoshop", "vlc", "excel", "winword")
foreach ($app in $appsToClose) {
    Get-Process -Name $app -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
Write-Host "`nClosed common applications." -ForegroundColor Yellow

# ================================
# 2. DISM (conditional RestoreHealth)
# ================================
Write-Host "`nRunning DISM..." -ForegroundColor Green
try {
    DISM /Online /Cleanup-Image /CheckHealth
    $scanResult = & DISM /Online /Cleanup-Image /ScanHealth 2>&1
    $scanResult | Write-Host
    if ($scanResult -match "corruption") {
        Write-Host "Corruption detected - running RestoreHealth..." -ForegroundColor Yellow
        DISM /Online /Cleanup-Image /RestoreHealth
    } else {
        Write-Host "No corruption found. Skipping RestoreHealth (saves time)." -ForegroundColor DarkGray
    }
    $dismOk = $true
} catch {
    $msg = "DISM failed: $_"
    Write-Host $msg -ForegroundColor Red
    $warnings += $msg
}

# ================================
# 3. SFC
# ================================
Write-Host "`nRunning System File Checker..." -ForegroundColor Green
try {
    $sfcOutput = & sfc /scannow 2>&1
    $sfcOutput | Write-Host
    if ($sfcOutput -match "found corrupt files and successfully repaired") {
        $sfcRepaired = $true
        $warnings += "SFC repaired corrupt system files - reboot recommended."
    }
} catch {
    $msg = "SFC failed: $_"
    Write-Host $msg -ForegroundColor Red
    $warnings += $msg
}

# ================================
# 4. Clear TEMP, PREFETCH, Recycle Bin
# ================================
Write-Host "`nClearing TEMP folders..." -ForegroundColor Green
try {
    Remove-Item "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "C:\Windows\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Clearing PREFETCH folder..." -ForegroundColor Green
    Remove-Item "C:\Windows\Prefetch\*" -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Emptying Recycle Bin..." -ForegroundColor Green
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
} catch {
    $msg = "Cleanup step failed: $_"
    Write-Host $msg -ForegroundColor Red
    $warnings += $msg
}

# ================================
# 5. Disk Cleanup
# ================================
Write-Host "`nRunning Disk Cleanup..." -ForegroundColor Green
try {
    cleanmgr /verylowdisk /d$driveLetter
} catch {
    $msg = "Disk Cleanup failed: $_"
    Write-Host $msg -ForegroundColor Red
    $warnings += $msg
}

# ================================
# 6. SSD vs HDD Detection (FIXED)
# ================================
Write-Host "`nChecking disk type..." -ForegroundColor Green
try {
    $diskNumber = (Get-Partition -DriveLetter $driveLetter -ErrorAction Stop).DiskNumber
    $mediaType  = (Get-PhysicalDisk | Where-Object DeviceId -eq $diskNumber).MediaType
    $driveType  = $mediaType

    if ($mediaType -eq "SSD" -or $mediaType -eq "NVMe") {
        Write-Host "SSD detected - running Trim instead of defrag." -ForegroundColor DarkGray
        defrag "$($driveLetter):" /retrim /U /V
    } elseif ($mediaType -eq "HDD") {
        Write-Host "HDD detected - running defrag." -ForegroundColor Green
        defrag "$($driveLetter):" /U /V
    } else {
        Write-Host "Drive type could not be confirmed ($mediaType) - skipping." -ForegroundColor Yellow
        $warnings += "Drive type unconfirmed ($mediaType) - defrag/trim skipped. Check manually."
    }
} catch {
    $msg = "Defrag/Trim step failed: $_"
    Write-Host $msg -ForegroundColor Red
    $warnings += $msg
}

# ================================
# 7. CHKDSK (read-only)
# ================================
Write-Host "`nRunning CHKDSK (read-only)..." -ForegroundColor Green
try {
    $chkOutput = & chkdsk "$($driveLetter):" 2>&1
    $chkOutput | Write-Host
    if ($chkOutput -match "found no problems") {
        $chkdskOk = $true
    } else {
        $warnings += "CHKDSK flagged issues - consider scheduling chkdsk /F on next reboot."
    }
} catch {
    $msg = "CHKDSK failed: $_"
    Write-Host $msg -ForegroundColor Red
    $warnings += $msg
}

# ================================
# 8. Disk Space Check
# ================================
$freeSpaceGB = 0
$freePct     = 0
try {
    $disk        = Get-PSDrive -Name $driveLetter
    $freeSpaceGB = [math]::Round($disk.Free / 1GB, 1)
    $totalGB     = [math]::Round(($disk.Used + $disk.Free) / 1GB, 1)
    $freePct     = [math]::Round(($disk.Free / ($disk.Used + $disk.Free)) * 100, 0)
    if ($freePct -lt 15) {
        $warnings += "Low disk space: ${freeSpaceGB} GB free (${freePct}% of ${totalGB} GB) - clean up soon."
    }
} catch {}

# ================================
# 9. Activation Check
# ================================
try {
    $activated = Get-WmiObject SoftwareLicensingProduct -Filter "Name like 'Windows%' AND LicenseStatus=1" -ErrorAction SilentlyContinue
    if (-not $activated) {
        $warnings += "Windows activation issue detected - run 'slui' to check."
    }
} catch {}

# ================================
# SUMMARY
# ================================
Write-Host "`n==============================" -ForegroundColor Cyan
Write-Host "       MAINTENANCE SUMMARY    " -ForegroundColor Cyan
Write-Host "==============================" -ForegroundColor Cyan
Write-Host "DISM        : $(if ($dismOk) { 'OK' } else { 'Check log' })"
Write-Host "SFC         : $(if ($sfcRepaired) { 'Repaired corrupt files' } else { 'Clean' })"
Write-Host "CHKDSK      : $(if ($chkdskOk) { 'No problems' } else { 'Check log' })"
Write-Host "Drive type  : $driveType"
Write-Host "Free space  : ${freeSpaceGB} GB (${freePct}%)"

if ($warnings.Count -gt 0) {
    Write-Host "`nWarnings:" -ForegroundColor Yellow
    foreach ($w in $warnings) {
        Write-Host "  ! $w" -ForegroundColor Yellow
    }
} else {
    Write-Host "`nNo issues found." -ForegroundColor Green
}

Write-Host "`n==== Maintenance Complete ====" -ForegroundColor Cyan
Write-Host "Log saved at: $logPath" -ForegroundColor Cyan

Stop-Transcript
