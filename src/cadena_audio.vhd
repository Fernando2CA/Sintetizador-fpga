library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity cadena_audio is
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;       -- reset sincrono, activo en alto
    nota    : in  t_nota;          -- indice de nota 0..23
    note_on : in  std_logic;       -- 1 mientras la nota debe sonar
    onda    : in  std_logic;       -- 0 cuadrada, 1 triangular
    att     : in  t_att;
    dec     : in  t_dec;
    sus     : in  t_sus;
    rel     : in  t_rel;
    vol     : in  t_vol;           -- volumen 0..4
    sw2     : in  std_logic;       -- tremolo encendido
    click   : in  t_muestra_s;     -- pitido del metronomo (0 = no suena)
    audio   : out t_muestra_u;     -- muestra de 0..255 que entra al PWM
    pwm_out : out std_logic        -- salida hacia el filtro RC
  );
end entity cadena_audio;

architecture rtl of cadena_audio is
  signal fase     : t_fase;
  signal m_onda   : t_muestra_s;
  signal m_adsr   : t_muestra_s;
  signal m_vol    : t_muestra_s;
  signal m_trem   : t_muestra_s;
  signal m_mezcla : t_muestra_u;
begin
  u_dds : entity work.dds_nota
    port map (clk => clk, rst => rst, nota => nota, fase => fase);

  u_onda : entity work.gen_onda
    port map (fase => fase, onda => onda, muestra => m_onda);

  u_adsr : entity work.adsr
    port map (clk => clk, rst => rst, note_on => note_on,
              att => att, dec => dec, sus => sus, rel => rel,
              muestra_in => m_onda, muestra_out => m_adsr, amp => open);

  u_vol : entity work.volumen
    port map (muestra_in => m_adsr, vol => vol, muestra_out => m_vol);

  u_trem : entity work.tremolo
    port map (clk => clk, rst => rst, sw2 => sw2,
              muestra_in => m_vol, muestra_out => m_trem);

  u_mezcla : entity work.mezclador
    port map (muestra => m_trem, click => click, salida => m_mezcla);

  u_pwm : entity work.pwm
    port map (clk => clk, rst => rst, muestra => m_mezcla, pwm_out => pwm_out);

  audio <= m_mezcla;
end architecture rtl;