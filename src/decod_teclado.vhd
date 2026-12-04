library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity decod_teclado is
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        tecla       : in  std_logic_vector(3 downto 0); -- Codigo de tecla 0..15 (x"0"..x"F")
        tecla_valida: in  std_logic;                    -- Pulso de 1 ciclo cuando hay tecla estable
        tecla_activa: in  std_logic;                    -- '1' mientras hay tecla presionada estable
        nota_tec    : out std_logic_vector(4 downto 0); -- Indice 0..23 (octava 3: 0..11, octava 4: 12..23)
        note_on_tec : out std_logic;                    -- '1' mientras una tecla de nota esta presionada
        octava      : out std_logic;                    -- '0' = octava baja (3), '1' = octava alta (4)
        btn_rec     : out std_logic;                    -- Pulso de 1 ciclo al pulsar C
        btn_play    : out std_logic                     -- Pulso de 1 ciclo al pulsar D
    );
end entity decod_teclado;

architecture rtl of decod_teclado is
    -- Mapeo de codigo de tecla (0..15) a semitono (0..11), octava ('0'/'1') o control:
    -- Fila 1: 0->C(0),  1->C#(1), 2->D(2),   3->A(oct_baja)
    -- Fila 2: 4->D#(3), 5->E(4),  6->F(5),   7->B(oct_alta)
    -- Fila 3: 8->F#(6), 9->G(7),  10->G#(8), 11->C(rec)
    -- Fila 4: 12->A(9), 13->A#(10),14->B(11),15->D(play)
    signal semi_reg   : unsigned(3 downto 0) := (others => '0');
    signal oct_reg    : std_logic := '0'; -- '0' = octava baja (3), '1' = octava alta (4)
    signal nota_act_r : std_logic := '0';
    signal btn_rec_r  : std_logic := '0';
    signal btn_play_r : std_logic := '0';
    signal nota_full  : unsigned(4 downto 0);
begin
    nota_full   <= ("0" & semi_reg) + 12 when oct_reg = '1' else ("0" & semi_reg);
    nota_tec    <= std_logic_vector(nota_full);
    note_on_tec <= nota_act_r when tecla_activa = '1' else '0';
    octava      <= oct_reg;
    btn_rec     <= btn_rec_r;
    btn_play    <= btn_play_r;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                semi_reg   <= (others => '0');
                oct_reg    <= '0';
                nota_act_r <= '0';
                btn_rec_r  <= '0';
                btn_play_r <= '0';
            else
                btn_rec_r  <= '0';
                btn_play_r <= '0';

                if tecla_activa = '0' then
                    nota_act_r <= '0';
                end if;

                if tecla_valida = '1' then
                    case tecla is
                        when x"0" => semi_reg <= to_unsigned(0, 4);  nota_act_r <= '1'; -- C
                        when x"1" => semi_reg <= to_unsigned(1, 4);  nota_act_r <= '1'; -- C#
                        when x"2" => semi_reg <= to_unsigned(2, 4);  nota_act_r <= '1'; -- D
                        when x"3" => oct_reg  <= '0';                 nota_act_r <= '0'; -- Octava baja
                        when x"4" => semi_reg <= to_unsigned(3, 4);  nota_act_r <= '1'; -- D#
                        when x"5" => semi_reg <= to_unsigned(4, 4);  nota_act_r <= '1'; -- E
                        when x"6" => semi_reg <= to_unsigned(5, 4);  nota_act_r <= '1'; -- F
                        when x"7" => oct_reg  <= '1';                 nota_act_r <= '0'; -- Octava alta
                        when x"8" => semi_reg <= to_unsigned(6, 4);  nota_act_r <= '1'; -- F#
                        when x"9" => semi_reg <= to_unsigned(7, 4);  nota_act_r <= '1'; -- G
                        when x"A" => semi_reg <= to_unsigned(8, 4);  nota_act_r <= '1'; -- G#
                        when x"B" => btn_rec_r <= '1';                nota_act_r <= '0'; -- Grabar/detener
                        when x"C" => semi_reg <= to_unsigned(9, 4);  nota_act_r <= '1'; -- A
                        when x"D" => semi_reg <= to_unsigned(10, 4); nota_act_r <= '1'; -- A#
                        when x"E" => semi_reg <= to_unsigned(11, 4); nota_act_r <= '1'; -- B
                        when x"F" => btn_play_r <= '1';               nota_act_r <= '0'; -- Reproducir/detener
                        when others => null;
                    end case;
                end if;
            end if;
        end if;
    end process;
end architecture rtl;