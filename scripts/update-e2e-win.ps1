# Has a release-built Alma update itself on Windows, in a temporary folder
# (kargnas/alma desktop-native/scripts/k2-update-e2e-win.ps1, from release
# files instead of its own builds):
#
#   pwsh scripts/update-e2e-win.ps1 -Dir <dir> -From <from> -Feed <feed> -To <to>
#
# <dir> holds alma-<from>-win-x64.exe, a release's installer; <feed> is the
# base URL of a feed that offers <to>. The installer puts <from> silently
# in a temporary folder. The app then runs `Alma.exe --self-test --update
# <feed>`, its own updater: it reads latest.yml, downloads the installer,
# checks its sha512, and leaves the helper that runs it /S into the same
# folder once the app has quit. The folder must then hold a working <to>.
# The installer writes the per-user uninstall entry, the alma:// class and
# shortcuts; the script uninstalls at the end. Meant for a CI runner, where
# no other Alma is installed.
param(
    [Parameter(Mandatory)][string]$Dir,
    [Parameter(Mandatory)][string]$From,
    [Parameter(Mandatory)][string]$Feed,
    [Parameter(Mandatory)][string]$To
)
$ErrorActionPreference = 'Stop'
# Electron Alma's GUID, which the native installer keeps
$uninstKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\53efb302-dbc3-52a1-8bb5-041beae96976'
if (Test-Path $uninstKey) { throw "an Alma is installed for this user ($uninstKey): not touching it" }
$t = Join-Path $env:RUNNER_TEMP ('alma-update-e2e-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$inst = Join-Path $t 'install\Alma'
New-Item -ItemType Directory $t | Out-Null
$env:HOME = "$t\home"
function Fail($msg) { throw "FAIL: $msg" }
try {
    $setup = Join-Path $Dir "alma-$From-win-x64.exe"
    Write-Host "== install $From silently into $inst"
    $p = Start-Process -FilePath $setup -ArgumentList "/S /D=$inst" -Wait -PassThru
    if ($p.ExitCode) { Fail "installer exit code $($p.ExitCode)" }
    $exe = Join-Path $inst 'Alma.exe'
    if (-not (Test-Path $exe) -or -not (Test-Path "$inst\Uninstall.exe")) { Fail "no Alma.exe or Uninstall.exe in $inst" }
    if ((Get-ItemProperty $uninstKey).DisplayVersion -ne $From) { Fail "the uninstall entry is not at $From" }
    Write-Host "== $From updates from: $((Get-Content "$inst\app-update.yml" | Select-String '^url:').Line)"

    Write-Host "== ${From}: --self-test --update $Feed"
    $env:ALMA_SELFTEST_REPORT = "$t\update.json"
    $p = Start-Process -FilePath $exe -ArgumentList "--self-test --update $Feed" -Wait -PassThru
    Get-Content "$t\update.json"
    $upd = Get-Content "$t\update.json" -Raw | ConvertFrom-Json
    if ($p.ExitCode -or -not $upd.ok) { Fail 'the update did not stage' }
    if ($upd.kind -ne 'nsis') { Fail "install kind $($upd.kind), not nsis" }
    if ($upd.offered -ne $To) { Fail "the feed offered $($upd.offered), not $To" }
    if (-not $upd.quit) { Fail 'no normal quit marked' }

    # The helper runs the new installer once the app has quit and removes
    # its work folder when the installer succeeded.
    $deadline = (Get-Date).AddMinutes(5)
    while ($true) {
        $work = @(Get-ChildItem -Force (Split-Path $inst) -Directory | Where-Object { $_.Name -like '.Alma.update-*' })
        $failed = $work | ForEach-Object { Join-Path $_.FullName 'failed' } | Where-Object { Test-Path $_ }
        if ($failed) { Fail ("helper: " + (Get-Content $failed)) }
        if ($work.Count -eq 0 -and (Get-ItemProperty $uninstKey).DisplayVersion -eq $To) { break }
        if ((Get-Date) -gt $deadline) { Fail "not updated: $((Get-ItemProperty $uninstKey).DisplayVersion), work $($work.Name)" }
        Start-Sleep -Milliseconds 500
    }
    Write-Host "== installed: the uninstall entry says $To"
    $left = @(Get-ChildItem -Force (Split-Path $inst) | Select-Object -ExpandProperty Name)
    if ($left.Count -ne 1) { Fail "left beside the app: $left" }

    Write-Host "== ${To}: --self-test"
    $env:ALMA_SELFTEST_REPORT = "$t\report.json"
    $p = Start-Process -FilePath $exe -ArgumentList '--self-test' -Wait -PassThru
    Get-Content "$t\report.json"
    $rep = Get-Content "$t\report.json" -Raw | ConvertFrom-Json
    if ($p.ExitCode -or -not $rep.ok -or $rep.version -ne $To) { Fail "the installed app is not a working $To" }
    if ($rep.health.body.versionMismatch) { Fail "the server's parts disagree on the version" }
    Write-Host "PASS: $From -> $To"
} finally {
    if (Test-Path "$inst\Uninstall.exe") {
        $u = Start-Process -FilePath "$inst\Uninstall.exe" -ArgumentList "/S _?=$inst" -Wait -PassThru
        Write-Host "== uninstalled (exit $($u.ExitCode))"
    }
    Get-Process | Where-Object { $_.Path -and $_.Path.StartsWith($t, 'OrdinalIgnoreCase') } | Stop-Process -Force -ErrorAction SilentlyContinue
}
