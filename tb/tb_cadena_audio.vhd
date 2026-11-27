library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_cadena_audio is
end entity tb_cadena_audio;

architecture sim of tb_cadena_audio is
  signal clk     : std_logic := '0';
  signal rst     : std_logic := '1';
  signal nota    : t_nota := std_logic_vector(to_unsigned(21, W_NOTA));  -- A4
  signal note_on : std_logic := '0';
  signal onda    : std_logic := '0';                                     -- cuadrada
  signal att     : t_att := (others => '0');                             -- 2 ms
  signal dec     : t_dec := (others => '0');
  signal sus     : t_sus := (others => '1');                             -- 100 %
  signal rel     : t_rel := (others => '0');                             -- 50 ms
  signal vol     : t_vol := std_logic_vector(to_unsigned(4, W_VOL));     -- maximo
  signal sw2     : std_logic := '0';
  signal click   : t_muestra_s := (others => '0');
  signal audio   : t_muestra_u;
  signal pwm_out : std_logic;
  signal fin     : boolean := false;
begin
  clk <= not clk after 10 ns when not fin;

  uut : entity work.cadena_audio
    port map (clk => clk, rst => rst, nota => nota, note_on => note_on,
              onda => onda, att => att, dec => dec, sus => sus, rel => rel,
              vol => vol, sw2 => sw2, click => click,
              audio => audio, pwm_out => pwm_out);

  estimulos : process
    variable maximo : integer;
    variable minimo : integer;
    variable t1, t2 : time;
    variable altos  : natural;

    procedure contar_altos is
    begin
      altos := 0;
      for i in 1 to 256 loop
        wait until rising_edge(clk);
        if pwm_out = '1' then
          altos := altos + 1;
        end if;
      end loop;
    end procedure;
  begin
    wait for 100 ns;
    wait until rising_edge(clk);
    rst <= '0';
    wait for 100 us;

    -- silencio antes de tocar
    assert to_integer(audio) = 128
      report "silencio: audio deberia valer 128" severity error;
    contar_altos;
    assert altos = 128
      report "silencio: el PWM deberia estar al 50 %, altos = " &
             integer'image(altos) severity error;

    -- se toca A4
    note_on <= '1';
    wait for 5 ms;

    maximo := 0;
    minimo := 255;
    for i in 1 to 300 loop
      wait for 10 us;
      if to_integer(audio) > maximo then
        maximo := to_integer(audio);
      end if;
      if to_integer(audio) < minimo then
        minimo := to_integer(audio);
      end if;
    end loop;
    assert maximo >= 250 and maximo <= 255
      report "maximo del audio fuera de rango: " & integer'image(maximo)
      severity error;
    assert minimo >= 0 and minimo <= 5
      report "minimo del audio fuera de rango: " & integer'image(minimo)
      severity error;

    -- periodo de la onda (A4 = 440 Hz, 2.27 ms)
    wait until audio < 50;
    wait until audio > 200;
    t1 := now;
    wait until audio < 50;
    wait until audio > 200;
    t2 := now;
    assert (t2 - t1) > 2250 us and (t2 - t1) < 2295 us
      report "periodo de A4 fuera de rango: " & time'image(t2 - t1)
      severity error;

    -- se suelta la nota
    note_on <= '0';
    wait for 60 ms;
    assert to_integer(audio) = 128
      report "despues del release: audio deberia valer 128" severity error;
    contar_altos;
    assert altos = 128
      report "despues del release: el PWM deberia estar al 50 %, altos = " &
             integer'image(altos) severity error;

    report "tb_cadena_audio: todas las pruebas pasaron" severity note;
    fin <= true;
    wait;
  end process;
end architecture sim;