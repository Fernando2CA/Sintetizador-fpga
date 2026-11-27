library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity volumen is
  port (
    muestra_in  : in  t_muestra_s;    -- muestra con signo
    vol         : in  t_vol;          -- nivel 0 a 4
    muestra_out : out t_muestra_s     -- muestra con la ganancia aplicada
  );
end entity volumen;

architecture rtl of volumen is
begin
  process (muestra_in, vol)
  begin
    case to_integer(unsigned(vol)) is
      when 1      => muestra_out <= shift_right(muestra_in, 3);  -- 1/8
      when 2      => muestra_out <= shift_right(muestra_in, 2);  -- 1/4
      when 3      => muestra_out <= shift_right(muestra_in, 1);  -- 1/2
      when 4      => muestra_out <= muestra_in;                  -- 1
      when others => muestra_out <= (others => '0');             -- silencio
    end case;
  end process;
end architecture rtl;