<#
.SYNOPSIS
  Диагностика и устранение InstallWatermark при /m:RecoverServer Exchange 2019.
.PARAMETER Fix
  Разрешить изменения (бэкап + снятие watermark). Без параметра — только диагностика.
.EXAMPLE
  .\Fix-ExchangeRecoverWatermark.ps1
  .\Fix-ExchangeRecoverWatermark.ps1 -Fix
#>

[CmdletBinding()]
param(
    [switch]$Fix, # Чтобы передать параметр из ISE замените "$Fix" на "$Fix = $true"
    [string]$ServerDn = "CN=SANDBOX-MAIL-1,CN=Servers,CN=Exchange Administrative Group (FYDIBOHF23SPDLT),CN=Administrative Groups,CN=BitOrg,CN=Microsoft Exchange,CN=Services,CN=Configuration,DC=bit,DC=local",
    [string]$BackupDir = "C:\ExchangeRecoverBackup"
)

$ErrorActionPreference = "Continue"

function Write-Head($text) {
    Write-Host ""
    Write-Host ("=" * 78) -ForegroundColor DarkCyan
    Write-Host "  $text" -ForegroundColor Cyan
    Write-Host ("=" * 78) -ForegroundColor DarkCyan
}
function Write-Ok($text)    { Write-Host "  [OK]    $text" -ForegroundColor Green }
function Write-Warn2($text) { Write-Host "  [WARN]  $text" -ForegroundColor Yellow }
function Write-Err2($text)  { Write-Host "  [ERROR] $text" -ForegroundColor Red }
function Write-Info($text)  { Write-Host "  [INFO]  $text" -ForegroundColor Gray }
function Write-Act($text)   { Write-Host "  [FIX]   $text" -ForegroundColor Magenta }

Write-Host ""
Write-Host "  Exchange 2019 - RecoverServer: диагностика InstallWatermark" -ForegroundColor White
if ($Fix) {
    Write-Host "  РЕЖИМ: ИЗМЕНЕНИЕ (бэкап + снятие watermark)" -ForegroundColor Magenta
} else {
    Write-Host "  РЕЖИМ: ТОЛЬКО ДИАГНОСТИКА (для изменений добавьте -Fix)" -ForegroundColor Yellow
}
Write-Host "  Хост: $env:COMPUTERNAME   Время: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkGray

if ($Fix -and -not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Err2 "Нужны права администратора для режима -Fix."
    return
}

Write-Head "1. Ожидающая перезагрузка (RebootPending)"
$reboot = $false
$pfr = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
if ($pfr) { $reboot = $true; Write-Warn2 "PendingFileRenameOperations задано." }
$cbs = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending"
if ($cbs) { $reboot = $true; Write-Warn2 "Component Based Servicing: RebootPending." }
$wu = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired"
if ($wu) { $reboot = $true; Write-Warn2 "Windows Update: RebootRequired." }
if (-not $reboot) { Write-Ok "Ожидающей перезагрузки нет." }

Write-Head "2. Локальные watermark ролей в реестре (HKLM\...\V15)"
$root = "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15"
$localWatermarks = @()
if (Test-Path $root) {
    Get-ChildItem $root -ErrorAction SilentlyContinue | ForEach-Object {
        $w = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).Watermark
        if ($w) {
            $localWatermarks += [pscustomobject]@{ Role = $_.PSChildName; Watermark = $w; Path = $_.PSPath }
            Write-Warn2 "$($_.PSChildName): $w"
        }
    }
    if ($localWatermarks.Count -eq 0) {
        Write-Ok "Локальных watermark не найдено."
    } else {
        Write-Info "Найдено watermark у $($localWatermarks.Count) ролей."
    }
} else {
    Write-Err2 "Ветка $root не найдена (Exchange, возможно, не установлен)."
}

Write-Head "2.1. Детали роли HubTransportRole"
$hubPath = "$root\HubTransportRole"
if (Test-Path $hubPath) {
    $hub = Get-ItemProperty $hubPath -ErrorAction SilentlyContinue
    if ($hub.Watermark) { Write-Warn2 "Watermark: $($hub.Watermark)" } else { Write-Ok "Watermark отсутствует." }
    if ($hub.UnpackedVersion) { Write-Info "UnpackedVersion: $($hub.UnpackedVersion)" }
    if ($hub.Action) { Write-Info "Action: $($hub.Action)" }
} else {
    Write-Info "Ветка HubTransportRole отсутствует."
}

Write-Head "3. Объект сервера в Active Directory"
$adOk = $false
$adWatermark = $null
try {
    Import-Module ActiveDirectory -ErrorAction Stop
    $adObj = Get-ADObject -Identity $ServerDn -Properties * -ErrorAction Stop
    $adOk = $true
    Write-Ok "Объект найден."
    Write-Info "Имя: $($adObj.Name)"
    Write-Info "Класс: $($adObj.ObjectClass)"
    Write-Info "WhenChanged: $($adObj.WhenChanged)"
    Write-Info "serialNumber: $($adObj.serialNumber)"
    Write-Info "msExchCurrentServerRoles: $($adObj.msExchCurrentServerRoles)"
    Write-Info "msExchProductMajorVersion: $($adObj.msExchProductMajorVersion) / Minor: $($adObj.msExchProductMinorVersion)"

    $adWatermark = $adObj.msExchInstallWatermark
    if ($adWatermark) {
        Write-Warn2 "msExchInstallWatermark: $($adWatermark -join ';')"
    } else {
        Write-Ok "msExchInstallWatermark пуст."
    }
} catch {
    Write-Err2 "Не удалось прочитать объект AD: $($_.Exception.Message)"
}

Write-Head "ИТОГ ДИАГНОСТИКИ"
$problems = @()
if ($reboot) { $problems += "Требуется перезагрузка" }
if ($localWatermarks.Count -gt 0) { $problems += "Локальные watermark: " + (($localWatermarks | ForEach-Object { $_.Role }) -join ", ") }
if ($adWatermark) { $problems += "AD msExchInstallWatermark заполнен" }

if ($problems.Count -eq 0) {
    Write-Ok "Блокирующих проблем не найдено — можно запускать Setup /m:RecoverServer."
    return
} else {
    $problems | ForEach-Object { Write-Warn2 $_ }
}

if (-not $Fix) {
    Write-Host ""
    Write-Host "  Для снятия watermark выполните:" -ForegroundColor Yellow
    Write-Host "  .\Fix-ExchangeRecoverWatermark.ps1 -Fix" -ForegroundColor White
    return
}

Write-Head "5. Снятие watermark (с бэкапом)"
if (-not (Test-Path $BackupDir)) { New-Item -Path $BackupDir -ItemType Directory -Force | Out-Null }
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

foreach ($wm in $localWatermarks) {
    $role = $wm.Role
    $exportPath = Join-Path $BackupDir "reg-$role-$stamp.reg"
    Write-Act "Бэкап ветки $role -> $exportPath"
    $regPath = "HKLM\SOFTWARE\Microsoft\ExchangeServer\V15\$role"
    reg export "$regPath" "$exportPath" /y | Out-Null

    Write-Act "Удаление свойства Watermark у роли $role"
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\$role" -Name "Watermark" -Force
    $now = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\$role" -ErrorAction SilentlyContinue).Watermark
    if ($now) { Write-Err2 "Не удалось удалить у $role (осталось: $now)" } else { Write-Ok "Удалено у $role." }
}

if ($adWatermark -and $adOk) {
    $backupFile = Join-Path $BackupDir "ad-msExchInstallWatermark-$stamp.txt"
    Write-Act "Бэкап AD-значения -> $backupFile"
    ($adWatermark -join ";") | Out-File -FilePath $backupFile -Encoding UTF8

    Write-Act "Очистка msExchInstallWatermark в AD"
    try {
        Set-ADObject -Identity $ServerDn -Clear "msExchInstallWatermark" -ErrorAction Stop
        $check = (Get-ADObject -Identity $ServerDn -Properties msExchInstallWatermark).msExchInstallWatermark
        if ($check) { Write-Err2 "AD-атрибут не очищен (осталось: $check)" } else { Write-Ok "AD-атрибут очищен." }
    } catch {
        Write-Err2 "Не удалось очистить AD-атрибут: $($_.Exception.Message)"
    }
}

Write-Head "ГОТОВО"
Write-Host "  Бэкапы в: $BackupDir" -ForegroundColor Gray
Write-Host "  Следующий шаг: E:\Setup.exe /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF /m:RecoverServer" -ForegroundColor White