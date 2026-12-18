param([switch]$SmokeTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
$launcherDir = $PSScriptRoot
$root = Split-Path -Parent $launcherDir
foreach ($dir in 'logs','backups') {
    [IO.Directory]::CreateDirectory((Join-Path $launcherDir $dir)) | Out-Null
}
$utf8 = New-Object Text.UTF8Encoding($true)
function Read-Setting($path, $key, $fallback) {
    if (Test-Path -LiteralPath $path) {
        foreach ($line in [IO.File]::ReadAllLines($path)) {
            if ($line -match ('^\s*' + [regex]::Escape($key) + '\s*=\s*([^;#]+)')) { $fallback = $Matches[1].Trim().Trim('"').Trim("'") }
        }
    }
    return $fallback
}
function Backup-Setting($path) {
    if (-not [IO.File]::Exists($path)) { return }
    $backup = "$path.launcher-backup"
    if ($path.StartsWith("$root\data\", [StringComparison]::OrdinalIgnoreCase)) {
        $relative = $path.Substring($root.Length + 1)
        $backup = Join-Path $launcherDir "backups\$relative.launcher-backup"
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($backup)) | Out-Null
    }
    if (-not [IO.File]::Exists($backup)) { [IO.File]::Copy($path, $backup) }
}
function Write-Setting($path, $key, $value) {
    $content = if (Test-Path -LiteralPath $path) { [IO.File]::ReadAllText($path) } else { '' }
    $pattern = '(?m)^\s*' + [regex]::Escape($key) + '\s*=[^\r\n]*'
    $new = if ([regex]::IsMatch($content, $pattern)) { [regex]::Replace($content, $pattern, "$key = $value") } else { $content.TrimEnd() + "`r`n$key = $value`r`n" }
    if ($content -ne $new) {
        Backup-Setting $path
        [IO.File]::WriteAllText($path, $new, $utf8)
    }
}
[xml]$xaml = [IO.File]::ReadAllText((Join-Path $launcherDir 'launcher-shell.xaml'))
$window = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$window.FindName('MinimizeWindow').Add_Click({ $window.WindowState = 'Minimized' })
$window.FindName('CloseWindow').Add_Click({ $window.Close() })
$window.FindName('MaximizeWindow').Add_Click({
    $window.WindowState = if ($window.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' }
})
$window.Add_StateChanged({
    if ($window.WindowState -eq 'Minimized') { return }
    $maximized = $window.WindowState -eq 'Maximized'
    $button = $window.FindName('MaximizeWindow')
    $button.ToolTip = if ($maximized) { 'Restaurar' } else { 'Maximizar' }
    [Windows.Automation.AutomationProperties]::SetName($button, $button.ToolTip)
    $window.FindName('MaximizeGlyph').Data = if ($maximized) { 'M0,3 H8 V11 H0 Z M3,3 V0 H11 V8 H8' } else { 'M0,0 H10 V10 H0 Z' }
    $window.FindName('WindowFrame').Margin = if ($maximized) { [Windows.SystemParameters]::WindowResizeBorderThickness } else { [Windows.Thickness]::new(0) }
})
foreach ($name in 'Play','Status','Console','Budget','Fsr','Intro','GamePath','Browse','Save','Logs','Build','AllSettings') { Set-Variable -Name "ui$name" -Value $window.FindName($name) }
$options = Join-Path $launcherDir 'options.ini'
$overrides = Join-Path $launcherDir 'user.env'
$prefs = Join-Path $launcherDir 'launcher-settings.json'
$uiConsole.SelectedIndex = 0
if (Test-Path $prefs) { try { $p = Get-Content $prefs -Raw | ConvertFrom-Json; $uiConsole.SelectedIndex = [int]($p.console -eq 'series-x'); $uiIntro.IsChecked = [bool]$p.intro } catch {} }
$uiBudget.Text = Read-Setting $options 'stream_budget' 'default'
$uiFsr.Text = Read-Setting $overrides 'LARP_FSR_FG_VERSION' (Read-Setting $options 'fsr_fg_version' 'default')
if (Test-Path (Join-Path $launcherDir 'game-dir.txt')) { $uiGamePath.Text = (Get-Content (Join-Path $launcherDir 'game-dir.txt') -TotalCount 1).Trim() }
$uiBuild.Text = 'Based in LarpCity & Vodka'
$playCaption = $window.FindName('PlayCaption')
function Validate-Game {
    if (-not (Test-Path -LiteralPath (Join-Path $root 'bin\larp.exe'))) { throw 'Falta bin\larp.exe en la instalación.' }
    if (-not $uiGamePath.Text -or -not (Test-Path -LiteralPath (Join-Path $uiGamePath.Text 'game_scarlett_master.exe'))) { throw 'Selecciona la carpeta que contiene game_scarlett_master.exe.' }
}
function Save-Settings {
    if (Get-Process larp -ErrorAction SilentlyContinue) { throw 'Cierra el juego antes de guardar para evitar que sobrescriba los ajustes.' }
    Validate-Game
    $budget = $uiBudget.Text.Trim(); $version = $uiFsr.Text.Trim()
    if ($budget -notmatch '^(default|[1-9][0-9]{0,6})$') { throw 'Memoria: escribe default o un número entero positivo de MB.' }
    if ($version -notmatch '^(default|[0-9]+(\.[0-9]+){0,2})$') { throw 'FSR: escribe default o una versión como 3.1.' }
    Write-Setting $options 'stream_budget' $budget
    Write-Setting $options 'fsr_fg_version' $version
    # Existing user overrides take precedence in the original launch script.
    if ((Read-Setting $overrides 'LARP_FSR_FG_VERSION' '') -ne '') { Write-Setting $overrides 'LARP_FSR_FG_VERSION' $(if ($version -eq 'default') { '' } else { $version }) }
    $gameFile = Join-Path $launcherDir 'game-dir.txt'
    if (-not (Test-Path -LiteralPath $gameFile) -or [IO.File]::ReadAllText($gameFile).Trim() -ne $uiGamePath.Text) {
        Backup-Setting $gameFile
        [IO.File]::WriteAllText($gameFile, $uiGamePath.Text, $utf8)
    }
    @{ console = $(if ($uiConsole.SelectedIndex -eq 0) { 'series-s' } else { 'series-x' }); intro = [bool]$uiIntro.IsChecked } | ConvertTo-Json | Set-Content -LiteralPath $prefs -Encoding UTF8
    $uiStatus.Text = 'Ajustes guardados. Listo para jugar.'
}
function Show-Error($err) { $uiStatus.Text = $err.Exception.Message; [Windows.MessageBox]::Show($window, $err.Exception.Message, 'LARPEX', 'OK', 'Warning') | Out-Null }
$uiBrowse.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = 'Selecciona la carpeta con game_scarlett_master.exe'
    $dialog.SelectedPath = $uiGamePath.Text
    if ($dialog.ShowDialog() -eq 'OK') { $uiGamePath.Text = $dialog.SelectedPath; $uiStatus.Text = 'Carpeta seleccionada. Guarda para aplicarla.' }
    $dialog.Dispose()
})
$uiSave.Add_Click({ try { Save-Settings } catch { Show-Error $_ } })
$uiLogs.Add_Click({ try { Start-Process explorer.exe -ArgumentList ('"' + (Join-Path $launcherDir 'logs') + '"') } catch { Show-Error $_ } })
. (Join-Path $launcherDir 'launcher-settings.ps1')
$uiAllSettings.Add_Click({ try { $uiHome.Visibility='Collapsed'; $uiPageHost.Visibility='Visible'; Open-AllSettings } catch { Show-Error $_ } })
$script:session = $null
$uiPlay.Add_Click({
    try {
        if (Get-Process larp -ErrorAction SilentlyContinue) { throw 'Larp ya está en ejecución. Cierra la sesión actual antes de iniciar otra.' }
        Save-Settings
        $launch = Join-Path $launcherDir 'launch.ps1'
        $arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $launch + '"'
        if ($uiConsole.SelectedIndex -eq 0) { $arguments += ' -SeriesS' }
        if ($uiIntro.IsChecked) { $arguments += ' -Intro' }
        $script:session = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList $arguments -WorkingDirectory $root -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $launcherDir 'logs\launcher-session.log') -RedirectStandardError (Join-Path $launcherDir 'logs\launcher-session.err')
        $uiPlay.IsEnabled = $false; $uiSave.IsEnabled = $false; $playCaption.Text = 'EN EJECUCIÓN'; $uiStatus.Text = 'Sesión iniciada. Puedes dejar el launcher abierto.'
    } catch { Show-Error $_ }
})
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromSeconds(2)
$timer.Add_Tick({
    if ($script:session -and $script:session.HasExited) {
        $code = $script:session.ExitCode
        $uiStatus.Text = if ($code -eq 0) { 'Sesión finalizada. Listo para volver a jugar.' } else { "El juego se cerró con código $code. Consulta los registros." }
        $script:session.Dispose(); $script:session = $null
        $uiPlay.IsEnabled = $true; $uiSave.IsEnabled = $true; $playCaption.Text = 'Jugar'
    }
})
$window.Add_Closed({ $timer.Stop() })
try { Validate-Game; $uiStatus.Text = 'Instalación detectada · Listo para jugar' } catch { $uiStatus.Text = $_.Exception.Message }
. (Join-Path $launcherDir 'launcher-features.ps1')
if ($SmokeTest) {
    $window.Show(); $window.UpdateLayout()
    $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap(1200,820,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($window)
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [IO.File]::Create((Join-Path $launcherDir 'launcher-preview.png')); $encoder.Save($stream); $stream.Dispose()
    $window.Close(); Write-Output 'WPF OK'; exit
}
$timer.Start()
$null = $window.ShowDialog()
