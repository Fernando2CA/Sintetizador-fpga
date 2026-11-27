-- tb_dds_nota.vhd
-- Mide el periodo de fase(31) para tres notas y lo compara con el esperado
-- (periodo = 2^32 / incremento * 20 ns).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_dds_nota is
end entity tb_dds_nota;

architecture sim of tb_dds_nota is
  signal clk  : std_logic := '0';
  signal rst  : std_logic := '1';
  signal nota : t_nota := (others => '0');
  signal fase : t_fase;
  signal fin  : boolean := false;
begin

  uut : entity work.dds_nota
    port map (clk => clk, rst => rst, nota => nota, fase => fase);

  clk <= not clk after 10 ns when not fin;   -- 50 MHz

  estimulos : process
    procedure medir(n : natural; nombre : string) is
      variable t1, t2   : time;
      variable esperado : real;
      variable medido   : real;
    begin
      nota <= std_logic_vector(to_unsigned(n, W_NOTA));
      rst  <= '1';
      wait for 100 ns;
      rst  <= '0';
      wait until rising_edge(fase(31));
      t1 := now;
      wait until rising_edge(fase(31));
      t2 := now;
      medido   := real((t2 - t1) / 1 ns);
      esperado := 4294967296.0 / real(INC_NOTA(n)) * 20.0;
      report nombre & ": periodo medido = " & integer'image(integer(medido)) &
             " ns, esperado = " & integer'image(integer(esperado)) & " ns";
      assert abs(medido - esperado) < esperado * 0.001
        report "Periodo incorrecto en " & nombre severity failure;
    end procedure;
  begin
    medir(0,  "C3");
    medir(21, "A4");
    medir(23, "B4");
    report "tb_dds_nota: todas las pruebas pasaron";
    fin <= true;
    wait;
  end process;

end architecture sim;