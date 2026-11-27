library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity gen_onda is
  port (
    fase    : in  t_fase;        -- fase del acumulador de 32 bits
    onda    : in  std_logic;     -- '0' cuadrada, '1' triangular
    muestra : out t_muestra_s    -- muestra de 8 bits con signo
  );
end entity gen_onda;

architecture rtl of gen_onda is
  signal tri : std_logic_vector(7 downto 0);
begin
  -- triangular: sube con fase(30:23) si fase(31)=0 y baja si fase(31)=1
  tri <= fase(30 downto 23) when fase(31) = '0' else not fase(30 downto 23);

  process (fase, onda, tri)
  begin
    if onda = '0' then
      if fase(31) = '1' then
        muestra <= to_signed(127, W_MUESTRA);
      else
        muestra <= to_signed(-127, W_MUESTRA);
      end if;
    else
      muestra <= signed(tri xor "10000000");
    end if;
  end process;
end architecture rtl;