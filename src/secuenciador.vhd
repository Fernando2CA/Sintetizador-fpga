-- secuenciador.vhd
-- RAM de 64 x 16 bits y maquina de estados de grabacion y reproduccion.
--
-- Evento de 16 bits:  [15] tipo (0 nota, 1 silencio) | [14:10] nota | [9:0] duracion
-- La duracion se cuenta en unidades de 10 ms con tick10ms (1 a 1023).
--
-- Estados (Figura 3 y Tabla 7 del documento). Para leer la RAM sincrona se
-- agregan dos estados internos de apoyo: REPRO_LEC2 (dato ya disponible) y
-- REPRO_GAP (separa dos notas distintas seguidas para reiniciar la ADSR).
--
-- Notas de integracion:
--  * grabando / reproduciendo son niveles que entrega fsm_control; el inicio de
--    cada accion se detecta por flanco de subida.
--  * note_on_tec es el nivel "tecla de nota presionada" (ya con antirrebote) y
--    nota_tec la nota de esa tecla.
--  * mem_llena queda en 1 desde que se guarda el evento 64 hasta que fsm_control
--    baja grabando (asi un reinicio de la grabacion no la ve como llena).
--  * fin_seq es un pulso de un ciclo al terminar la reproduccion.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity secuenciador is
  port (
    clk           : in  std_logic;
    rst           : in  std_logic;             -- reset sincrono, activo en alto
    tick10ms      : in  std_logic;             -- pulso cada 10 ms
    grabando      : in  std_logic;             -- de fsm_control
    reproduciendo : in  std_logic;             -- de fsm_control
    nota_tec      : in  t_nota;                -- nota del teclado (0 a 23)
    note_on_tec   : in  std_logic;             -- 1 mientras la tecla esta presionada
    nota_seq      : out t_nota;                -- nota que reproduce
    note_on_seq   : out std_logic;             -- 1 mientras suena un evento de nota
    fin_seq       : out std_logic;             -- pulso: termino la secuencia
    mem_llena     : out std_logic;             -- memoria llena (64 eventos)
    n_eventos     : out t_neventos;            -- eventos grabados (0 a 64)
    evento_actual : out t_dir                  -- evento que se reproduce (0 a 63)
  );
end entity secuenciador;

architecture rtl of secuenciador is

  type t_estado is (REPOSO, GRAB_ESPERA, GRAB_NOTA, GRAB_SIL,
                    REPRO_LECTURA, REPRO_LEC2, REPRO_GAP, REPRO_SONIDO);
  signal est : t_estado := REPOSO;

  -- memoria de eventos
  type t_ram is array (0 to MAX_EVENTOS-1) of t_evento;
  signal ram   : t_ram := (others => (others => '0'));
  signal we    : std_logic := '0';
  signal waddr : unsigned(W_DIR-1 downto 0) := (others => '0');
  signal raddr : unsigned(W_DIR-1 downto 0) := (others => '0');
  signal wdata : t_evento := (others => '0');
  signal rdata : t_evento := (others => '0');

  signal n        : natural range 0 to MAX_EVENTOS := 0;       -- eventos guardados
  signal idx      : natural range 0 to MAX_EVENTOS-1 := 0;     -- evento en reproduccion
  signal dur      : natural range 0 to MAX_DURACION := 0;      -- cuenta de ticks
  signal nota_lat : t_nota := (others => '0');                 -- nota que se graba
  signal nota_s   : t_nota := (others => '0');                 -- nota que se reproduce
  signal nota_pend: t_nota := (others => '0');
  signal on_s     : std_logic := '0';
  signal llena    : std_logic := '0';

  signal grab_prev : std_logic := '0';
  signal repr_prev : std_logic := '0';

  function palabra (tipo : std_logic; nota : t_nota; d : natural) return t_evento is
    variable w : t_evento;
  begin
    w(15)           := tipo;
    w(14 downto 10) := nota;
    w(9 downto 0)   := std_logic_vector(to_unsigned(d, 10));
    return w;
  end function;

begin

  ---------------------------------------------------------------------------
  -- RAM: escritura y lectura sincronas (se infiere en bloques M9K)
  ---------------------------------------------------------------------------
  process (clk)
  begin
    if rising_edge(clk) then
      if we = '1' then
        ram(to_integer(waddr)) <= wdata;
      end if;
      rdata <= ram(to_integer(raddr));
    end if;
  end process;

  raddr <= to_unsigned(idx, W_DIR);

  ---------------------------------------------------------------------------
  -- Maquina de estados
  ---------------------------------------------------------------------------
  process (clk)
    variable escribe : boolean;
    variable w       : t_evento;
    variable d       : natural range 0 to 1023;
  begin
    if rising_edge(clk) then
      escribe   := false;
      w         := (others => '0');
      we        <= '0';
      fin_seq   <= '0';
      grab_prev <= grabando;
      repr_prev <= reproduciendo;

      if rst = '1' then
        est       <= REPOSO;
        n         <= 0;
        idx       <= 0;
        dur       <= 0;
        on_s      <= '0';
        llena     <= '0';
        nota_s    <= (others => '0');
        nota_lat  <= (others => '0');
        grab_prev <= '0';
        repr_prev <= '0';
      else
        case est is

          -------------------------------------------------------------------
          when REPOSO =>
            on_s <= '0';
            if grabando = '0' then
              llena <= '0';
            end if;
            if grabando = '1' and grab_prev = '0' then
              n     <= 0;                       -- la nueva grabacion sustituye a la anterior
              llena <= '0';
              dur   <= 0;
              est   <= GRAB_ESPERA;
            elsif reproduciendo = '1' and repr_prev = '0' then
              if n = 0 then
                fin_seq <= '1';                 -- no hay nada que reproducir
              else
                idx <= 0;
                est <= REPRO_LECTURA;
              end if;
            end if;

          -------------------------------------------------------------------
          when GRAB_ESPERA =>                   -- todavia no cuenta tiempo
            if grabando = '0' then
              est <= REPOSO;
            elsif note_on_tec = '1' then
              nota_lat <= nota_tec;
              dur      <= 0;
              est      <= GRAB_NOTA;
            end if;

          -------------------------------------------------------------------
          when GRAB_NOTA =>                     -- cuenta mientras la tecla sigue presionada
            if grabando = '0' then              -- se guarda la nota pendiente
              if dur > 0 then
                escribe := true;
                w := palabra('0', nota_lat, dur);
              end if;
              est <= REPOSO;
            elsif note_on_tec = '0' then        -- se solto la tecla
              if dur > 0 then
                escribe := true;
                w := palabra('0', nota_lat, dur);
              end if;
              dur <= 0;
              est <= GRAB_SIL;
            elsif nota_tec /= nota_lat then     -- otra tecla sin soltar la anterior
              if dur > 0 then
                escribe := true;
                w := palabra('0', nota_lat, dur);
              end if;
              nota_lat <= nota_tec;
              dur      <= 0;
            elsif tick10ms = '1' then
              if dur = MAX_DURACION - 1 then    -- 1023: se parte en otro evento
                escribe := true;
                w := palabra('0', nota_lat, MAX_DURACION);
                dur <= 0;
              else
                dur <= dur + 1;
              end if;
            end if;

          -------------------------------------------------------------------
          when GRAB_SIL =>                      -- tiempo entre una tecla y la siguiente
            if grabando = '0' then              -- silencio al final: no se guarda
              est <= REPOSO;
            elsif note_on_tec = '1' then
              if dur > 0 then                   -- pausa menor a 10 ms: no se guarda
                escribe := true;
                w := palabra('1', (others => '0'), dur);
              end if;
              nota_lat <= nota_tec;
              dur      <= 0;
              est      <= GRAB_NOTA;
            elsif tick10ms = '1' then
              if dur = MAX_DURACION - 1 then
                escribe := true;
                w := palabra('1', (others => '0'), MAX_DURACION);
                dur <= 0;
              else
                dur <= dur + 1;
              end if;
            end if;

          -------------------------------------------------------------------
          when REPRO_LECTURA =>                 -- raddr ya apunta al evento; espera el dato
            est <= REPRO_LEC2;

          when REPRO_LEC2 =>                    -- rdata ya tiene el evento
            d := to_integer(unsigned(rdata(9 downto 0)));
            if d = 0 then
              d := 1;                           -- proteccion: duracion nunca es 0
            end if;
            dur <= d;
            if rdata(15) = '1' then             -- silencio
              on_s <= '0';
              est  <= REPRO_SONIDO;
            elsif on_s = '1' and nota_s = rdata(14 downto 10) then
              est <= REPRO_SONIDO;              -- misma nota seguida: sigue sonando
            elsif on_s = '1' then               -- otra nota seguida: baja note_on un ciclo
              on_s      <= '0';
              nota_pend <= rdata(14 downto 10);
              est       <= REPRO_GAP;
            else
              nota_s <= rdata(14 downto 10);
              on_s   <= '1';
              est    <= REPRO_SONIDO;
            end if;

          when REPRO_GAP =>
            nota_s <= nota_pend;
            on_s   <= '1';
            est    <= REPRO_SONIDO;

          when REPRO_SONIDO =>
            if tick10ms = '1' then
              if dur <= 1 then                  -- termino la duracion del evento
                if idx + 1 >= n then            -- era el ultimo
                  on_s    <= '0';
                  fin_seq <= '1';
                  est     <= REPOSO;
                else
                  idx <= idx + 1;
                  est <= REPRO_LECTURA;
                end if;
              else
                dur <= dur - 1;
              end if;
            end if;

        end case;

        -- escritura del evento en la RAM (una por ciclo como maximo)
        if escribe then
          we    <= '1';
          waddr <= to_unsigned(n, W_DIR);
          wdata <= w;
          n     <= n + 1;
          if n = MAX_EVENTOS - 1 then           -- memoria llena: la grabacion se detiene sola
            llena <= '1';
            est   <= REPOSO;
          end if;
        end if;

        -- la reproduccion se detiene si fsm_control baja reproduciendo
        if reproduciendo = '0' and
           (est = REPRO_LECTURA or est = REPRO_LEC2 or est = REPRO_GAP or est = REPRO_SONIDO) then
          on_s <= '0';
          est  <= REPOSO;
        end if;
      end if;
    end if;
  end process;

  nota_seq      <= nota_s;
  note_on_seq   <= on_s;
  mem_llena     <= llena;
  n_eventos     <= std_logic_vector(to_unsigned(n, W_NEVENTOS));
  evento_actual <= std_logic_vector(to_unsigned(idx, W_DIR));

end architecture rtl;
