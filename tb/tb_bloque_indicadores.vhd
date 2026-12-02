-- tb_bloque_indicadores.vhd
-- Prueba de integracion del bloque (display_led + lcd_texto + lcd_i2c): comprueba los
-- displays y LEDs en un par de modos y que la LCD empieza a transmitir por I2C.
-- (El detalle de los textos y del bus se verifica en tb_lcd_texto y tb_lcd_i2c.)
-- Sin adaptador conectado, lcd_ack_err debe activarse porque nadie contesta el ACK.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity tb_bloque_indicadores is
end entity tb_bloque_indicadores;

architecture sim of tb_bloque_indicadores is
  constant T_CLK : time := 20 ns;
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal modo : t_modo := MODO_INTERP;
  signal nota : t_nota := std_logic_vector(to_unsigned(13, W_NOTA));   -- C#4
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
  signal lcd_scl, lcd_sda, ack_err : std_logic;
  signal flancos : natural := 0;
  signal fin : boolean := false;
begin

  clk <= not clk after T_CLK/2 when not fin else '0';
  lcd_sda <= 'H';                                  -- pull-up externo

  dut : entity work.bloque_indicadores
    generic map (CICLOS_MS => 50)
    port map (clk => clk, rst => rst, modo => modo, nota => nota, note_on => note_on,
              sw2 => sw2, sw3 => sw3, led_metro => led_metro, param => param, att => att,
              dec => dec, sus => sus, rel => rel, onda => onda, vol => vol, tempo => tempo,
              grabando => grabando, reproduciendo => reproduciendo,
              n_eventos => n_eventos, evento_actual => evento_actual,
              hex0 => hex0, hex1 => hex1, hex2 => hex2, hex3 => hex3, hex4 => hex4,
              hex5 => hex5, ledr => ledr, lcd_scl => lcd_scl, lcd_sda => lcd_sda,
              lcd_ack_err => ack_err);

  process (lcd_scl) begin
    if rising_edge(lcd_scl) then flancos <= flancos + 1; end if;
  end process;

  estimulos : process
  begin
    wait for 10 * T_CLK;
    wait until rising_edge(clk);
    rst <= '0';

    -- Interpretacion con metronomo a 120 BPM: C#4 -> "C4-" y "120"
    sw3 <= '1';  note_on <= '1';  vol <= "011";
    wait for 1 us;
    assert hex5 = not "0111001" report "HEX5 debe ser C" severity failure;
    assert hex4 = not "1100110" report "HEX4 debe ser 4" severity failure;
    assert hex3 = not "1000000" report "HEX3 debe ser '-' (nota sostenida)" severity failure;
    assert hex2 = not "0000110" and hex1 = not "1011011" and hex0 = not "0111111"
      report "HEX2:HEX0 debe ser 120" severity failure;
    assert ledr(0) = '1' and ledr(2) = '1' and ledr(9 downto 6) = "0111"
      report "LEDs de octava, nota y volumen" severity failure;

    -- Grabacion: "rEC" y 12 eventos
    modo <= MODO_GRAB;  grabando <= '1';
    n_eventos <= std_logic_vector(to_unsigned(12, W_NEVENTOS));
    wait for 1 us;
    assert hex5 = not "1010000" and hex4 = not "1111001" and hex3 = not "0111001"
      report "HEX5:HEX3 debe ser rEC" severity failure;
    assert hex1 = not "0000110" and hex0 = not "1011011"
      report "HEX1:HEX0 debe ser 12" severity failure;
    assert ledr(3) = '1' report "LEDR3 (grabando)" severity failure;

    -- la LCD arranca (50 ms escalados a 50 us) y transmite por I2C a 100 kHz
    wait for 3 ms;
    assert flancos > 100 report "la LCD no esta transmitiendo por I2C" severity failure;
    assert ack_err = '1' report "sin adaptador debia activarse lcd_ack_err" severity failure;

    report "tb_bloque_indicadores: todas las pruebas pasaron";
    fin <= true;
    wait;
  end process;

end architecture sim;
