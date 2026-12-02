-- bloque_tiempo.vhd
-- Agrupa base_tiempo, metronomo y secuenciador (bloque de tiempo y secuencia).
-- Hacia afuera solo muestra las entradas y salidas importantes, igual que
-- cadena_audio: el top instancia un solo bloque en vez de tres modulos.
--
-- Los generics se pasan a los modulos internos para poder simular con valores
-- reducidos; con los valores por defecto el bloque trabaja con los tiempos reales.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity bloque_tiempo is
  generic (
    CICLOS_TICK  : positive := CICLOS_10MS;                    -- ciclos de tick10ms
    ESCALA_TEMPO : positive := 1;                              -- divisor de los tempos
    CICLOS_CLICK : positive := CLICK_TICKS * CICLOS_10MS       -- duracion del pitido
  );
  port (
    clk           : in  std_logic;
    rst           : in  std_logic;
    -- metronomo
    sw3           : in  std_logic;          -- metronomo encendido (de sync_reset)
    tempo         : in  t_tempo;            -- de config_regs
    click         : out t_muestra_s;        -- pitido hacia cadena_audio (0 = no suena)
    led_metro     : out std_logic;          -- hacia display_led (LEDR1)
    -- secuenciador
    grabando      : in  std_logic;          -- de fsm_control
    reproduciendo : in  std_logic;          -- de fsm_control
    nota_tec      : in  t_nota;             -- de decod_teclado
    note_on_tec   : in  std_logic;          -- de decod_teclado
    nota_seq      : out t_nota;             -- hacia selector_nota
    note_on_seq   : out std_logic;          -- hacia selector_nota
    fin_seq       : out std_logic;          -- hacia fsm_control
    mem_llena     : out std_logic;          -- hacia fsm_control
    n_eventos     : out t_neventos;         -- hacia fsm_control, display_led, lcd_texto
    evento_actual : out t_dir;              -- hacia display_led, lcd_texto
    -- base de tiempo
    tick10ms      : out std_logic           -- pulso cada 10 ms (para otros modulos o pruebas)
  );
end entity bloque_tiempo;

architecture rtl of bloque_tiempo is
  signal tick : std_logic;
begin

  u_base : entity work.base_tiempo
    generic map (CICLOS => CICLOS_TICK)
    port map (clk => clk, rst => rst, tick10ms => tick);

  u_metro : entity work.metronomo
    generic map (ESCALA => ESCALA_TEMPO, CICLOS_CLICK => CICLOS_CLICK)
    port map (clk => clk, rst => rst, sw3 => sw3, tempo => tempo,
              click => click, led_metro => led_metro);

  u_seq : entity work.secuenciador
    port map (clk => clk, rst => rst, tick10ms => tick,
              grabando => grabando, reproduciendo => reproduciendo,
              nota_tec => nota_tec, note_on_tec => note_on_tec,
              nota_seq => nota_seq, note_on_seq => note_on_seq,
              fin_seq => fin_seq, mem_llena => mem_llena,
              n_eventos => n_eventos, evento_actual => evento_actual);

  tick10ms <= tick;

end architecture rtl;
