-- bloque_indicadores.vhd
-- Agrupa display_led, lcd_texto y lcd_i2c (bloque de indicadores).
-- Recibe el estado del sistema y maneja los displays de 7 segmentos, los LEDs y la
-- pantalla LCD por I2C. Hacia afuera solo muestra entradas y salidas importantes.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity bloque_indicadores is
  generic (
    CICLOS_BIT : positive := I2C_CICLOS_BIT;
    CICLOS_MS  : positive := CLK_HZ / 1000;
    DIR_I2C    : std_logic_vector(6 downto 0) := LCD_DIR_I2C
  );
  port (
    clk           : in    std_logic;
    rst           : in    std_logic;
    modo          : in    t_modo;            -- de sync_reset (SW9:SW8)
    nota          : in    t_nota;            -- de selector_nota
    note_on       : in    std_logic;         -- de selector_nota
    sw2           : in    std_logic;         -- tremolo
    sw3           : in    std_logic;         -- metronomo
    led_metro     : in    std_logic;         -- de metronomo
    param         : in    t_param;           -- de config_regs
    att           : in    t_att;
    dec           : in    t_dec;
    sus           : in    t_sus;
    rel           : in    t_rel;
    onda          : in    std_logic;
    vol           : in    t_vol;
    tempo         : in    t_tempo;
    grabando      : in    std_logic;         -- de fsm_control
    reproduciendo : in    std_logic;         -- de fsm_control
    n_eventos     : in    t_neventos;        -- de secuenciador
    evento_actual : in    t_dir;             -- de secuenciador
    hex0          : out   t_seg7;
    hex1          : out   t_seg7;
    hex2          : out   t_seg7;
    hex3          : out   t_seg7;
    hex4          : out   t_seg7;
    hex5          : out   t_seg7;
    ledr          : out   std_logic_vector(9 downto 0);
    lcd_scl       : out   std_logic;
    lcd_sda       : inout std_logic;
    lcd_ack_err   : out   std_logic          -- opcional: 1 si la LCD no responde
  );
end entity bloque_indicadores;

architecture rtl of bloque_indicadores is
  signal texto : t_texto;
begin

  u_display : entity work.display_led
    port map (modo => modo, nota => nota, note_on => note_on, sw2 => sw2, sw3 => sw3,
              led_metro => led_metro, param => param, att => att, dec => dec, sus => sus,
              rel => rel, onda => onda, vol => vol, tempo => tempo,
              grabando => grabando, reproduciendo => reproduciendo,
              n_eventos => n_eventos, evento_actual => evento_actual,
              hex0 => hex0, hex1 => hex1, hex2 => hex2, hex3 => hex3,
              hex4 => hex4, hex5 => hex5, ledr => ledr);

  u_texto : entity work.lcd_texto
    port map (modo => modo, nota => nota, sw3 => sw3, param => param, att => att,
              dec => dec, sus => sus, rel => rel, onda => onda, vol => vol,
              tempo => tempo, grabando => grabando, reproduciendo => reproduciendo,
              n_eventos => n_eventos, evento_actual => evento_actual, texto => texto);

  u_lcd : entity work.lcd_i2c
    generic map (CICLOS_BIT => CICLOS_BIT, CICLOS_MS => CICLOS_MS, DIR_I2C => DIR_I2C)
    port map (clk => clk, rst => rst, texto => texto, lcd_scl => lcd_scl,
              lcd_sda => lcd_sda, ack_err => lcd_ack_err);

end architecture rtl;
