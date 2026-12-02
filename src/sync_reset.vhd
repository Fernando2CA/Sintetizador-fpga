library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity sync_reset is
    generic (
        -- Por defecto 1 ms (50,000 ciclos a 50 MHz); en testbench se puede reducir
        CICLOS_RESET : natural := CLK_HZ / 1000
    );
    port (
        clk       : in  std_logic;
        sw_in     : in  std_logic_vector(9 downto 0);
        key_in    : in  std_logic_vector(1 downto 0);
        fila_in   : in  std_logic_vector(3 downto 0);
        rst       : out std_logic;
        sw_sync   : out std_logic_vector(9 downto 0);
        key_sync  : out std_logic_vector(1 downto 0);
        fila_sync : out std_logic_vector(3 downto 0)
    );
end entity sync_reset;

architecture rtl of sync_reset is
    signal sw_ff1, sw_ff2     : std_logic_vector(9 downto 0) := (others => '0');
    signal key_ff1, key_ff2   : std_logic_vector(1 downto 0) := (others => '1');
    signal fila_ff1, fila_ff2 : std_logic_vector(3 downto 0) := (others => '1');

    signal cnt_rst : natural range 0 to CICLOS_RESET := 0;
    signal rst_reg : std_logic := '1';
begin

    process(clk)
    begin
        if rising_edge(clk) then
            sw_ff1   <= sw_in;
            sw_ff2   <= sw_ff1;

            key_ff1  <= key_in;
            key_ff2  <= key_ff1;

            fila_ff1 <= fila_in;
            fila_ff2 <= fila_ff1;

            if cnt_rst < CICLOS_RESET then
                cnt_rst <= cnt_rst + 1;
                rst_reg <= '1';
            else
                rst_reg <= '0';
            end if;
        end if;
    end process;

    rst       <= rst_reg;
    sw_sync   <= sw_ff2;
    key_sync  <= key_ff2;
    fila_sync <= fila_ff2;

end architecture rtl;