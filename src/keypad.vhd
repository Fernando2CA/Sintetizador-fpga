library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity keypad is
    generic (
        CLK_FREQ_HZ : positive := 50_000_000;
        DEBOUNCE_MS : positive := 20;
        SCAN_US     : positive := 250
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic; -- Reset sincrono activo en '1'
        col       : in  std_logic_vector(3 downto 0);
        row       : out std_logic_vector(3 downto 0);
        key_code  : out std_logic_vector(3 downto 0);
        key_valid : out std_logic;
        key_held  : out std_logic
    );
end entity keypad;

architecture rtl of keypad is
    constant SCAN_CYCLES     : natural := (CLK_FREQ_HZ / 1_000_000) * SCAN_US;
    constant DEBOUNCE_CYCLES : natural := (CLK_FREQ_HZ / 1_000) * DEBOUNCE_MS;

    signal scan_cnt     : natural range 0 to SCAN_CYCLES := 0;
    signal row_idx      : integer range 0 to 3 := 0;
    signal row_reg      : std_logic_vector(3 downto 0) := "0001";

    signal col_ff1      : std_logic_vector(3 downto 0) := (others => '0');
    signal col_ff2      : std_logic_vector(3 downto 0) := (others => '0');

    signal raw_pressed  : std_logic := '0';
    signal raw_code     : std_logic_vector(3 downto 0) := (others => '0');

    signal stable_state : std_logic := '0';
    signal stable_code  : std_logic_vector(3 downto 0) := (others => '0');
    signal db_cnt       : natural range 0 to DEBOUNCE_CYCLES := 0;

    signal valid_reg    : std_logic := '0';
    signal code_reg     : std_logic_vector(3 downto 0) := (others => '0');
begin
    row       <= row_reg;
    key_code  <= code_reg;
    key_valid <= valid_reg;
    key_held  <= stable_state;

    -- Sincronizacion de entradas de columnas al dominio de clk
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                col_ff1 <= (others => '0');
                col_ff2 <= (others => '0');
            else
                col_ff1 <= col;
                col_ff2 <= col_ff1;
            end if;
        end if;
    end process;

    -- Barrido ciclico de filas y decodificacion de tecla activa en alto
    process (clk)
        variable v_code    : std_logic_vector(3 downto 0);
        variable v_pressed : std_logic;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                scan_cnt    <= 0;
                row_idx     <= 0;
                row_reg     <= "0001";
                raw_pressed <= '0';
                raw_code    <= (others => '0');
            else
                if scan_cnt >= SCAN_CYCLES - 1 then
                    scan_cnt <= 0;

                    v_pressed := '0';
                    v_code    := (others => '0');

                    if col_ff2(0) = '1' then
                        v_pressed := '1';
                        v_code    := std_logic_vector(to_unsigned(row_idx * 4 + 0, 4));
                    elsif col_ff2(1) = '1' then
                        v_pressed := '1';
                        v_code    := std_logic_vector(to_unsigned(row_idx * 4 + 1, 4));
                    elsif col_ff2(2) = '1' then
                        v_pressed := '1';
                        v_code    := std_logic_vector(to_unsigned(row_idx * 4 + 2, 4));
                    elsif col_ff2(3) = '1' then
                        v_pressed := '1';
                        v_code    := std_logic_vector(to_unsigned(row_idx * 4 + 3, 4));
                    end if;

                    if v_pressed = '1' then
                        raw_pressed <= '1';
                        raw_code    <= v_code;
                    elsif raw_pressed = '1' and
                          row_idx = to_integer(unsigned(raw_code(3 downto 2))) then
                        raw_pressed <= '0';          -- se soltó: solo lo detecta su propia fila
                    end if;

                    if row_idx = 3 then
                        row_idx <= 0;
                        row_reg <= "0001";
                    else
                        row_idx <= row_idx + 1;
                        case row_idx + 1 is
                            when 0      => row_reg <= "0001";
                            when 1      => row_reg <= "0010";
                            when 2      => row_reg <= "0100";
                            when others => row_reg <= "1000";
                        end case;
                    end if;
                else
                    scan_cnt <= scan_cnt + 1;
                end if;
            end if;
        end if;
    end process;

    -- Antirrebote y generacion de pulso key_valid de 1 ciclo
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                stable_state <= '0';
                stable_code  <= (others => '0');
                db_cnt       <= 0;
                valid_reg    <= '0';
                code_reg     <= (others => '0');
            else
                valid_reg <= '0';

                if (raw_pressed = stable_state) and (raw_code = stable_code) then
                    db_cnt <= 0;
                else
                    if db_cnt >= DEBOUNCE_CYCLES - 1 then
                        db_cnt       <= 0;
                        stable_state <= raw_pressed;
                        stable_code  <= raw_code;

                        if raw_pressed = '1' then
                            code_reg  <= raw_code;
                            valid_reg <= '1';
                        end if;
                    else
                        db_cnt <= db_cnt + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture rtl;