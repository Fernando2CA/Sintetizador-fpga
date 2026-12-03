library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fsm_control is
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        modo          : in  std_logic_vector(1 downto 0);
        btn_rec       : in  std_logic;
        btn_play      : in  std_logic;
        fin_seq       : in  std_logic;
        mem_llena     : in  std_logic;
        n_eventos     : in  std_logic_vector(6 downto 0);
        grabando      : out std_logic;
        reproduciendo : out std_logic;
        fuente        : out std_logic;
        estado        : out std_logic_vector(2 downto 0)
    );
end entity fsm_control;

architecture rtl of fsm_control is
    type t_estado is (
        ST_INTERPRETACION,
        ST_GRAB_ESPERA,
        ST_GRABANDO,
        ST_REPRO_ESPERA,
        ST_REPRODUCIENDO,
        ST_CONFIGURACION
    );

    signal estado_act_r : t_estado := ST_INTERPRETACION;
    signal modo_ant_r   : std_logic_vector(1 downto 0) := "00";
begin
    process (clk, rst)
    begin
        if rst = '1' then
            estado_act_r <= ST_INTERPRETACION;
            modo_ant_r   <= "00";
        elsif rising_edge(clk) then
            modo_ant_r <= modo;

            -- Si cambia SW9:SW8, transicion directa al estado base del nuevo modo
            if modo /= modo_ant_r then
                case modo is
                    when "00" =>
                        estado_act_r <= ST_INTERPRETACION;
                    when "01" =>
                        estado_act_r <= ST_GRAB_ESPERA;
                    when "10" =>
                        estado_act_r <= ST_REPRO_ESPERA;
                    when others =>
                        estado_act_r <= ST_CONFIGURACION;
                end case;
            else
                case estado_act_r is
                    when ST_INTERPRETACION =>
                        if modo = "01" then
                            estado_act_r <= ST_GRAB_ESPERA;
                        elsif modo = "10" then
                            estado_act_r <= ST_REPRO_ESPERA;
                        elsif modo = "11" then
                            estado_act_r <= ST_CONFIGURACION;
                        end if;

                    when ST_GRAB_ESPERA =>
                        if btn_rec = '1' then
                            estado_act_r <= ST_GRABANDO;
                        end if;

                    when ST_GRABANDO =>
                        if btn_rec = '1' or mem_llena = '1' then
                            estado_act_r <= ST_GRAB_ESPERA;
                        end if;

                    when ST_REPRO_ESPERA =>
                        if btn_play = '1' and unsigned(n_eventos) > 0 then
                            estado_act_r <= ST_REPRODUCIENDO;
                        end if;

                    when ST_REPRODUCIENDO =>
                        if btn_play = '1' or fin_seq = '1' then
                            estado_act_r <= ST_REPRO_ESPERA;
                        end if;

                    when ST_CONFIGURACION =>
                        null;
                end case;
            end if;
        end if;
    end process;

    -- Salidas tipo Moore segun estado actual (Tabla 6)
    with estado_act_r select
        grabando <= '1' when ST_GRABANDO,
                    '0' when others;

    with estado_act_r select
        reproduciendo <= '1' when ST_REPRODUCIENDO,
                         '0' when others;

    with estado_act_r select
        fuente <= '1' when ST_REPRO_ESPERA | ST_REPRODUCIENDO,
                  '0' when others;

    with estado_act_r select
        estado <= "000" when ST_INTERPRETACION,
                  "001" when ST_GRAB_ESPERA,
                  "010" when ST_GRABANDO,
                  "011" when ST_REPRO_ESPERA,
                  "100" when ST_REPRODUCIENDO,
                  "101" when ST_CONFIGURACION,
                  "000" when others;
end architecture rtl;