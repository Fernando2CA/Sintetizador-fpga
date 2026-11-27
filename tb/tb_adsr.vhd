library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_adsr is
end entity tb_adsr;

architecture sim of tb_adsr is
  signal clk         : std_logic := '0';
  signal rst         : std_logic := '1';
  signal note_on     : std_logic := '0';
  signal att         : t_att := (others => '0');
  signal dec         : t_dec := (others => '0');
  signal sus         : t_sus := (others => '0');
  signal rel         : t_rel := (others => '0');
  signal muestra_in  : t_muestra_s := to_signed(100, W_MUESTRA);
  signal muestra_out : t_muestra_s;
  signal amp         : t_muestra_u;
  signal fin         : boolean := false;
begin
  clk <= not clk after 10 ns when not fin;

  uut : entity work.adsr
    port map (clk => clk, rst => rst, note_on => note_on,
              att => att, dec => dec, sus => sus, rel => rel,
              muestra_in => muestra_in, muestra_out => muestra_out,
              amp => amp);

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
    -- parametros rapidos: Attack 2 ms, Decay 50 ms, Sustain 50 %, Release 50 ms
    att <= "00000";
    dec <= "00";
    sus <= "01";
    rel <= "00";

    wait for 100 ns;
    wait until rising_edge(clk);
    rst <= '0';
    wait until rising_edge(clk);
    entre(to_integer(amp), 0, 0, "reposo despues del reset");

    -- se toca la nota
    note_on <= '1';
    wait for 1 ms;
    entre(to_integer(amp), 125, 130, "attack a 1 ms");

    wait for 4 ms;
    entre(to_integer(amp), 238, 242, "decay a 5 ms");

    wait for 25 ms;
    entre(to_integer(amp), 128, 128, "sustain a 30 ms");
    entre(to_integer(muestra_out), 50, 50, "muestra en sustain");

    -- se suelta la nota
    note_on <= '0';
    wait for 10 ms;
    entre(to_integer(amp), 75, 79, "release a 10 ms");

    wait for 30 ms;
    entre(to_integer(amp), 0, 0, "release terminado");

    -- se toca, se suelta y se vuelve a tocar durante el release
    note_on <= '1';
    wait for 1 ms;
    note_on <= '0';
    wait for 1 ms;
    note_on <= '1';
    wait for 500 us;
    entre(to_integer(amp), 180, 190, "attack desde el nivel actual");

    report "tb_adsr: todas las pruebas pasaron" severity note;
    fin <= true;
    wait;
  end process;
end architecture sim;