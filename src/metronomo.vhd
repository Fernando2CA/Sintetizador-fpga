-- metronomo.vhd
-- Pulso periodico segun el tempo (60, 90, 120 o 150 BPM) y pitido de 2 kHz de
-- 30 ms con amplitud fija de +/-96 al inicio de cada pulso.
-- Es independiente del generador de notas y de tick10ms: todo se cuenta en
-- ciclos de reloj. Con sw3 = 0 no suena (click = 0) y el contador se reinicia.
--
-- Generics (para simular sin esperar segundos):
--   ESCALA       divide los periodos de la tabla CICLOS_TEMPO (1 = valores reales)
--   CICLOS_CLICK duracion del pitido en ciclos (por defecto 30 ms)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity metronomo is
  generic (
    ESCALA       : positive := 1;
    CICLOS_CLICK : positive := CLICK_TICKS * CICLOS_10MS
  );
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;           -- reset sincrono, activo en alto
    sw3       : in  std_logic;           -- 1 = metronomo encendido
    tempo     : in  t_tempo;             -- 0..3 (opcion 1..4: 60, 90, 120, 150 BPM)
    click     : out t_muestra_s;         -- pitido con signo; 0 = no suena
    led_metro : out std_logic            -- 1 mientras dura el pitido (LEDR1)
  );
end entity metronomo;

architecture rtl of metronomo is

  function f_tabla return t_paso_4 is
    variable r : t_paso_4;
  begin
    for i in 0 to 3 loop
      r(i) := CICLOS_TEMPO(i) / ESCALA;
    end loop;
    return r;
  end function;

  constant TABLA : t_paso_4 := f_tabla;

  signal cnt    : natural range 0 to 50_000_000 := 0;   -- ciclos dentro del pulso
  signal fase   : unsigned(W_FASE-1 downto 0) := (others => '0');
  signal activo : std_logic;

begin

  -- el pitido debe caber dentro del periodo mas corto (150 BPM)
  assert CICLOS_CLICK < TABLA(3)
    report "metronomo: CICLOS_CLICK debe ser menor que el periodo de 150 BPM"
    severity failure;

  process (clk)
    variable per : natural;
  begin
    if rising_edge(clk) then
      if rst = '1' or sw3 = '0' then
        cnt  <= 0;
        fase <= (others => '0');
      else
        per := TABLA(to_integer(unsigned(tempo)));
        if cnt >= per - 1 then
          cnt  <= 0;
          fase <= (others => '0');            -- cada pitido empieza igual
        else
          cnt  <= cnt + 1;
          fase <= fase + to_unsigned(INC_CLICK, W_FASE);
        end if;
      end if;
    end if;
  end process;

  activo    <= '1' when (sw3 = '1' and cnt < CICLOS_CLICK) else '0';
  led_metro <= activo;

  click <= to_signed( CLICK_AMP, W_MUESTRA) when (activo = '1' and fase(W_FASE-1) = '1') else
           to_signed(-CLICK_AMP, W_MUESTRA) when (activo = '1') else
           to_signed(0, W_MUESTRA);

end architecture rtl;
