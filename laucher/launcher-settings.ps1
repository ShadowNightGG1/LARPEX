function Open-AllSettings {
    $settingsFiles = @()
    if (Test-Path -LiteralPath (Join-Path $root 'data')) {
        $settingsFiles = @(Get-ChildItem -LiteralPath (Join-Path $root 'data') -Filter settings.ini -Recurse -File)
    }
    if ($script:settingsBody) {
        $reuse = $settingsFiles.Count -eq $script:settingsFileCount
        foreach ($path in $script:fileSnapshots.Keys) {
            $current = if ([IO.File]::Exists($path)) { [IO.File]::ReadAllText($path) } else { '' }
            if ($current -cne $script:fileSnapshots[$path]) { $reuse = $false; break }
        }
        if ($reuse -or $script:settingsAutoTimer.IsEnabled) {
            $uiPageHost.Content = $script:settingsBody
            return
        }
        $script:settingsBody = $null
        $script:settingsAutoTimer.Stop()
        $script:settingsWindow.Close()
    }
    $script:settingsFileCount = $settingsFiles.Count
    [xml]$settingsXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="LARPEX · Todos los ajustes" Width="1000" Height="760" MinWidth="800" MinHeight="600" Background="#121212" Foreground="#EEF0FA" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner">
 <Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <StackPanel><TextBlock Text="Configuración" FontSize="28" FontWeight="Bold"/><TextBlock Text="El impacto en FPS es orientativo y varía según el equipo y la escena." Foreground="#AAAAAA" Margin="0,8,0,16"/></StackPanel>
  <TextBox x:Name="Search" Grid.Row="1" Margin="0,0,0,14" ToolTip="Buscar por nombre, variable o descripción"/>
  <TabControl TabStripPlacement="Left" x:Name="Tabs" Grid.Row="2" Background="#121212" BorderThickness="0"/>
  <DockPanel Grid.Row="3" Margin="0,18,0,0"><Button x:Name="Apply" Content="Guardar todos los cambios" Visibility="Collapsed" DockPanel.Dock="Right" Background="#F4F4F4" Foreground="#080808"/><TextBlock x:Name="Notice" Text="Guardado automático · Los cambios se guardan al terminar de editar." Foreground="#AAAAAA" TextWrapping="Wrap" VerticalAlignment="Center" Margin="0,0,18,0"/></DockPanel>
 </Grid>
</Window>
'@
    $script:settingsWindow = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $settingsXaml))
    $settingsWindow.Owner = $window
    $settingsWindow.Resources = $window.Resources
    $script:settingsRows = New-Object Collections.ArrayList
    $script:fileSnapshots = @{}
    $script:rawEditors = New-Object Collections.ArrayList
    $tabs = $settingsWindow.FindName('Tabs')
    $script:settingsNotice = $settingsWindow.FindName('Notice')
    $script:panels = @{}
    $script:sectionRows = @{}
    $listStyle = [Windows.Markup.XamlReader]::Parse(@'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" TargetType="ListBox">
 <Setter Property="Background" Value="Transparent"/>
 <Setter Property="BorderThickness" Value="0"/>
 <Setter Property="ScrollViewer.HorizontalScrollBarVisibility" Value="Disabled"/>
 <Setter Property="ScrollViewer.CanContentScroll" Value="True"/>
 <Setter Property="VirtualizingPanel.IsVirtualizing" Value="True"/>
 <Setter Property="VirtualizingPanel.VirtualizationMode" Value="Recycling"/>
 <Setter Property="VirtualizingPanel.ScrollUnit" Value="Pixel"/>
 <Setter Property="ItemContainerStyle"><Setter.Value>
  <Style TargetType="ListBoxItem">
   <Setter Property="Focusable" Value="False"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><ContentPresenter/></ControlTemplate></Setter.Value></Setter>
  </Style>
 </Setter.Value></Setter>
 <Setter Property="ItemTemplate"><Setter.Value>
  <DataTemplate>
   <Border Background="#1B1B1B" CornerRadius="8" Padding="14" Margin="0,0,8,8" ToolTip="{Binding Help}">
    <Grid>
     <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="250"/></Grid.ColumnDefinitions>
     <StackPanel Margin="0,0,16,0">
      <TextBlock Text="{Binding Display}" Foreground="#F5F5F5" FontWeight="SemiBold" FontSize="14" TextWrapping="Wrap"/>
      <TextBlock Text="{Binding Summary}" Foreground="#B8B8B8" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0"/>
      <TextBlock Text="{Binding Metric}" Foreground="#CECECE" FontSize="11" Margin="0,6,0,0" TextWrapping="Wrap"/>
     </StackPanel>
     <ContentPresenter Grid.Column="1" Content="{Binding Editor}" VerticalAlignment="Center"/>
    </Grid>
   </Border>
  </DataTemplate>
 </Setter.Value></Setter>
</Style>
'@)
    foreach ($name in 'Imagen','Calidad (experimental)','Motor','Controles','Variables','Archivos') {
        $tab = New-Object Windows.Controls.TabItem; $tab.Header = $name; $tab.Padding = '12,8'
        if ($name -eq 'Archivos') {
            $panel = [Windows.Controls.StackPanel]::new()
            $scroll = [Windows.Controls.ScrollViewer]::new()
            $scroll.Content = $panel; $tab.Content = $scroll
        } else {
            $panel = [Windows.Controls.ListBox]::new()
            $panel.Style = $listStyle
            $sectionRows[$name] = [Collections.ArrayList]::new()
            $panel.Tag = $name
            $tab.Content = $panel
        }
        $panel.Margin = '4,16,12,8'
        $null = $tabs.Items.Add($tab); $panels[$name] = $panel
    }
    $labels = @{
        language='Idioma'; resolution='Resolución'; frame_rate='FPS base'; upscaler='Reescalado'; upscaler_mode='Calidad del reescalado'; upscaler_sharpening='Nitidez'; frame_generation='Multiplicador de fotogramas'; frame_generator='Generador de fotogramas'; reflex='NVIDIA Reflex'; antilag2='AMD Anti-Lag 2'; texture_detail='Detalle de texturas'; first_person='Primera persona'; motion_blur='Desenfoque de movimiento'; gamma='Gamma'; exposure='Exposición'; hud_scale='Escala del HUD'; hud_placement='Posición del HUD'; scaling_mode='Escala de renderizado'; taa='Antialiasing temporal'; sync_interval='Intervalo de sincronización'; sensitivity='Sensibilidad del ratón'; invert_y='Invertir eje Y'; keyboard_driving='Conducción con teclado'; profile='Perfil de controles'; move_up='Avanzar'; move_down='Retroceder'; move_left='Izquierda'; move_right='Derecha'; sprint='Correr'; jump='Saltar'; crouch='Agacharse'; reload='Recargar'; enter_vehicle='Entrar en vehículo'; aim_key='Apuntar'; shoot_key='Disparar'; half_left_trigger='Gatillo izquierdo al 50 %'; half_right_trigger='Gatillo derecho al 50 %'; vehicle_auto_center='Centrado de cámara del vehículo'
    }
    $labels += @{
        desired_fps = 'Objetivo de FPS del motor'
        directional_shadow_quality = 'Sombras del sol'
        global_illumination_quality = 'Iluminación global'
        graphics_quality_preset = 'Perfil gráfico'
        lighting_quality = 'Iluminación'
        local_shadow_quality = 'Sombras de luces cercanas'
        mirror_quality = 'Reflejos en espejos'
        particle_quality = 'Partículas'
        reflection_quality = 'Reflejos'
        subsurface_scatter_quality = 'Luz bajo la piel'
        tessellation = 'Detalle geométrico'
        texture_quality = 'Calidad de texturas'
        volumetrics_quality = 'Niebla y rayos de luz'
        water_quality = 'Calidad del agua'
        async_compute_enabled = 'Cálculo gráfico en paralelo'
        alpha_transmission = 'Luz a través de hojas y telas'
        bvh_quality = 'Estructuras de trazado de rayos'
        damage_models_enabled = 'Daños visibles'
        decal_quality = 'Marcas en superficies'
        decoration_texture_shift = 'Texturas de decoración'
        deepsurface_quality = 'Deformación del terreno'
        directional_screen_space_shadow_quality = 'Sombras solares en pantalla'
        fur_display_quality = 'Pelaje'
        grass_lod = 'Distancia del césped'
        hair_gpu_memory_budget = 'Memoria gráfica para el pelo'
        hair_simulation_quality = 'Simulación del pelo'
        object_detail_distance = 'Distancia de detalle de objetos'
        texture_distance_all = 'Distancia de las texturas'
        texture_distance_high_mat = 'Materiales de alto detalle'
        texture_distance_medium_mat = 'Materiales de detalle medio'
        texture_distance_low_mat = 'Materiales de bajo detalle'
        texture_distance_buildings = 'Texturas de edificios'
        texture_distance_objects = 'Texturas de objetos'
        texture_distance_hd_models = 'Texturas de modelos detallados'
        texture_distance_lone_hd = 'Texturas de modelos aislados'
        texture_distance_distant = 'Texturas lejanas'
        small_cull_threshold = 'Visibilidad de objetos pequeños'
        texture_upgrades_a_frame = 'Mejoras de textura por fotograma'
        texture_streaming_quality = 'Carga progresiva de texturas'
        lens_flares_screen_res_div_exponent = 'Resolución de destellos'
        people_texture_limit = 'Texturas de personajes'
        people_props_texture_limit = 'Texturas de accesorios'
        pom_quality = 'Relieve de superficies'
        rt_directional_shadows = 'Sombras solares por trazado de rayos'
        rt_local_shadows = 'Sombras locales por trazado de rayos'
        rt_lod_light_shadows = 'Sombras de luces lejanas'
        rt_dynamic_shadows = 'Sombras dinámicas por trazado de rayos'
        shadow_alpha_shadow_quality = 'Sombras de transparencias'
        shadow_alpha_tinted_shadows = 'Sombras de color'
        shadow_grass_shadows = 'Sombras del césped'
        shadow_long_shadows = 'Sombras alargadas'
        shadow_particle_shadows = 'Sombras de partículas'
        shadow_soft_shadows = 'Suavidad de sombras'
        sharpen_intensity = 'Nitidez del motor'
        ssro_sample_count = 'Muestras de oclusión en pantalla'
        transfer_queues_enabled = 'Colas de transferencia'
        tree_quality = 'Detalle de árboles'
        tree_tessellation_enabled = 'Geometría de árboles'
        imposter_quality = 'Representación de objetos lejanos'
        vehicle_lod_bias = 'Detalle de vehículos a distancia'
        vehicle_texture_limit = 'Texturas de vehículos'
        vehicle_hd_count = 'Vehículos de alta definición'
        volumetrics_lighting_quality = 'Iluminación de la niebla'
        volumetrics_raymarch_resolution_unclamped = 'Resolución de efectos volumétricos'
        water_lighting_quality = 'Iluminación del agua'
        water_reflection_res_x = 'Anchura del reflejo en el agua'
        water_reflection_res_y = 'Altura del reflejo en el agua'
        water_reflection_ssr = 'Reflejos del agua en pantalla'
        water_simulation_quality = 'Simulación del agua'
        water_surface_wave_sim_quality = 'Simulación de olas'
        water_tessellation_quality = 'Geometría del agua'
        weapon_texture_limit = 'Texturas de armas'
        world_height_shadow_quality = 'Sombras del terreno'
        map_msaa = 'Suavizado del mapa'
        vrs_enabled = 'Sombreado de frecuencia variable'
        timecycle_quality = 'Iluminación según la hora'
        texture_level_bias = 'Nivel de detalle de texturas'
        walk = 'Caminar'
        interact = 'Interactuar'
        weapon_wheel = 'Selector de armas'
        cover = 'Cobertura'
        look_behind = 'Mirar atrás'
        focus = 'Concentración'
        confirm = 'Confirmar'
        cancel = 'Cancelar'
        view = 'Cambiar vista'
        menu = 'Menú'
        pause = 'Pausa'
        map = 'Mapa'
        dpad_up = 'Cruceta arriba'
        dpad_down = 'Cruceta abajo'
        dpad_left = 'Cruceta izquierda'
        dpad_right = 'Cruceta derecha'
        handbrake = 'Freno de mano'
        right_stick_mouse = 'Palanca derecha con ratón'
        horn = 'Claxon'
        radio_wheel = 'Selector de radio'
        headlights = 'Faros'
        left_stick_drag = 'Arrastre de la palanca izquierda'
        right_stick_drag = 'Arrastre de la palanca derecha'
        flight_throttle_up = 'Aceleración en vuelo'
        flight_throttle_down = 'Frenado en vuelo'
        flight_yaw_left = 'Giro de vuelo a la izquierda'
        flight_yaw_right = 'Giro de vuelo a la derecha'
        flight_pitch_down = 'Inclinar el morro hacia abajo'
        flight_pitch_up = 'Inclinar el morro hacia arriba'
        flight_roll_left = 'Inclinación lateral izquierda'
        flight_roll_right = 'Inclinación lateral derecha'
        flight_fire = 'Disparo en vuelo'
        flight_gear = 'Tren de aterrizaje'
        wheel_invert = 'Invertir rueda del ratón'
        walk_scale = 'Velocidad al caminar'
        ads_sensitivity = 'Sensibilidad al apuntar'
        stick_drag_range = 'Recorrido de la palanca'
        flight_mouse = 'Control de vuelo con ratón'
        lmb_melee = 'Golpe con el botón izquierdo'
    }
    $details = @{
        language = @('Idioma de los menús','Cambia el idioma de la interfaz y del panel de rendimiento.','Sin efecto directo')
        resolution = @('Resolución de pantalla','Define cuántos píxeles tiene la imagen final.','Alto')
        frame_rate = @('Límite de FPS base','Fija el objetivo de fotogramas por segundo antes de la generación.','Límite directo')
        upscaler = @('Método de reescalado','Reconstruye la imagen final a partir del renderizado interno.','Variable según la GPU')
        upscaler_mode = @('Calidad del reescalado','Determina la resolución interna que usa el reescalado.','Alto')
        upscaler_sharpening = @('Nitidez de la imagen','Realza los bordes después del reescalado.','Bajo')
        hud_placement = @('Posición del radar','Alinea el radar en pantallas ultrapanorámicas.','Sin efecto directo')
        hud_scale = @('Tamaño del radar','Cambia el tamaño del radar en pantalla.','Sin efecto directo')
        exposure = @('Exposición','Aclara u oscurece la imagen final.','Bajo')
        frame_generation = @('Generación de fotogramas','Intercala imágenes calculadas entre fotogramas reales.','Afecta a los FPS mostrados')
        frame_generator = @('Motor de generación','Elige la tecnología que calcula las imágenes intermedias.','Variable según la GPU')
        reflex = @('Latencia de NVIDIA','Controla cuándo empieza a trabajar el procesador en cada fotograma.','Variable')
        antilag2 = @('Latencia de AMD','Coordina el trabajo del procesador y de la tarjeta gráfica.','Variable')
        texture_detail = @('Detalle de texturas','Define la resolución de las texturas que se cargan en memoria.','Depende de la memoria gráfica')
        nvapi_cvv = @('Memoria gráfica accesible por la CPU','Permite el acceso del procesador a memoria de tarjetas NVIDIA compatibles.','Variable')
        first_person = @('Cámara en primera persona','Cambia la perspectiva de la cámara.','Variable según la escena')
        scaling_mode = @('Escala de renderizado','Define la proporción entre resolución interna y final.','Alto')
        taa = @('Suavizado de bordes temporal','Combina información de varios fotogramas para suavizar los bordes.','Variable')
        motion_blur = @('Desenfoque de movimiento','Simula el desenfoque de objetos en movimiento.','Bajo a medio')
        motion_blur_limit = @('Longitud del desenfoque','Limita la longitud de las estelas de movimiento.','Bajo')
        motion_blur_scale = @('Intensidad del desenfoque','Regula la fuerza del efecto de movimiento.','Bajo')
        gamma = @('Brillo de los tonos medios','Ajusta los tonos intermedios sin cambiar la resolución.','Bajo')
        sync_interval = @('Sincronización de pantalla','Define cuántos refrescos de pantalla dura un fotograma.','Puede limitar los FPS')
        pipeline_cache_dir = @('Carpeta de caché gráfica','Ubicación de los datos gráficos compilados.','Afecta sobre todo a la carga')
        keep_graphics_pipelines = @('Conservar datos gráficos en RAM','Mantiene en memoria los datos gráficos ya preparados.','Depende de la RAM disponible')
    }
    function Add-SettingRow($panel, $path, $key, $value, $description, $choices, $envKey, $kind) {
        $id = $key -replace '^LARP_', ''
        $id = $id.ToLowerInvariant()
        if ($id -eq 'upscaler_scale') { $id='upscaler_mode' }
        if ($id -eq 'sharpening') { $id='upscaler_sharpening' }
        $impact = 'Sin verificar'
        $summary = 'Parámetro interno del motor. Su efecto depende de la versión instalada.'
        if ($details.ContainsKey($id)) {
            $display, $summary, $impact = $details[$id]
        } elseif ($labels.ContainsKey($id)) {
            $display = $labels[$id]
            $summary = 'Opción experimental. El motor puede ignorar este valor.'
            if ($id -like 'texture_distance_*') { $summary='Regula hasta qué distancia se conserva el detalle de las texturas.' }
            elseif ($id -like '*_quality') { $summary='Controla el nivel de detalle de este efecto visual.' }
            elseif ($id -like '*_texture_limit') { $summary='Limita la calidad máxima de estas texturas en memoria gráfica.' }
            elseif ($id -like '*shadow*') { $summary='Modifica cómo se calculan y dibujan estas sombras.' }
        } else {
            $display = [Globalization.CultureInfo]::CurrentCulture.TextInfo.ToTitleCase($id.Replace('_',' '))
        }
        if ($kind -eq 'control') {
            $impact='Sin efecto directo'
            $summary = switch -Regex ($id) {
                'sensitivity' { 'Regula la respuesta al movimiento del ratón.'; break }
                'profile' { 'Conjunto de asignaciones de teclado y ratón.'; break }
                'invert' { 'Invierte el sentido de este movimiento.'; break }
                'walk_scale|stick_drag_range|flight_mouse|lmb_melee|keyboard_driving|vehicle_auto_center' { 'Preferencia de movimiento y respuesta de los controles.'; break }
                default { 'Asignación de teclado o ratón para esta acción.' }
            }
        }
        $override = if ($envKey) { $envValues[$envKey] }
        if ($override) { $summary += "`nValor prioritario en user.env · $override" }
        $description = "$key`n$description"
        if ($choices -and $choices.Count -gt 0) {
            $editor = [Windows.Controls.ComboBox]::new()
            foreach ($choice in $choices) { $null = $editor.Items.Add([string]$choice) }
            if (-not $editor.Items.Contains($value)) { $null = $editor.Items.Add($value) }
            $editor.SelectedItem = $value
        } else { $editor = [Windows.Controls.TextBox]::new(); $editor.Text = $value }
        if($envKey -and $override -and $editor -is [Windows.Controls.ComboBox] -and $editor.Items.Contains($override)) {$editor.SelectedItem=$override;$value=$override}
        $item = [pscustomobject]@{
            Path=$path; Key=$key; Original=$value; Editor=$editor
            Display=$display; Summary=$summary; Metric="Impacto en FPS · $impact"; Help=$description
            Search="$key $summary $impact $description $envKey $display"; EnvKey=$envKey; Kind=$kind
        }
        $null = $script:settingsRows.Add($item)
        $null = $sectionRows[$panel.Tag].Add($item)
    }
    $envValues = @{}
    if ([IO.File]::Exists($overrides)) {
        foreach ($line in [IO.File]::ReadAllLines($overrides)) {
            if ($line -match '^\s*(\w+)\s*=\s*(.*?)\s*$') { $envValues[$Matches[1]] = $Matches[2].Trim('"').Trim("'") }
        }
    }
    foreach ($file in $settingsFiles) {
        $fileSnapshots[$file.FullName] = [IO.File]::ReadAllText($file.FullName)
        $section = 'picture'; $comments = @()
        foreach ($line in [IO.File]::ReadAllLines($file.FullName)) {
            if ($line -match '^\[(.+)\]') { $section = $Matches[1]; $comments = @(); continue }
            if ($line -match '^\s*;\s?(.*)') { $comments += $Matches[1]; continue }
            if ($line -notmatch '^\s*([a-zA-Z0-9_]+)\s*=\s*(.*?)\s*$') { continue }
            $key = $Matches[1]; $value = $Matches[2]; $description = $comments -join "`n"; $choices = @(); $envKey = ''
            if ($description -match 'Values: (.*?)(?:\. Takes|\r?\n|$)') {
                $spec = $Matches[1].TrimEnd('.') -replace 'default \(off\)', 'default'
                if ($spec -notmatch 'folder|0 to 30') { $choices = @($spec -split ', ' | ForEach-Object { $_.Trim() }) }
                elseif ($spec -match '0 to 30') { $choices = @('default') + @(0..30 | ForEach-Object { [string]$_ }) }
            }
            if ($description -match '(LARP_[A-Z0-9_]+) wins') { $envKey = $Matches[1] }
            if ($key -eq 'frame_generator') { $choices = @('default','dlss','fsr','xess','mvfg','ditto'); $envKey = 'LARP_FRAME_GENERATOR' }
            if (-not $envKey -and $envValues['LARP_' + $key.ToUpperInvariant()]) { $envKey = 'LARP_' + $key.ToUpperInvariant() }
            $category = switch ($section) { 'picture' { 'Imagen' }; 'untested' { 'Calidad (experimental)' }; default { 'Motor' } }
            Add-SettingRow $panels[$category] $file.FullName $key $value $description $choices $envKey 'game'
            $comments = @()
        }
    }
    $controlsPath = Join-Path $launcherDir 'controls.ini'
    $controlValues = [ordered]@{}
    foreach ($file in @((Join-Path $launcherDir 'controls.example.ini'),$controlsPath)) {
        if (Test-Path $file) { foreach ($line in [IO.File]::ReadAllLines($file)) { if ($line -match '^\s*([a-z_]+)\s*=\s*([^;#]+)') { $controlValues[$Matches[1]] = $Matches[2].Trim() } } }
    }
    foreach ($entry in @{invert_y='0';wheel_invert='0';walk_scale='0.4';ads_sensitivity='1.0';stick_drag_range='400';flight_mouse='0';lmb_melee='0'}.GetEnumerator()) { if (-not $controlValues.Contains($entry.Key)) { $controlValues[$entry.Key] = $entry.Value } }
    $fileSnapshots[$controlsPath] = if (Test-Path $controlsPath) { [IO.File]::ReadAllText($controlsPath) } else { '' }
    foreach ($key in $controlValues.Keys) {
        $choices = switch ($key) { 'profile' { @('classic','modern','custom') }; { $_ -in 'invert_y','wheel_invert','keyboard_driving','flight_mouse','lmb_melee' } { @('0','1') }; 'vehicle_auto_center' { @('auto','0','1') }; default { @() } }
        Add-SettingRow $panels['Controles'] $controlsPath $key $controlValues[$key] 'Teclas: W, SPACE, SHIFT, CTRL, MOUSE1… Alternativas separadas por comas. none desactiva una asignación. Los números ajustan la sensibilidad.' $choices '' 'control'
    }
    $fileSnapshots[$overrides] = if (Test-Path $overrides) { [IO.File]::ReadAllText($overrides) } else { '' }
    # One row per setting. Keep alternate names searchable on the existing row.
    $represented = @{ LARP_FSR_FG_VERSION = $true }
    $controlNames = @{
        sensitivity='LARP_MOUSE_SENS'
        invert_y='LARP_MOUSE_INVERT_Y'
        ads_sensitivity='LARP_ADS_SENS'
    }
    foreach ($setting in $script:settingsRows) {
        $aliasName = $setting.EnvKey
        if ($setting.Kind -eq 'control' -and $controlNames.ContainsKey($setting.Key)) {
            $aliasName = $controlNames[$setting.Key]
        }
        if (-not $aliasName) { $aliasName = 'LARP_' + $setting.Key.ToUpperInvariant() }
        $represented[$aliasName] = $true
        $setting.Search += " $aliasName"
    }
    $variables = [ordered]@{}
    foreach ($line in ($fileSnapshots[$overrides] -split '\r?\n')) {
        if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
            $variables[$Matches[1]] = $Matches[2]
        }
    }
    $catalog = Join-Path $launcherDir 'launcher-variables.txt'
    if (Test-Path $catalog) {
        foreach ($variable in Get-Content $catalog) {
            $variable=$variable.Trim().Trim('"')
            if ($variable -match '^LARP_[A-Z0-9_]+$' -and -not $variables.Contains($variable)) { $variables[$variable] = '' }
        }
    }
    foreach ($variable in $variables.Keys) {
        if ($represented.ContainsKey($variable)) { continue }
        Add-SettingRow $panels['Variables'] $overrides $variable $variables[$variable] 'Variable avanzada de user.env.' @() '' 'env'
    }
    $rawIntro = New-Object Windows.Controls.TextBlock; $rawIntro.Text = 'Edición completa para opciones adicionales. Conserva la sintaxis de cada archivo. No mezcles cambios del mismo archivo aquí y en las otras pestañas en una misma operación.'; $rawIntro.TextWrapping = 'Wrap'; $rawIntro.Foreground = '#B5BED4'; $rawIntro.Margin = '0,0,0,12'; $panels['Archivos'].Children.Add($rawIntro) | Out-Null
    foreach ($relative in 'user.env','user.ps1','options.ini') {
        $path = Join-Path $launcherDir $relative
        $original = if (Test-Path $path) { [IO.File]::ReadAllText($path) } else { '' }
        $fileSnapshots[$path] = $original
        $label = New-Object Windows.Controls.TextBlock; $label.Text = $relative; $label.Foreground = '#FFFFFF'; $label.Margin = '0,12,0,8'; $panels['Archivos'].Children.Add($label) | Out-Null
        $editor = [Windows.Controls.TextBox]::new(); $editor.Text = $original; $editor.AcceptsReturn = $true; $editor.AcceptsTab = $true; $editor.FontFamily = 'Consolas'; $editor.FontSize = 12; $editor.Height = 260; $editor.VerticalScrollBarVisibility = 'Auto'; $editor.HorizontalScrollBarVisibility = 'Auto'; $panels['Archivos'].Children.Add($editor) | Out-Null
        $null = $rawEditors.Add([pscustomobject]@{Path=$path;Original=$original;Editor=$editor})
    }
    foreach ($name in $sectionRows.Keys) { $panels[$name].ItemsSource = $sectionRows[$name] }
    $settingsWindow.FindName('Search').Add_TextChanged({
        $query = $this.Text.Trim()
        foreach ($name in $script:sectionRows.Keys) {
            $items = $script:sectionRows[$name]
            if ($query) {
                $items = @($items.Where({ $_.Search.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0 }))
            }
            $script:panels[$name].ItemsSource = $items
        }
    })
    $settingsWindow.FindName('Apply').Add_Click({
        try {
            if (Get-Process larp -ErrorAction SilentlyContinue) { throw 'Cierra el juego antes de guardar: su menú puede sobrescribir los archivos mientras está abierto.' }
            $changes = @(); $rawChanges = @($script:rawEditors | Where-Object { $_.Editor.Text -ne $_.Original })
            foreach ($row in $script:settingsRows) {
                $value = if ($row.Editor -is [Windows.Controls.ComboBox]) { [string]$row.Editor.SelectedItem } else { $row.Editor.Text.Trim() }
                if ($value -eq $row.Original) { continue }
                if ($value -match '[\r\n;#]') { throw "Valor no válido en $($row.Key)." }
                if ($row.Kind -eq 'control' -and $row.Key -in 'sensitivity','ads_sensitivity','walk_scale','stick_drag_range') {
                    $number = 0.0
                    if (-not [double]::TryParse($value,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::InvariantCulture,[ref]$number) -or $number -le 0) { throw "Introduce un número positivo en $($row.Key), usando punto decimal." }
                }
                $changes += [pscustomobject]@{ Row=$row; Value=$value }
            }
            $affected = @($changes | ForEach-Object { $_.Row.Path }) + @($rawChanges | ForEach-Object { $_.Path })
            if (@($changes | Where-Object { $_.Row.EnvKey }).Count) { $affected += $overrides }
            foreach ($raw in $rawChanges) {
                if (@($changes | Where-Object { $_.Row.Path -eq $raw.Path -or ($_.Row.EnvKey -and $raw.Path -eq $overrides) }).Count) { throw 'Guarda por separado los cambios de Archivos y los de las otras pestañas que afectan al mismo archivo.' }
                if ($raw.Path -like '*.ps1') {
                    $tokens = $null; $parseErrors = $null; $null = [Management.Automation.Language.Parser]::ParseInput($raw.Editor.Text,[ref]$tokens,[ref]$parseErrors)
                    if ($parseErrors.Count) { throw ('Error de sintaxis en user.ps1: ' + $parseErrors[0].Message) }
                } else {
                    foreach ($line in ($raw.Editor.Text -split '\r?\n')) { if ($line.Trim() -and $line -notmatch '^\s*[#;]' -and $line -notmatch '^\s*[A-Za-z_][A-Za-z0-9_]*\s*=') { throw "Línea no válida en $([IO.Path]::GetFileName($raw.Path)): $line" } }
                }
            }
            foreach ($change in $changes) {
                if ($change.Row.EnvKey -and @($changes | Where-Object { $_.Row.Kind -eq 'env' -and $_.Row.Key -eq $change.Row.EnvKey }).Count) { throw "Has cambiado $($change.Row.Key) y su variable $($change.Row.EnvKey). Guarda solo una de las dos para evitar contradicciones." }
            }
            foreach ($path in @($affected | Select-Object -Unique)) {
                $current = if (Test-Path $path) { [IO.File]::ReadAllText($path) } else { '' }
                if ($current -ne $script:fileSnapshots[$path]) { throw 'Un archivo ha cambiado desde que abriste los ajustes. Cierra y vuelve a abrir esta ventana para recargarlo.' }
            }
            foreach ($change in $changes) {
                Write-Setting $change.Row.Path $change.Row.Key $change.Value
                if ($change.Row.EnvKey) {
                    if ($change.Row.Key -eq 'frame_rate') { Write-Setting $overrides $change.Row.EnvKey $(if ($change.Value -eq 'default') { '60' } else { $change.Value }) }
                    elseif (Read-Setting $overrides $change.Row.EnvKey '') { Write-Setting $overrides $change.Row.EnvKey '' }
                }
            }
            foreach ($raw in $rawChanges) {
                Backup-Setting $raw.Path
                [IO.File]::WriteAllText($raw.Path,$raw.Editor.Text,$utf8)
            }
            foreach ($change in $changes) { $change.Row.Original=$change.Value }
foreach ($raw in $rawChanges) { $raw.Original=$raw.Editor.Text }
foreach ($path in @($affected | Select-Object -Unique)) { $script:fileSnapshots[$path]=[IO.File]::ReadAllText($path) }
$script:syncingEditors=$true
try {
 foreach ($entry in $script:settingsRows) {
  if ($entry.Path -notin $affected) {continue}
  $currentValue=Read-Setting $entry.Path $entry.Key ''
  $entry.Original=$currentValue
  if($entry.Editor -is [Windows.Controls.ComboBox]){
   if(-not $entry.Editor.Items.Contains($currentValue)){$null=$entry.Editor.Items.Add($currentValue)}
   $entry.Editor.SelectedItem=$currentValue
  }else{$entry.Editor.Text=$currentValue}
 }
 foreach($raw in $script:rawEditors){if($raw.Path -in $affected){$raw.Original=[IO.File]::ReadAllText($raw.Path);$raw.Editor.Text=$raw.Original}}
}finally{$script:syncingEditors=$false}
$script:settingsNotice.Text='Guardado automáticamente · Se aplicará al próximo inicio.'
Refresh-QuickSettings
        } catch { $script:settingsNotice.Text = $_.Exception.Message }
    })
    if ($script:settingsAutoTimer) { $script:settingsAutoTimer.Stop() }
    $script:settingsAutoTimer=New-Object Windows.Threading.DispatcherTimer
    $script:settingsAutoTimer.Interval=[TimeSpan]::FromMilliseconds(800)
    $script:settingsAutoTimer.Add_Tick({
        $script:settingsAutoTimer.Stop()
        if (Get-Process larp -ErrorAction SilentlyContinue) {
            $script:settingsNotice.Text='Cambios pendientes: se guardarán cuando cierres el juego.'
            $script:settingsAutoTimer.Interval=[TimeSpan]::FromSeconds(2);$script:settingsAutoTimer.Start();return
        }
        $script:settingsWindow.FindName('Apply').RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Button]::ClickEvent)))
    })
    $queueSave={ if($script:syncingEditors){return}
        $script:settingsNotice.Text='Guardando…'
        $script:settingsAutoTimer.Stop();$script:settingsAutoTimer.Interval=[TimeSpan]::FromMilliseconds(800);$script:settingsAutoTimer.Start()
    }
    foreach ($row in $script:settingsRows) {
        if ($row.Editor -is [Windows.Controls.ComboBox]) { $row.Editor.Add_SelectionChanged($queueSave) }
        else {$row.Editor.Add_TextChanged($queueSave)}
    }
    foreach ($raw in $script:rawEditors) {$raw.Editor.Add_TextChanged($queueSave)}
    if ($uiPageHost) {
    $body=$settingsWindow.Content
    $settingsWindow.Content=$null
    $script:settingsBody=$body
    $uiPageHost.Content=$body
} else { $null = $settingsWindow.ShowDialog() }
    if (Get-Command Refresh-QuickSettings -ErrorAction SilentlyContinue) { Refresh-QuickSettings }
    $uiBudget.Text = Read-Setting $options 'stream_budget' 'default'
    $uiFsr.Text = Read-Setting $overrides 'LARP_FSR_FG_VERSION' (Read-Setting $options 'fsr_fg_version' 'default')
}
