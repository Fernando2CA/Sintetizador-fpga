library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_selector_nota is
end entity tb_selector_nota;

architecture sim of tb_selector_nota is
    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal clk         : std_logic := '0';
    signal rst         : std_logic := '1';
    signal fuente      : std_logic := '0';
    signal nota_tec    : std_logic_vector(4 downto 0) := (others => '0');
    signal note_on_tec : std_logic := '0';
    signal nota_seq    : std_logic_vector(4 downto 0) := (others => '0');
    signal note_on_seq : std_logic := '0';

    signal nota        : std_logic_vector(4 downto 0);
    signal note_on     : std_logic;

    signal done        : boolean := false;
begin
    clk <= not clk after CLK_PERIOD / 2 when not done else '0';

    uut : entity work.selector_nota
        port map (
            clk         => clk,
            rst         => rst,
            fuente      => fuente,
            nota_tec    => nota_tec,
            note_on_tec => note_on_tec,
            nota_seq    => nota_seq,
            note_on_seq => note_on_seq,
            nota        => nota,
            note_on     => note_on
        );

    stim_proc : process
    begin
        rst         <= '1';
        fuente      <= '0';
        nota_tec    <= std_logic_vector(to_unsigned(0, 5));  -- C3
        note_on_tec <= '0';
        nota_seq    <= std_logic_vector(to_unsigned(21, 5)); -- A4
        note_on_seq <= '0';
        wait for 60 ns;

        wait until rising_edge(clk);
        rst <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;

        -- 1. Tras reset, nota y note_on deben iniciar en 0
        assert unsigned(nota) = 0 report "Error: nota inicial debe ser 0" severity error;
        assert note_on = '0'      report "Error: note_on inicial debe ser '0'" severity error;

        -- 2. Con fuente = '0' (teclado), presionar nota 9 (A3) y verificar activacion
        nota_tec    <= std_logic_vector(to_unsigned(9, 5));
        note_on_tec <= '1';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert unsigned(nota) = 9 report "Error: nota debio ser 9 (A3) desde teclado" severity error;
        assert note_on = '1'      report "Error: note_on debio ser '1' con tecla presionada" severity error;

        -- 3. Soltar tecla (note_on_tec = '0') y comprobar que nota conserva el valor 9
        note_on_tec <= '0';
        nota_tec    <= std_logic_vector(to_unsigned(0, 5));
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert note_on = '0'      report "Error: note_on debio volver a '0' al soltar tecla" severity error;
        assert unsigned(nota) = 9 report "Error: nota debio conservarse en 9 al soltar tecla" severity error;

        -- 4. Mientras fuente = '0', cambios en nota_seq / note_on_seq no deben afectar salida
        nota_seq    <= std_logic_vector(to_unsigned(23, 5)); -- B4
        note_on_seq <= '1';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert note_on = '0'      report "Error: fuente '0' no debe tomar note_on_seq" severity error;
        assert unsigned(nota) = 9 report "Error: fuente '0' no debe tomar nota_seq" severity error;

        -- 5. Cambiar a fuente = '1' (secuenciador) y verificar nota 23 (B4) activa
        fuente <= '1';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert unsigned(nota) = 23 report "Error: nota debio ser 23 (B4) desde secuenciador" severity error;
        assert note_on = '1'       report "Error: note_on debio ser '1' en evento de secuenciador" severity error;

        -- 6. Terminar evento de secuenciador y verificar retencion de nota 23
        note_on_seq <= '0';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert note_on = '0'       report "Error: note_on debio pasar a '0' al terminar evento" severity error;
        assert unsigned(nota) = 23 report "Error: nota debio conservarse en 23 tras evento" severity error;

        wait for 60 ns;
        done <= true;
        report "Simulacion tb_selector_nota completada" severity note;
        wait;
    end process;
end architecture sim;