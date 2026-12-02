-- indic_pkg.vhd
-- Paquete auxiliar del bloque C (tiempo, secuenciador, indicadores).
-- Completa a synth_pkg SIN modificarlo: tipos y funciones que synth_pkg no trae
-- (parametro activo, texto de la LCD, decodificador de 7 segmentos, contadores del
-- secuenciador). Si el equipo prefiere, estas declaraciones se pueden mover a
-- synth_pkg.vhd; los nombres no cambian.
-- Compilar DESPUES de synth_pkg.vhd.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

package indic_pkg is

  ---------------------------------------------------------------------------
  -- Parametro activo del modo Configuracion (lo entrega config_regs).
  -- Orden del ciclo de KEY1: A -> d -> S -> r -> o -> U -> t -> A
  ---------------------------------------------------------------------------
  constant W_PARAM : natural := 3;
  subtype t_param is std_logic_vector(W_PARAM-1 downto 0);
  constant PARAM_ATT   : t_param := "000";   -- A
  constant PARAM_DEC   : t_param := "001";   -- d
  constant PARAM_SUS   : t_param := "010";   -- S
  constant PARAM_REL   : t_param := "011";   -- r
  constant PARAM_ONDA  : t_param := "100";   -- o
  constant PARAM_VOL   : t_param := "101";   -- U
  constant PARAM_TEMPO : t_param := "110";   -- t

  ---------------------------------------------------------------------------
  -- Contadores del secuenciador
  ---------------------------------------------------------------------------
  subtype t_neventos is std_logic_vector(W_NEVENTOS-1 downto 0);  -- 0..64
  subtype t_dir      is std_logic_vector(W_DIR-1 downto 0);       -- 0..63

  ---------------------------------------------------------------------------
  -- Displays de 7 segmentos: bit 0 = segmento a ... bit 6 = segmento g
  -- (igual que HEXn[0] ... HEXn[6] de la DE10-Lite), ACTIVOS EN BAJO.
  ---------------------------------------------------------------------------
  subtype t_seg7 is std_logic_vector(6 downto 0);

  ---------------------------------------------------------------------------
  -- Texto de la pantalla LCD: 32 caracteres ASCII (2 lineas de 16)
  ---------------------------------------------------------------------------
  type t_texto is array (0 to 31) of std_logic_vector(7 downto 0);

  function seg7  (c : character) return t_seg7;             -- activo en bajo
  function ascii (c : character) return std_logic_vector;   -- 8 bits
  function digito (n : natural) return character;           -- 0..9 -> '0'..'9'
  function pc_nota (idx : natural) return natural;          -- 0..11 (do..si)
  function letra_nota (pc : natural) return character;      -- 'C','D','E',...
  function es_sostenida (pc : natural) return boolean;
  function bpm_de_tempo (t : natural) return natural;       -- 0..3 -> 60..150
  -- n / 10 y n mod 10 SIN divisor (solo comparadores): validos para n = 0..99
  -- (con n > 99 saturan en 9 decenas). Evitan que Quartus infiera lpm_divide.
  function div10 (n : natural) return natural;
  function mod10 (n : natural) return natural;

end package indic_pkg;


package body indic_pkg is

  function seg7 (c : character) return t_seg7 is
    variable p : t_seg7;     -- patron activo en alto, orden g f e d c b a
  begin
    case c is
      when '0'       => p := "0111111";
      when '1'       => p := "0000110";
      when '2'       => p := "1011011";
      when '3'       => p := "1001111";
      when '4'       => p := "1100110";
      when '5' | 'S' | 's' => p := "1101101";
      when '6'       => p := "1111101";
      when '7'       => p := "0000111";
      when '8'       => p := "1111111";
      when '9'       => p := "1101111";
      when 'A' | 'a' => p := "1110111";
      when 'b' | 'B' => p := "1111100";
      when 'C'       => p := "0111001";
      when 'd' | 'D' => p := "1011110";
      when 'E'       => p := "1111001";
      when 'F'       => p := "1110001";
      when 'G'       => p := "0111101";
      when 'r' | 'R' => p := "1010000";
      when 'P'       => p := "1110011";
      when 'L'       => p := "0111000";
      when 'y' | 'Y' => p := "1101110";
      when 'o' | 'O' => p := "1011100";
      when 'U' | 'u' => p := "0111110";
      when 't' | 'T' => p := "1111000";
      when '-'       => p := "1000000";
      when others    => p := "0000000";   -- apagado
    end case;
    return not p;                          -- activo en bajo
  end function;

  function ascii (c : character) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(character'pos(c), 8));
  end function;

  function digito (n : natural) return character is
  begin
    if n > 9 then
      return '?';
    end if;
    return character'val(48 + n);
  end function;

  function pc_nota (idx : natural) return natural is
  begin
    if idx >= 12 then
      return idx - 12;
    end if;
    return idx;
  end function;

  function letra_nota (pc : natural) return character is
  begin
    case pc is
      when 0 | 1   => return 'C';
      when 2 | 3   => return 'D';
      when 4       => return 'E';
      when 5 | 6   => return 'F';
      when 7 | 8   => return 'G';
      when 9 | 10  => return 'A';
      when others  => return 'B';
    end case;
  end function;

  function es_sostenida (pc : natural) return boolean is
  begin
    return pc = 1 or pc = 3 or pc = 6 or pc = 8 or pc = 10;
  end function;

  function bpm_de_tempo (t : natural) return natural is
  begin
    case t is
      when 0      => return 60;
      when 1      => return 90;
      when 2      => return 120;
      when others => return 150;
    end case;
  end function;

  function div10 (n : natural) return natural is
    variable q : natural range 0 to 9 := 0;
  begin
    for i in 1 to 9 loop
      if n >= 10 * i then
        q := i;
      end if;
    end loop;
    return q;
  end function;

  function mod10 (n : natural) return natural is
  begin
    return n - 10 * div10(n);
  end function;

end package body indic_pkg;
