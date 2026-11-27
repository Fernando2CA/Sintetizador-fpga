library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity tb_volumen is
end entity tb_volumen;

architecture sim of tb_volumen is
  signal muestra_in  : t_muestra_s := (others => '0');
  signal vol         : t_vol := (others => '0');
  signal muestra_out : t_muestra_s;
begin
  uut : entity work.volumen
    port map (muestra_in => muestra_in, vol => vol,
              muestra_out => muestra_out);

  estimulos : process
    procedure probar(m : in integer; nivel : in natural;
                     esperado : in integer) is
    begin
      muestra_in <= to_signed(m, W_MUESTRA);
      vol        <= std_logic_vector(to_unsigned(nivel, W_VOL));
      wait for 10 ns;
      assert to_integer(muestra_out) = esperado
        report "entrada " & integer'image(m) &
               ", nivel " & integer'image(nivel) &
               ": esperado " & integer'image(esperado) &
               ", obtenido " & integer'image(to_integer(muestra_out))
        severity error;
    end procedure;
  begin
    probar( 100, 0,    0);
    probar( 100, 1,   12);
    probar( 100, 2,   25);
    probar( 100, 3,   50);
    probar( 100, 4,  100);
    probar(-100, 0,    0);
    probar(-100, 1,  -13);
    probar(-100, 2,  -25);
    probar(-100, 3,  -50);
    probar(-100, 4, -100);
    probar( 100, 5,    0);   -- nivel invalido: silencio

    -- barrido: una rampa de -127 a 127 en cada nivel
    for v in 0 to 4 loop
      vol <= std_logic_vector(to_unsigned(v, W_VOL));
      for i in -127 to 127 loop
        muestra_in <= to_signed(i, W_MUESTRA);
        wait for 10 ns;
      end loop;
    end loop;

    report "tb_volumen: todas las pruebas pasaron" severity note;
    wait;
  end process;
end architecture sim;