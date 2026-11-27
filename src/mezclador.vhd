library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity mezclador is
  port (
    muestra : in  t_muestra_s;    -- notas, con signo
    click   : in  t_muestra_s;    -- pitido del metronomo, con signo (0 = no suena)
    salida  : out t_muestra_u     -- 0 a 255, hacia el PWM
  );
end entity mezclador;

architecture rtl of mezclador is
begin
  process (muestra, click)
    variable suma   : signed(W_MUESTRA downto 0);   -- 9 bits, para que no se desborde
    variable mezcla : t_muestra_s;
  begin
    if click = 0 then
      mezcla := muestra;                            -- sin pitido, pasa sin cambios
    else
      suma   := resize(muestra, W_MUESTRA + 1) + resize(click, W_MUESTRA + 1);
      mezcla := resize(shift_right(suma, 1), W_MUESTRA);   -- (muestra + click) / 2
    end if;
    salida <= to_unsigned(to_integer(mezcla) + 128, W_MUESTRA);
  end process;
end architecture rtl;