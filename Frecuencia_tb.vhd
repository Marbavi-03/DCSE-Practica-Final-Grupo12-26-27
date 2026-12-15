----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 23.11.2026 21:49:00
-- Design Name: 
-- Module Name: Frecuencia_tb - Behavioral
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

entity Frecuencia_tb is
end Frecuencia_tb;

architecture Behavioral of Frecuencia_tb is

    constant CLK_PERIOD : time := 10 ns;            -- CLK100

    -- Componente a probar
    component Frecuencia
        Port (
            CLK100  : in  std_logic;
            nRST    : in  std_logic;
            DATO    : in  std_logic_vector(11 downto 0);
            DRDY    : in  std_logic;
            PERIODO : out std_logic_vector(31 downto 0);
            PER_OK  : out std_logic
        );
    end component;

    -- Senales del testbench
    signal CLK100_tb   : std_logic := '0';
    signal nRST_tb     : std_logic := '0';
    signal DATO_tb     : std_logic_vector(11 downto 0) := (others => '0');
    signal DRDY_tb     : std_logic := '0';
    signal PERIODO_tb  : std_logic_vector(31 downto 0);
    signal PER_OK_tb   : std_logic;

    signal fin_tb      : boolean := false;          -- para parar el reloj y para el temporizador de seguridad
    signal n_ok        : integer := 0;              -- cuantos pulsos de PER_OK han salido
    signal ok_ant      : std_logic := '0';

    -- Un periodo de la senal de prueba: 40 muestras. Sube, hace "rebotes" alrededor de 2048
    -- (entre 1984 y 2112, que son los umbrales) y luego baja del todo.
    -- Solo hay un cruce ascendente de verdad (la muestra 2130).
    type tabla_tipo is array (0 to 39) of integer;
    constant onda : tabla_tipo := (
           0,  300,  600,  900, 1200, 1500, 1800, 1900, 2000, 2090,
        2030, 2130, 2040, 2120, 2060, 2200, 2400, 2700, 3000, 3300,
        3600, 3900, 4095, 3900, 3600, 3300, 3000, 2700, 2400, 2100,
        1800, 1500, 1200,  900,  600,  300,  100,   50,   20,    0
    );

begin

    -- Instanciacion del componente
    UUT: Frecuencia
        port map (
            CLK100  => CLK100_tb,
            nRST    => nRST_tb,
            DATO    => DATO_tb,
            DRDY    => DRDY_tb,
            PERIODO => PERIODO_tb,
            PER_OK  => PER_OK_tb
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

    -- Cuenta los pulsos de PER_OK y comprueba que duran 1 ciclo
    monitor: process(CLK100_tb)
    begin
        if rising_edge(CLK100_tb) then
            if PER_OK_tb = '1' then
                n_ok <= n_ok + 1;
            end if;
            assert not (PER_OK_tb = '1' and ok_ant = '1')
                report "PER_OK tiene que durar solo 1 ciclo" severity ERROR;
            ok_ant <= PER_OK_tb;
        end if;
    end process monitor;

    -- Temporizador de seguridad
    vigilante: process
    begin
        wait until fin_tb for 5 ms;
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

        -- Manda una muestra: DRDY a 1 un ciclo y luego espera hasta completar "espera" ciclos
        procedure manda (valor : in integer; espera : in integer) is
        begin
            DATO_tb <= std_logic_vector(to_unsigned(valor, 12));
            DRDY_tb <= '1';
            wait until rising_edge(CLK100_tb);
            DRDY_tb <= '0';
            ciclos(espera - 1);
        end procedure;

        -- Manda n periodos de la onda. Las muestras pares esperan esp_a ciclos y las impares esp_b
        procedure periodos (n : in integer; esp_a : in integer; esp_b : in integer) is
        begin
            for p in 1 to n loop
                for k in 0 to 39 loop
                    if k mod 2 = 0 then
                        manda(onda(k), esp_a);
                    else
                        manda(onda(k), esp_b);
                    end if;
                end loop;
            end loop;
        end procedure;

        -- Comprueba el ultimo periodo medido y cuantos pulsos de PER_OK han salido
        procedure comprueba (n_antes : in integer; pulsos : in integer; esperado : in integer;
                             texto : in string) is
        begin
            ciclos(3);
            assert (n_ok - n_antes = pulsos)
                report texto & ": han salido " & integer'image(n_ok - n_antes) &
                       " pulsos de PER_OK y tenian que ser " & integer'image(pulsos) severity ERROR;
            assert (to_integer(unsigned(PERIODO_tb)) = esperado)
                report texto & ": PERIODO = " & integer'image(to_integer(unsigned(PERIODO_tb))) &
                       " y tenia que ser " & integer'image(esperado) severity ERROR;
        end procedure;

        -- Hace un reset de unos ciclos
        procedure reset is
        begin
            nRST_tb <= '0';
            ciclos(3);
            nRST_tb <= '1';
            ciclos(3);
        end procedure;

        variable n_antes : integer;
    begin

        ------------------------------------------------------------------
        -- Test 0: reset
        ------------------------------------------------------------------
        report "Test 0: reset" severity NOTE;
        nRST_tb <= '0';
        ciclos(5);
        assert (PER_OK_tb = '0') report "Reset: PER_OK tiene que ser 0" severity ERROR;
        assert (unsigned(PERIODO_tb) = 0) report "Reset: PERIODO tiene que ser 0" severity ERROR;
        nRST_tb <= '1';
        ciclos(5);

        ------------------------------------------------------------------
        -- Test 1: senales que no cruzan nunca el umbral, no tiene que salir ningun periodo
        ------------------------------------------------------------------
        report "Test 1: sin cruces" severity NOTE;
        n_antes := n_ok;
        for i in 1 to 200 loop
            manda(3000, 100);                           -- siempre por encima
        end loop;
        for i in 1 to 200 loop
            manda(1000, 100);                           -- siempre por debajo
        end loop;
        for i in 1 to 200 loop
            manda(2018, 100);                           -- ruido pequeno alrededor de 2048
            manda(2078, 100);                           -- (dentro de la histeresis)
        end loop;
        comprueba(n_antes, 0, 0, "Test 1");

        ------------------------------------------------------------------
        -- Test 2: 6 periodos con muestras cada 100 ciclos -> periodo = 40*100 = 4000
        --         (5 pulsos: el primer cruce solo arranca la cuenta)
        ------------------------------------------------------------------
        report "Test 2: periodo regular" severity NOTE;
        reset;
        n_antes := n_ok;
        periodos(6, 100, 100);
        comprueba(n_antes, 5, 4000, "Test 2");

        ------------------------------------------------------------------
        -- Test 3: muestras irregulares (90 y 110 ciclos alternando), el periodo es el mismo
        ------------------------------------------------------------------
        report "Test 3: muestreo irregular" severity NOTE;
        reset;
        n_antes := n_ok;
        periodos(6, 90, 110);
        comprueba(n_antes, 5, 4000, "Test 3");

        ------------------------------------------------------------------
        -- Test 4: una muestra cada ~213 ciclos (como la fs real del ADC, unos 467 kSPS)
        ------------------------------------------------------------------
        report "Test 4: fs parecida a la real" severity NOTE;
        reset;
        n_antes := n_ok;
        periodos(4, 213, 211);
        comprueba(n_antes, 3, 8480, "Test 4");

        ------------------------------------------------------------------
        -- Test 5: cambia la frecuencia sin reset, al final mide el periodo nuevo
        ------------------------------------------------------------------
        report "Test 5: cambio de frecuencia" severity NOTE;
        periodos(5, 50, 50);
        ciclos(3);
        assert (to_integer(unsigned(PERIODO_tb)) = 2000)
            report "Test 5: PERIODO = " & integer'image(to_integer(unsigned(PERIODO_tb))) &
                   " y tenia que ser 2000" severity ERROR;

        ------------------------------------------------------------------
        -- Test 6: empieza por encima del umbral, ese primer tramo no cuenta como cruce
        ------------------------------------------------------------------
        report "Test 6: empieza por encima" severity NOTE;
        reset;
        n_antes := n_ok;
        for i in 1 to 15 loop
            manda(3000, 100);
        end loop;
        periodos(3, 100, 100);
        comprueba(n_antes, 2, 4000, "Test 6");

        ------------------------------------------------------------------
        -- Test 7: reset despues del primer cruce, la cuenta empieza de cero
        ------------------------------------------------------------------
        report "Test 7: reset a mitad" severity NOTE;
        reset;
        for k in 0 to 24 loop                           -- pasa por el cruce (muestra 11)
            manda(onda(k), 100);
        end loop;
        nRST_tb <= '0';
        ciclos(3);
        assert (unsigned(PERIODO_tb) = 0) report "Test 7: el reset tiene que poner PERIODO a 0" severity ERROR;
        nRST_tb <= '1';
        ciclos(3);
        n_antes := n_ok;
        periodos(2, 100, 100);                          -- 2 cruces: el primero solo arranca la cuenta
        comprueba(n_antes, 1, 4000, "Test 7");

        ciclos(10);
        report "--- Fin del testbench ---" severity NOTE;
        fin_tb <= true;
        wait;
    end process stim_proc;

end Behavioral;
