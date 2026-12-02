library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_decod_teclado is
end entity tb_decod_teclado;

architecture sim of tb_decod_teclado is
    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal clk          : std_logic := '0';
    signal rst          : std_logic := '1';
    signal tecla        : std_logic_vector(3 downto 0) := (others => '0');
    signal tecla_valida : std_logic := '0';
    signal tecla_activa : std_logic := '0';

    signal nota_tec     : std_logic_vector(4 downto 0);
    signal note_on_tec  : std_logic;
    signal octava       : std_logic;
    signal btn_rec      : std_logic;
    signal btn_play     : std_logic;

    signal done         : boolean := false;

    procedure pulsar_tecla(
        constant cod      : in std_logic_vector(3 downto 0);
        constant duracion : in time;
        signal   s_tecla  : out std_logic_vector(3 downto 0);
        signal   s_valida : out std_logic;
        signal   s_activa : out std_logic
    ) is
    begin
        wait until rising_edge(clk);
        s_tecla  <= cod;
        s_activa <= '1';
        s_valida <= '1';
        wait until rising_edge(clk);
        s_valida <= '0';

        if duracion > CLK_PERIOD then
            wait for duracion - CLK_PERIOD;
        end if;

        wait until rising_edge(clk);
        s_activa <= '0';
        wait for 100 ns;
    end procedure;
begin
    clk <= not clk after CLK_PERIOD / 2 when not done else '0';

    uut : entity work.decod_teclado
        port map (
            clk          => clk,
            rst          => rst,
            tecla        => tecla,
            tecla_valida => tecla_valida,
            tecla_activa => tecla_activa,
            nota_tec     => nota_tec,
            note_on_tec  => note_on_tec,
            octava       => octava,
            btn_rec      => btn_rec,
            btn_play     => btn_play
        );

    stim_proc : process
    begin
        rst <= '1';
        tecla <= x"0";
        tecla_valida <= '0';
        tecla_activa <= '0';
        wait for 100 ns;

        wait until rising_edge(clk);
        rst <= '0';
        wait for 40 ns;

        -- 1. Octava baja ('0') y nota C# (codigo x"1" -> indice 1)
        pulsar_tecla(x"1", 120 ns, tecla, tecla_valida, tecla_activa);
        assert octava = '0' report "Error: se esperaba octava baja ('0')" severity error;
        assert unsigned(nota_tec) = 1 report "Error: se esperaba nota_tec = 1 (C#3)" severity error;
        assert note_on_tec = '0' report "Error: note_on_tec debe volver a '0' al soltar" severity error;

        -- 2. Cambiar a octava alta ('1') con tecla x"7" y tocar G# (codigo x"A" -> 8 + 12 = 20)
        pulsar_tecla(x"7", 60 ns, tecla, tecla_valida, tecla_activa);
        assert octava = '1' report "Error: se esperaba octava alta ('1')" severity error;

        pulsar_tecla(x"A", 120 ns, tecla, tecla_valida, tecla_activa);
        assert unsigned(nota_tec) = 20 report "Error: se esperaba nota_tec = 20 (G#4)" severity error;

        -- 3. Pulso de btn_rec (codigo x"B")
        pulsar_tecla(x"B", 60 ns, tecla, tecla_valida, tecla_activa);
        assert btn_rec = '0' report "Error: btn_rec debe durar un solo ciclo de reloj" severity error;

        -- 4. Pulso de btn_play (codigo x"F")
        pulsar_tecla(x"F", 60 ns, tecla, tecla_valida, tecla_activa);
        assert btn_play = '0' report "Error: btn_play debe durar un solo ciclo de reloj" severity error;

        wait for 100 ns;
        done <= true;
        report "Simulacion tb_decod_teclado completada" severity note;
        wait;
    end process;
end architecture sim;