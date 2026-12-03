library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity config_regs is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        modo       : in  std_logic_vector(1 downto 0); -- "11" = Configuracion
        key0_sync  : in  std_logic; -- KEY0 sincronizado (activo en bajo: '0' al pulsar)
        key1_sync  : in  std_logic; -- KEY1 sincronizado (activo en bajo: '0' al pulsar)
        param_sel  : out std_logic_vector(2 downto 0); -- 0:A, 1:d, 2:S, 3:r, 4:o, 5:U, 6:t
        att        : out std_logic_vector(4 downto 0); -- 0..23, inicial 11 (100 ms)
        dec        : out std_logic_vector(1 downto 0); -- 0..3,  inicial 1  (150 ms)
        sus        : out std_logic_vector(1 downto 0); -- 0..3,  inicial 2  (75%)
        rel        : out std_logic_vector(1 downto 0); -- 0..3,  inicial 1  (200 ms)
        onda       : out std_logic;                    -- 0..1,  inicial '0' (cuadrada)
        vol        : out std_logic_vector(2 downto 0); -- 0..4,  inicial 3
        tempo      : out std_logic_vector(1 downto 0)  -- 1..4 (1,2,3 en 2 bits o ajusta codificacion)
    );
end entity config_regs;

architecture rtl of config_regs is
    signal key0_prev  : std_logic := '1';
    signal key1_prev  : std_logic := '1';
    signal inc_pulse  : std_logic;
    signal next_pulse : std_logic;

    signal sel_r      : unsigned(2 downto 0) := to_unsigned(0, 3);
    signal att_r      : unsigned(4 downto 0) := to_unsigned(11, 5);
    signal dec_r      : unsigned(1 downto 0) := to_unsigned(1, 2);
    signal sus_r      : unsigned(1 downto 0) := to_unsigned(2, 2);
    signal rel_r      : unsigned(1 downto 0) := to_unsigned(1, 2);
    signal onda_r     : std_logic := '0';
    signal vol_r      : unsigned(2 downto 0) := to_unsigned(3, 3);
    signal tempo_r    : unsigned(1 downto 0) := to_unsigned(3, 2);
begin
    next_pulse <= '1' when (key1_prev = '1' and key1_sync = '0') else '0';
    inc_pulse  <= '1' when (key0_prev = '1' and key0_sync = '0') else '0';

    param_sel <= std_logic_vector(sel_r);
    att       <= std_logic_vector(att_r);
    dec       <= std_logic_vector(dec_r);
    sus       <= std_logic_vector(sus_r);
    rel       <= std_logic_vector(rel_r);
    onda      <= onda_r;
    vol       <= std_logic_vector(vol_r);
    tempo     <= std_logic_vector(tempo_r);

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                key0_prev <= '1';
                key1_prev <= '1';
                sel_r     <= to_unsigned(0, 3);
                att_r     <= to_unsigned(11, 5);
                dec_r     <= to_unsigned(1, 2);
                sus_r     <= to_unsigned(2, 2);
                rel_r     <= to_unsigned(1, 2);
                onda_r    <= '0';
                vol_r     <= to_unsigned(3, 3);
                tempo_r   <= to_unsigned(3, 2);
            else
                key0_prev <= key0_sync;
                key1_prev <= key1_sync;

                if modo = "11" then
                    if next_pulse = '1' then
                        if sel_r = to_unsigned(6, 3) then
                            sel_r <= to_unsigned(0, 3);
                        else
                            sel_r <= sel_r + 1;
                        end if;
                    end if;

                    if inc_pulse = '1' then
                        case to_integer(sel_r) is
                            when 0 =>
                                if att_r >= to_unsigned(23, 5) then
                                    att_r <= (others => '0');
                                else
                                    att_r <= att_r + 1;
                                end if;
                            when 1 =>
                                dec_r <= dec_r + 1;
                            when 2 =>
                                sus_r <= sus_r + 1;
                            when 3 =>
                                rel_r <= rel_r + 1;
                            when 4 =>
                                onda_r <= not onda_r;
                            when 5 =>
                                if vol_r >= to_unsigned(4, 3) then
                                    vol_r <= (others => '0');
                                else
                                    vol_r <= vol_r + 1;
                                end if;
                            when 6 =>
                                if tempo_r >= to_unsigned(3, 2) then
                                    tempo_r <= to_unsigned(1, 2);
                                else
                                    tempo_r <= tempo_r + 1;
                                end if;
                            when others =>
                                null;
                        end case;
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture rtl;