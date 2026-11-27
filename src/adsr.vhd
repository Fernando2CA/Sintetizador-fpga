library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.synth_pkg.all;

entity adsr is
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;       -- reset sincrono, activo en alto
    note_on     : in  std_logic;       -- 1 mientras la nota esta activa
    att         : in  t_att;           -- Attack, 0 a 23
    dec         : in  t_dec;           -- Decay, 0 a 3
    sus         : in  t_sus;           -- Sustain, 0 a 3
    rel         : in  t_rel;           -- Release, 0 a 3
    muestra_in  : in  t_muestra_s;     -- muestra con signo
    muestra_out : out t_muestra_s;     -- muestra con la envolvente aplicada
    amp         : out t_muestra_u      -- amplitud actual, 0 a 255
  );
end entity adsr;

architecture rtl of adsr is
  signal nivel : unsigned(7 downto 0) := (others => '0');  -- amplitud
  signal cnt   : natural range 0 to 524287 := 0;           -- ciclos del paso actual
  signal pico  : std_logic := '0';                         -- 1 si el Attack ya llego a 255
  signal prod  : signed(16 downto 0);
begin
  process (clk)
    variable i_att : natural range 0 to 31;
    variable paso  : natural;
    variable sust  : natural;
  begin
    if rising_edge(clk) then
      if rst = '1' then
        nivel <= (others => '0');
        cnt   <= 0;
        pico  <= '0';
      else
        i_att := to_integer(unsigned(att));
        if i_att > 23 then
          i_att := 23;
        end if;
        sust := NIVEL_SUS(to_integer(unsigned(sus)));

        if note_on = '0' then
          pico <= '0';
          if nivel > 0 then
            -- Release
            paso := PASO_REL(to_integer(unsigned(rel)));
            if cnt >= paso - 1 then
              nivel <= nivel - 1;
              cnt   <= 0;
            else
              cnt <= cnt + 1;
            end if;
          else
            cnt <= 0;                      -- Reposo
          end if;

        elsif pico = '0' then
          -- Attack
          if nivel = 255 then
            pico <= '1';
            cnt  <= 0;
          else
            paso := PASO_ATT(i_att);
            if cnt >= paso - 1 then
              nivel <= nivel + 1;
              cnt   <= 0;
            else
              cnt <= cnt + 1;
            end if;
          end if;

        elsif nivel > sust then
          -- Decay
          paso := PASO_DEC(to_integer(unsigned(dec)));
          if cnt >= paso - 1 then
            nivel <= nivel - 1;
            cnt   <= 0;
          else
            cnt <= cnt + 1;
          end if;

        else
          cnt <= 0;                        -- Sustain
        end if;
      end if;
    end if;
  end process;

  amp         <= nivel;
  prod        <= muestra_in * signed('0' & nivel);
  muestra_out <= prod(15 downto 8);        -- (muestra * amplitud) / 256
end architecture rtl;