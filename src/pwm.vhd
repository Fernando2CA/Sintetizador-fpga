library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity pwm is
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;       -- reset sincrono, activo en alto
    muestra : in  t_muestra_u;     -- ciclo de trabajo, 0 a 255
    pwm_out : out std_logic        -- salida hacia el filtro RC
  );
end entity pwm;

architecture rtl of pwm is
  signal cnt : unsigned(PWM_BITS-1 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        cnt     <= (others => '0');
        pwm_out <= '0';
      else
        cnt <= cnt + 1;
        if cnt < muestra then
          pwm_out <= '1';
        else
          pwm_out <= '0';
        end if;
      end if;
    end if;
  end process;
end architecture rtl;