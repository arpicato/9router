[CmdletBinding()]
param([string]$Branch, [string]$Repository='https://github.com/qianze0628/9router.git', [switch]$Latest)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
if (($Latest -and $Branch) -or (!$Latest -and !$Branch)) { throw 'Use -Latest OR -Branch <branch> [-Repository <url>]' }
$root=Join-Path $env:USERPROFILE '9router-maintenance'
New-Item -ItemType Directory -Force $root | Out-Null
$lock=[IO.File]::Open((Join-Path $root 'update.lock'),'OpenOrCreate','ReadWrite','None')
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$run=Join-Path $root $stamp
New-Item -ItemType Directory $run | Out-Null
Start-Transcript -Path (Join-Path $run 'update.log')
function Run([string]$Exe,[string[]]$Arguments) { & $Exe @Arguments; if ($LASTEXITCODE -ne 0) { throw "$Exe failed: $LASTEXITCODE" } }
function Stop-Router {
  Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'node.exe' -and $_.CommandLine -match '[\\/]node_modules[\\/]9router[\\/]' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Seconds 2
}
function Start-Router {
  $node=(Get-Command node.exe).Source
  $cli=Join-Path $global '9router\cli.js'
  $action=New-ScheduledTaskAction -Execute $node -Argument "`"$cli`" --tray --skip-update --no-browser --port 20128"
  $principal=New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive -RunLevel Limited
  $settings=New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
  Register-ScheduledTask -TaskName '9Router' -Action $action -Principal $principal -Settings $settings -Force | Out-Null
  Start-ScheduledTask -TaskName '9Router'
}
function Healthy {
  for ($i=0; $i -lt 40; $i++) {
    try { $r=Invoke-WebRequest 'http://127.0.0.1:20128/api/health' -UseBasicParsing -TimeoutSec 3; if ($r.StatusCode -eq 200) { return } } catch {}
    Start-Sleep -Seconds 3
  }
  throw '9Router health check failed'
}
$stopped=$false; $installed=$false
try {
  $global=(& npm.cmd root -g).Trim(); if ($LASTEXITCODE) { throw 'npm root failed' }
  $old=Join-Path $global '9router'
  if (!(Test-Path $old)) { throw "Missing installed package: $old" }
  if ($Latest) {
    Push-Location $run
    try { Run 'npm.cmd' @('pack','9router@latest','--prefer-online','--quiet') } finally { Pop-Location }
    $revision='npm latest'
  } else {
    $source=Join-Path $run 'source'
    Run 'git.exe' @('clone','--depth','1','--single-branch','--branch',$Branch,$Repository,$source)
    Push-Location $source
    try {
      $revision=(& git.exe rev-parse HEAD).Trim()
      Run 'npm.cmd' @('install','--no-audit','--no-fund','--fetch-retries=5','--maxsockets=5')
      Run 'npm.cmd' @('--prefix','cli','install','--no-audit','--no-fund','--fetch-retries=5','--maxsockets=5')
      Run 'npm.cmd' @('run','cli:pack')
    } finally { Pop-Location }
    Move-Item (Join-Path $source '9router-*.tgz') $run
  }
  $package=@(Get-ChildItem $run -Filter '*.tgz')
  if ($package.Count -ne 1) { throw 'Expected one package archive' }
  # Preserve the old package before touching the running server.
  Copy-Item $old (Join-Path $run 'previous-package') -Recurse
  Stop-Router; $stopped=$true
  $data=Join-Path $env:APPDATA '9router'
  Copy-Item $data (Join-Path $run 'previous-data') -Recurse
  Run 'npm.cmd' @('install','-g',$package[0].FullName,'--no-audit','--no-fund')
  $installed=$true
  Start-Router
  Healthy
  @{ branch=$Branch; repository=$Repository; revision=$revision; package=(Get-Content "$old\package.json" | ConvertFrom-Json).version; backup=$run; updatedUtc=[DateTime]::UtcNow.ToString('o') } | ConvertTo-Json | Set-Content (Join-Path $root 'current.json')
  Write-Output "SUCCESS revision=$revision backup=$run"
} catch {
  $failure=$_
  if ($stopped) {
    Stop-Router
    if (Test-Path (Join-Path $run 'previous-package')) {
      if (Test-Path $old) { Remove-Item $old -Recurse -Force }
      Copy-Item (Join-Path $run 'previous-package') $old -Recurse
    }
    # Restore the pre-migration database if the new server was started.
    if ($installed -and (Test-Path (Join-Path $run 'previous-data'))) {
      Move-Item $data (Join-Path $run 'failed-data')
      Copy-Item (Join-Path $run 'previous-data') $data -Recurse
    }
    Start-Router
    Healthy
  }
  throw $failure
} finally {
  Stop-Transcript
  $lock.Dispose()
}
