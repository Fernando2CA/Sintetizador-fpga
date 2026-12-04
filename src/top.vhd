-- top.vhd : integracion del sintetizador
-- Une sync_reset + bloque_control + bloque_tiempo + cadena_audio + bloque_indicadores.
library ieee;
use ieee.std_logic_1164.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity top is
  port (
    clk50   : in    std_logic;                       -- PIN_P11
    sw      : in    std_logic_vector(9 downto 0);    -- SW0..SW9
    key     : in    std_logic_vector(1 downto 0);    -- KEY0, KEY1
    kp_row  : out   std_logic_vector(3 downto 0);    -- teclado: salidas de escaneo (GPIO_0,2,4,6)
    kp_col  : in    std_logic_vector(3 downto 0);    -- teclado: entradas (GPIO_1,3,5,7)
    lcd_scl : out   std_logic;                       -- GPIO_8
    lcd_sda : inout std_logic;                       -- GPIO_9
    pwm_out : out   std_logic;                       -- GPIO_10
    hex0    : out   std_logic_vector(6 downto 0);
    hex1    : out   std_logic_vector(6 downto 0);
    hex2    : out   std_logic_vector(6 downto 0);
    hex3    : out   std_logic_vector(6 downto 0);
    hex4    : out   std_logic_vector(6 downto 0);
    hex5    : out   std_logic_vector(6 downto 0);
    ledr    : out   std_logic_vector(9 downto 0)
  );
end entity top;

architecture rtl of top is
  -- sync_reset
  signal rst        : std_logic;
  signal sw_sync    : std_logic_vector(9 downto 0);
  signal key_sync   : std_logic_vector(1 downto 0);
  signal col_sync   : std_logic_vector(3 downto 0);

  -- bloque_control -> resto
  signal nota       : t_nota;
  signal note_on    : std_logic;
  signal onda       : std_logic;
  signal att        : t_att;
  signal dec        : t_dec;
  signal sus        : t_sus;
  signal rel        : t_rel;
  signal vol        : t_vol;
  signal tempo      : t_tempo;
  signal param_sel  : std_logic_vector(2 downto 0);
  signal grabando   : std_logic;
  signal reproduc   : std_logic;

  -- bloque_tiempo -> bloque_control / audio / indicadores
  signal nota_seq    : t_nota;
  signal note_on_seq : std_logic;
  signal fin_seq     : std_logic;
  signal mem_llena   : std_logic;
  signal n_eventos   : t_neventos;
  signal evento_act  : t_dir;
  signal click       : t_muestra_s;
  signal led_metro   : std_logic;
begin

  u_sync : entity work.sync_reset
    port map (
      clk       => clk50,
      sw_in     => sw,
      key_in    => key,
      fila_in   => kp_col,
      rst       => rst,
      sw_sync   => sw_sync,
      key_sync  => key_sync,
      fila_sync => col_sync
    );

  u_control : entity work.bloque_control
    port map (
      clk           => clk50,
      rst           => rst,
      modo          => sw_sync(9 downto 8),
      key0_sync     => key_sync(0),
      key1_sync     => key_sync(1),
      col           => col_sync,
      row           => kp_row,
      nota_seq      => nota_seq,
      note_on_seq   => note_on_seq,
      fin_seq       => fin_seq,
      mem_llena     => mem_llena,
      n_eventos     => n_eventos,
      nota          => nota,
      note_on       => note_on,
      onda          => onda,
      att           => att,
      dec           => dec,
      sus           => sus,
      rel           => rel,
      vol           => vol,
      tempo         => tempo,
      param_sel     => param_sel,
      octava        => open,
      grabando      => grabando,
      reproduciendo => reproduc,
      fuente        => open,
      estado        => open
    );

  -- Mientras se graba, fuente = teclado, asi que nota/note_on son las del teclado.
  u_tiempo : entity work.bloque_tiempo
    port map (
      clk           => clk50,
      rst           => rst,
      sw3           => sw_sync(3),
      tempo         => tempo,
      click         => click,
      led_metro     => led_metro,
      grabando      => grabando,
      reproduciendo => reproduc,
      nota_tec      => nota,
      note_on_tec   => note_on,
      nota_seq      => nota_seq,
      note_on_seq   => note_on_seq,
      fin_seq       => fin_seq,
      mem_llena     => mem_llena,
      n_eventos     => n_eventos,
      evento_actual => evento_act,
      tick10ms      => open
    );

  u_audio : entity work.cadena_audio
    port map (
      clk     => clk50,
      rst     => rst,
      nota    => nota,
      note_on => note_on,
      onda    => onda,
      att     => att,
      dec     => dec,
      sus     => sus,
      rel     => rel,
      vol     => vol,
      sw2     => sw_sync(2),
      click   => click,
      audio   => open,
      pwm_out => pwm_out
    );

  u_indic : entity work.bloque_indicadores
    port map (
      clk           => clk50,
      rst           => rst,
      modo          => sw_sync(9 downto 8),
      nota          => nota,
      note_on       => note_on,
      sw2           => sw_sync(2),
      sw3           => sw_sync(3),
      led_metro     => led_metro,
      param         => param_sel,
      att           => att,
      dec           => dec,
      sus           => sus,
      rel           => rel,
      onda          => onda,
      vol           => vol,
      tempo         => tempo,
      grabando      => grabando,
      reproduciendo => reproduc,
      n_eventos     => n_eventos,
      evento_actual => evento_act,
      hex0          => hex0,
      hex1          => hex1,
      hex2          => hex2,
      hex3          => hex3,
      hex4          => hex4,
      hex5          => hex5,
      ledr          => ledr,
      lcd_scl       => lcd_scl,
      lcd_sda       => lcd_sda,
      lcd_ack_err   => open
    );

end architecture rtl;