-- base_tiempo.vhd
-- Genera tick10ms: un pulso de un ciclo de reloj cada 10 ms.
-- Contador de CICLOS ciclos (500,000 a 50 MHz). El generic permite simular con
-- un valor reducido sin esperar millones de ciclos.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity base_tiempo is
  generic (
    CICLOS : positive := CICLOS_10MS      -- ciclos de reloj entre pulsos
  );
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;             -- reset sincrono, activo en alto
    tick10ms : out std_logic              -- pulso de 1 ciclo cada CICLOS ciclos
  );
end entity base_tiempo;

architecture rtl of base_tiempo is
  signal cnt : natural range 0 to CICLOS-1 := 0;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        cnt      <= 0;
        tick10ms <= '0';
      elsif cnt = CICLOS-1 then
        cnt      <= 0;
        tick10ms <= '1';
      else
        cnt      <= cnt + 1;
        tick10ms <= '0';
      end if;
    end if;
  end process;
end architecture rtl;
