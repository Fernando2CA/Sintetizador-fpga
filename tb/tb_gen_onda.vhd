library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_gen_onda is
end entity tb_gen_onda;

architecture sim of tb_gen_onda is
  signal fase    : t_fase := (others => '0');
  signal onda    : std_logic := '0';
  signal muestra : t_muestra_s;
begin
  uut : entity work.gen_onda
    port map (fase => fase, onda => onda, muestra => muestra);

  estimulos : process
    procedure probar(f : in t_fase; o : in std_logic;
                     esperado : in integer; nombre : in string) is
    begin
      fase <= f;
      onda <= o;
      wait for 10 ns;
      assert to_integer(muestra) = esperado
        report nombre & ": esperado " & integer'image(esperado) &
               ", obtenido " & integer'image(to_integer(muestra))
        severity error;
    end procedure;
  begin
    -- onda cuadrada
    probar(x"00000000", '0', -127, "cuadrada fase 0");
    probar(x"7FFFFFFF", '0', -127, "cuadrada antes de la mitad");
    probar(x"80000000", '0',  127, "cuadrada en la mitad");
    probar(x"FFFFFFFF", '0',  127, "cuadrada al final");

    -- onda triangular
    probar(x"00000000", '1', -128, "triangular minimo");
    probar(x"40000000", '1',    0, "triangular a un cuarto");
    probar(x"7F800000", '1',  127, "triangular maximo subiendo");
    probar(x"80000000", '1',  127, "triangular maximo bajando");
    probar(x"FF800000", '1', -128, "triangular minimo bajando");

    -- barrido de un periodo completo para la grafica
    onda <= '0';
    for i in 0 to 1023 loop
      fase <= std_logic_vector(shift_left(to_unsigned(i, 32), 22));
      wait for 10 ns;
    end loop;

    onda <= '1';
    for i in 0 to 1023 loop
      fase <= std_logic_vector(shift_left(to_unsigned(i, 32), 22));
      wait for 10 ns;
    end loop;

    report "tb_gen_onda: todas las pruebas pasaron" severity note;
    wait;
  end process;
end architecture sim;