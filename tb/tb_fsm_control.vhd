library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_fsm_control is
end entity tb_fsm_control;

architecture sim of tb_fsm_control is
    constant CLK_PERIOD : time := 20 ns; -- 50 MHz

    signal clk           : std_logic := '0';
    signal rst           : std_logic := '1';
    signal modo          : std_logic_vector(1 downto 0) := "00";
    signal btn_rec       : std_logic := '0';
    signal btn_play      : std_logic := '0';
    signal fin_seq       : std_logic := '0';
    signal mem_llena     : std_logic := '0';
    signal n_eventos     : std_logic_vector(6 downto 0) := (others => '0');

    signal grabando      : std_logic;
    signal reproduciendo : std_logic;
    signal fuente        : std_logic;
    signal estado        : std_logic_vector(2 downto 0);

    signal done          : boolean := false;

    procedure pulso_ciclo(
        signal s_sig : out std_logic
    ) is
    begin
        wait until rising_edge(clk);
        s_sig <= '1';
        wait until rising_edge(clk);
        s_sig <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
    end procedure;
begin
    clk <= not clk after CLK_PERIOD / 2 when not done else '0';

    uut : entity work.fsm_control
        port map (
            clk           => clk,
            rst           => rst,
            modo          => modo,
            btn_rec       => btn_rec,
            btn_play      => btn_play,
            fin_seq       => fin_seq,
            mem_llena     => mem_llena,
            n_eventos     => n_eventos,
            grabando      => grabando,
            reproduciendo => reproduciendo,
            fuente        => fuente,
            estado        => estado
        );

    stim_proc : process
    begin
        rst       <= '1';
        modo      <= "00";
        btn_rec   <= '0';
        btn_play  <= '0';
        fin_seq   <= '0';
        mem_llena <= '0';
        n_eventos <= (others => '0');
        wait for 60 ns;

        wait until rising_edge(clk);
        rst <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;

        -- 1. Estado inicial: Interpretacion ("000"), fuente teclado ('0')
        assert estado = "000" and grabando = '0' and reproduciendo = '0' and fuente = '0'
            report "Error: estado inicial debio ser Interpretacion (000)" severity error;

        -- Botones de control fuera de su modo deben ignorarse
        pulso_ciclo(btn_rec);
        pulso_ciclo(btn_play);
        assert estado = "000" report "Error: botones fuera de modo no deben cambiar estado" severity error;

        -- 2. Pasar a modo Grabacion ("01") -> Grab. espera ("001"), iniciar y detener con btn_rec
        modo <= "01";
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert estado = "001" and grabando = '0' and fuente = '0'
            report "Error: modo 01 debio entrar a Grab. espera (001)" severity error;

        pulso_ciclo(btn_rec); -- pasa a Grabando ("010")
        assert estado = "010" and grabando = '1'
            report "Error: btn_rec debio activar Grabando (010)" severity error;

        pulso_ciclo(btn_rec); -- regresa a Grab. espera ("001")
        assert estado = "001" and grabando = '0'
            report "Error: segundo btn_rec debio regresar a Grab. espera (001)" severity error;

        -- 3. Iniciar grabacion y verificar detencion automatica cuando mem_llena = '1'
        pulso_ciclo(btn_rec);
        assert estado = "010" and grabando = '1' report "Error: no entro a Grabando" severity error;

        wait until rising_edge(clk);
        mem_llena <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert estado = "001" and grabando = '0'
            report "Error: mem_llena debio detener la grabacion y volver a 001" severity error;
        mem_llena <= '0';

        -- 4. Pasar a modo Reproduccion ("10") -> Repro. espera ("011"), fuente = '1'
        modo <= "10";
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert estado = "011" and fuente = '1' and reproduciendo = '0'
            report "Error: modo 10 debio entrar a Repro. espera (011) con fuente = '1'" severity error;

        -- Con n_eventos = 0, btn_play no debe iniciar reproduccion
        pulso_ciclo(btn_play);
        assert estado = "011" and reproduciendo = '0'
            report "Error: no debe reproducir cuando n_eventos = 0" severity error;

        -- Con n_eventos > 0, btn_play inicia Reproduciendo ("100") y fin_seq regresa a espera ("011")
        n_eventos <= std_logic_vector(to_unsigned(5, 7));
        pulso_ciclo(btn_play);
        assert estado = "100" and reproduciendo = '1' and fuente = '1'
            report "Error: btn_play con eventos debio iniciar Reproduciendo (100)" severity error;

        pulso_ciclo(fin_seq);
        assert estado = "011" and reproduciendo = '0'
            report "Error: fin_seq debio regresar a Repro. espera (011)" severity error;

        -- 5. Iniciar reproduccion y cambiar abruptamente a modo Configuracion ("11")
        pulso_ciclo(btn_play);
        assert estado = "100" and reproduciendo = '1' report "Error: no entro a Reproduciendo" severity error;

        modo <= "11";
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert estado = "101" and reproduciendo = '0' and grabando = '0' and fuente = '0'
            report "Error: cambio de modo a 11 debio pasar a Configuracion (101) con fuente = '0'" severity error;

        wait for 60 ns;
        done <= true;
        report "Simulacion tb_fsm_control completada" severity note;
        wait;
    end process;
end architecture sim;