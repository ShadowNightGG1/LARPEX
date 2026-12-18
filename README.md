# LARPEX

**Larp para Windows con perfiles de Xbox Series S y Series X.** El lanzador reúne los ajustes gráficos, la precarga de shaders y las copias de seguridad de las partidas. Permite combinar el reescalado de **AMD FSR** con la generación de fotogramas de **Intel XeSS**.

## Controles predeterminados

El perfil **Classic PC** se activa de forma predeterminada. Haz clic dentro de la ventana para capturar el ratón. Puedes cambiar las teclas en **F10 → Controles**.

| Tecla | A pie | En vehículo |
|:---|:---|:---|
| `W` / `S` | Avanzar / retroceder | Acelerar / frenar o dar marcha atrás |
| `A` / `D` | Moverse a izquierda o derecha | Girar |
| `Espacio` | Saltar o trepar | Freno de mano |
| `E` o `F` | Interactuar o entrar en un vehículo | Salir del vehículo |
| `G` | Caminar despacio | Claxon |
| `Q` | Cubrirse | Radio o menú del vehículo |
| `C` | Mirar atrás | Mirar atrás |

| Otros controles | Tecla o botón |
|:---|:---|
| Correr / agacharse | `Shift` / `Ctrl` |
| Mover la cámara | Mover el ratón |
| Apuntar / disparar | Clic derecho / clic izquierdo |
| Rueda de armas / ataque cuerpo a cuerpo | `Tab` / `B` |
| Luces del vehículo | `H` |
| Confirmar / volver | `Enter` / `Retroceso` |
| Menú / pausa | `Esc` / `P` |
| Cambiar el tamaño del panel de rendimiento u ocultarlo | `F9` |
| Abrir los ajustes y liberar el ratón | `F10` |
| Alternar entre ventana y pantalla completa sin bordes | `Alt` + `Enter` |

## Prueba de rendimiento

**Radeon RX 6600 de 8 GB · Ryzen 5 5600X · 16 GB de RAM · SSD · Windows 11**

Prueba del 18 de diciembre de 2026 con el perfil **Series S**, salida a **1920 × 1080** sin bordes, FSR 4.1.2 en modo Equilibrado y límite de 60 FPS.

| Escenario | FPS renderizados | FPS mostrados con XeSS | Medición |
|:---|---:|---:|:---|
| Inicio y carga ligera sin FG | 59,87 | — | Media de 19 muestras |
| Escena 3D sin FG | 28,95 | — | Media de 4 muestras en 20 s |
| Escena 3D con XeSS FG 2× | 23,3 | **46,5** | Lectura puntual del contador |

En la escena 3D sin generación de fotogramas, las muestras oscilaron entre **27,6 y 30,2 FPS**. La lectura con XeSS procede de otra sesión. Los 46,5 FPS incluyen los fotogramas intermedios que genera XeSS.
