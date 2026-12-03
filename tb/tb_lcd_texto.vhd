-- tb_lcd_texto.vhd
-- Comprueba los 32 caracteres (2 lineas de 16) de cada modo, incluido el simbolo '#'.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity tb_lcd_texto is
end entity tb_lcd_texto;

architecture sim of tb_lcd_texto is
  signal modo : t_modo := MODO_INTERP;
  signal nota : t_nota := (others => '0');
  signal sw3 : std_logic := '0';
  signal param : t_param := PARAM_ATT;
  signal att : t_att := "01011";
  signal dec : t_dec := "01";
  signal sus : t_sus := "10";
  signal rel : t_rel := "01";
  signal onda : std_logic := '0';
  signal vol : t_vol := "011";
  signal tempo : t_tempo := "10";
  signal grabando, reproduciendo : std_logic := '0';
  signal n_eventos : t_neventos := (others => '0');
  signal evento_actual : t_dir := (others => '0');
  signal texto : t_texto;
begin

  dut : entity work.lcd_texto
    port map (modo => modo, nota => nota, sw3 => sw3, param => param, att => att,
              dec => dec, sus => sus, rel => rel, onda => onda, vol => vol,
              tempo => tempo, grabando => grabando, reproduciendo => reproduciendo,
              n_eventos => n_eventos, evento_actual => evento_actual, texto => texto);

  estimulos : process

    function linea (t : t_texto; n : natural) return string is
      variable s : string(1 to 16);
    begin
      for i in 0 to 15 loop
        s(i + 1) := character'val(to_integer(unsigned(t(16 * n + i))));
      end loop;
      return s;
    end function;

    procedure es (l1 : string; l2 : string; msg : string) is
    begin
      wait for 1 ns;
      assert l1'length = 16 and l2'length = 16 report "TB: cadena de longitud incorrecta en " & msg severity failure;
      assert linea(texto, 0) = l1
        report msg & " linea 1: [" & linea(texto, 0) & "] y se esperaba [" & l1 & "]" severity failure;
      assert linea(texto, 1) = l2
        report msg & " linea 2: [" & linea(texto, 1) & "] y se esperaba [" & l2 & "]" severity failure;
    end procedure;

    procedure pon_nota (n : natural) is
    begin
      nota <= std_logic_vector(to_unsigned(n, W_NOTA));
    end procedure;

    procedure pon_n (n : natural) is
    begin
      n_eventos <= std_logic_vector(to_unsigned(n, W_NEVENTOS));
    end procedure;
  begin
    ---------------------------------------------------------------------
    -- Interpretacion
    ---------------------------------------------------------------------
    modo <= MODO_INTERP;  sw3 <= '0';
    pon_nota(13);  es("INTERPRETACION  ", "Nota C#4        ", "C#4");
    pon_nota(0);   es("INTERPRETACION  ", "Nota C3         ", "C3");
    pon_nota(21);  es("INTERPRETACION  ", "Nota A4         ", "A4");
    pon_nota(6);   es("INTERPRETACION  ", "Nota F#3        ", "F#3");
    pon_nota(23);  es("INTERPRETACION  ", "Nota B4         ", "B4");
    sw3 <= '1';
    pon_nota(13);
    tempo <= "10"; es("INTERPRETACION  ", "Nota C#4 120 BPM", "C#4 120 BPM");
    tempo <= "00"; es("INTERPRETACION  ", "Nota C#4  60 BPM", "60 BPM");
    tempo <= "01"; es("INTERPRETACION  ", "Nota C#4  90 BPM", "90 BPM");
    tempo <= "11"; es("INTERPRETACION  ", "Nota C#4 150 BPM", "150 BPM");
    pon_nota(9);
    tempo <= "10"; es("INTERPRETACION  ", "Nota A3  120 BPM", "A3 120 BPM");

    ---------------------------------------------------------------------
    -- Grabacion
    ---------------------------------------------------------------------
    modo <= MODO_GRAB;
    grabando <= '0'; pon_n(0);   es("GRABACION       ", "Eventos: 00/64  ", "espera 0");
    grabando <= '1'; pon_n(12);  es("GRABANDO        ", "Eventos: 12/64  ", "grabando 12");
    pon_n(64);                   es("GRABANDO        ", "Eventos: 64/64  ", "grabando 64");

    ---------------------------------------------------------------------
    -- Reproduccion
    ---------------------------------------------------------------------
    modo <= MODO_REPRO;  grabando <= '0';
    reproduciendo <= '0'; pon_n(12);
    evento_actual <= std_logic_vector(to_unsigned(0, W_DIR));
                                 es("REPRODUCCION    ", "Evento: 00/12   ", "repro espera");
    reproduciendo <= '1';
    evento_actual <= std_logic_vector(to_unsigned(4, W_DIR));
                                 es("REPRODUCIENDO   ", "Evento: 05/12   ", "repro 5/12");
    pon_n(64);
    evento_actual <= std_logic_vector(to_unsigned(63, W_DIR));
                                 es("REPRODUCIENDO   ", "Evento: 64/64   ", "repro 64/64");

    ---------------------------------------------------------------------
    -- Configuracion
    ---------------------------------------------------------------------
    modo <= MODO_CONFIG;  reproduciendo <= '0';
    param <= PARAM_ATT;   att <= "01011";  es("CONFIGURACION   ", "Attack: 11      ", "Attack 11");
    att <= "00101";                        es("CONFIGURACION   ", "Attack: 05      ", "Attack 05");
    param <= PARAM_DEC;   dec <= "01";     es("CONFIGURACION   ", "Decay: 1        ", "Decay");
    param <= PARAM_SUS;   sus <= "10";     es("CONFIGURACION   ", "Sustain: 2      ", "Sustain");
    param <= PARAM_REL;   rel <= "11";     es("CONFIGURACION   ", "Release: 3      ", "Release");
    param <= PARAM_ONDA;  onda <= '0';     es("CONFIGURACION   ", "Onda: Cuadrada  ", "onda 0");
    onda <= '1';                           es("CONFIGURACION   ", "Onda: Triangular", "onda 1");
    param <= PARAM_VOL;   vol <= "011";    es("CONFIGURACION   ", "Volumen: 3      ", "Volumen");
    param <= PARAM_TEMPO; tempo <= "10";   es("CONFIGURACION   ", "Tempo: 3 120 BPM", "Tempo 3");
    tempo <= "00";                         es("CONFIGURACION   ", "Tempo: 1  60 BPM", "Tempo 1");

    report "tb_lcd_texto: todas las pruebas pasaron";
    wait;
  end process;

end architecture sim;
