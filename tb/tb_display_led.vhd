-- tb_display_led.vhd
-- Comprueba, modo por modo, los displays de 7 segmentos (activos en bajo) y los LEDs.
-- La tabla de codificacion de este testbench se escribio aparte del codigo, a mano,
-- para no comparar el decodificador contra si mismo.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity tb_display_led is
end entity tb_display_led;

architecture sim of tb_display_led is
  signal modo : t_modo := MODO_INTERP;
  signal nota : t_nota := (others => '0');
  signal note_on, sw2, sw3, led_metro : std_logic := '0';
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
  signal hex0, hex1, hex2, hex3, hex4, hex5 : t_seg7;
  signal ledr : std_logic_vector(9 downto 0);

  -- tabla de codificacion escrita a mano: orden g f e d c b a, activo en BAJO
  function lit (c : character) return std_logic_vector is
  begin
    case c is
      when '0' => return "1000000";
      when '1' => return "1111001";
      when '2' => return "0100100";
      when '3' => return "0110000";
      when '4' => return "0011001";
      when '5' => return "0010010";
      when '6' => return "0000010";
      when '7' => return "1111000";
      when '8' => return "0000000";
      when '9' => return "0010000";
      when 'A' => return "0001000";
      when 'b' => return "0000011";
      when 'C' => return "1000110";
      when 'd' => return "0100001";
      when 'E' => return "0000110";
      when 'F' => return "0001110";
      when 'G' => return "1000010";
      when 'r' => return "0101111";
      when 'P' => return "0001100";
      when 'L' => return "1000111";
      when 'y' => return "0010001";
      when 'S' => return "0010010";
      when 'o' => return "0100011";
      when 'U' => return "1000001";
      when 't' => return "0000111";
      when '-' => return "0111111";
      when others => return "1111111";    -- apagado (' ')
    end case;
  end function;
begin

  dut : entity work.display_led
    port map (modo => modo, nota => nota, note_on => note_on, sw2 => sw2, sw3 => sw3,
              led_metro => led_metro, param => param, att => att, dec => dec, sus => sus,
              rel => rel, onda => onda, vol => vol, tempo => tempo,
              grabando => grabando, reproduciendo => reproduciendo,
              n_eventos => n_eventos, evento_actual => evento_actual,
              hex0 => hex0, hex1 => hex1, hex2 => hex2, hex3 => hex3,
              hex4 => hex4, hex5 => hex5, ledr => ledr);

  estimulos : process
    -- s = 6 caracteres: HEX5 HEX4 HEX3 HEX2 HEX1 HEX0
    procedure hex_es (s : string; msg : string) is
    begin
      wait for 1 ns;
      assert hex5 = lit(s(1)) and hex4 = lit(s(2)) and hex3 = lit(s(3)) and
             hex2 = lit(s(4)) and hex1 = lit(s(5)) and hex0 = lit(s(6))
        report msg & ": se esperaba [" & s & "]" severity failure;
    end procedure;

    procedure pon_nota (n : natural) is
    begin
      nota <= std_logic_vector(to_unsigned(n, W_NOTA));
    end procedure;
  begin
    ---------------------------------------------------------------------
    -- Interpretacion: letra, octava y '-' para sostenidas; tempo solo con sw3
    ---------------------------------------------------------------------
    modo <= MODO_INTERP;
    sw3 <= '0';
    pon_nota(0);   hex_es("C3    ", "C3");
    pon_nota(1);   hex_es("C3-   ", "C#3");
    pon_nota(2);   hex_es("d3    ", "D3");
    pon_nota(4);   hex_es("E3    ", "E3");
    pon_nota(5);   hex_es("F3    ", "F3");
    pon_nota(7);   hex_es("G3    ", "G3");
    pon_nota(9);   hex_es("A3    ", "A3");
    pon_nota(10);  hex_es("A3-   ", "A#3");
    pon_nota(11);  hex_es("b3    ", "B3");
    pon_nota(12);  hex_es("C4    ", "C4");
    pon_nota(13);  hex_es("C4-   ", "C#4");
    pon_nota(21);  hex_es("A4    ", "A4");
    pon_nota(23);  hex_es("b4    ", "B4");
    pon_nota(18);  hex_es("F4-   ", "F#4");
    sw3 <= '1';
    wait for 1 ns;
    tempo <= "00"; hex_es("F4-" & " 60", "60 BPM");
    tempo <= "01"; hex_es("F4-" & " 90", "90 BPM");
    tempo <= "10"; hex_es("F4-" & "120", "120 BPM");
    tempo <= "11"; hex_es("F4-" & "150", "150 BPM");
    sw3 <= '0';    hex_es("F4-   ", "sin metronomo");

    ---------------------------------------------------------------------
    -- Grabacion y reproduccion
    ---------------------------------------------------------------------
    modo <= MODO_GRAB;
    n_eventos <= std_logic_vector(to_unsigned(0, W_NEVENTOS));
    hex_es("rEC" & " 00", "rEC 0 eventos");
    n_eventos <= std_logic_vector(to_unsigned(12, W_NEVENTOS)); hex_es("rEC" & " 12", "rEC 12");
    n_eventos <= std_logic_vector(to_unsigned(64, W_NEVENTOS)); hex_es("rEC" & " 64", "rEC 64");
    modo <= MODO_REPRO;
    evento_actual <= std_logic_vector(to_unsigned(5, W_DIR));   hex_es("PLy" & " 05", "PLy 05");
    evento_actual <= std_logic_vector(to_unsigned(63, W_DIR));  hex_es("PLy" & " 63", "PLy 63");

    ---------------------------------------------------------------------
    -- Configuracion: letra del parametro y valor
    ---------------------------------------------------------------------
    modo <= MODO_CONFIG;
    param <= PARAM_ATT;
    att <= "01011";  hex_es("A   11", "Attack 11");
    att <= "00000";  hex_es("A   00", "Attack 00");
    att <= "10111";  hex_es("A   23", "Attack 23");
    param <= PARAM_DEC;   dec <= "11";   hex_es("d    3", "Decay 3");
    param <= PARAM_SUS;   sus <= "10";   hex_es("S    2", "Sustain 2");
    param <= PARAM_REL;   rel <= "01";   hex_es("r    1", "Release 1");
    param <= PARAM_ONDA;  onda <= '0';   hex_es("o    0", "onda cuadrada");
    onda <= '1';                         hex_es("o    1", "onda triangular");
    param <= PARAM_VOL;   vol <= "100";  hex_es("U    4", "Volumen 4");
    vol <= "000";                        hex_es("U    0", "Volumen 0");
    param <= PARAM_TEMPO; tempo <= "10"; hex_es("t    3", "Tempo 3 (120 BPM)");
    tempo <= "00";                       hex_es("t    1", "Tempo 1");
    tempo <= "11";                       hex_es("t    4", "Tempo 4");

    ---------------------------------------------------------------------
    -- LEDs
    ---------------------------------------------------------------------
    modo <= MODO_INTERP;
    pon_nota(5); note_on <= '0'; sw2 <= '0'; sw3 <= '0'; led_metro <= '0';
    grabando <= '0'; reproduciendo <= '0'; vol <= "000";
    wait for 1 ns;
    assert ledr = "0000000000" report "LEDs: todo debe estar apagado" severity failure;
    pon_nota(12); wait for 1 ns;
    assert ledr(0) = '1' report "LEDR0 (octava alta)" severity failure;
    pon_nota(11); wait for 1 ns;
    assert ledr(0) = '0' report "LEDR0 (octava baja)" severity failure;
    led_metro <= '1'; sw3 <= '0'; wait for 1 ns;
    assert ledr(1) = '0' report "LEDR1 no debe encender con sw3 = 0" severity failure;
    sw3 <= '1'; wait for 1 ns;
    assert ledr(1) = '1' report "LEDR1 (metronomo)" severity failure;
    note_on <= '1'; wait for 1 ns;
    assert ledr(2) = '1' report "LEDR2 (nota sonando)" severity failure;
    grabando <= '1'; wait for 1 ns;
    assert ledr(3) = '1' and ledr(4) = '0' report "LEDR3 (grabando)" severity failure;
    grabando <= '0'; reproduciendo <= '1'; wait for 1 ns;
    assert ledr(3) = '0' and ledr(4) = '1' report "LEDR4 (reproduciendo)" severity failure;
    sw2 <= '1'; wait for 1 ns;
    assert ledr(5) = '1' report "LEDR5 (tremolo)" severity failure;
    -- barra de volumen LEDR9:LEDR6 = 0000, 0001, 0011, 0111, 1111
    vol <= "000"; wait for 1 ns; assert ledr(9 downto 6) = "0000" report "volumen 0" severity failure;
    vol <= "001"; wait for 1 ns; assert ledr(9 downto 6) = "0001" report "volumen 1" severity failure;
    vol <= "010"; wait for 1 ns; assert ledr(9 downto 6) = "0011" report "volumen 2" severity failure;
    vol <= "011"; wait for 1 ns; assert ledr(9 downto 6) = "0111" report "volumen 3" severity failure;
    vol <= "100"; wait for 1 ns; assert ledr(9 downto 6) = "1111" report "volumen 4" severity failure;

    report "tb_display_led: todas las pruebas pasaron";
    wait;
  end process;

end architecture sim;
