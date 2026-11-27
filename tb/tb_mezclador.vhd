library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_mezclador is
end entity tb_mezclador;

architecture sim of tb_mezclador is
  signal muestra : t_muestra_s := (others => '0');
  signal click   : t_muestra_s := (others => '0');
  signal salida  : t_muestra_u;
begin
  uut : entity work.mezclador
    port map (muestra => muestra, click => click, salida => salida);

  estimulos : process
    variable valor : integer;

    procedure probar(m, c, esperado : in integer) is
    begin
      muestra <= to_signed(m, W_MUESTRA);
      click   <= to_signed(c, W_MUESTRA);
      wait for 10 ns;
      assert to_integer(salida) = esperado
        report "muestra " & integer'image(m) &
               ", click " & integer'image(c) &
               ": esperado " & integer'image(esperado) &
               ", obtenido " & integer'image(to_integer(salida))
        severity error;
    end procedure;
  begin
    -- sin pitido: la muestra pasa sin cambios, mas 128
    probar(   0,   0, 128);
    probar( 100,   0, 228);
    probar(-100,   0,  28);
    probar( 127,   0, 255);
    probar(-128,   0,   0);

    -- con pitido: promedio de las dos senales, mas 128
    probar( 100,  96, 226);
    probar(-100, -96,  30);
    probar( 127,  96, 239);
    probar(-128, -96,  16);
    probar(   0,  96, 176);
    probar( 100, -96, 130);

    -- barrido: una rampa de -127 a 127 con el pitido en 0, +96 y -96
    for p in 0 to 2 loop
      case p is
        when 0      => valor := 0;
        when 1      => valor := 96;
        when others => valor := -96;
      end case;
      click <= to_signed(valor, W_MUESTRA);
      for i in -127 to 127 loop
        muestra <= to_signed(i, W_MUESTRA);
        wait for 10 ns;
      end loop;
    end loop;

    report "tb_mezclador: todas las pruebas pasaron" severity note;
    wait;
  end process;
end architecture sim;