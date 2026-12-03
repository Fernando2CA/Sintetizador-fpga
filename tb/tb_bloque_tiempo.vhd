-- tb_bloque_tiempo.vhd
-- Prueba el bloque completo (base_tiempo + metronomo + secuenciador) con generics reducidos:
-- tick10ms cada 10 ciclos y pitido corto. Comprueba que el tick es el que usa el
-- secuenciador (se graba y se reproduce una secuencia) y que el metronomo trabaja
-- al mismo tiempo sin afectar la grabacion ni la reproduccion.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity tb_bloque_tiempo is
end entity tb_bloque_tiempo;

architecture sim of tb_bloque_tiempo is
  constant T_CLK     : time := 20 ns;
  constant TICK_CLKS : positive := 10;
  constant T_TICK    : time := TICK_CLKS * T_CLK;

  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal sw3 : std_logic := '0';
  signal tempo : t_tempo := "11";
  signal click : t_muestra_s;
  signal led_metro : std_logic;
  signal grabando, reproduciendo : std_logic := '0';
  signal nota_tec : t_nota := (others => '0');
  signal note_on_tec : std_logic := '0';
  signal nota_seq : t_nota;
  signal note_on_seq, fin_seq, mem_llena : std_logic;
  signal n_eventos : t_neventos;
  signal evento_actual : t_dir;
  signal tick10ms : std_logic;
  signal n_fin : natural := 0;
  signal n_pulsos : natural := 0;
  signal fin : boolean := false;
begin

  clk <= not clk after T_CLK/2 when not fin else '0';

  dut : entity work.bloque_tiempo
    generic map (CICLOS_TICK => TICK_CLKS, ESCALA_TEMPO => 1000, CICLOS_CLICK => 15_000)
    port map (clk => clk, rst => rst, sw3 => sw3, tempo => tempo, click => click,
              led_metro => led_metro, grabando => grabando, reproduciendo => reproduciendo,
              nota_tec => nota_tec, note_on_tec => note_on_tec, nota_seq => nota_seq,
              note_on_seq => note_on_seq, fin_seq => fin_seq, mem_llena => mem_llena,
              n_eventos => n_eventos, evento_actual => evento_actual, tick10ms => tick10ms);

  process (fin_seq) begin
    if rising_edge(fin_seq) then n_fin <= n_fin + 1; end if;
  end process;
  process (led_metro) begin
    if rising_edge(led_metro) then n_pulsos <= n_pulsos + 1; end if;
  end process;

  estimulos : process
    variable t0, t1, t_on, t_off : time;
    variable f0, p0 : natural;

    procedure ticks (n : natural) is
    begin
      for i in 1 to n loop
        wait until rising_edge(clk) and tick10ms = '1';
      end loop;
    end procedure;

    procedure tocar (nota : natural; n : natural) is
    begin
      wait until rising_edge(clk);
      nota_tec    <= std_logic_vector(to_unsigned(nota, W_NOTA));
      note_on_tec <= '1';
      ticks(n);
      note_on_tec <= '0';
    end procedure;
  begin
    wait for 5 * T_CLK;
    wait until rising_edge(clk);
    rst <= '0';

    -- tick10ms: pulso de un ciclo cada TICK_CLKS ciclos
    wait until rising_edge(tick10ms);  t0 := now;
    wait until falling_edge(tick10ms);
    assert now - t0 = T_CLK report "tick10ms no dura un ciclo" severity failure;
    wait until rising_edge(tick10ms);
    assert now - t0 = T_TICK report "periodo de tick10ms incorrecto" severity failure;

    -- metronomo encendido durante todo el resto de la prueba
    sw3 <= '1';
    p0 := n_pulsos;
    wait until rising_edge(led_metro);
    t0 := now;
    wait until rising_edge(led_metro);
    assert now - t0 = (CICLOS_TEMPO(3) / 1000) * T_CLK
      report "periodo del metronomo (150 BPM) incorrecto" severity failure;

    -- grabar: nota 9 (5 ticks), pausa (3 ticks), nota 21 (7 ticks)
    grabando <= '1';
    ticks(2);
    tocar(9, 5);
    ticks(3);
    tocar(21, 7);
    ticks(2);
    grabando <= '0';
    wait for 5 * T_CLK;
    assert to_integer(unsigned(n_eventos)) = 3
      report "el bloque debia grabar 3 eventos, grabo " &
             integer'image(to_integer(unsigned(n_eventos))) severity failure;

    -- reproducir con el metronomo sonando
    ticks(2);
    f0 := n_fin;
    reproduciendo <= '1';
    wait until note_on_seq = '1' for 10 ms;
    assert to_integer(unsigned(nota_seq)) = 9 report "primera nota" severity failure;
    t_on := now;
    wait until note_on_seq = '0' for 10 ms;
    assert now - t_on > 4 * T_TICK - 3 * T_CLK and now - t_on <= 5 * T_TICK + 3 * T_CLK
      report "duracion de la primera nota: " & time'image(now - t_on) severity failure;
    wait until note_on_seq = '1' for 10 ms;
    assert to_integer(unsigned(nota_seq)) = 21 report "segunda nota" severity failure;
    t_on := now;
    wait until note_on_seq = '0' for 10 ms;
    assert now - t_on >= 7 * T_TICK - 3 * T_CLK and now - t_on <= 7 * T_TICK + 3 * T_CLK
      report "duracion de la segunda nota: " & time'image(now - t_on) severity failure;
    wait until n_fin /= f0 for 10 ms;
    assert n_fin /= f0 report "falto fin_seq" severity failure;
    reproduciendo <= '0';

    -- el metronomo siguio sonando durante la grabacion y la reproduccion
    assert n_pulsos >= p0 + 5 report "el metronomo se detuvo durante la secuencia" severity failure;
    wait until led_metro = '1';
    assert click = to_signed(96, 8) or click = to_signed(-96, 8)
      report "click durante el pulso" severity failure;
    sw3 <= '0';
    wait for 2 * T_CLK;
    assert click = 0 and led_metro = '0' report "el metronomo no se apago" severity failure;

    report "tb_bloque_tiempo: todas las pruebas pasaron";
    fin <= true;
    wait;
  end process;

end architecture sim;
