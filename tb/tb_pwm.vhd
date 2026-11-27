library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_pwm is
end entity tb_pwm;

architecture sim of tb_pwm is
  signal clk     : std_logic := '0';
  signal rst     : std_logic := '1';
  signal muestra : t_muestra_u := (others => '0');
  signal pwm_out : std_logic;
  signal fin     : boolean := false;
begin
  clk <= not clk after 10 ns when not fin;

  uut : entity work.pwm
    port map (clk => clk, rst => rst, muestra => muestra, pwm_out => pwm_out);

  estimulos : process
    procedure medir(d : in natural) is
      variable altos : natural;
    begin
      muestra <= to_unsigned(d, W_MUESTRA);
      -- esperamos a que se estabilice
      for i in 1 to 300 loop
        wait until rising_edge(clk);
      end loop;
      -- contamos los ciclos en alto durante un periodo completo
      altos := 0;
      for i in 1 to 256 loop
        wait until rising_edge(clk);
        if pwm_out = '1' then
          altos := altos + 1;
        end if;
      end loop;
      assert altos = d
        report "ciclo de trabajo " & integer'image(d) &
               ": esperado " & integer'image(d) &
               ", obtenido " & integer'image(altos)
        severity error;
    end procedure;
  begin
    wait for 100 ns;
    wait until rising_edge(clk);
    rst <= '0';

    medir(0);
    medir(1);
    medir(64);
    medir(128);
    medir(192);
    medir(255);

    report "tb_pwm: todas las pruebas pasaron" severity note;
    fin <= true;
    wait;
  end process;
end architecture sim;