-- lcd_texto.vhd
-- Arma los 32 caracteres (2 lineas de 16) de la pantalla LCD segun la Tabla 5
-- del documento. Combinacional; lcd_i2c solo escribe cuando el texto cambia.
--
--  Interpretacion  "INTERPRETACION" / "Nota C#4 120 BPM" (el tempo solo con sw3 = 1)
--  Grabacion       "GRABACION" o "GRABANDO" / "Eventos: 12/64"
--  Reproduccion    "REPRODUCCION" o "REPRODUCIENDO" / "Evento: 05/12"
--  Configuracion   "CONFIGURACION" / nombre y valor del parametro ("Attack: 11")

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity lcd_texto is
  port (
    modo          : in  t_modo;
    nota          : in  t_nota;
    sw3           : in  std_logic;            -- metronomo encendido
    param         : in  t_param;
    att           : in  t_att;
    dec           : in  t_dec;
    sus           : in  t_sus;
    rel           : in  t_rel;
    onda          : in  std_logic;
    vol           : in  t_vol;
    tempo         : in  t_tempo;
    grabando      : in  std_logic;
    reproduciendo : in  std_logic;
    n_eventos     : in  t_neventos;
    evento_actual : in  t_dir;
    texto         : out t_texto
  );
end entity lcd_texto;

architecture rtl of lcd_texto is
begin

  process (modo, nota, sw3, param, att, dec, sus, rel, onda, vol, tempo,
           grabando, reproduciendo, n_eventos, evento_actual)
    type t_buf is array (0 to 31) of character;
    variable t   : t_buf;
    variable idx : natural;
    variable pc  : natural;
    variable v   : natural;
    variable bpm : natural;
    variable p   : natural;

    -- escribe una cadena a partir de la posicion pos
    procedure poner (pos : natural; s : string) is
    begin
      for i in s'range loop
        t(pos + i - s'low) := s(i);
      end loop;
    end procedure;

    -- escribe un numero de 2 digitos (con cero a la izquierda)
    procedure poner2 (pos : natural; n : natural) is
      variable m : natural;
    begin
      m := n;
      if m > 99 then m := 99; end if;
      t(pos)     := digito(div10(m));
      t(pos + 1) := digito(mod10(m));
    end procedure;

    -- escribe un numero de 3 digitos sin ceros a la izquierda (alineado a la derecha)
    procedure poner3 (pos : natural; n : natural) is
      variable c : natural;
      variable r : natural;
    begin
      if n >= 100 then c := 1; else c := 0; end if;
      r := n - 100 * c;                            -- 0 a 99
      if c > 0 then t(pos) := digito(c); end if;
      if n >= 10 then t(pos + 1) := digito(div10(r)); end if;
      t(pos + 2) := digito(mod10(r));
    end procedure;

  begin
    t   := (others => ' ');
    idx := to_integer(unsigned(nota));

    case modo is

      when MODO_INTERP =>
        poner(0, "INTERPRETACION");
        poner(16, "Nota ");
        if idx <= 23 then
          pc := pc_nota(idx);
          t(21) := letra_nota(pc);
          if es_sostenida(pc) then
            t(22) := '#';
            if idx >= 12 then t(23) := '4'; else t(23) := '3'; end if;
          else
            if idx >= 12 then t(22) := '4'; else t(22) := '3'; end if;
          end if;
        else
          t(21) := '-';
        end if;
        if sw3 = '1' then
          bpm := bpm_de_tempo(to_integer(unsigned(tempo)));
          poner3(16 + 9, bpm);                  -- columnas 9 a 11
          poner(16 + 13, "BPM");
        end if;

      when MODO_GRAB =>
        if grabando = '1' then poner(0, "GRABANDO"); else poner(0, "GRABACION"); end if;
        poner(16, "Eventos: ");
        poner2(16 + 9, to_integer(unsigned(n_eventos)));
        t(16 + 11) := '/';
        poner(16 + 12, "64");

      when MODO_REPRO =>
        if reproduciendo = '1' then poner(0, "REPRODUCIENDO"); else poner(0, "REPRODUCCION"); end if;
        poner(16, "Evento: ");
        v := to_integer(unsigned(n_eventos));
        if reproduciendo = '1' then
          poner2(16 + 8, to_integer(unsigned(evento_actual)) + 1);   -- se muestra de 1 a n
        else
          poner2(16 + 8, 0);
        end if;
        t(16 + 10) := '/';
        poner2(16 + 11, v);

      when others =>                            -- Configuracion
        poner(0, "CONFIGURACION");
        if param = PARAM_ATT then
          poner(16, "Attack: ");
          poner2(16 + 8, to_integer(unsigned(att)));
        elsif param = PARAM_DEC then
          poner(16, "Decay: ");
          t(16 + 7) := digito(to_integer(unsigned(dec)));
        elsif param = PARAM_SUS then
          poner(16, "Sustain: ");
          t(16 + 9) := digito(to_integer(unsigned(sus)));
        elsif param = PARAM_REL then
          poner(16, "Release: ");
          t(16 + 9) := digito(to_integer(unsigned(rel)));
        elsif param = PARAM_ONDA then
          if onda = '1' then poner(16, "Onda: Triangular"); else poner(16, "Onda: Cuadrada"); end if;
        elsif param = PARAM_VOL then
          poner(16, "Volumen: ");
          t(16 + 9) := digito(to_integer(unsigned(vol)));
        else
          poner(16, "Tempo: ");
          p := to_integer(unsigned(tempo));
          t(16 + 7) := digito(p + 1);
          poner3(16 + 9, bpm_de_tempo(p));
          poner(16 + 13, "BPM");
        end if;

    end case;

    for i in 0 to 31 loop
      texto(i) <= ascii(t(i));
    end loop;
  end process;

end architecture rtl;
