library ieee;
use ieee.std_logic_1164.all;
use work.synth_pkg.all;

entity bloque_control is
  generic (
    CLK_FREQ_HZ : positive := CLK_HZ;
    DEBOUNCE_MS : positive := 20;
    SCAN_US     : positive := 250
  );
  port (
    clk           : in  std_logic;
    rst           : in  std_logic;

    -- Entradas sincronizadas de usuario (desde sync_reset)
    modo          : in  t_modo;
    key0_sync     : in  std_logic;
    key1_sync     : in  std_logic;

    -- Interfaz fisica del teclado matricial
    col           : in  std_logic_vector(3 downto 0);
    row           : out std_logic_vector(3 downto 0);

    -- Entradas desde secuenciador / bloque de tiempo
    nota_seq      : in  t_nota;
    note_on_seq   : in  std_logic;
    fin_seq       : in  std_logic;
    mem_llena     : in  std_logic;
    n_eventos     : in  std_logic_vector(W_NEVENTOS-1 downto 0);

    -- Salidas hacia cadena_audio
    nota          : out t_nota;
    note_on       : out std_logic;
    onda          : out std_logic;
    att           : out t_att;
    dec           : out t_dec;
    sus           : out t_sus;
    rel           : out t_rel;
    vol           : out t_vol;

    -- Salidas hacia bloque de tiempo / secuenciador / indicadores
    tempo         : out t_tempo;
    param_sel     : out std_logic_vector(2 downto 0);
    octava        : out std_logic;
    grabando      : out std_logic;
    reproduciendo : out std_logic;
    fuente        : out std_logic;
    estado        : out std_logic_vector(2 downto 0)
  );
end entity bloque_control;

architecture rtl of bloque_control is
  signal key_code_s    : std_logic_vector(3 downto 0);
  signal key_valid_s   : std_logic;
  signal key_held_s    : std_logic;

  signal nota_tec_s    : t_nota;
  signal note_on_tec_s : std_logic;
  signal btn_rec_s     : std_logic;
  signal btn_play_s    : std_logic;
  signal fuente_s      : std_logic;
begin

  u_keypad : entity work.keypad
    generic map (
      CLK_FREQ_HZ => CLK_FREQ_HZ,
      DEBOUNCE_MS => DEBOUNCE_MS,
      SCAN_US     => SCAN_US
    )
    port map (
      clk       => clk,
      rst       => rst,
      col       => col,
      row       => row,
      key_code  => key_code_s,
      key_valid => key_valid_s,
      key_held  => key_held_s
    );

  u_decod : entity work.decod_teclado
    port map (
      clk          => clk,
      rst          => rst,
      tecla        => key_code_s,
      tecla_valida => key_valid_s,
      tecla_activa => key_held_s,
      nota_tec     => nota_tec_s,
      note_on_tec  => note_on_tec_s,
      octava       => octava,
      btn_rec      => btn_rec_s,
      btn_play     => btn_play_s
    );

  u_config : entity work.config_regs
    port map (
      clk       => clk,
      rst       => rst,
      modo      => modo,
      key0_sync => key0_sync,
      key1_sync => key1_sync,
      param_sel => param_sel,
      att       => att,
      dec       => dec,
      sus       => sus,
      rel       => rel,
      onda      => onda,
      vol       => vol,
      tempo     => tempo
    );

  u_fsm : entity work.fsm_control
    port map (
      clk           => clk,
      rst           => rst,
      modo          => modo,
      btn_rec       => btn_rec_s,
      btn_play      => btn_play_s,
      fin_seq       => fin_seq,
      mem_llena     => mem_llena,
      n_eventos     => n_eventos,
      grabando      => grabando,
      reproduciendo => reproduciendo,
      fuente        => fuente_s,
      estado        => estado
    );

  u_selector : entity work.selector_nota
    port map (
      clk         => clk,
      rst         => rst,
      fuente      => fuente_s,
      nota_tec    => nota_tec_s,
      note_on_tec => note_on_tec_s,
      nota_seq    => nota_seq,
      note_on_seq => note_on_seq,
      nota        => nota,
      note_on     => note_on
    );

  fuente <= fuente_s;

end architecture rtl;