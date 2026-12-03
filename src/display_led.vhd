-- display_led.vhd
-- Decodificador de los 6 displays de 7 segmentos (HEX5..HEX0, activos en bajo) y
-- de los 10 LEDs (LEDR9..LEDR0), segun la seccion 5.7 del documento. Combinacional.
--
--  Modo   HEX5      HEX4     HEX3        HEX2..HEX0
--  00     letra     octava   '-' si #    tempo en BPM (solo si sw3 = 1)
--  01     r         E        C           HEX2 apagado, HEX1:0 = eventos grabados (00 a 64)
--  10     P         L        y           HEX2 apagado, HEX1:0 = evento actual   (00 a 63)
--  11     parametro apagado  apagado     HEX1:0 = valor (Attack con 2 digitos)
--
-- La octava se obtiene de la nota (0 a 11 = octava 3, 12 a 23 = octava 4).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity display_led is
  port (
    modo          : in  t_modo;
    nota          : in  t_nota;               -- ultima nota (de selector_nota)
    note_on       : in  std_logic;            -- nota sonando
    sw2           : in  std_logic;            -- tremolo
    sw3           : in  std_logic;            -- metronomo
    led_metro     : in  std_logic;            -- pulso del metronomo
    param         : in  t_param;              -- parametro activo (config_regs)
    att           : in  t_att;
    dec           : in  t_dec;
    sus           : in  t_sus;
    rel           : in  t_rel;
    onda          : in  std_logic;
    vol           : in  t_vol;
    tempo         : in  t_tempo;              -- 0..3 (se muestra como 1..4 en Configuracion)
    grabando      : in  std_logic;
    reproduciendo : in  std_logic;
    n_eventos     : in  t_neventos;
    evento_actual : in  t_dir;
    hex0          : out t_seg7;
    hex1          : out t_seg7;
    hex2          : out t_seg7;
    hex3          : out t_seg7;
    hex4          : out t_seg7;
    hex5          : out t_seg7;
    ledr          : out std_logic_vector(9 downto 0)
  );
end entity display_led;

architecture rtl of display_led is
begin

  process (modo, nota, param, att, dec, sus, rel, onda, vol, tempo, sw3,
           n_eventos, evento_actual)
    type t_car6 is array (0 to 5) of character;   -- indice 0 = HEX0 ... 5 = HEX5
    variable c      : t_car6;
    variable idx    : natural;
    variable pc     : natural;
    variable v      : natural;
    variable bpm    : natural;
    variable cen    : natural;
    variable resto  : natural;
    variable dec_d  : natural;
  begin
    c := (others => ' ');
    idx := to_integer(unsigned(nota));

    case modo is

      when MODO_INTERP =>
        if idx <= 23 then
          pc := pc_nota(idx);
          c(5) := letra_nota(pc);
          if idx >= 12 then c(4) := '4'; else c(4) := '3'; end if;
          if es_sostenida(pc) then c(3) := '-'; end if;
        else
          c(5) := '-';
        end if;
        if sw3 = '1' then                       -- tempo en HEX2:HEX0 (sin ceros a la izquierda)
          bpm := bpm_de_tempo(to_integer(unsigned(tempo)));
          if bpm >= 100 then cen := 1; else cen := 0; end if;
          resto := bpm - 100 * cen;                 -- 0 a 99
          if cen > 0 then c(2) := digito(cen); end if;
          dec_d := div10(resto);
          if cen > 0 or dec_d > 0 then c(1) := digito(dec_d); end if;
          c(0) := digito(mod10(resto));
        end if;

      when MODO_GRAB =>
        c(5) := 'r';  c(4) := 'E';  c(3) := 'C';
        v := to_integer(unsigned(n_eventos));
        if v > 99 then v := 99; end if;
        c(1) := digito(div10(v));
        c(0) := digito(mod10(v));

      when MODO_REPRO =>
        c(5) := 'P';  c(4) := 'L';  c(3) := 'y';
        v := to_integer(unsigned(evento_actual));
        c(1) := digito(div10(v));
        c(0) := digito(mod10(v));

      when others =>                            -- Configuracion
        if    param = PARAM_ATT   then c(5) := 'A';  v := to_integer(unsigned(att));
        elsif param = PARAM_DEC   then c(5) := 'd';  v := to_integer(unsigned(dec));
        elsif param = PARAM_SUS   then c(5) := 'S';  v := to_integer(unsigned(sus));
        elsif param = PARAM_REL   then c(5) := 'r';  v := to_integer(unsigned(rel));
        elsif param = PARAM_ONDA  then c(5) := 'o';  if onda = '1' then v := 1; else v := 0; end if;
        elsif param = PARAM_VOL   then c(5) := 'U';  v := to_integer(unsigned(vol));
        else                           c(5) := 't';  v := to_integer(unsigned(tempo)) + 1;
        end if;
        if v > 99 then v := 99; end if;
        if param = PARAM_ATT then               -- Attack: 00 a 23
          c(1) := digito(div10(v));
          c(0) := digito(mod10(v));
        else                                    -- los demas: un solo digito
          c(0) := digito(mod10(v));
        end if;

    end case;

    hex0 <= seg7(c(0));
    hex1 <= seg7(c(1));
    hex2 <= seg7(c(2));
    hex3 <= seg7(c(3));
    hex4 <= seg7(c(4));
    hex5 <= seg7(c(5));
  end process;

  -- LEDs
  process (nota, note_on, sw2, sw3, led_metro, vol, grabando, reproduciendo)
    variable v : natural;
  begin
    v := to_integer(unsigned(vol));
    if to_integer(unsigned(nota)) >= 12 then ledr(0) <= '1'; else ledr(0) <= '0'; end if;
    ledr(1) <= led_metro and sw3;
    ledr(2) <= note_on;
    ledr(3) <= grabando;
    ledr(4) <= reproduciendo;
    ledr(5) <= sw2;
    -- barra de volumen: 0 = apagada, 4 = las cuatro encendidas
    if v >= 1 then ledr(6) <= '1'; else ledr(6) <= '0'; end if;
    if v >= 2 then ledr(7) <= '1'; else ledr(7) <= '0'; end if;
    if v >= 3 then ledr(8) <= '1'; else ledr(8) <= '0'; end if;
    if v >= 4 then ledr(9) <= '1'; else ledr(9) <= '0'; end if;
  end process;

end architecture rtl;
