library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_keypad is
end entity tb_keypad;

architecture sim of tb_keypad is
    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal col       : std_logic_vector(3 downto 0) := (others => '0');
    signal row       : std_logic_vector(3 downto 0);
    signal key_code  : std_logic_vector(3 downto 0);
    signal key_valid : std_logic;
    signal key_held  : std_logic;

    signal done      : boolean := false;
begin
    clk <= not clk after CLK_PERIOD / 2 when not done else '0';

    uut : entity work.keypad
        generic map (
            CLK_FREQ_HZ => 50_000_000,
            DEBOUNCE_MS => 1,
            SCAN_US     => 10
        )
        port map (
            clk       => clk,
            rst       => rst,
            col       => col,
            row       => row,
            key_code  => key_code,
            key_valid => key_valid,
            key_held  => key_held
        );

    stim_proc : process
    begin
        rst <= '1';
        col <= "0000";
        wait for 200 ns;

        rst <= '0';
        wait for 50 us;

        -- Esperar a que la fila 1 ("0010") este activa para simular tecla en col(2) -> codigo 4 + 2 = 6
        wait until row = "0010";

        -- Simular rebote mecanico al pulsar
        col <= "0100";
        wait for 8 us;
        col <= "0000";
        wait for 6 us;
        col <= "0100";
        wait for 10 us;
        col <= "0000";
        wait for 6 us;

        -- Mantener tecla estable hasta que pase el antirrebote
        col <= "0100";
        wait until rising_edge(key_valid);
        assert key_code = std_logic_vector(to_unsigned(6, 4))
            report "Codigo inesperado al pulsar fila 1, col 2"
            severity error;

        wait for 2 ms;

        -- Soltar tecla
        col <= "0000";
        wait for 2 ms;

        done <= true;
        report "Simulacion tb_keypad completada" severity note;
        wait;
    end process;
end architecture sim;