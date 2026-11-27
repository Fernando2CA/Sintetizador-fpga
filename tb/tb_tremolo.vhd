library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_tremolo is
end entity tb_tremolo;

architecture sim of tb_tremolo is
  signal clk         : std_logic := '0';
  signal rst         : std_logic := '1';
  signal sw2         : std_logic := '0';
  signal muestra_in  : t_muestra_s := to_signed(100, W_MUESTRA);
  signal muestra_out : t_muestra_s;
  signal fin         : boolean := false;
begin
  clk <= not clk after 10 ns when not fin;

  uut : entity work.tremolo
    port map (clk => clk, rst => rst, sw2 => sw2,
              muestra_in => muestra_in, muestra_out => muestra_out);

  estimulos : process
    procedure entre(v, lo, hi : in integer; nombre : in string) is
    begin
      assert v >= lo and v <= hi
        report nombre & ": valor " & integer'image(v) &
               ", esperado entre " & integer'image(lo) &
               " y " & integer'image(hi)
        severity error;
    end procedure;
  begin
    wait for 100 ns;
    wait until rising_edge(clk);
    rst <= '0';

    -- tremolo apagado: la muestra pasa sin cambios
    wait for 1 ms;
    entre(to_integer(muestra_out), 100, 100, "tremolo apagado");

    -- tremolo encendido, al inicio del ciclo la ganancia es casi 1
    sw2 <= '1';
    wait for 1 us;
    entre(to_integer(muestra_out), 98, 99, "tremolo al inicio del ciclo");

    -- a la mitad del ciclo (~100 ms) la ganancia baja a 1/2
    wait for 99.1 ms;
    entre(to_integer(muestra_out), 49, 51, "tremolo a la mitad del ciclo");

    -- al final del ciclo (~200 ms) la ganancia regresa a casi 1
    wait for 100.1 ms;
    entre(to_integer(muestra_out), 98, 99, "tremolo al final del ciclo");

    -- se apaga otra vez
    sw2 <= '0';
    wait for 1 us;
    entre(to_integer(muestra_out), 100, 100, "tremolo apagado otra vez");

    report "tb_tremolo: todas las pruebas pasaron" severity note;
    fin <= true;
    wait;
  end process;
end architecture sim;