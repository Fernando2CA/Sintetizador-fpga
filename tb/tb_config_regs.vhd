library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_config_regs is
end entity tb_config_regs;

architecture sim of tb_config_regs is
    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal clk        : std_logic := '0';
    signal rst        : std_logic := '1';
    signal modo       : std_logic_vector(1 downto 0) := "00";
    signal key0_sync  : std_logic := '1';
    signal key1_sync  : std_logic := '1';

    signal param_sel  : std_logic_vector(2 downto 0);
    signal att        : std_logic_vector(4 downto 0);
    signal dec        : std_logic_vector(1 downto 0);
    signal sus        : std_logic_vector(1 downto 0);
    signal rel        : std_logic_vector(1 downto 0);
    signal onda       : std_logic;
    signal vol        : std_logic_vector(2 downto 0);
    signal tempo      : std_logic_vector(1 downto 0);

    signal done       : boolean := false;

    procedure pulsar_boton(
        signal s_btn : out std_logic
    ) is
    begin
        wait until rising_edge(clk);
        s_btn <= '0';
        wait for 60 ns;
        wait until rising_edge(clk);
        s_btn <= '1';
        wait for 80 ns;
    end procedure;
begin
    clk <= not clk after CLK_PERIOD / 2 when not done else '0';

    uut : entity work.config_regs
        port map (
            clk       => clk,
            rst       => rst,
            modo      => modo,
            key0_sync => key0_sync,
            key1_sync => key1_sync,
            param_sel => param_sel,
            att       => att,
            dec       => dec,
            sus       => sus,
            rel       => rel,
            onda      => onda,
            vol       => vol,
            tempo     => tempo
        );

    stim_proc : process
    begin
        rst       <= '1';
        modo      <= "00";
        key0_sync <= '1';
        key1_sync <= '1';
        wait for 100 ns;

        wait until rising_edge(clk);
        rst <= '0';
        wait for 40 ns;

        -- 1. Verificar valores iniciales tras el reset
        assert unsigned(param_sel) = 0 report "Error: param_sel inicial debe ser 0" severity error;
        assert unsigned(att) = 11       report "Error: att inicial debe ser 11" severity error;
        assert unsigned(dec) = 1        report "Error: dec inicial debe ser 1" severity error;
        assert unsigned(sus) = 2        report "Error: sus inicial debe ser 2" severity error;
        assert unsigned(rel) = 1        report "Error: rel inicial debe ser 1" severity error;
        assert onda = '0'               report "Error: onda inicial debe ser '0'" severity error;
        assert unsigned(vol) = 3        report "Error: vol inicial debe ser 3" severity error;
        assert unsigned(tempo) = 3      report "Error: tempo inicial debe ser 3" severity error;

        -- 2. Fuera de modo Configuracion ("00"), los botones no deben cambiar nada
        pulsar_boton(key1_sync);
        pulsar_boton(key0_sync);
        assert unsigned(param_sel) = 0 report "Error: param_sel cambio fuera de modo 11" severity error;
        assert unsigned(att) = 11      report "Error: att cambio fuera de modo 11" severity error;

        -- 3. Entrar a modo Configuracion ("11") y probar Attack (param 0, max 23 -> wrap a 0)
        modo <= "11";
        wait for 40 ns;
        for i in 1 to 13 loop
            pulsar_boton(key0_sync); -- 11 + 13 = 24 -> wrap a 0
        end loop;
        assert unsigned(att) = 0 report "Error: att debio hacer wrap-around a 0" severity error;

        -- 4. Avanzar parametro a Decay (1) y probar wrap de 2 bits (1 -> 2 -> 3 -> 0)
        pulsar_boton(key1_sync);
        assert unsigned(param_sel) = 1 report "Error: param_sel debio pasar a 1 (Decay)" severity error;
        pulsar_boton(key0_sync); -- 2
        pulsar_boton(key0_sync); -- 3
        pulsar_boton(key0_sync); -- 0
        assert unsigned(dec) = 0 report "Error: dec debio volver a 0" severity error;

        -- 5. Avanzar a Sustain (2), Release (3), Onda (4), Volumen (5) y Tempo (6)
        pulsar_boton(key1_sync); -- param 2 (sus)
        pulsar_boton(key0_sync); -- sus: 2 -> 3
        assert unsigned(sus) = 3 report "Error: sus debio ser 3" severity error;

        pulsar_boton(key1_sync); -- param 3 (rel)
        pulsar_boton(key0_sync); -- rel: 1 -> 2
        assert unsigned(rel) = 2 report "Error: rel debio ser 2" severity error;

        pulsar_boton(key1_sync); -- param 4 (onda)
        pulsar_boton(key0_sync); -- onda: '0' -> '1'
        assert onda = '1' report "Error: onda debio cambiar a '1'" severity error;

        pulsar_boton(key1_sync); -- param 5 (vol)
        pulsar_boton(key0_sync); -- vol: 3 -> 4
        pulsar_boton(key0_sync); -- vol: 4 -> 0
        assert unsigned(vol) = 0 report "Error: vol debio volver a 0 tras 4" severity error;

        pulsar_boton(key1_sync); -- param 6 (tempo)
        pulsar_boton(key0_sync); -- tempo: 3 -> 1
        assert unsigned(tempo) = 1 report "Error: tempo debio volver a 1 tras 3" severity error;

        -- 6. Ciclar param_sel de 6 de vuelta a 0 y salir de modo 11 conservando valores
        pulsar_boton(key1_sync);
        assert unsigned(param_sel) = 0 report "Error: param_sel debio volver a 0 tras 6" severity error;

        modo <= "01";
        wait for 40 ns;
        pulsar_boton(key0_sync);
        assert unsigned(att) = 0 report "Error: att cambio al salir de modo 11" severity error;

        wait for 100 ns;
        done <= true;
        report "Simulacion tb_config_regs completada" severity note;
        wait;
    end process;
end architecture sim;