library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity selector_nota is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        fuente       : in  std_logic; -- '0': teclado, '1': secuenciador
        nota_tec     : in  std_logic_vector(4 downto 0);
        note_on_tec  : in  std_logic;
        nota_seq     : in  std_logic_vector(4 downto 0);
        note_on_seq  : in  std_logic;
        nota         : out std_logic_vector(4 downto 0);
        note_on      : out std_logic
    );
end entity selector_nota;

architecture rtl of selector_nota is
    signal nota_act_s   : std_logic_vector(4 downto 0);
    signal note_on_act_s: std_logic;
    signal ultima_nota_r: std_logic_vector(4 downto 0) := (others => '0');
begin
    -- Selecciona la entrada activa segun la fuente indicada por fsm_control
    nota_act_s    <= nota_seq when fuente = '1' else nota_tec;
    note_on_act_s <= note_on_seq when fuente = '1' else note_on_tec;

    process (clk, rst)
    begin
        if rst = '1' then
            ultima_nota_r <= (others => '0');
            note_on       <= '0';
        elsif rising_edge(clk) then
            note_on <= note_on_act_s;
            if note_on_act_s = '1' then
                ultima_nota_r <= nota_act_s;
            end if;
        end if;
    end process;

    nota <= ultima_nota_r;
end architecture rtl;