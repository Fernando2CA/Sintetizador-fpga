-- tb_metronomo.vhd
-- Comprueba: los 4 tempos (periodo del pulso), el pitido (duracion, amplitud +/-96,
-- frecuencia de 2 kHz), sw3 = 0 (silencio) y un caso con los valores reales.
-- Instancia "esc": ESCALA = 100 y pitido de 3 ms (rapida).
-- Instancia "real": valores reales, 150 BPM (pitido de 30 ms, periodo de 400 ms).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_metronomo is
end entity tb_metronomo;

architecture sim of tb_metronomo is
  constant T_CLK  : time := 20 ns;
  constant ESC    : positive := 100;
  constant CLK_C  : positive := 150_000;        -- 3 ms de pitido en la instancia rapida
  -- false = omite la prueba con valores reales (400 ms simulados, tarda mas)
  constant PROBAR_REAL : boolean := true;

  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal sw3    : std_logic := '0';
  signal tempo  : t_tempo := "10";
  signal click  : t_muestra_s;
  signal led    : std_logic;

  signal sw3_r  : std_logic := '0';
  signal click_r: t_muestra_s;
  signal led_r  : std_logic;
  signal fin    : boolean := false;

  type t_tiempos is array (0 to 3) of time;
begin

  clk <= not clk after T_CLK/2 when not fin else '0';

  u_esc : entity work.metronomo
    generic map (ESCALA => ESC, CICLOS_CLICK => CLK_C)
    port map (clk => clk, rst => rst, sw3 => sw3, tempo => tempo,
              click => click, led_metro => led);

  u_real : entity work.metronomo
    port map (clk => clk, rst => rst, sw3 => sw3_r, tempo => "11",
              click => click_r, led_metro => led_r);

  -- el led debe coincidir siempre con "click distinto de 0"
  chequeo_led : process (clk)
  begin
    if rising_edge(clk) then
      if led = '1' then
        assert click = to_signed(CLICK_AMP, 8) or click = to_signed(-CLICK_AMP, 8)
          report "con el led encendido el click no vale +/-96" severity failure;
      else
        assert click = 0 report "click distinto de 0 con el led apagado" severity failure;
      end if;
    end if;
  end process;

  estimulos : process
    variable t0, t1, ta, tb : time;
    variable esperado : time;
    variable cuentas : natural;
    variable prev : t_muestra_s;
    variable mitad_min, mitad_max : time;
    variable n_cambios : natural;
  begin
    wait for 5 * T_CLK;
    wait until rising_edge(clk);
    rst <= '0';

    -- con sw3 = 0 no suena nada
    wait for 2 ms;
    assert led = '0' and click = 0 report "suena con sw3 = 0" severity failure;

    ---------------------------------------------------------------------
    -- los 4 tempos (instancia con ESCALA)
    ---------------------------------------------------------------------
    for k in 0 to 3 loop
      sw3 <= '0';
      wait for 5 * T_CLK;
      tempo <= std_logic_vector(to_unsigned(k, 2));
      wait until rising_edge(clk);
      sw3 <= '1';

      -- el primer pitido empieza al encender
      wait until rising_edge(led);
      t0 := now;
      -- duracion del pitido
      wait until falling_edge(led);
      assert (now - t0) = CLK_C * T_CLK
        report "duracion del pitido incorrecta (tempo " & integer'image(k) & ")"
        severity failure;
      -- periodo entre pulsos
      wait until rising_edge(led);
      esperado := (CICLOS_TEMPO(k) / ESC) * T_CLK;
      assert (now - t0) = esperado
        report "periodo incorrecto en tempo " & integer'image(k) &
               ": " & time'image(now - t0) & " vs " & time'image(esperado)
        severity failure;
      -- tercer pulso: el periodo se mantiene
      t0 := now;
      wait until rising_edge(led);
      assert (now - t0) = esperado report "periodo no estable" severity failure;
    end loop;

    ---------------------------------------------------------------------
    -- frecuencia del pitido: 2 kHz = semiperiodo de 250 us (pitido de 3 ms)
    ---------------------------------------------------------------------
    sw3 <= '0';
    wait for 5 * T_CLK;
    tempo <= "11";
    wait until rising_edge(clk);
    sw3 <= '1';
    wait until rising_edge(led);
    prev := click;
    n_cambios := 0;
    mitad_min := 1 sec;  mitad_max := 0 sec;
    ta := now;
    while led = '1' loop
      wait until click'event or falling_edge(led);
      if led = '1' and click /= prev then
        n_cambios := n_cambios + 1;
        if n_cambios > 1 then
          if (now - ta) < mitad_min then mitad_min := now - ta; end if;
          if (now - ta) > mitad_max then mitad_max := now - ta; end if;
        end if;
        ta := now;
        prev := click;
      end if;
    end loop;
    assert mitad_min >= 249.9 us and mitad_max <= 250.1 us
      report "el pitido no es de 2 kHz: semiperiodo " & time'image(mitad_min) &
             " a " & time'image(mitad_max)
      severity failure;
    assert n_cambios >= 10 report "pocos ciclos de pitido" severity failure;

    ---------------------------------------------------------------------
    -- apagar sw3 en medio de un pitido corta el sonido de inmediato
    ---------------------------------------------------------------------
    wait until rising_edge(led);
    wait for 1 ms;
    sw3 <= '0';
    wait for 2 * T_CLK;
    assert led = '0' and click = 0 report "no se apago al bajar sw3" severity failure;

    ---------------------------------------------------------------------
    -- valores reales: 150 BPM, pitido de 30 ms, periodo de 400 ms
    ---------------------------------------------------------------------
    if PROBAR_REAL then
      wait until rising_edge(clk);
      sw3_r <= '1';
      wait until rising_edge(led_r);
      t0 := now;
      wait until falling_edge(led_r);
      assert (now - t0) = 30 ms report "el pitido real no dura 30 ms" severity failure;
      wait until rising_edge(led_r);
      assert (now - t0) = 400 ms report "el periodo real de 150 BPM no es 400 ms" severity failure;
    end if;

    report "tb_metronomo: todas las pruebas pasaron";
    fin <= true;
    wait;
  end process;

end architecture sim;
