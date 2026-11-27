-- dds_nota.vhd
-- Acumulador de fase (DDS) de 32 bits. La nota (0 a 23) elige el incremento de fase
-- de la tabla INC_NOTA del paquete synth_pkg: fase = fase + incremento en cada ciclo.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity dds_nota is
  port (
    clk  : in  std_logic;
    rst  : in  std_logic;     -- reset sincrono, activo en alto
    nota : in  t_nota;        -- indice de nota 0..23
    fase : out t_fase         -- acumulador de fase de 32 bits
  );
end entity dds_nota;

architecture rtl of dds_nota is
  signal acc : unsigned(W_FASE-1 downto 0) := (others => '0');
begin

  process (clk)
    variable idx : natural range 0 to 31;
    variable inc : natural;
  begin
    if rising_edge(clk) then
      if rst = '1' then
        acc <= (others => '0');
      else
        idx := to_integer(unsigned(nota));
        if idx <= 23 then
          inc := INC_NOTA(idx);
        else
          inc := 0;           -- nota fuera de rango: la fase no avanza
        end if;
        acc <= acc + to_unsigned(inc, W_FASE);
      end if;
    end if;
  end process;

  fase <= std_logic_vector(acc);

end architecture rtl;