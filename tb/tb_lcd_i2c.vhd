-- tb_lcd_i2c.vhd
-- Incluye un modelo sencillo del adaptador PCF8574 + LCD HD44780 (direccion 0x27):
--  * detecta START / STOP, recibe los bytes y responde ACK;
--  * reconstruye los nibbles de la LCD (flanco de bajada de EN) y los comandos;
--  * mantiene una DDRAM de 32 caracteres para comparar con el texto enviado.
-- Se comprueba: secuencia de inicio, direccion, ACK, STOP, SCL de 100 kHz,
-- escritura de los 32 caracteres, que solo se reescribe cuando el texto cambia, y
-- que sin adaptador se activa ack_err.
-- Los generics CICLOS_MS reducen solo las esperas de arranque; el bus va a 100 kHz reales.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity tb_lcd_i2c is
end entity tb_lcd_i2c;

architecture sim of tb_lcd_i2c is
  constant T_CLK : time := 20 ns;

  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal texto : t_texto := (others => (others => '0'));

  -- bus con adaptador
  signal scl     : std_logic;
  signal sda     : std_logic;
  signal sda_esc : std_logic := 'Z';
  signal ack_err : std_logic;
  -- bus sin adaptador (solo pull-up)
  signal scl2    : std_logic;
  signal sda2    : std_logic;
  signal ack_err2: std_logic;

  type t_dd  is array (0 to 31) of character;
  type t_nib is array (0 to 31) of std_logic_vector(3 downto 0);
  signal ddram    : t_dd := (others => '?');
  signal nibs     : t_nib := (others => "0000");
  signal n_nib    : natural := 0;
  signal n_start  : natural := 0;
  signal n_stop   : natural := 0;
  signal n_clear  : natural := 0;
  signal n_dir_mal: natural := 0;
  signal n_luz_mal: natural := 0;
  signal n_dato   : natural := 0;
  signal t_primer_start : time := 0 ns;
  signal per_min  : time := 1 sec;
  signal per_max  : time := 0 sec;
  signal pantalla_on : boolean := false;
  signal fin      : boolean := false;

  function a_texto (l1, l2 : string) return t_texto is
    variable r : t_texto;
  begin
    for i in 0 to 15 loop
      r(i)      := ascii(l1(l1'low + i));
      r(16 + i) := ascii(l2(l2'low + i));
    end loop;
    return r;
  end function;

  function a_cadena (t : t_dd) return string is
    variable s : string(1 to 32);
  begin
    for i in 0 to 31 loop s(i + 1) := t(i); end loop;
    return s;
  end function;
begin

  clk <= not clk after T_CLK/2 when not fin else '0';

  -- pull-ups externos
  sda  <= 'H';
  sda  <= sda_esc;
  sda2 <= 'H';

  dut : entity work.lcd_i2c
    generic map (CICLOS_MS => 50)
    port map (clk => clk, rst => rst, texto => texto, lcd_scl => scl, lcd_sda => sda,
              ack_err => ack_err);

  dut_sin : entity work.lcd_i2c
    generic map (CICLOS_MS => 50)
    port map (clk => clk, rst => rst, texto => texto, lcd_scl => scl2, lcd_sda => sda2,
              ack_err => ack_err2);

  ---------------------------------------------------------------------------
  -- Modelo del adaptador PCF8574 + LCD
  ---------------------------------------------------------------------------
  esclavo : process (scl, sda)
    variable en_trama : boolean := false;
    variable cnt      : natural := 0;
    variable sh       : std_logic_vector(7 downto 0) := (others => '0');
    variable nbyte    : natural := 0;
    variable prev_b   : std_logic_vector(7 downto 0) := (others => '0');
    variable mitad    : natural := 0;
    variable hi       : std_logic_vector(3 downto 0) := (others => '0');
    variable rs_hi    : std_logic := '0';
    variable nib      : std_logic_vector(3 downto 0);
    variable by       : std_logic_vector(7 downto 0);
    variable addr     : natural := 0;
    variable dd       : t_dd := (others => '?');
    variable cnt_nib  : natural := 0;
    variable pos      : integer;

    procedure comando_o_dato (rs : std_logic; b : std_logic_vector(7 downto 0)) is
    begin
      if rs = '0' then
        if b(7) = '1' then
          addr := to_integer(unsigned(b(6 downto 0)));
        elsif b = x"01" then
          dd := (others => ' ');
          addr := 0;
          n_clear <= n_clear + 1;
        elsif b = x"0C" then
          pantalla_on <= true;
        end if;
      else
        if addr < 16 then
          pos := addr;
        elsif addr >= 64 and addr < 80 then
          pos := 16 + (addr - 64);
        else
          pos := -1;
        end if;
        if pos >= 0 then
          dd(pos) := character'val(to_integer(unsigned(b)));
        end if;
        addr := addr + 1;
        n_dato <= n_dato + 1;
        ddram <= dd;
      end if;
    end procedure;
  begin
    -- START y STOP: SDA cambia con SCL en alto
    if to_x01(scl) = '1' then
      if falling_edge(sda) then
        en_trama := true;  cnt := 0;  nbyte := 0;
        n_start <= n_start + 1;
        if n_start = 0 then t_primer_start <= now; end if;
      elsif rising_edge(sda) then
        if en_trama then n_stop <= n_stop + 1; end if;
        en_trama := false;
        sda_esc <= 'Z';
      end if;
    end if;

    if en_trama then
      if rising_edge(scl) then
        if cnt < 8 then
          sh  := sh(6 downto 0) & to_x01(sda);
          cnt := cnt + 1;
          if cnt = 8 then
            if nbyte = 0 then
              if sh /= x"4E" then n_dir_mal <= n_dir_mal + 1; end if;   -- 0x27 + escritura
            else
              if sh(3) /= '1' then n_luz_mal <= n_luz_mal + 1; end if;  -- luz de fondo
              -- flanco de bajada de EN: la LCD captura el nibble anterior
              if sh(2) = '0' and prev_b(2) = '1' then
                nib := prev_b(7 downto 4);
                if cnt_nib < 32 then nibs(cnt_nib) <= nib; end if;
                cnt_nib := cnt_nib + 1;
                n_nib <= cnt_nib;
                if mitad = 0 then
                  hi := nib;  rs_hi := prev_b(0);  mitad := 1;
                else
                  by := hi & nib;  mitad := 0;
                  comando_o_dato(rs_hi, by);
                end if;
              end if;
              prev_b := sh;
            end if;
          end if;
        end if;
      elsif falling_edge(scl) then
        if cnt = 8 then
          sda_esc <= '0';                 -- ACK
          cnt := 9;
        elsif cnt = 9 then
          sda_esc <= 'Z';
          cnt := 0;
          nbyte := nbyte + 1;
        end if;
      end if;
    end if;
  end process;

  -- periodo de SCL dentro de las tramas
  medidor : process (scl)
    variable t_ant : time := 0 ns;
    variable d : time;
  begin
    if rising_edge(scl) then
      d := now - t_ant;
      if t_ant > 0 ns and d < 15 us then
        if d < per_min then per_min <= d; end if;
        if d > per_max then per_max <= d; end if;
      end if;
      t_ant := now;
    end if;
  end process;

  -- SDA nunca debe quedar en 'X' (dos fuentes forzando niveles distintos)
  monitor_sda : process (sda)
  begin
    if rst = '0' then
      assert sda /= 'X' and sda /= 'U' report "SDA en conflicto (X/U)" severity failure;
    end if;
  end process;

  ---------------------------------------------------------------------------
  estimulos : process
    constant ESPERADOS : t_nib := (
      x"3", x"3", x"3", x"2",          -- modo de 4 bits
      x"2", x"8",                      -- 0x28: 4 bits, 2 lineas
      x"0", x"8",                      -- 0x08: pantalla apagada
      x"0", x"1",                      -- 0x01: borrar
      x"0", x"6",                      -- 0x06: modo de entrada
      x"0", x"C",                      -- 0x0C: pantalla encendida
      others => x"0");
    variable t0 : time;
    variable n0 : natural;
  begin
    texto <= a_texto("INTERPRETACION  ", "Nota C#4 120 BPM");
    wait for 10 * T_CLK;
    wait until rising_edge(clk);
    rst <= '0';
    t0 := now;

    -- esperar la escritura completa (~35 ms)
    wait for 45 ms;

    assert t_primer_start - t0 >= 50 us
      report "la LCD empezo antes de la espera de arranque" severity failure;
    for i in 0 to 13 loop
      assert nibs(i) = ESPERADOS(i)
        report "secuencia de inicio: nibble " & integer'image(i) & " incorrecto" severity failure;
    end loop;
    assert n_clear >= 1 report "no se envio el comando de borrado" severity failure;
    assert pantalla_on report "no se encendio la pantalla" severity failure;
    assert n_dir_mal = 0 report "direccion I2C distinta de 0x27" severity failure;
    assert n_luz_mal = 0 report "la luz de fondo no se mantiene encendida" severity failure;
    assert ack_err = '0' report "ack_err activo con el adaptador conectado" severity failure;
    assert ack_err2 = '1' report "sin adaptador debia activarse ack_err" severity failure;
    assert n_start = n_stop and n_start > 0
      report "cada START debe terminar en un STOP" severity failure;
    assert n_dato = 32 report "se debian escribir 32 caracteres, se escribieron " & integer'image(n_dato)
      severity failure;
    assert a_cadena(ddram) = "INTERPRETACION  Nota C#4 120 BPM"
      report "texto en la LCD: [" & a_cadena(ddram) & "]" severity failure;
    assert per_min >= 9.9 us and per_max <= 10.1 us
      report "SCL no es de 100 kHz: " & time'image(per_min) & " a " & time'image(per_max)
      severity failure;

    -- sin cambios en el texto no se escribe nada
    n0 := n_start;
    wait for 10 ms;
    assert n_start = n0 report "se reescribio la LCD sin que cambiara el texto" severity failure;

    -- cambia el texto: se vuelve a escribir
    texto <= a_texto("CONFIGURACION   ", "Attack: 11      ");
    wait for 45 ms;
    assert n_dato = 64 report "al cambiar el texto debian escribirse otros 32 caracteres" severity failure;
    assert a_cadena(ddram) = "CONFIGURACION   Attack: 11      "
      report "texto nuevo en la LCD: [" & a_cadena(ddram) & "]" severity failure;
    assert n_start = n_stop report "START/STOP desbalanceados" severity failure;

    -- un cambio en un solo caracter tambien se detecta
    texto(16 + 8)  <= ascii('0');
    texto(16 + 9)  <= ascii('5');
    wait for 45 ms;
    assert a_cadena(ddram) = "CONFIGURACION   Attack: 05      "
      report "cambio de un caracter no detectado: [" & a_cadena(ddram) & "]" severity failure;

    assert n_dir_mal = 0 and n_luz_mal = 0 report "error en direccion o luz de fondo" severity failure;
    assert ack_err = '0' report "ack_err inesperado" severity failure;

    report "tb_lcd_i2c: todas las pruebas pasaron";
    fin <= true;
    wait;
  end process;

end architecture sim;
