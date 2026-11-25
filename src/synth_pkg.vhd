-- synth_pkg.vhd
-- Paquete comun del sintetizador: constantes, anchos y tipos que usan todos los modulos.
-- Reloj de la tarjeta: 50 MHz (DE10-Lite).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package synth_pkg is

  ---------------------------------------------------------------------------
  -- Reloj y tiempos base
  ---------------------------------------------------------------------------
  constant CLK_HZ       : natural := 50_000_000;
  constant CICLOS_10MS  : natural := 500_000;      -- tick10ms (base_tiempo)

  ---------------------------------------------------------------------------
  -- Anchos de las senales entre modulos
  ---------------------------------------------------------------------------
  constant W_NOTA    : natural := 5;   -- indice de nota 0..23
  constant W_MODO    : natural := 2;   -- SW9:SW8
  constant W_ATT     : natural := 5;   -- Attack 0..23
  constant W_DEC     : natural := 2;   -- Decay 0..3
  constant W_SUS     : natural := 2;   -- Sustain 0..3
  constant W_REL     : natural := 2;   -- Release 0..3
  constant W_VOL     : natural := 3;   -- Volumen 0..4
  constant W_TEMPO   : natural := 2;   -- Tempo 0..3 (opcion 1..4)
  constant W_MUESTRA : natural := 8;   -- audio de 8 bits
  constant W_FASE    : natural := 32;  -- acumulador del DDS
  constant W_EVENTO  : natural := 16;  -- palabra de la memoria de eventos
  constant W_DIR     : natural := 6;   -- direccion 0..63
  constant W_NEVENTOS: natural := 7;   -- contador de eventos 0..64

  subtype t_nota     is std_logic_vector(W_NOTA-1 downto 0);
  subtype t_modo     is std_logic_vector(W_MODO-1 downto 0);
  subtype t_att      is std_logic_vector(W_ATT-1 downto 0);
  subtype t_dec      is std_logic_vector(W_DEC-1 downto 0);
  subtype t_sus      is std_logic_vector(W_SUS-1 downto 0);
  subtype t_rel      is std_logic_vector(W_REL-1 downto 0);
  subtype t_vol      is std_logic_vector(W_VOL-1 downto 0);
  subtype t_tempo    is std_logic_vector(W_TEMPO-1 downto 0);
  subtype t_fase     is std_logic_vector(W_FASE-1 downto 0);
  subtype t_evento   is std_logic_vector(W_EVENTO-1 downto 0);
  subtype t_muestra_u is unsigned(W_MUESTRA-1 downto 0);  -- sin signo (0..255)
  subtype t_muestra_s is signed(W_MUESTRA-1 downto 0);    -- con signo (muestra - 128)

  ---------------------------------------------------------------------------
  -- Modos de operacion (SW9:SW8)
  ---------------------------------------------------------------------------
  constant MODO_INTERP : t_modo := "00";
  constant MODO_GRAB   : t_modo := "01";
  constant MODO_REPRO  : t_modo := "10";
  constant MODO_CONFIG : t_modo := "11";

  -- Fuente de la nota (fsm_control -> selector_nota)
  constant FUENTE_TECLADO : std_logic := '0';
  constant FUENTE_SEQ     : std_logic := '1';

  ---------------------------------------------------------------------------
  -- Valores iniciales de los parametros (config_regs)
  ---------------------------------------------------------------------------
  constant ATT_INICIAL   : natural := 11;  -- 100 ms
  constant DEC_INICIAL   : natural := 1;   -- 150 ms
  constant SUS_INICIAL   : natural := 2;   -- 75 %
  constant REL_INICIAL   : natural := 1;   -- 200 ms
  constant ONDA_INICIAL  : natural := 0;   -- 0 cuadrada, 1 triangular
  constant VOL_INICIAL   : natural := 3;   -- nivel 3
  constant TEMPO_INICIAL : natural := 2;   -- opcion 3 (120 BPM), se muestra como 3

  ---------------------------------------------------------------------------
  -- DDS: incremento de fase de las 24 notas (C3 a B4, A4 = 440 Hz)
  -- inc = round(f * 2^32 / 50 MHz)
  ---------------------------------------------------------------------------
  type t_inc_array is array (0 to 23) of natural;
  constant INC_NOTA : t_inc_array := (
      11237, 11905, 12613, 13363, 14157, 14999,
      15891, 16836, 17837, 18898, 20022, 21212,
      22473, 23810, 25226, 26726, 28315, 29998,
      31782, 33672, 35674, 37796, 40043, 42424
  );

  constant INC_CLICK   : natural := 171_799;  -- pitido del metronomo, 2 kHz
  constant INC_LFO     : natural := 429;      -- tremolo, 5 Hz aprox.

  ---------------------------------------------------------------------------
  -- Envolvente ADSR: ciclos de reloj por paso (tiempo * 50e6 / 255)
  ---------------------------------------------------------------------------
  type t_paso_att is array (0 to 23) of natural;
  type t_paso_4   is array (0 to 3)  of natural;

  constant PASO_ATT : t_paso_att := (
      392, 980, 1569, 1961, 2941, 3922,
      5882, 7843, 9804, 11765, 15686, 19608,
      29412, 39216, 58824, 78431, 98039, 117647,
      137255, 156863, 196078, 235294, 294118, 392157
  );
  constant PASO_DEC : t_paso_4 := (9804, 29412, 58824, 117647);
  constant PASO_REL : t_paso_4 := (9804, 39216, 98039, 196078);
  constant NIVEL_SUS : t_paso_4 := (64, 128, 192, 255);

  ---------------------------------------------------------------------------
  -- Metronomo: ciclos de reloj por pulso (60, 90, 120 y 150 BPM)
  ---------------------------------------------------------------------------
  constant CICLOS_TEMPO : t_paso_4 := (50_000_000, 33_333_333, 25_000_000, 20_000_000);
  constant CLICK_TICKS  : natural := 3;    -- 30 ms = 3 ticks de 10 ms
  constant CLICK_AMP    : natural := 96;   -- amplitud fija del pitido (+/-96)

  ---------------------------------------------------------------------------
  -- Secuenciador
  ---------------------------------------------------------------------------
  constant MAX_EVENTOS   : natural := 64;
  constant MAX_DURACION  : natural := 1023;  -- unidades de 10 ms (10.23 s)

  ---------------------------------------------------------------------------
  -- Teclado e I2C
  ---------------------------------------------------------------------------
  constant CICLOS_COLUMNA : natural := 50_000;  -- 1 ms por columna
  constant BARRIDOS_ANTIRREBOTE : natural := 4; -- unos 16 ms
  constant I2C_CICLOS_BIT : natural := 500;     -- 100 kHz
  constant LCD_DIR_I2C    : std_logic_vector(6 downto 0) := "0100111";  -- 0x27

  ---------------------------------------------------------------------------
  -- PWM
  ---------------------------------------------------------------------------
  constant PWM_BITS : natural := 8;             -- portadora = 50 MHz / 256

end package synth_pkg;