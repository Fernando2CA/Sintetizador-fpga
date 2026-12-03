-- tb_base_tiempo.vhd
-- Comprueba tick10ms con el generic reducido y con el valor real (500,000 ciclos).

library ieee;
use ieee.std_logic_1164.all;
use work.synth_pkg.all;

entity tb_base_tiempo is
end entity tb_base_tiempo;

architecture sim of tb_base_tiempo is
  constant T_CLK : time := 20 ns;               -- 50 MHz
  constant N_CORTO : positive := 8;

  signal clk      : std_logic := '0';
  signal rst      : std_logic := '1';
  signal tick_c   : std_logic;                  -- generic reducido
  signal tick_r   : std_logic;                  -- valor real
  signal fin      : boolean := false;
begin

  clk <= not clk after T_CLK/2 when not fin else '0';

  u_corto : entity work.base_tiempo
    generic map (CICLOS => N_CORTO)
    port map (clk => clk, rst => rst, tick10ms => tick_c);

  u_real : entity work.base_tiempo
    port map (clk => clk, rst => rst, tick10ms => tick_r);

  estimulos : process
    variable t0, t1, t2 : time;
    variable n : natural;
  begin
    -- reset: no debe haber pulsos
    wait for 5 * T_CLK;
    assert tick_c = '0' and tick_r = '0' report "hay tick durante el reset" severity failure;
    wait until rising_edge(clk);
    rst <= '0';

    ---------------------------------------------------------------------
    -- generic reducido: periodo exacto de N_CORTO ciclos, ancho de 1 ciclo
    ---------------------------------------------------------------------
    wait until rising_edge(tick_c);  t0 := now;
    wait until falling_edge(tick_c); t1 := now;
    assert (t1 - t0) = T_CLK report "tick_c no dura 1 ciclo" severity failure;
    for i in 1 to 5 loop
      wait until rising_edge(tick_c);
      t2 := now;
      assert (t2 - t0) = N_CORTO * T_CLK
        report "periodo de tick_c incorrecto" severity failure;
      t0 := t2;
    end loop;

    ---------------------------------------------------------------------
    -- valor real: 500,000 ciclos = 10 ms exactos
    ---------------------------------------------------------------------
    wait until rising_edge(tick_r);  t0 := now;
    wait until falling_edge(tick_r); t1 := now;
    assert (t1 - t0) = T_CLK report "tick_r no dura 1 ciclo" severity failure;
    for i in 1 to 3 loop
      wait until rising_edge(tick_r);
      t2 := now;
      assert (t2 - t0) = 10 ms report "tick_r no es de 10 ms" severity failure;
      t0 := t2;
    end loop;

    ---------------------------------------------------------------------
    -- un reset a la mitad reinicia la cuenta
    ---------------------------------------------------------------------
    wait for 3 ms;
    wait until rising_edge(clk);  rst <= '1';
    wait until rising_edge(clk);  rst <= '0';
    t0 := now;
    wait until rising_edge(tick_r);
    assert (now - t0) >= 10 ms - 2 * T_CLK and (now - t0) <= 10 ms
      report "el reset no reinicio la cuenta de 10 ms" severity failure;

    report "tb_base_tiempo: todas las pruebas pasaron";
    fin <= true;
    wait;
  end process;

end architecture sim;
