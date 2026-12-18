# Launcher preferences and logs live here. Game binaries, data and caches live in the parent folder.
param([switch]$Intro, [switch]$SeriesS)
$ErrorActionPreference = 'Stop'
$launcherDir = $PSScriptRoot
$here = Split-Path -Parent $launcherDir
$bin = Join-Path $here 'bin'

$gameFile = Join-Path $launcherDir 'game-dir.txt'
if (-not (Test-Path $gameFile)) { throw 'Selecciona la carpeta del juego en LARPEX.' }
$gameDir = (Get-Content $gameFile -TotalCount 1).Trim()
$title = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not (Test-Path $title)) { throw "no game at ${title}: revisa la carpeta del juego en LARPEX" }

# options.ini: `key = value` lines, `;` starts a comment. A key left out keeps the value below.
$ini = Join-Path $launcherDir 'options.ini'
$opt = @{ frame_rate = '60'; stream_budget = 'default'; fsr_fg_version = 'default' }
if (Test-Path $ini) {
    foreach ($line in Get-Content $ini) {
        $t = ($line -replace '[;#].*$', '').Trim()
        if (-not $t) { continue }
        $k, $v = $t -split '=', 2 | ForEach-Object { $_.Trim().ToLowerInvariant() }
        # A key this version does not know (left from an older package, as wave_lanes) is skipped, not fatal.
        if ($null -eq $v -or -not $opt.ContainsKey($k)) { Write-Warning "${ini}: skipped, not an option of this version: $line"; continue }
        $opt[$k] = $v
    }
}
if ($opt['frame_rate'] -notin '30', '40', '60') {
    throw "${ini}: frame_rate is 30, 40 or 60, not $($opt['frame_rate'])"
}
if ($opt['stream_budget'] -notmatch '^(default|[1-9][0-9]{0,6})$') {
    throw "${ini}: stream_budget is default or a number of MB (as 2000), not $($opt['stream_budget'])"
}
if ($opt['fsr_fg_version'] -notmatch '^(default|[0-9]+(\.[0-9]+){0,2})$') {
    throw "${ini}: fsr_fg_version is default or a version (as 3.1), not $($opt['fsr_fg_version'])"
}

# Only these switches: none taken over from the shell this is started in.
Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
$env:LARP_CACHE_DIR = Join-Path $here 'cache'
$env:LARP_DATA_DIR = Join-Path $here 'data'
$env:LARP_FRAME_RATE = $opt['frame_rate']
$env:LARP_DLSS_PATH = Join-Path $bin 'dlss'
$env:LARP_FSR_PATH = Join-Path $bin 'fsr'
$env:LARP_XESS_PATH = Join-Path $here 'xess'
$env:LARP_DISPLAY_MODE = 'borderless'
$env:LARP_CONTROLS_INI = Join-Path $launcherDir 'controls.ini'
$env:LARP_DS_TRIGGERS = '1'
$env:LARP_PROMPTS = 'auto'
$env:LARP_TRAINER = '1'
if ($opt['fsr_fg_version'] -ne 'default') { $env:LARP_FSR_FG_VERSION = $opt['fsr_fg_version'] }
# Optional: uncomment to enable MFGUnlocker (DLSS FG on RTX 30-series) or HDR10 output:
# $env:LARP_MFG_UNLOCKER = '1'
# $env:LARP_HDR = '1'

$logs = Join-Path $launcherDir 'logs'
New-Item -ItemType Directory -Force $env:LARP_CACHE_DIR, $env:LARP_DATA_DIR, $logs | Out-Null
$log = Join-Path $logs 'play.log'
Set-Location $here

# Personal overrides live beside options.ini and take precedence over the defaults.
$userEnv = Join-Path $launcherDir 'user.env'
if (Test-Path -LiteralPath $userEnv -PathType Leaf) {
    Write-Host "user.env: $userEnv"
    try {
        # NAME=value lines, taken as written (nothing in them is run); `#` or `;` starts a comment line.
        foreach ($userLine in Get-Content -LiteralPath $userEnv) {
            $userText = $userLine.Trim()
            if (-not $userText -or $userText -match '^[#;]') { continue }
            if ($userText -notmatch '^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$') {
                Write-Warning "user.env: skipped, not NAME=value: $userLine"
                continue
            }
            $userName = $Matches[1]
            $userValue = $Matches[2]
            if ($userValue -match '^"(.*)"$' -or $userValue -match "^'(.*)'$") { $userValue = $Matches[1] }
            # An empty value takes the variable away.
            if ($userValue) { Set-Item -LiteralPath "env:$userName" -Value $userValue }
            elseif (Test-Path -LiteralPath "env:$userName") { Remove-Item -LiteralPath "env:$userName" }
        }
    } catch {
        Write-Warning "user.env: $($_.Exception.Message) The game starts all the same."
    }
}
$userPs1 = Join-Path $launcherDir 'user.ps1'
if (Test-Path -LiteralPath $userPs1 -PathType Leaf) {
    Write-Host "user.ps1: $userPs1"
    try {
        . $userPs1
    } catch {
        Write-Warning "user.ps1, line $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message) The game starts all the same."
    }
    $ErrorActionPreference = 'Stop'
    Set-Location -LiteralPath $here
}
$args_ = @('run', "`"$title`"", '--execute')
if ($SeriesS) { $args_ += @('--console', 'series-s') }
if ($opt['stream_budget'] -ne 'default') { $args_ += @('--stream-budget', $opt['stream_budget']) }
$args_ += '--'
if (-not $Intro) { $args_ += '-skipToIIS' }
# LarpCity build line
$buildFile = Join-Path $here 'BUILD.txt'
if (Test-Path -LiteralPath $buildFile) { Write-Host ((Get-Content -LiteralPath $buildFile -TotalCount 1) + ' - official builds: github.com/larpcity/larp/releases') }
Write-Host "game: $title, as an Xbox Series $(if ($SeriesS) { 'S' } else { 'X' })"
Write-Host "options.ini: $($opt['frame_rate']) frames a second, stream budget $($opt['stream_budget']), FSR frame generation version $($opt['fsr_fg_version'])"
Write-Host "log:  $log"
$p = Start-Process -FilePath (Join-Path $bin 'larp.exe') -ArgumentList $args_ -NoNewWindow -PassThru `
    -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$null = $p.Handle
$p.WaitForExit()
Get-Content "$log.err" | Add-Content $log
Remove-Item -LiteralPath "$log.err"
Write-Host "exit $($p.ExitCode)"
exit $p.ExitCode
