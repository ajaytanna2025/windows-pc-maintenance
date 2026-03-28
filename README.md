# Windows PC Maintenance Script

A PowerShell automation script for routine Windows system maintenance. Built and tested on Windows 11.

## What it does

Runs the following in sequence:

- **DISM** — scans Windows image health, runs RestoreHealth only if corruption is detected
- **SFC** — scans and repairs corrupt system files
- **TEMP/PREFETCH cleanup** — clears user and system temp folders and prefetch cache
- **Recycle Bin** — empties automatically
- **Disk Cleanup** — runs Windows built-in cleaner in low-disk mode
- **Defrag or Trim** — detects drive type and runs defrag (HDD) or retrim (SSD) accordingly
- **CHKDSK** — read-only disk health check
- **Disk space check** — warns if free space drops below 15%
- **Activation check** — flags if Windows is not activated

All output is saved to a timestamped log file.

## Requirements

- Windows 10 or Windows 11
- PowerShell 5.1 or later
- **Must be run as Administrator**

## How to use

### Option 1 — Run directly
```powershell
powershell -ExecutionPolicy Bypass -File "PC_Maintenance_Auto.ps1"
```

### Option 2 — Use the included launcher
Double-click `Launch_PC_Maintenance.bat`
> Note: Edit the path inside the `.bat` file to match where you saved the script.

## Log output

Logs are saved to:
```
D:\Scripts\PC_Maintenance\Logs\PC_Maintenance_Log_YYYY-MM-DD_HH-mm-ss.txt
```
The folder is created automatically if it doesn't exist.

## End of run summary

After each run the script prints a summary:
```
==============================
       MAINTENANCE SUMMARY
==============================
DISM        : OK
SFC         : Clean
CHKDSK      : No problems
Drive type  : SSD
Free space  : 42.1 GB (24%)

No issues found.
```

## Configuration

Edit the top of the script to change defaults:
```powershell
$logDir      = "D:\Scripts\PC_Maintenance\Logs"
$driveLetter = "C"
```

## Version history

| Version | Changes |
|---------|---------|
| v2.0 | Fixed SSD detection bug, added try/catch error handling, conditional DISM RestoreHealth, activation check, disk space warning, end-of-run summary |
| v1.0 | Initial version — DISM, SFC, cleanup, defrag, CHKDSK |
