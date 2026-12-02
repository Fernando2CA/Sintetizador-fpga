-- lcd_i2c.vhd
-- Inicializa una LCD 16x2 (controlador HD44780 con adaptador I2C PCF8574) y escribe
-- los 32 caracteres de "texto" solo cuando el texto cambia.
--
-- Estructura (secciones 5.7 y 6.3 del documento):
--   * Maquina de control (Figura 4):  ARRANQUE -> INICIO -> REPOSO <-> ESCRITURA
--   * Maquina de transferencia I2C (Figura 5): LIBRE -> INICIO(START) -> BITS -> ACK -> FIN(STOP)
--   * Entre ambas, un pequeno motor que convierte un byte de la LCD (comando o dato)
--     en cuatro tramas I2C (nibble alto con EN=1 y EN=0, nibble bajo con EN=1 y EN=0).
--
-- Bus: 100 kHz (500 ciclos de reloj por bit). Cada bit se divide en 4 cuartos:
--      SCL baja | SCL sube | SCL alta | SCL baja. SDA se maneja en COLECTOR ABIERTO:
--      solo se pone en '0' o en 'Z' (alta impedancia); nunca se fuerza un '1'.
--      Hacen falta resistencias pull-up externas.
--
-- Mapa del PCF8574 (el mas comun; si el modulo es distinto, solo se cambia la funcion
-- byte_lcd):  P7..P4 = D7..D4, P3 = luz de fondo, P2 = EN, P1 = RW, P0 = RS.
--
-- Generics (para simular con tiempos cortos):
--   CICLOS_BIT : ciclos de reloj por bit de I2C (500 = 100 kHz)
--   CICLOS_MS  : ciclos de reloj por milisegundo (50,000 a 50 MHz); fija las esperas
--                de arranque (50 ms) y de los comandos de inicio
--   DIR_I2C    : direccion de 7 bits del adaptador (0x27; algunos modulos usan 0x3F)
--
-- ack_err (opcional, puede dejarse sin conectar): se queda en 1 si el adaptador alguna
-- vez no respondio con ACK. Sirve para depurar el cableado en la tarjeta.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;
use work.indic_pkg.all;

entity lcd_i2c is
  generic (
    CICLOS_BIT : positive := I2C_CICLOS_BIT;
    CICLOS_MS  : positive := CLK_HZ / 1000;
    DIR_I2C    : std_logic_vector(6 downto 0) := LCD_DIR_I2C
  );
  port (
    clk     : in    std_logic;
    rst     : in    std_logic;                -- reset sincrono, activo en alto
    texto   : in    t_texto;                  -- 32 caracteres ASCII
    lcd_scl : out   std_logic;                -- reloj I2C
    lcd_sda : inout std_logic;                -- datos I2C (colector abierto)
    ack_err : out   std_logic                 -- 1 si hubo un NACK (opcional)
  );
end entity lcd_i2c;

architecture rtl of lcd_i2c is

  subtype t_byte is std_logic_vector(7 downto 0);
  constant Q : positive := CICLOS_BIT / 4;          -- ciclos por cuarto de bit

  ---------------------------------------------------------------------------
  -- Capa 1: transferencia de una trama I2C = START + direccion + dato + STOP
  ---------------------------------------------------------------------------
  type t_i2c is (I_LIBRE, I_INICIO, I_BITS, I_ACK, I_FIN);
  signal i2c_e    : t_i2c := I_LIBRE;
  signal ph       : natural range 0 to 3 := 0;
  signal tq       : natural range 0 to Q-1 := 0;
  signal bit_idx  : natural range 0 to 7 := 7;
  signal scl_r    : std_logic := '1';
  signal sda_r    : std_logic := '1';               -- '0' = tira de la linea, '1' = suelta
  signal fase_dir : boolean := true;                -- true: se envia la direccion
  signal reg_tx   : t_byte := (others => '0');
  signal dato_tx  : t_byte := (others => '0');
  signal tx_go    : std_logic := '0';
  signal tx_dato  : t_byte := (others => '0');
  signal tx_listo : std_logic := '0';
  signal tx_err   : std_logic := '0';

  ---------------------------------------------------------------------------
  -- Capa 2: un byte de la LCD (comando o dato) -> 4 tramas
  ---------------------------------------------------------------------------
  type t_eng is (M_LIBRE, M_ENVIA, M_ESPERA_TX, M_PAUSA);
  signal eng        : t_eng := M_LIBRE;
  signal fr         : natural range 0 to 3 := 0;
  signal e_go       : std_logic := '0';
  signal e_listo    : std_logic := '0';
  signal e_dato     : t_byte := (others => '0');
  signal e_rs       : std_logic := '0';
  signal e_solo_alto: boolean := false;
  signal e_pausa    : natural range 0 to 2**26-1 := 0;
  signal e_cnt      : natural range 0 to 2**26-1 := 0;

  ---------------------------------------------------------------------------
  -- Capa 3: maquina de control de la pantalla
  ---------------------------------------------------------------------------
  type t_ctrl is (C_ARRANQUE, C_INICIO, C_REPOSO, C_ESCRIBE);
  signal ctrl      : t_ctrl := C_ARRANQUE;
  signal paso      : natural range 0 to 63 := 0;
  signal lanz      : std_logic := '0';              -- ya se lanzo el paso actual
  signal c_cnt     : natural range 0 to 2**26-1 := 0;
  signal texto_ant : t_texto := (others => (others => '0'));
  signal sucio     : std_logic := '1';              -- fuerza la primera escritura

  constant N_INIT : natural := 9;                   -- pasos de inicializacion

begin

  ---------------------------------------------------------------------------
  -- Lineas del bus (SDA en colector abierto)
  ---------------------------------------------------------------------------
  lcd_scl <= scl_r;
  lcd_sda <= '0' when sda_r = '0' else 'Z';
  ack_err <= tx_err;

  ---------------------------------------------------------------------------
  -- Capa 1: maquina de la transferencia I2C
  ---------------------------------------------------------------------------
  process (clk)
    variable q_fin : boolean;
  begin
    if rising_edge(clk) then
      tx_listo <= '0';
      if rst = '1' then
        i2c_e  <= I_LIBRE;
        ph     <= 0;
        tq     <= 0;
        scl_r  <= '1';
        sda_r  <= '1';
        tx_err <= '0';
      else
        q_fin := (tq = Q - 1);
        if q_fin then
          tq <= 0;
        else
          tq <= tq + 1;
        end if;

        case i2c_e is

          when I_LIBRE =>                           -- bus libre (SCL = SDA = 1)
            scl_r <= '1';
            sda_r <= '1';
            tq    <= 0;
            ph    <= 0;
            if tx_go = '1' then
              reg_tx   <= DIR_I2C & '0';            -- direccion + bit de escritura
              dato_tx  <= tx_dato;
              fase_dir <= true;
              i2c_e    <= I_INICIO;
            end if;

          when I_INICIO =>                          -- START: SDA baja con SCL en alto
            if q_fin then
              case ph is
                when 0 =>
                  sda_r <= '0';
                  ph    <= 1;
                when 1 =>
                  scl_r <= '0';
                  ph    <= 2;
                when others =>
                  i2c_e   <= I_BITS;
                  ph      <= 0;
                  bit_idx <= 7;
                  sda_r   <= reg_tx(7);
              end case;
            end if;

          when I_BITS =>                            -- 8 bits, MSB primero
            if q_fin then
              case ph is
                when 0 =>
                  scl_r <= '1';
                  ph    <= 1;
                when 1 =>
                  ph    <= 2;
                when 2 =>
                  scl_r <= '0';
                  ph    <= 3;
                when others =>
                  ph <= 0;
                  if bit_idx = 0 then
                    i2c_e <= I_ACK;
                    sda_r <= '1';                   -- se suelta SDA para el ACK
                  else
                    bit_idx <= bit_idx - 1;
                    sda_r   <= reg_tx(bit_idx - 1);
                  end if;
              end case;
            end if;

          when I_ACK =>                             -- noveno pulso: responde el esclavo
            if q_fin then
              case ph is
                when 0 =>
                  scl_r <= '1';
                  ph    <= 1;
                when 1 =>
                  ph    <= 2;
                when 2 =>
                  if lcd_sda /= '0' then            -- no hubo ACK
                    tx_err <= '1';
                  end if;
                  scl_r <= '0';
                  ph    <= 3;
                when others =>
                  ph <= 0;
                  if fase_dir then                  -- sigue el byte de datos
                    fase_dir <= false;
                    reg_tx   <= dato_tx;
                    bit_idx  <= 7;
                    sda_r    <= dato_tx(7);
                    i2c_e    <= I_BITS;
                  else
                    sda_r <= '0';                   -- prepara el STOP
                    i2c_e <= I_FIN;
                  end if;
              end case;
            end if;

          when I_FIN =>                             -- STOP: SDA sube con SCL en alto
            if q_fin then
              case ph is
                when 0 =>
                  scl_r <= '1';
                  ph    <= 1;
                when 1 =>
                  sda_r <= '1';
                  ph    <= 2;
                when 2 =>
                  ph    <= 3;                       -- tiempo de bus libre
                when others =>
                  tx_listo <= '1';
                  i2c_e    <= I_LIBRE;
              end case;
            end if;

        end case;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------------
  -- Capa 2: byte de la LCD -> nibble alto (EN=1, EN=0) y nibble bajo (EN=1, EN=0)
  -- Byte del PCF8574:  D7 D6 D5 D4 | luz | EN | RW | RS
  ---------------------------------------------------------------------------
  process (clk)
    variable b : t_byte;
  begin
    if rising_edge(clk) then
      tx_go   <= '0';
      e_listo <= '0';
      if rst = '1' then
        eng <= M_LIBRE;
        fr  <= 0;
      else
        case eng is

          when M_LIBRE =>
            if e_go = '1' then
              fr  <= 0;
              eng <= M_ENVIA;
            end if;

          when M_ENVIA =>
            case fr is
              when 0      => b := e_dato(7 downto 4) & '1' & '1' & '0' & e_rs;
              when 1      => b := e_dato(7 downto 4) & '1' & '0' & '0' & e_rs;
              when 2      => b := e_dato(3 downto 0) & '1' & '1' & '0' & e_rs;
              when others => b := e_dato(3 downto 0) & '1' & '0' & '0' & e_rs;
            end case;
            tx_go   <= '1';
            tx_dato <= b;
            eng     <= M_ESPERA_TX;

          when M_ESPERA_TX =>
            if tx_listo = '1' then
              if (e_solo_alto and fr = 1) or fr = 3 then
                eng   <= M_PAUSA;
                e_cnt <= e_pausa;
              else
                fr  <= fr + 1;
                eng <= M_ENVIA;
              end if;
            end if;

          when M_PAUSA =>                           -- espera extra del comando (p. ej. borrado)
            if e_cnt = 0 then
              e_listo <= '1';
              eng     <= M_LIBRE;
            else
              e_cnt <= e_cnt - 1;
            end if;

        end case;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------------
  -- Capa 3: maquina de control (arranque, inicio, reposo, escritura)
  ---------------------------------------------------------------------------
  process (clk)
  begin
    if rising_edge(clk) then
      e_go <= '0';
      if rst = '1' then
        ctrl  <= C_ARRANQUE;
        c_cnt <= 0;
        paso  <= 0;
        lanz  <= '0';
        sucio <= '1';
      else
        case ctrl is

          when C_ARRANQUE =>                        -- la LCD necesita unos 50 ms para encender
            if c_cnt >= 50 * CICLOS_MS - 1 then
              ctrl <= C_INICIO;
              paso <= 0;
              lanz <= '0';
            else
              c_cnt <= c_cnt + 1;
            end if;

          when C_INICIO =>                          -- secuencia de inicio (modo de 4 bits)
            if lanz = '0' then
              e_rs        <= '0';
              e_solo_alto <= false;
              e_pausa     <= 0;
              case paso is
                when 0 =>                           -- 0x3 (tres veces) y 0x2: modo de 4 bits
                  e_dato <= x"30"; e_solo_alto <= true; e_pausa <= 5 * CICLOS_MS;
                when 1 =>
                  e_dato <= x"30"; e_solo_alto <= true; e_pausa <= CICLOS_MS;
                when 2 =>
                  e_dato <= x"30"; e_solo_alto <= true; e_pausa <= CICLOS_MS;
                when 3 =>
                  e_dato <= x"20"; e_solo_alto <= true; e_pausa <= CICLOS_MS;
                when 4 =>
                  e_dato <= x"28";                  -- 4 bits, 2 lineas, 5x8
                when 5 =>
                  e_dato <= x"08";                  -- pantalla apagada
                when 6 =>
                  e_dato <= x"01"; e_pausa <= 2 * CICLOS_MS;   -- borrar
                when 7 =>
                  e_dato <= x"06";                  -- cursor hacia la derecha
                when others =>
                  e_dato <= x"0C";                  -- pantalla encendida, sin cursor
              end case;
              e_go <= '1';
              lanz <= '1';
            elsif e_listo = '1' then
              lanz <= '0';
              if paso = N_INIT - 1 then
                ctrl <= C_REPOSO;
              else
                paso <= paso + 1;
              end if;
            end if;

          when C_REPOSO =>                          -- espera a que cambie el texto
            if texto /= texto_ant or sucio = '1' then
              texto_ant <= texto;
              sucio     <= '0';
              paso      <= 0;
              lanz      <= '0';
              ctrl      <= C_ESCRIBE;
            end if;

          when C_ESCRIBE =>                         -- 0x80, 16 caracteres, 0xC0, 16 caracteres
            if lanz = '0' then
              e_solo_alto <= false;
              e_pausa     <= 0;
              if paso = 0 then
                e_rs <= '0';  e_dato <= x"80";
              elsif paso <= 16 then
                e_rs <= '1';  e_dato <= texto_ant(paso - 1);
              elsif paso = 17 then
                e_rs <= '0';  e_dato <= x"C0";
              else
                e_rs <= '1';  e_dato <= texto_ant(paso - 2);
              end if;
              e_go <= '1';
              lanz <= '1';
            elsif e_listo = '1' then
              lanz <= '0';
              if paso = 33 then
                ctrl <= C_REPOSO;
              else
                paso <= paso + 1;
              end if;
            end if;

        end case;
      end if;
    end if;
  end process;

end architecture rtl;
