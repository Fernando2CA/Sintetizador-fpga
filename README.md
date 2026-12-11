# Sintetizador musical digital en FPGA

Proyecto final de Diseño Digital VLSI. Sintetizador musical escrito en VHDL para la tarjeta DE10-Lite (MAX 10 10M50DAF484C7G). Convierte las teclas de un teclado matricial de 4×4 en notas de dos octavas (C3 a B4), las genera con un DDS de 32 bits y las entrega como una señal PWM que, después de un filtro RC y de un amplificador, se escucha en una bocina.

## Integrantes

- Belmont Dorantes Rodrigo
- Carrillo Alemán Luis Fernando
- Castillo Matsuo Victor Sungwoo

## Qué hace

- Dos octavas con forma de onda cuadrada o triangular.
- Envolvente ADSR configurable (Attack de 24 opciones, Decay, Sustain y Release de 4 opciones cada uno).
- Control digital de volumen (5 niveles) y efecto de trémolo (SW2).
- Metrónomo con cuatro tempos: 60, 90, 120 y 150 BPM (SW3).
- Grabación y reproducción de hasta 64 eventos de nota y silencio.
- Cuatro modos de operación con SW9:SW8: interpretación (00), grabación (01), reproducción (10) y configuración (11).
- Indicadores en seis displays de siete segmentos, diez LEDs y una pantalla LCD de 16×2 por I²C.

## Arquitectura

El módulo superior `top` conecta `sync_reset` y cuatro bloques:

| Bloque | Módulos |
| --- | --- |
| `bloque_control` | `keypad`, `decod_teclado`, `config_regs`, `fsm_control`, `selector_nota` |
| `bloque_tiempo` | `base_tiempo`, `metronomo`, `secuenciador` |
| `cadena_audio` | `dds_nota`, `gen_onda`, `adsr`, `volumen`, `tremolo`, `mezclador`, `pwm` |
| `bloque_indicadores` | `display_led`, `lcd_texto`, `lcd_i2c` |

Las constantes y los tipos comunes están en `src/synth_pkg.vhd`, y los auxiliares del bloque de indicadores en `src/indic_pkg.vhd`. Todo el diseño trabaja con el reloj de 50 MHz y con reset activo en alto, que genera y sincroniza el módulo `sync_reset`.

Hay máquinas de estados en `fsm_control`, `secuenciador` y `lcd_i2c` (tres capas). El antirrebote del teclado y la envolvente ADSR se resuelven con contadores y no son máquinas de estados.

## Estructura del repositorio

| Carpeta | Contenido |
| --- | --- |
| `src/` | Código VHDL, un archivo por módulo |
| `tb/` | Testbenches de los módulos |
| `quartus/` | Proyecto de Quartus (`sintetizador.qpf`, `top.qsf` y la restricción de reloj `top.sdc`) |
| `docs/` | Diagramas, descripción de módulos, manual de usuario y capturas de simulación |

## Cómo sintetizar y programar

1. Abrir `quartus/sintetizador.qpf` en Quartus Prime Lite y compilar (Processing → Start Compilation).
2. Conectar la DE10-Lite por USB y abrir Tools → Programmer.
3. Elegir USB-Blaster en Hardware Setup, cargar `quartus/output_files/top.sof` y presionar Start.

La carpeta `output_files` no se sube al repositorio, por lo que el archivo `.sof` se genera al compilar. El proyecto usa la configuración Single Uncompressed Image with Memory Initialization, necesaria para la memoria del secuenciador.

## Conexiones en la cabecera GPIO

Las señales de la cabecera trabajan a 3.3 V.

| Pin | GPIO | Pin FPGA | Señal | Conexión |
| --- | --- | --- | --- | --- |
| 1 | GPIO_0 | V10 | `kp_row[0]` | Fila 1 del teclado |
| 2 | GPIO_1 | W10 | `kp_col[0]` | Columna 1 |
| 3 | GPIO_2 | V9 | `kp_row[1]` | Fila 2 |
| 4 | GPIO_3 | W9 | `kp_col[1]` | Columna 2 |
| 5 | GPIO_4 | V8 | `kp_row[2]` | Fila 3 |
| 6 | GPIO_5 | W8 | `kp_col[2]` | Columna 3 |
| 7 | GPIO_6 | V7 | `kp_row[3]` | Fila 4 |
| 8 | GPIO_7 | W7 | `kp_col[3]` | Columna 4 |
| 9 | GPIO_8 | W6 | `lcd_scl` | Reloj de la LCD |
| 10 | GPIO_9 | V5 | `lcd_sda` | Datos de la LCD |
| 11 | 5 V | – | – | Alimentación del PAM8403, de la LCD y del lado de 5 V del convertidor de nivel |
| 12 | GND | – | – | Tierra común |
| 13 | GPIO_10 | W5 | `pwm_out` | Audio PWM (filtro RC de 3.3 kΩ y 10 nF) |
| 29 | 3.3 V | – | – | Alimentación del lado de 3.3 V del convertidor de nivel |
| 30 | GND | – | – | Tierra del lado de 3.3 V del convertidor de nivel |

Cada columna del teclado lleva una resistencia de 10 kΩ a GND (pull-down), porque el diseño detecta una tecla cuando la columna lee un 1. La dirección I²C de la LCD es la constante `LCD_DIR_I2C` de `synth_pkg.vhd` (0x27 por defecto; algunos módulos usan 0x3F).

La LCD trabaja a 5 V, por lo que las líneas SCL y SDA pasan por un convertidor de nivel bidireccional de 3.3 V a 5 V (con 3.3 V en el pin 29 y 5 V en el pin 11). Sin el convertidor la pantalla también funciona, pero se ve muy tenue.

## Documentación

Todo está en la carpeta `docs/`:

- `Manual_usuario.pdf`: conexiones, puesta en marcha, controles y modos de operación.
- `descripcion_modulos.pdf`: descripción de cada módulo.
- `diagrama_general.png`: diagrama de bloques del sistema completo.
- `diagrama_bloque_control.png`, `diagrama_bloque_tiempo.png`, `diagrama_bloque_audio.png` y `diagrama_bloque_indicadores.png`: diagramas de cada bloque.
- `fsm_control.png`, `fsm_secuenciador.png`, `fsm_lcd_control.png`, `fsm_lcd_byte.png` y `fsm_i2c.png`: diagramas de las máquinas de estados.
- `flujo_antirrebote.png` y `flujo_adsr.png`: diagramas de funcionamiento del antirrebote y de la envolvente.
- `sim_*.png`: capturas de las simulaciones de cada módulo.

## Estado del diseño

- La compilación en Quartus termina sin errores.
- La restricción de reloj de 50 MHz (`quartus/top.sdc`) se cumple: el análisis de tiempos no muestra violaciones.
- Cada módulo tiene su testbench en `tb/`, y las capturas de las simulaciones están en `docs/`.
- El sintetizador se armó y se probó en la tarjeta DE10-Lite, y los cuatro modos de operación funcionan.
