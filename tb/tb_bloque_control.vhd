library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_bloque_control is
end entity tb_bloque_control;

architecture sim of tb_bloque_control is
  constant CLK_PERIOD : time := 20 ns; -- 50 MHz

  signal clk           : std_logic := '0';
  signal rst           : std_logic := '1';
  signal modo          : t_modo    := MODO_INTERP;
  signal key0_sync     : std_logic := '1';
  signal key1_sync     : std_logic := '1';
  signal col           : std_logic_vector(3 downto 0) := (others => '0');
  signal row           : std_logic_vector(3 downto 0);

  signal nota_seq      : t_nota    := (others => '0');
  signal note_on_seq   : std_logic := '0';
  signal fin_seq       : std_logic := '0';
  signal mem_llena     : std_logic := '0';
  signal n_eventos     : std_logic_vector(W_NEVENTOS-1 downto 0) := (others => '0');

  signal nota          : t_nota;
  signal note_on       : std_logic;
  signal onda          : std_logic;
  signal att           : t_att;
  signal dec           : t_dec;
  signal sus           : t_sus;
  signal rel           : t_rel;
  signal vol           : t_vol;
  signal tempo         : t_tempo;
  signal param_sel     : std_logic_vector(2 downto 0);
  signal octava        : std_logic;
  signal grabando      : std_logic;
  signal reproduciendo : std_logic;
  signal fuente        : std_logic;
  signal estado        : std_logic_vector(2 downto 0);
begin

  clk <= not clk after CLK_PERIOD / 2;

  uut : entity work.bloque_control
    generic map (
      CLK_FREQ_HZ => CLK_HZ,
      DEBOUNCE_MS => 1,
      SCAN_US     => 10
    )
    port map (
      clk           => clk,
      rst           => rst,
      modo          => modo,
      key0_sync     => key0_sync,
      key1_sync     => key1_sync,
      col           => col,
      row           => row,
      nota_seq      => nota_seq,
      note_on_seq   => note_on_seq,
      fin_seq       => fin_seq,
      mem_llena     => mem_llena,
      n_eventos     => n_eventos,
      nota          => nota,
      note_on       => note_on,
      onda          => onda,
      att           => att,
      dec           => dec,
      sus           => sus,
      rel           => rel,
      vol           => vol,
      tempo         => tempo,
      param_sel     => param_sel,
      octava        => octava,
      grabando      => grabando,
      reproduciendo => reproduciendo,
      fuente        => fuente,
      estado        => estado
    );

  stim : process
    procedure press_key(target_row : integer range 0 to 3; target_col : integer range 0 to 3; hold_time : time) is
    begin
      wait until row(target_row) = '1';
      col(target_col) <= '1';
      wait for hold_time;
      col(target_col) <= '0';
      wait for 2 ms;
    end procedure;
  begin
    -- 1. Reset inicial y valores por defecto
    rst <= '1';
    modo <= MODO_INTERP;
    wait for 200 ns;
    rst <= '0';
    wait for 100 ns;

    assert to_integer(unsigned(tempo)) = TEMPO_INICIAL
      report "Error: tempo inicial no coincide con TEMPO_INICIAL" severity failure;
    assert fuente = FUENTE_TECLADO
      report "Error: fuente inicial deberia ser teclado" severity failure;

    -- 2. Pulsar tecla en fila 0, columna 0 y verificar disparo y liberacion de note_on
    press_key(0, 0, 3 ms);
    assert note_on = '0'
      report "Error: note_on deberia volver a '0' tras soltar la tecla" severity failure;

    -- 3. Entrar a modo configuracion (MODO_CONFIG = "11"), avanzar parametro y ciclar tempo
    modo <= MODO_CONFIG;
    wait for 100 ns;
    assert estado = "101"
      report "Error: estado deberia ser 101 en configuracion" severity failure;

    -- Seleccionar param_sel = 6 (tempo) con KEY1
    for i in 1 to 6 loop
      key1_sync <= '0';
      wait for 60 ns;
      key1_sync <= '1';
      wait for 100 ns;
    end loop;
    assert to_integer(unsigned(param_sel)) = 6
      report "Error: param_sel deberia ser 6" severity failure;

    -- Incrementar tempo desde 2 -> 3 -> 0 con KEY0
    key0_sync <= '0'; wait for 60 ns; key0_sync <= '1'; wait for 100 ns;
    assert to_integer(unsigned(tempo)) = 3
      report "Error: tempo deberia pasar a 3" severity failure;

    key0_sync <= '0'; wait for 60 ns; key0_sync <= '1'; wait for 100 ns;
    assert to_integer(unsigned(tempo)) = 0
      report "Error: tempo deberia ciclar a 0" severity failure;

    -- 4. Probar modo reproduccion con eventos y conmutacion de fuente
    n_eventos <= std_logic_vector(to_unsigned(2, W_NEVENTOS));
    modo <= MODO_REPRO;
    wait for 100 ns;
    assert fuente = FUENTE_SEQ
      report "Error: fuente deberia conmutar a secuenciador en reproduccion" severity failure;

    nota_seq <= std_logic_vector(to_unsigned(9, W_NOTA)); -- A3
    note_on_seq <= '1';
    wait for 100 ns;
    assert to_integer(unsigned(nota)) = 9 and note_on = '1'
      report "Error: selector_nota no paso nota_seq/note_on_seq" severity failure;

    note_on_seq <= '0';
    modo <= MODO_INTERP;
    wait for 100 ns;

    report "tb_bloque_control: todas las pruebas pasaron" severity note;
    wait;
  end process;

end architecture sim;