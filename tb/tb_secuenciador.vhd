-- tb_secuenciador.vhd
-- Graba secuencias con "teclas" simuladas, las reproduce y comprueba tiempos y casos
-- especiales de la seccion 6.2 del documento. tick10ms se simula cada 10 ciclos de reloj.
-- El contenido de la RAM se verifica por la reproduccion (nota y duracion de cada evento).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity tb_secuenciador is
end entity tb_secuenciador;

architecture sim of tb_secuenciador is
  constant T_CLK     : time := 20 ns;
  constant TICK_CLKS : positive := 10;
  constant T_TICK    : time := TICK_CLKS * T_CLK;

  signal clk           : std_logic := '0';
  signal rst           : std_logic := '1';
  signal tick          : std_logic := '0';
  signal grabando      : std_logic := '0';
  signal reproduciendo : std_logic := '0';
  signal nota_tec      : t_nota := (others => '0');
  signal note_on_tec   : std_logic := '0';
  signal nota_seq      : t_nota;
  signal note_on_seq   : std_logic;
  signal fin_seq       : std_logic;
  signal mem_llena     : std_logic;
  signal n_eventos     : t_neventos;
  signal evento_actual : t_dir;

  signal subidas : natural := 0;    -- flancos de subida de note_on_seq
  signal n_fin   : natural := 0;    -- pulsos de fin_seq
  signal fin     : boolean := false;
begin

  clk <= not clk after T_CLK/2 when not fin else '0';

  dut : entity work.secuenciador
    port map (clk => clk, rst => rst, tick10ms => tick, grabando => grabando,
              reproduciendo => reproduciendo, nota_tec => nota_tec,
              note_on_tec => note_on_tec, nota_seq => nota_seq,
              note_on_seq => note_on_seq, fin_seq => fin_seq,
              mem_llena => mem_llena, n_eventos => n_eventos,
              evento_actual => evento_actual);

  -- generador de tick10ms
  process (clk)
    variable c : natural := 0;
  begin
    if rising_edge(clk) then
      if c = TICK_CLKS - 1 then tick <= '1'; c := 0; else tick <= '0'; c := c + 1; end if;
    end if;
  end process;

  -- contadores de eventos de salida
  process (note_on_seq) begin
    if rising_edge(note_on_seq) then subidas <= subidas + 1; end if;
  end process;
  process (fin_seq) begin
    if rising_edge(fin_seq) then n_fin <= n_fin + 1; end if;
  end process;

  -- fin_seq debe durar un solo ciclo y note_on_seq no puede sonar sin evento
  process (clk)
    variable prev : std_logic := '0';
  begin
    if rising_edge(clk) then
      assert not (prev = '1' and fin_seq = '1') report "fin_seq dura mas de un ciclo" severity failure;
      prev := fin_seq;
    end if;
  end process;

  estimulos : process
    variable t_on, t_off, t_on2 : time;
    variable s0, f0 : natural;

    function ev(n : std_logic_vector) return natural is
    begin
      return to_integer(unsigned(n));
    end function;

    procedure ticks (n : natural) is
    begin
      for i in 1 to n loop
        wait until rising_edge(clk) and tick = '1';
      end loop;
    end procedure;

    -- tecla presionada n ticks (se llama justo despues de un tick)
    procedure tocar (nota : natural; n : natural) is
    begin
      wait until rising_edge(clk);
      nota_tec    <= std_logic_vector(to_unsigned(nota, W_NOTA));
      note_on_tec <= '1';
      ticks(n);
      note_on_tec <= '0';
    end procedure;

    procedure pasar (n : natural) is
    begin
      ticks(n);
    end procedure;

    procedure grabar_inicio is
    begin
      grabando <= '1';
      ticks(2);
    end procedure;

    procedure grabar_fin is
    begin
      grabando <= '0';
      wait for 5 * T_CLK;
    end procedure;

    -- espera un pulso de note_on_seq y mide su duracion
    procedure medir_nota (variable a, b : out time) is
    begin
      if note_on_seq /= '1' then
        wait until note_on_seq = '1' for 100 ms;
      end if;
      assert note_on_seq = '1' report "no empezo a sonar la nota" severity failure;
      a := now;
      wait until note_on_seq = '0' for 100 ms;
      assert note_on_seq = '0' report "la nota no termino" severity failure;
      b := now;
    end procedure;

    procedure esperar_fin is
    begin
      if n_fin = f0 then
        wait until n_fin /= f0 for 100 ms;
      end if;
      assert n_fin /= f0 report "no llego fin_seq" severity failure;
    end procedure;

    procedure chequea_dur (d : time; ticks_n : natural; primero : boolean; msg : string) is
    begin
      if primero then      -- el primer evento arranca en cualquier fase del tick
        assert d > (ticks_n - 1) * T_TICK - 3 * T_CLK and d <= ticks_n * T_TICK + 3 * T_CLK
          report msg & ": duracion " & time'image(d) severity failure;
      else
        assert d >= ticks_n * T_TICK - 3 * T_CLK and d <= ticks_n * T_TICK + 3 * T_CLK
          report msg & ": duracion " & time'image(d) severity failure;
      end if;
    end procedure;

  begin
    wait for 5 * T_CLK;
    assert ev(n_eventos) = 0 and note_on_seq = '0' and mem_llena = '0'
      report "estado inicial incorrecto" severity failure;
    wait until rising_edge(clk);
    rst <= '0';
    ticks(1);

    ---------------------------------------------------------------------
    -- 1) nota, silencio, nota -> 3 eventos; se reproducen con su duracion
    ---------------------------------------------------------------------
    grabar_inicio;
    tocar(9, 5);
    pasar(3);
    tocar(21, 7);
    pasar(4);                       -- silencio final: no se guarda
    grabar_fin;
    assert ev(n_eventos) = 3 report "paso 1: debian ser 3 eventos, hay " & integer'image(ev(n_eventos)) severity failure;
    assert mem_llena = '0' report "paso 1: mem_llena no debe estar activa" severity failure;

    ticks(2);
    f0 := n_fin;
    reproduciendo <= '1';
    nota_tec <= std_logic_vector(to_unsigned(15, W_NOTA));
    note_on_tec <= '1';             -- el teclado se ignora durante la reproduccion
    medir_nota(t_on, t_off);
    assert ev(nota_seq) = 9 report "paso 1: la primera nota no es 9" severity failure;
    chequea_dur(t_off - t_on, 5, true, "paso 1 nota 1");
    wait until note_on_seq = '1' for 100 ms;
    t_on2 := now;
    assert t_on2 - t_off >= 3 * T_TICK - 3 * T_CLK and t_on2 - t_off <= 3 * T_TICK + 3 * T_CLK
      report "paso 1: silencio incorrecto " & time'image(t_on2 - t_off) severity failure;
    assert ev(nota_seq) = 21 report "paso 1: la segunda nota no es 21" severity failure;
    medir_nota(t_on, t_off);
    chequea_dur(t_off - t_on, 7, false, "paso 1 nota 2");
    esperar_fin;
    note_on_tec <= '0';
    reproduciendo <= '0';
    ticks(2);
    assert ev(n_eventos) = 3 report "paso 1: el teclado cambio la memoria" severity failure;
    assert ev(evento_actual) = 2 report "paso 1: evento_actual debia terminar en 2" severity failure;

    ---------------------------------------------------------------------
    -- 2) misma nota seguida (pausa < 10 ms, sin silencio): suena continua
    ---------------------------------------------------------------------
    grabar_inicio;
    tocar(5, 4);
    tocar(5, 3);
    grabar_fin;
    assert ev(n_eventos) = 2 report "paso 2: debian ser 2 eventos" severity failure;
    ticks(2);
    s0 := subidas;  f0 := n_fin;
    reproduciendo <= '1';
    medir_nota(t_on, t_off);
    chequea_dur(t_off - t_on, 7, true, "paso 2");
    esperar_fin;
    assert subidas = s0 + 1 report "paso 2: note_on_seq se reinicio entre notas iguales" severity failure;
    reproduciendo <= '0';
    ticks(2);

    ---------------------------------------------------------------------
    -- 3) notas distintas seguidas: note_on_seq baja un ciclo (reinicia la ADSR)
    ---------------------------------------------------------------------
    grabar_inicio;
    tocar(5, 3);
    tocar(7, 3);
    grabar_fin;
    assert ev(n_eventos) = 2 report "paso 3: debian ser 2 eventos" severity failure;
    ticks(2);
    s0 := subidas;  f0 := n_fin;
    reproduciendo <= '1';
    wait until note_on_seq = '1' for 10 ms;
    assert ev(nota_seq) = 5 report "paso 3: primera nota" severity failure;
    wait until note_on_seq = '0' for 10 ms;
    wait until note_on_seq = '1' for 10 ms;
    assert ev(nota_seq) = 7 report "paso 3: segunda nota" severity failure;
    esperar_fin;
    assert subidas = s0 + 2 report "paso 3: debian ser dos notas separadas" severity failure;
    reproduciendo <= '0';
    ticks(2);

    ---------------------------------------------------------------------
    -- 4) nota mayor a 10.23 s: se parte en varios eventos (1023 + 27 ticks)
    ---------------------------------------------------------------------
    grabar_inicio;
    tocar(10, 1050);
    grabar_fin;
    assert ev(n_eventos) = 2 report "paso 4: debian ser 2 eventos, hay " & integer'image(ev(n_eventos)) severity failure;
    ticks(2);
    f0 := n_fin;
    reproduciendo <= '1';
    medir_nota(t_on, t_off);
    chequea_dur(t_off - t_on, 1050, true, "paso 4");
    esperar_fin;
    reproduciendo <= '0';
    ticks(2);

    ---------------------------------------------------------------------
    -- 5) C (grabando = 0) con la tecla todavia presionada: se guarda la nota pendiente
    ---------------------------------------------------------------------
    grabar_inicio;
    wait until rising_edge(clk);
    nota_tec    <= std_logic_vector(to_unsigned(12, W_NOTA));
    note_on_tec <= '1';
    ticks(6);
    grabando <= '0';
    wait for 5 * T_CLK;
    note_on_tec <= '0';
    wait for 5 * T_CLK;
    assert ev(n_eventos) = 1 report "paso 5: debia guardarse la nota pendiente" severity failure;
    ticks(2);
    f0 := n_fin;
    reproduciendo <= '1';
    medir_nota(t_on, t_off);
    assert ev(nota_seq) = 12 report "paso 5: nota" severity failure;
    chequea_dur(t_off - t_on, 6, true, "paso 5");
    esperar_fin;
    reproduciendo <= '0';
    ticks(2);

    ---------------------------------------------------------------------
    -- 6) silencio al final no se guarda; una nueva grabacion borra la anterior
    ---------------------------------------------------------------------
    grabar_inicio;
    assert ev(n_eventos) = 0 report "paso 6: la nueva grabacion debe borrar el contador" severity failure;
    tocar(3, 2);
    pasar(5);
    grabar_fin;
    assert ev(n_eventos) = 1 report "paso 6: el silencio final no debe guardarse" severity failure;

    ---------------------------------------------------------------------
    -- 7) reproducir sin eventos: no inicia (pulso fin_seq, nada suena)
    ---------------------------------------------------------------------
    grabar_inicio;
    grabar_fin;                     -- grabacion vacia
    assert ev(n_eventos) = 0 report "paso 7: debia haber 0 eventos" severity failure;
    f0 := n_fin;
    reproduciendo <= '1';
    wait for 10 * T_CLK;
    assert note_on_seq = '0' report "paso 7: no debe sonar nada" severity failure;
    assert n_fin /= f0 report "paso 7: debia salir fin_seq" severity failure;
    reproduciendo <= '0';
    ticks(2);

    ---------------------------------------------------------------------
    -- 8) interrumpir la reproduccion (D o cambio de modo) y volver a empezar
    ---------------------------------------------------------------------
    grabar_inicio;
    tocar(4, 30);
    pasar(2);
    tocar(8, 30);
    grabar_fin;
    assert ev(n_eventos) = 3 report "paso 8: debian ser 3 eventos" severity failure;
    ticks(2);
    f0 := n_fin;
    reproduciendo <= '1';
    wait until note_on_seq = '1' for 10 ms;
    ticks(10);
    reproduciendo <= '0';
    wait for 4 * T_CLK;
    assert note_on_seq = '0' report "paso 8: no se detuvo la nota" severity failure;
    assert n_fin = f0 report "paso 8: no debe haber fin_seq al interrumpir" severity failure;
    ticks(5);
    assert note_on_seq = '0' report "paso 8: sigue sonando" severity failure;
    reproduciendo <= '1';           -- vuelve a empezar desde el evento 0
    wait until note_on_seq = '1' for 10 ms;
    assert ev(nota_seq) = 4 and ev(evento_actual) = 0 report "paso 8: no reinicio desde 0" severity failure;
    esperar_fin;
    reproduciendo <= '0';
    ticks(2);

    ---------------------------------------------------------------------
    -- 9) memoria llena: se guarda el evento en curso y la grabacion se detiene sola
    ---------------------------------------------------------------------
    grabar_inicio;
    for i in 0 to 79 loop
      exit when mem_llena = '1';
      tocar(i mod 24, 1);
      pasar(1);
    end loop;
    wait for 5 * T_CLK;
    assert mem_llena = '1' report "paso 9: mem_llena no se activo" severity failure;
    assert ev(n_eventos) = 64 report "paso 9: el contador debia marcar 64" severity failure;
    tocar(1, 2);                    -- ya no se graba nada mas
    assert ev(n_eventos) = 64 report "paso 9: sigue grabando con la memoria llena" severity failure;
    assert mem_llena = '1' report "paso 9: mem_llena debe mantenerse hasta que baje grabando" severity failure;
    grabar_fin;
    assert mem_llena = '0' report "paso 9: mem_llena debia bajar con grabando = 0" severity failure;
    assert ev(n_eventos) = 64 report "paso 9: se perdio el contador" severity failure;
    ticks(2);
    f0 := n_fin;
    reproduciendo <= '1';
    esperar_fin;
    assert ev(evento_actual) = 63 report "paso 9: debia llegar al evento 63" severity failure;
    reproduciendo <= '0';
    ticks(2);

    report "tb_secuenciador: todas las pruebas pasaron";
    fin <= true;
    wait;
  end process;

end architecture sim;
