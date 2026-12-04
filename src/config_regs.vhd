library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity config_regs is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        modo       : in  t_modo;                        -- MODO_CONFIG ("11") = Configuracion
        key0_sync  : in  std_logic;                     -- KEY0 sincronizado (activo en bajo: '0' al pulsar)
        key1_sync  : in  std_logic;                     -- KEY1 sincronizado (activo en bajo: '0' al pulsar)
        param_sel  : out std_logic_vector(2 downto 0);  -- 0:A, 1:d, 2:S, 3:r, 4:o, 5:U, 6:t
        att        : out t_att;                         -- 0..23, inicial ATT_INICIAL (11)
        dec        : out t_dec;                         -- 0..3,  inicial DEC_INICIAL (1)
        sus        : out t_sus;                         -- 0..3,  inicial SUS_INICIAL (2)
        rel        : out t_rel;                         -- 0..3,  inicial REL_INICIAL (1)
        onda       : out std_logic;                     -- 0..1,  inicial ONDA_INICIAL ('0')
        vol        : out t_vol;                         -- 0..4,  inicial VOL_INICIAL (3)
        tempo      : out t_tempo                        -- 0..3,  inicial TEMPO_INICIAL (2)
    );
end entity config_regs;

architecture rtl of config_regs is
    constant ONDA_RST_VAL : std_logic := std_logic(to_unsigned(ONDA_INICIAL, 1)(0));

    signal key0_prev  : std_logic := '1';
    signal key1_prev  : std_logic := '1';
    signal inc_pulse  : std_logic;
    signal next_pulse : std_logic;

    signal sel_r      : unsigned(2 downto 0) := to_unsigned(0, 3);
    signal att_r      : unsigned(W_ATT-1 downto 0) := to_unsigned(ATT_INICIAL, W_ATT);
    signal dec_r      : unsigned(W_DEC-1 downto 0) := to_unsigned(DEC_INICIAL, W_DEC);
    signal sus_r      : unsigned(W_SUS-1 downto 0) := to_unsigned(SUS_INICIAL, W_SUS);
    signal rel_r      : unsigned(W_REL-1 downto 0) := to_unsigned(REL_INICIAL, W_REL);
    signal onda_r     : std_logic := ONDA_RST_VAL;
    signal vol_r      : unsigned(W_VOL-1 downto 0) := to_unsigned(VOL_INICIAL, W_VOL);
    signal tempo_r    : unsigned(W_TEMPO-1 downto 0) := to_unsigned(TEMPO_INICIAL, W_TEMPO);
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
                att_r     <= to_unsigned(ATT_INICIAL, W_ATT);
                dec_r     <= to_unsigned(DEC_INICIAL, W_DEC);
                sus_r     <= to_unsigned(SUS_INICIAL, W_SUS);
                rel_r     <= to_unsigned(REL_INICIAL, W_REL);
                onda_r    <= ONDA_RST_VAL;
                vol_r     <= to_unsigned(VOL_INICIAL, W_VOL);
                tempo_r   <= to_unsigned(TEMPO_INICIAL, W_TEMPO);
            else
                key0_prev <= key0_sync;
                key1_prev <= key1_sync;

                if modo = MODO_CONFIG then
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
                                if att_r >= to_unsigned(23, W_ATT) then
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
                                if vol_r >= to_unsigned(4, W_VOL) then
                                    vol_r <= (others => '0');
                                else
                                    vol_r <= vol_r + 1;
                                end if;
                            when 6 =>
                                if tempo_r >= to_unsigned(3, W_TEMPO) then
                                    tempo_r <= (others => '0');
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