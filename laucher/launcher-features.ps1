$script:updateProcess=$null
foreach ($name in 'Home','PageHost','NavPlay','NavSaves','ConfigShortcut','Repo','Update','UpdateStatus','AutoUpdate','Hardware') { Set-Variable -Name "ui$name" -Value $window.FindName($name) -Scope Script }
function Show-Home { Fade-Page $uiHome; $uiHome.Visibility='Visible'; $uiPageHost.Visibility='Collapsed' }
function New-Page($title,$description) {
 $uiHome.Visibility='Collapsed'; $uiPageHost.Visibility='Visible'
 $panel=New-Object Windows.Controls.StackPanel; $panel.Margin='36,28,36,24'
 $heading=New-Object Windows.Controls.TextBlock; $heading.Text=$title; $heading.FontSize=36; $heading.FontWeight='Bold'; $panel.Children.Add($heading)|Out-Null
 $sub=New-Object Windows.Controls.TextBlock; $sub.Text=$description; $sub.Foreground='#AAAAAA'; $sub.TextWrapping='Wrap'; $sub.Margin='0,12,0,24'; $panel.Children.Add($sub)|Out-Null
 $scroll=New-Object Windows.Controls.ScrollViewer; $scroll.VerticalScrollBarVisibility='Auto'; $scroll.Content=$panel; $uiPageHost.Content=$scroll; Fade-Page $uiPageHost
 return $panel
}
function Page-Button($panel,$label,$action) { $button=New-Object Windows.Controls.Button; $button.Content=$label; $button.Margin='0,0,0,12'; $button.HorizontalAlignment='Left'; $button.Add_Click($action); $panel.Children.Add($button)|Out-Null }
function Backup-Saves {
 $destination=Join-Path $launcherDir ('backups\saves-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
 New-Item -ItemType Directory -Force $destination|Out-Null
 Copy-Item -LiteralPath (Join-Path $root 'data\7952987A\saves') -Destination (Join-Path $destination 'saves') -Recurse
 $uiStatus.Text="Copia creada: $destination"
 return $destination
}
$uiNavPlay.Add_Click({Show-Home})
$uiConfigShortcut.Add_Click({$uiAllSettings.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Button]::ClickEvent)))})
$uiRepo.Add_Click({Start-Process 'https://github.com/ShadowNightGG1/LARPEX'})
$window.FindName('KoFi').Add_Click({
 try { Start-Process -FilePath 'https://ko-fi.com/shadownightgg' -ErrorAction Stop }
 catch { $uiStatus.Text = 'No se pudo abrir Ko-fi en el navegador.' }
})
$uiNavSaves.Add_Click({
 $panel=New-Page 'Partidas' 'Tus partidas locales. Se crea una copia antes de cada importación o actualización.'
 Page-Button $panel 'Abrir carpeta de partidas' {Start-Process explorer.exe -ArgumentList ('"'+(Join-Path $root 'data\7952987A\saves')+'"')}
 Page-Button $panel 'Crear copia ahora' {try {$null=Backup-Saves} catch {Show-Error $_}}
 Page-Button $panel 'Importar / restaurar desde una carpeta' {
  try {
   if (Get-Process larp -ErrorAction SilentlyContinue) {throw 'Cierra el juego antes de importar partidas.'}
   $dialog=New-Object System.Windows.Forms.FolderBrowserDialog; $dialog.Description='Selecciona la carpeta saves que deseas importar'
   if ($dialog.ShowDialog() -eq 'OK') {
    $source=$dialog.SelectedPath
    if (-not (Get-ChildItem -LiteralPath $source -File -Recurse | Select-Object -First 1)) {throw 'La carpeta está vacía.'}
    if ([Windows.MessageBox]::Show($window,"Importar las partidas de $source y reemplazar los archivos coincidentes? Se guardará una copia previa.",'Importar partidas','YesNo','Question') -eq 'Yes') {
     $null=Backup-Saves
     Get-ChildItem -LiteralPath $source | Copy-Item -Destination (Join-Path $root 'data\7952987A\saves') -Recurse -Force
     $uiStatus.Text='Partidas importadas. Copia anterior conservada.'
    }
   }; $dialog.Dispose()
  } catch {Show-Error $_}
 }
 Page-Button $panel 'Ver todas las copias de seguridad' {Start-Process explorer.exe -ArgumentList ('"'+(Join-Path $launcherDir 'backups')+'"')}
 foreach ($dir in @(Get-ChildItem (Join-Path $launcherDir 'backups') -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 12)) { $label=New-Object Windows.Controls.TextBlock; $label.Text=$dir.Name; $label.Margin='0,10'; $label.Foreground='#AAAAAA'; $panel.Children.Add($label)|Out-Null }
})
function Start-Update([switch]$Install) {
 if (-not (Test-Path -LiteralPath (Join-Path $launcherDir 'launcher-update.ps1'))) {
  $uiUpdateStatus.Text='Actualizador no incluido en esta instalación.'
  $uiUpdate.IsEnabled=$false
  $uiAutoUpdate.IsEnabled=$false
  return
 }
 if ($script:updateProcess -and -not $script:updateProcess.HasExited) {return}
 $args='-NoProfile -ExecutionPolicy Bypass -File "'+(Join-Path $launcherDir 'launcher-update.ps1')+'"'
 if ($Install) {$args+=' -Install'} elseif ($uiAutoUpdate.IsChecked) {$args+=' -Auto'}
 $script:updateProcess=Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList $args -WindowStyle Hidden -PassThru
 $uiPlay.IsEnabled=$false; $uiUpdate.IsEnabled=$false; $uiUpdateStatus.Text='Comprobando LARPEX…'
}
$autoFile=Join-Path $launcherDir 'launcher-auto-update.txt'
if (Test-Path $autoFile) {$uiAutoUpdate.IsChecked=(Get-Content $autoFile -Raw).Trim() -ne 'off'}
$uiAutoUpdate.Add_Click({ $(if ($uiAutoUpdate.IsChecked) {'on'} else {'off'}) | Set-Content (Join-Path $launcherDir 'launcher-auto-update.txt') })
$uiUpdate.Add_Click({Start-Update -Install})
$featureTimer=New-Object Windows.Threading.DispatcherTimer; $featureTimer.Interval=[TimeSpan]::FromSeconds(1)
$featureTimer.Add_Tick({
 $statusFile=Join-Path $launcherDir 'launcher-update-status.json'
 if (Test-Path $statusFile) {try {$state=Get-Content $statusFile -Raw|ConvertFrom-Json; $uiUpdateStatus.Text=$state.message} catch {}}
 if ($script:updateProcess -and $script:updateProcess.HasExited) { $script:updateProcess.Dispose(); $script:updateProcess=$null; $uiUpdate.IsEnabled=$true; if (-not $script:session -and -not $script:shaderProcess) {$uiPlay.IsEnabled=$true} }
})
$window.Add_Closed({$featureTimer.Stop()})
try { $gpu=Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name; $uiHardware.Text=$gpu -join ' · ' } catch {}
if (-not $SmokeTest) {$featureTimer.Start(); Start-Update}

function Refresh-QuickSettings {
 $graphicsPath = Join-Path $root 'data\7952987A\settings.ini'
 $values = foreach ($key in 'resolution','upscaler','upscaler_mode','frame_generator','frame_generation') {
  $envName = if ($key -eq 'upscaler_mode') { 'LARP_UPSCALER_SCALE' } else { 'LARP_' + $key.ToUpperInvariant() }
  $value = Read-Setting $overrides $envName (Read-Setting $graphicsPath $key 'default')
  switch ($value) {
   'default' { 'Automático' }
   'off' { 'Desactivado' }
   'performance' { 'Rendimiento' }
   'quality' { 'Calidad' }
   'balanced' { 'Equilibrado' }
   'native' { 'Nativo' }
   default { $value }
  }
 }
 $limit = Read-Setting $overrides 'LARP_FRAME_RATE' (Read-Setting $options 'frame_rate' '60')
 $window.FindName('QuickGraphics').Text = "$($values[0])   ·   $limit FPS   ·   Reescalado $($values[1]) ($($values[2]))   ·   Generación $($values[3]) ($($values[4]))"
}
Refresh-QuickSettings
function Fade-Page($element) {
 $animation=New-Object Windows.Media.Animation.DoubleAnimation(0,1,[TimeSpan]::FromMilliseconds(200))
 $element.BeginAnimation([Windows.UIElement]::OpacityProperty,$animation)
}
$script:homeSavePending=$false
$homeAutoTimer=New-Object Windows.Threading.DispatcherTimer;$homeAutoTimer.Interval=[TimeSpan]::FromMilliseconds(900)
$homeAutoTimer.Add_Tick({
 $homeAutoTimer.Stop()
 if (Get-Process larp -ErrorAction SilentlyContinue) { $uiStatus.Text='Cambios pendientes · se guardarán al cerrar el juego.';$homeAutoTimer.Interval=[TimeSpan]::FromSeconds(2);$homeAutoTimer.Start();return }
 try {Save-Settings;$script:homeSavePending=$false;$uiStatus.Text='Guardado automáticamente.'} catch {$uiStatus.Text=$_.Exception.Message}
})
$queueHomeSave={
 $script:homeSavePending=$true;$uiStatus.Text='Guardando…';$homeAutoTimer.Stop();$homeAutoTimer.Interval=[TimeSpan]::FromMilliseconds(900);$homeAutoTimer.Start()
}
$uiConsole.Add_SelectionChanged($queueHomeSave)
$uiBudget.Add_TextChanged($queueHomeSave);$uiFsr.Add_TextChanged($queueHomeSave);$uiGamePath.Add_TextChanged($queueHomeSave);$uiIntro.Add_Click($queueHomeSave)

$window.Add_Closing({ param($sender,$eventArgs) 
 if($script:homeSavePending){try{Save-Settings;$script:homeSavePending=$false}catch{$eventArgs.Cancel=$true;$uiStatus.Text='Hay cambios sin guardar. Cierra el juego o corrige el valor antes de salir.'}}
 if($script:settingsAutoTimer -and $script:settingsAutoTimer.IsEnabled){$eventArgs.Cancel=$true;$uiStatus.Text='Hay ajustes pendientes. Espera al guardado o cierra el juego para aplicarlos.'}
})
$window.Add_Closed({$homeAutoTimer.Stop();if($script:settingsAutoTimer){$script:settingsAutoTimer.Stop()}})
$script:shaderProcess=$null
foreach($name in 'PrepareShaders','CancelShaders','ShaderStatus','ShaderProgress') {Set-Variable -Name "ui$name" -Value $window.FindName($name) -Scope Script}
$uiPrepareShaders.Add_Click({
 try {
  if(Get-Process larp -ErrorAction SilentlyContinue){throw 'Cierra el juego antes de precargar shaders.'}
  if($script:updateProcess -and -not $script:updateProcess.HasExited){throw 'Espera a que termine la actualización.'}
  Validate-Game
  $oldEnv=@{};Get-ChildItem Env:LARP_*|ForEach-Object{$oldEnv[$_.Name]=$_.Value}
  try {
   Get-ChildItem Env:LARP_*|ForEach-Object{Remove-Item -LiteralPath ('Env:'+$_.Name)}
   $env:LARP_GAME_DIR=$uiGamePath.Text;$env:LARP_CACHE_DIR=Join-Path $root 'cache';$env:LARP_DATA_DIR=Join-Path $root 'data'
   if(Test-Path $overrides){foreach($line in Get-Content $overrides){if($line -match '^\s*(LARP_[A-Z0-9_]+)\s*=\s*(.+?)\s*$'){Set-Item -LiteralPath ('Env:'+$Matches[1]) -Value $Matches[2].Trim('"').Trim("'")}}}
   $jobs=[Math]::Max(1,[Math]::Min(6,[Environment]::ProcessorCount-2))
   $args='prepare-shaders --pipelines --jobs '+$jobs+' "'+$uiGamePath.Text+'"'
   $script:shaderProcess=Start-Process (Join-Path $root 'bin\larp.exe') -ArgumentList $args -WorkingDirectory $root -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $launcherDir 'logs\prepare-shaders.log') -RedirectStandardError (Join-Path $launcherDir 'logs\prepare-shaders.err')
  } finally {
   Get-ChildItem Env:LARP_*|ForEach-Object{Remove-Item -LiteralPath ('Env:'+$_.Name)}
   foreach($key in $oldEnv.Keys){Set-Item -LiteralPath ('Env:'+$key) -Value $oldEnv[$key]}
  }
  $uiPrepareShaders.IsEnabled=$false;$uiPlay.IsEnabled=$false;$uiCancelShaders.Visibility='Visible';$uiShaderProgress.Visibility='Visible';$uiShaderStatus.Text='Preparando shaders y pipelines… Puedes seguir consultando los ajustes.'
 } catch {Show-Error $_}
})
$uiCancelShaders.Add_Click({
 if($script:shaderProcess -and -not $script:shaderProcess.HasExited){$script:shaderProcess.Kill();$uiShaderStatus.Text='Precarga cancelada. La caché ya generada se conserva.';$script:shaderCancelled=$true}
})
$shaderTimer=New-Object Windows.Threading.DispatcherTimer;$shaderTimer.Interval=[TimeSpan]::FromSeconds(1)
$shaderTimer.Add_Tick({
 if($script:shaderProcess){
  if($script:shaderProcess.HasExited){
   $code=$script:shaderProcess.ExitCode
   if(-not $script:shaderCancelled){$uiShaderStatus.Text=if($code -eq 0){'Precarga completada. La caché está lista para los shaders encontrados.'}else{"La precarga terminó con código $code. Consulta laucher\logs\prepare-shaders.err."}}
   $script:shaderCancelled=$false;$script:shaderProcess.Dispose();$script:shaderProcess=$null
   $uiPrepareShaders.IsEnabled=$true;$uiPlay.IsEnabled=$true;$uiCancelShaders.Visibility='Collapsed';$uiShaderProgress.Visibility='Collapsed'
  }else{
   $tail=Get-Content (Join-Path $launcherDir 'logs\prepare-shaders.log') -Tail 1 -ErrorAction SilentlyContinue
   if($tail){$uiShaderStatus.Text=[string]$tail}
  }
 }
})
if(-not $SmokeTest){$shaderTimer.Start()}
$window.Add_Closing({ param($sender,$eventArgs) if($script:shaderProcess -and -not $script:shaderProcess.HasExited){$eventArgs.Cancel=$true;$uiStatus.Text='La precarga sigue activa. Espera o pulsa Cancelar precarga antes de cerrar.'}})
$window.Add_Closed({$shaderTimer.Stop()})
$window.FindName('NavShaders').Add_Click({Show-Home;$window.UpdateLayout();$uiPrepareShaders.BringIntoView();Fade-Page $uiHome})
