-- tb_top.vhd : simulacion del sistema completo (top) con los tiempos reales.
-- Un modelo del teclado conecta kp_row con kp_col, igual que el teclado fisico:
-- al presionar una tecla, la columna lee 1 cuando su fila esta activa.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_top is
end entity tb_top;

architecture sim of tb_top is
  signal clk50   : std_logic := '0';
  signal sw      : std_logic_vector(9 downto 0) := (others => '0');
  signal key     : std_logic_vector(1 downto 0) := "11";   -- botones activos en bajo
  signal kp_row  : std_logic_vector(3 downto 0);
  signal kp_col  : std_logic_vector(3 downto 0) := (others => '0');
  signal lcd_scl : std_logic;
  signal lcd_sda : std_logic;
  signal pwm_out : std_logic;
  signal hex0, hex1, hex2, hex3, hex4, hex5 : std_logic_vector(6 downto 0);
  signal ledr    : std_logic_vector(9 downto 0);

  signal presionada : boolean := false;
  signal cod_tecla  : integer range 0 to 15 := 0;
  signal fin        : boolean := false;
  signal flancos_pwm: natural := 0;
begin
  clk50 <= not clk50 after 10 ns when not fin;
  lcd_sda <= 'H';                                   -- pull-up del bus I2C

  uut : entity work.top
    port map (clk50 => clk50, sw => sw, key => key, kp_row => kp_row, kp_col => kp_col,
              lcd_scl => lcd_scl, lcd_sda => lcd_sda, pwm_out => pwm_out,
              hex0 => hex0, hex1 => hex1, hex2 => hex2, hex3 => hex3,
              hex4 => hex4, hex5 => hex5, ledr => ledr);

  -- modelo del teclado matricial
  teclado : process (kp_row, presionada, cod_tecla)
    variable f, c : integer;
    variable col  : std_logic_vector(3 downto 0);
  begin
    f := cod_tecla / 4;
    c := cod_tecla mod 4;
    col := (others => '0');
    if presionada and kp_row(f) = '1' then
      col(c) := '1';
    end if;
    kp_col <= col;
  end process;

  -- cuenta los cambios de la salida PWM
  cuenta : process (pwm_out)
  begin
    flancos_pwm <= flancos_pwm + 1;
  end process;

  estimulos : process
    variable n0 : natural;

    -- tecla con rebote al inicio y al final
    procedure tecla (cod : in integer; dur : in time) is
    begin
      cod_tecla <= cod;
      presionada <= true;  wait for 300 us;
      presionada <= false; wait for 200 us;
      presionada <= true;  wait for 400 us;
      presionada <= false; wait for 150 us;
      presionada <= true;  wait for dur;
      presionada <= false; wait for 300 us;
      presionada <= true;  wait for 200 us;
      presionada <= false;
    end procedure;

    procedure pulsar_key (k : in integer) is
    begin
      key(k) <= '0'; wait for 1 ms;
      key(k) <= '1'; wait for 1 ms;
    end procedure;

    procedure revisar (cond : in boolean; msg : in string) is
    begin
      if cond then
        report "OK    " & msg;
      else
        report "FALLA " & msg severity error;
      end if;
    end procedure;
  begin
    -- encendido: el reset interno dura 1 ms
    wait for 2 ms;
    revisar(ledr(2) = '0' and ledr(3) = '0' and ledr(4) = '0', "tras el reset: sin nota, sin grabar, sin reproducir");
    revisar(ledr(9 downto 6) = "0111", "volumen inicial 3 (tres LEDs de barra)");
    wait for 5 ms;

    -- 1. interpretacion: tecla 1 = C3 (se mantiene presionada)
    cod_tecla <= 0; presionada <= true;
    wait for 60 ms;
    revisar(ledr(2) = '1', "interpretacion: tecla 1 presionada, LEDR2 (nota sonando) en 1");
    revisar(ledr(0) = '0', "octava baja: LEDR0 apagado");
    n0 := flancos_pwm;
    wait for 5 ms;
    revisar(flancos_pwm > n0 + 100, "interpretacion: el PWM esta conmutando");
    presionada <= false;
    wait for 60 ms;
    revisar(ledr(2) = '0', "interpretacion: al soltar la tecla la nota termina");

    -- 2. octava alta: tecla B y luego tecla 1
    tecla(7, 30 ms);
    wait for 10 ms;
    cod_tecla <= 0; presionada <= true;
    wait for 60 ms;
    revisar(ledr(0) = '1', "tecla B: octava alta, LEDR0 en 1");
    presionada <= false;
    wait for 60 ms;

    -- 3. tremolo y metronomo
    sw(3) <= '1'; sw(2) <= '1';
    wait for 10 ms;
    revisar(ledr(5) = '1', "SW2 encendido: LEDR5 (tremolo) en 1");
    wait until ledr(1) = '1' for 800 ms;
    revisar(ledr(1) = '1', "SW3 encendido: LEDR1 (metronomo) da pulso");
    sw(3) <= '0'; sw(2) <= '0';
    wait for 10 ms;
    revisar(ledr(5) = '0', "SW2 apagado: LEDR5 en 0");

    -- 4. configuracion: cambia el volumen (parametro U = 6o paso de KEY1)
    sw(9 downto 8) <= "11";
    wait for 10 ms;
    for i in 1 to 5 loop pulsar_key(1); end loop;   -- A -> d -> S -> r -> o -> U
    pulsar_key(0);                                   -- vol 3 -> 4
    wait for 1 ms;
    revisar(ledr(9 downto 6) = "1111", "configuracion: volumen 4, barra completa");
    pulsar_key(0);                                   -- vol 4 -> 0
    revisar(ledr(9 downto 6) = "0000", "configuracion: volumen 0, barra apagada");
    pulsar_key(0); pulsar_key(0); pulsar_key(0);     -- vol 0 -> 3
    revisar(ledr(9 downto 6) = "0111", "configuracion: volumen otra vez en 3");

    -- 5. grabacion: C empieza, dos notas, C termina
    sw(9 downto 8) <= "01";
    wait for 10 ms;
    tecla(11, 30 ms);                                -- tecla C
    wait for 10 ms;
    revisar(ledr(3) = '1', "grabacion: tecla C, LEDR3 (grabando) en 1");
    wait for 40 ms;
    tecla(0, 150 ms);                                -- nota C
    wait for 60 ms;
    tecla(5, 150 ms);                                -- nota E
    wait for 30 ms;
    tecla(11, 30 ms);                                -- tecla C: detener
    wait for 10 ms;
    revisar(ledr(3) = '0', "grabacion: segunda C, LEDR3 en 0");

    -- 6. reproduccion
    sw(9 downto 8) <= "10";
    wait for 10 ms;
    tecla(15, 30 ms);                                -- tecla D
    wait for 10 ms;
    revisar(ledr(4) = '1', "reproduccion: tecla D, LEDR4 (reproduciendo) en 1");
    wait for 100 ms;
    n0 := flancos_pwm;
    wait for 5 ms;
    revisar(flancos_pwm > n0 + 100, "reproduccion: el PWM suena sin presionar el teclado");
    wait until ledr(4) = '0' for 1500 ms;
    revisar(ledr(4) = '0', "reproduccion: termina sola al acabar los eventos");

    report "Fin de la simulacion";
    fin <= true;
    wait;
  end process;
end architecture sim;