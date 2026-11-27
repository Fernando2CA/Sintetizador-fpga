library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tremolo is
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;       -- reset sincrono, activo en alto
    sw2         : in  std_logic;       -- '1' enciende el tremolo
    muestra_in  : in  t_muestra_s;     -- muestra con signo
    muestra_out : out t_muestra_s      -- muestra con el tremolo aplicado
  );
end entity tremolo;

architecture rtl of tremolo is
  signal fase_lfo : unsigned(W_FASE-1 downto 0) := (others => '0');
  signal tri      : unsigned(7 downto 0);     -- LFO triangular, 0 a 255
  signal ganancia : unsigned(7 downto 0);     -- 255 - LFO/2, entre 128 y 255
  signal prod     : signed(16 downto 0);
begin
  -- oscilador lento: acumulador de fase de 32 bits
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        fase_lfo <= (others => '0');
      else
        fase_lfo <= fase_lfo + to_unsigned(INC_LFO, W_FASE);
      end if;
    end if;
  end process;

  -- onda triangular de 8 bits a partir de la fase
  tri <= fase_lfo(30 downto 23) when fase_lfo(31) = '0'
         else not fase_lfo(30 downto 23);

  ganancia <= to_unsigned(255, 8) - shift_right(tri, 1);

  prod <= muestra_in * signed('0' & ganancia);

  -- (muestra * ganancia) / 256, solo si el tremolo esta encendido
  muestra_out <= muestra_in when sw2 = '0' else prod(15 downto 8);
end architecture rtl;