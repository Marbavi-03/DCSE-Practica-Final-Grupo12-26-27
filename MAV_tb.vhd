----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 23.11.2026 21:38:53
-- Design Name: 
-- Module Name: MAV_tb - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity MAV_tb is
end MAV_tb;

architecture Behavioral of MAV_tb is

    constant CLK_PERIOD : time := 10 ns;            -- CLK100
    constant N_VENTANA  : integer := 16384;         -- tiene que ser igual que N en MAV.vhd

    -- Componente a probar
    component MAV
        Port (
            CLK100  : in  std_logic;
            nRST    : in  std_logic;
            DATO    : in  std_logic_vector(11 downto 0);
            DRDY    : in  std_logic;
            MAV_VAL : out std_logic_vector(11 downto 0);
            MAV_OK  : out std_logic
        );
    end component;

    -- Senales del testbench
    signal CLK100_tb   : std_logic := '0';
    signal nRST_tb     : std_logic := '0';
    signal DATO_tb     : std_logic_vector(11 downto 0) := (others => '0');
    signal DRDY_tb     : std_logic := '0';
    signal MAV_VAL_tb  : std_logic_vector(11 downto 0);
    signal MAV_OK_tb   : std_logic;

    signal fin_tb      : boolean := false;          -- para parar el reloj y para el temporizador de seguridad
    signal n_ok        : integer := 0;              -- cuantos pulsos de MAV_OK han salido
    signal ok_ant      : std_logic := '0';

begin

    -- Instanciacion del componente
    UUT: MAV
        port map (
            CLK100  => CLK100_tb,
            nRST    => nRST_tb,
            DATO    => DATO_tb,
            DRDY    => DRDY_tb,
            MAV_VAL => MAV_VAL_tb,
            MAV_OK  => MAV_OK_tb
        );

    -- Reloj de 100 MHz (se para cuando acaba el testbench)
    esti_clk: process
    begin
        while not fin_tb loop
            CLK100_tb <= '0';
            wait for CLK_PERIOD / 2;
            CLK100_tb <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process esti_clk;

    -- Cuenta los pulsos de MAV_OK y comprueba que duran 1 ciclo
    monitor: process(CLK100_tb)
    begin
        if rising_edge(CLK100_tb) then
            if MAV_OK_tb = '1' then
                n_ok <= n_ok + 1;
            end if;
            assert not (MAV_OK_tb = '1' and ok_ant = '1')
                report "MAV_OK tiene que durar solo 1 ciclo" severity ERROR;
            ok_ant <= MAV_OK_tb;
        end if;
    end process monitor;

    -- Temporizador de seguridad
    vigilante: process
    begin
        wait until fin_tb for 10 ms;
        assert fin_tb report "El testbench no ha terminado (se ha quedado esperando)" severity ERROR;
        wait;
    end process vigilante;

    -- Estimulos
    stim_proc: process

        -- Espera n ciclos de reloj (siempre justo despues de un flanco de subida,
        -- asi las entradas nunca cambian a la vez que el flanco)
        procedure ciclos (n : in integer) is
        begin
            for k in 1 to n loop
                wait until rising_edge(CLK100_tb);
            end loop;
        end procedure;

        -- Manda una muestra: DRDY a 1 durante un ciclo y otro ciclo de descanso
        procedure manda (valor : in integer) is
        begin
            DATO_tb <= std_logic_vector(to_unsigned(valor, 12));
            DRDY_tb <= '1';
            wait until rising_edge(CLK100_tb);
            DRDY_tb <= '0';
            wait until rising_edge(CLK100_tb);
        end procedure;

        -- Manda una ventana completa de muestras y comprueba el resultado
        --   tipo 0: todas las muestras valen a
        --   tipo 1: las muestras alternan entre a y b
        --   tipo 2: rampa de 0 a 4095 que se repite
        procedure ventana (tipo : in integer; a : in integer; b : in integer;
                           esperado : in integer; texto : in string) is
            variable n_antes : integer;
            variable valor   : integer;
        begin
            n_antes := n_ok;
            for i in 0 to N_VENTANA-1 loop
                if tipo = 0 then
                    valor := a;
                elsif tipo = 1 then
                    if i mod 2 = 0 then
                        valor := a;
                    else
                        valor := b;
                    end if;
                else
                    valor := i mod 4096;
                end if;
                manda(valor);
                -- cuando faltaba una muestra todavia no puede haber resultado
                if i = N_VENTANA-2 then
                    assert (n_ok = n_antes)
                        report texto & ": MAV_OK ha salido antes de la ultima muestra" severity ERROR;
                end if;
            end loop;
            ciclos(3);
            assert (n_ok = n_antes + 1)
                report texto & ": tenia que salir un solo pulso de MAV_OK" severity ERROR;
            assert (to_integer(unsigned(MAV_VAL_tb)) = esperado)
                report texto & ": MAV = " & integer'image(to_integer(unsigned(MAV_VAL_tb))) &
                       " y tenia que ser " & integer'image(esperado) severity ERROR;
        end procedure;

        variable n_antes : integer;
    begin

        ------------------------------------------------------------------
        -- Test 0: reset
        ------------------------------------------------------------------
        report "Test 0: reset" severity NOTE;
        nRST_tb <= '0';
        ciclos(5);
        assert (MAV_OK_tb = '0') report "Reset: MAV_OK tiene que ser 0" severity ERROR;
        assert (unsigned(MAV_VAL_tb) = 0) report "Reset: MAV_VAL tiene que ser 0" severity ERROR;
        nRST_tb <= '1';
        ciclos(5);

        ------------------------------------------------------------------
        -- Test 1: sin DRDY no se acumula nada, aunque DATO se mueva
        ------------------------------------------------------------------
        report "Test 1: sin DRDY" severity NOTE;
        n_antes := n_ok;
        DATO_tb <= x"FFF";
        ciclos(20000);                                  -- mas ciclos que una ventana
        assert (n_ok = n_antes) report "Sin DRDY no tiene que salir ningun resultado" severity ERROR;
        assert (unsigned(MAV_VAL_tb) = 0) report "Sin DRDY MAV_VAL tiene que seguir en 0" severity ERROR;

        ------------------------------------------------------------------
        -- Test 2: senal constante por encima de la referencia (2048 + 500)
        ------------------------------------------------------------------
        report "Test 2: constante 2548" severity NOTE;
        ventana(0, 2548, 0, 500, "Test 2");

        ------------------------------------------------------------------
        -- Test 3: senal constante por debajo de la referencia (2048 - 300), el valor absoluto
        ------------------------------------------------------------------
        report "Test 3: constante 1748" severity NOTE;
        ventana(0, 1748, 0, 300, "Test 3");

        ------------------------------------------------------------------
        -- Test 4: onda cuadrada entre 1548 y 2548 (una arriba y otra abajo)
        ------------------------------------------------------------------
        report "Test 4: cuadrada" severity NOTE;
        ventana(1, 1548, 2548, 500, "Test 4");

        ------------------------------------------------------------------
        -- Test 5: rampa 0..4095 repetida 4 veces, MAV = 1024
        ------------------------------------------------------------------
        report "Test 5: rampa" severity NOTE;
        ventana(2, 0, 0, 1024, "Test 5");

        ------------------------------------------------------------------
        -- Test 6: valores extremos
        ------------------------------------------------------------------
        report "Test 6: extremos" severity NOTE;
        ventana(0, 0,    0, 2048, "Test 6a (0)");
        ventana(0, 4095, 0, 2047, "Test 6b (4095)");
        ventana(0, 2048, 0, 0,    "Test 6c (2048)");

        ------------------------------------------------------------------
        -- Test 7: reset a mitad de ventana, la ventana siguiente empieza de cero
        ------------------------------------------------------------------
        report "Test 7: reset a mitad de ventana" severity NOTE;
        n_antes := n_ok;
        for i in 0 to (N_VENTANA/2)-1 loop
            manda(4095);
        end loop;
        assert (n_ok = n_antes) report "Test 7: no tenia que salir resultado a mitad de ventana" severity ERROR;
        nRST_tb <= '0';
        ciclos(3);
        assert (unsigned(MAV_VAL_tb) = 0) report "Test 7: el reset tiene que poner MAV_VAL a 0" severity ERROR;
        nRST_tb <= '1';
        ciclos(3);
        ventana(0, 2548, 0, 500, "Test 7 (despues del reset)");

        ciclos(10);
        report "--- Fin del testbench ---" severity NOTE;
        fin_tb <= true;
        wait;
    end process stim_proc;

end Behavioral;

