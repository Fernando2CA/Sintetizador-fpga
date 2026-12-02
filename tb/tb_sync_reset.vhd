library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_sync_reset is
end entity tb_sync_reset;

architecture sim of tb_sync_reset is
    constant SIM_CICLOS_RESET : natural := 10;
    constant CLK_PERIOD       : time := 20 ns; -- 50 MHz

    signal clk       : std_logic := '0';
    signal sw_in     : std_logic_vector(9 downto 0) := (others => '0');
    signal key_in    : std_logic_vector(1 downto 0) := (others => '1');
    signal fila_in   : std_logic_vector(3 downto 0) := (others => '1');

    signal rst       : std_logic;
    signal sw_sync   : std_logic_vector(9 downto 0);
    signal key_sync  : std_logic_vector(1 downto 0);
    signal fila_sync : std_logic_vector(3 downto 0);
begin

    uut: entity work.sync_reset
        generic map (
            CICLOS_RESET => SIM_CICLOS_RESET
        )
        port map (
            clk       => clk,
            sw_in     => sw_in,
            key_in    => key_in,
            fila_in   => fila_in,
            rst       => rst,
            sw_sync   => sw_sync,
            key_sync  => key_sync,
            fila_sync => fila_sync
        );

    clk_proc: process
    begin
        clk <= '0';
        wait for CLK_PERIOD / 2;
        clk <= '1';
        wait for CLK_PERIOD / 2;
    end process;

    stim_proc: process
    begin
        -- 1. Verificar reset activo al arranque
        wait for 1 ns;
        assert rst = '1'
            report "Error: rst deberia iniciar en '1'"
            severity error;

        -- Esperar a que termine el conteo de reset
        for i in 1 to SIM_CICLOS_RESET + 2 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert rst = '0'
            report "Error: rst deberia desactivarse ('0') tras CICLOS_RESET"
            severity error;

        -- 2. Probar retardo de 2 ciclos en sw_in (ej. SW9:SW8 = "11")
        sw_in <= "1100000000";
        wait until rising_edge(clk);
        wait for 1 ns;
        assert sw_sync(9 downto 8) = "00"
            report "Error: sw_sync no debe cambiar en el primer flanco"
            severity error;

        wait until rising_edge(clk);
        wait for 1 ns;
        assert sw_sync(9 downto 8) = "11"
            report "Error: sw_sync debio actualizarse tras 2 flancos de reloj"
            severity error;

        -- 3. Probar sincronizacion de key_in y fila_in
        key_in(0)  <= '0';
        fila_in(1) <= '0';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert key_sync(0) = '0'
            report "Error: key_sync(0) debio sincronizarse en '0'"
            severity error;
        assert fila_sync(1) = '0'
            report "Error: fila_sync(1) debio sincronizarse en '0'"
            severity error;

        report "tb_sync_reset: todas las pruebas pasaron";
        wait;
    end process;

end architecture sim;