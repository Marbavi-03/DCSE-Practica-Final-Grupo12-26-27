----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 21.11.2026 18:32:18
-- Design Name: 
-- Module Name: ADC_Controller_tb - Behavioral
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

entity ADC_Controller_tb is
end ADC_Controller_tb;

architecture Behavioral of ADC_Controller_tb is

    constant CLK_PERIOD : time := 10 ns;            -- CLK100
    constant T_DATO     : time := 20 ns;            -- lo que tarda el ADC en sacar un bit tras el flanco de bajada

    -- Componente a probar
    component ADC_Controller
        Port (
            CLK100  : in  std_logic;
            nRST    : in  std_logic;
            START   : in  std_logic;
            D0      : in  std_logic;
            CS      : out std_logic;
            SCLK    : out std_logic;
            DRDY    : out std_logic;
            DATA    : out std_logic_vector(11 downto 0)
        );
    end component;

    -- Senales del testbench
    signal CLK100_tb  : std_logic := '0';
    signal nRST_tb    : std_logic := '0';
    signal START_tb   : std_logic := '0';
    signal D0_tb      : std_logic := 'Z';           -- el ADC la mueve, en reposo esta en alta impedancia

    signal CS_tb      : std_logic;
    signal SCLK_tb    : std_logic;
    signal DRDY_tb    : std_logic;
    signal DATA_tb    : std_logic_vector(11 downto 0);

    -- Patrones de entrada (lo que "mide" el ADC en cada conversion)
    type lista_muestras is array (0 to 5) of std_logic_vector(11 downto 0);
    constant muestras : lista_muestras := (X"000", X"FFF", X"A5C", X"5A3", X"801", X"001");

    -- Senales del modelo del ADC
    signal muestra_adc : std_logic_vector(11 downto 0) := (others => '0');  -- la muestra que va a sacar
    signal trama       : std_logic_vector(15 downto 0);                     -- 4 ceros + la muestra
    signal cont_tx     : integer := 0;                                      -- bits que ha sacado en esta trama

    -- Senales para medir tiempos
    signal n_sclk       : integer := 0;                 -- flancos de bajada de SCLK en la conversion
    signal t_cs_baja    : time := 0 ns;
    signal t_sclk1      : time := 0 ns;                 -- primer flanco de bajada de SCLK
    signal t_sclk2      : time := 0 ns;                 -- segundo flanco de bajada de SCLK
    signal t_drdy_sube  : time := 0 ns;
    signal t_drdy_baja  : time := 0 ns;
    signal n_drdy       : integer := 0;                 -- pulsos de DRDY (conversiones acabadas)

    signal fin_tb       : boolean := false;             -- para el temporizador de seguridad

begin

    -- Instanciacion del componente
    UUT: ADC_Controller
        port map (
            CLK100  => CLK100_tb,
            nRST    => nRST_tb,
            START   => START_tb,
            D0      => D0_tb,
            CS      => CS_tb,
            SCLK    => SCLK_tb,
            DRDY    => DRDY_tb,
            DATA    => DATA_tb
        );

    -- Reloj de 100 MHz
    esti_clk: process
    begin
        CLK100_tb <= '0';
        wait for CLK_PERIOD / 2;
        CLK100_tb <= '1';
        wait for CLK_PERIOD / 2;
    end process esti_clk;

    -- Modelo del ADC: con la bajada de CS saca el primer 0 y despues un bit en cada flanco de BAJADA de SCLK
    trama <= "0000" & muestra_adc;

    modelo_adc: process(CS_tb, SCLK_tb)
    begin
        if falling_edge(CS_tb) then                     -- empieza la conversion
            cont_tx <= 1;
            D0_tb   <= trama(15) after T_DATO;          -- primer 0
        elsif falling_edge(SCLK_tb) and CS_tb = '0' then
            if cont_tx < 16 then
                D0_tb <= trama(15 - cont_tx) after T_DATO;  -- siguiente bit (el MSB sale primero)
            else
                D0_tb <= 'Z' after T_DATO;              -- tras el flanco 16 se desconecta
            end if;
            cont_tx <= cont_tx + 1;
        elsif rising_edge(CS_tb) then                   -- acaba la trama
            D0_tb <= 'Z';
        end if;
    end process modelo_adc;

    -- Medidas: instantes de CS y SCLK
    med_tiempos: process(CS_tb, SCLK_tb)
    begin
        if falling_edge(CS_tb) then
            t_cs_baja <= now;
            n_sclk    <= 0;
        elsif falling_edge(SCLK_tb) and CS_tb = '0' then
            n_sclk <= n_sclk + 1;
            if n_sclk = 0 then
                t_sclk1 <= now;
            elsif n_sclk = 1 then
                t_sclk2 <= now;
            end if;
        end if;
    end process med_tiempos;

    -- Medidas: pulso de DRDY
    med_drdy: process(DRDY_tb)
    begin
        if rising_edge(DRDY_tb) then
            t_drdy_sube <= now;
            n_drdy      <= n_drdy + 1;
        elsif falling_edge(DRDY_tb) then
            t_drdy_baja <= now;
        end if;
    end process med_drdy;

    -- Temporizador de seguridad: si el testbench se queda esperando, da error
    vigilante: process
    begin
        wait until fin_tb for 40 us;
        assert fin_tb report "El testbench no ha terminado (se ha quedado esperando una conversion)" severity ERROR;
        wait;
    end process vigilante;

    -- Estimulos
    stim_proc: process
        variable n_ref    : integer;
        variable anterior : std_logic_vector(11 downto 0) := (others => '0');   -- muestra de la conversion anterior
    begin

        ------------------------------------------------------------------
        -- 1. Reset
        ------------------------------------------------------------------
        report "--- 1. Reset ---" severity NOTE;
        nRST_tb  <= '0';
        START_tb <= '0';
        wait for CLK_PERIOD * 5;
        nRST_tb  <= '1';
        wait for 333 ns;                                -- un rato en HOLD
        assert (CS_tb = '1')   report "Tras el reset CS tiene que estar a 1" severity ERROR;
        assert (SCLK_tb = '1') report "Tras el reset SCLK tiene que estar en reposo a 1" severity ERROR;
        assert (DRDY_tb = '0') report "Tras el reset DRDY tiene que estar a 0" severity ERROR;
        assert (DATA_tb = X"000") report "Tras el reset DATA tiene que ser 000" severity ERROR;

        ------------------------------------------------------------------
        -- 2. Sin START no tiene que pasar nada
        ------------------------------------------------------------------
        report "--- 2. Sin START no hay conversion ---" severity NOTE;
        wait for 2 us;
        assert (CS_tb = '1')   report "CS ha bajado sin dar START" severity ERROR;
        assert (n_drdy = 0)    report "Ha habido una conversion sin dar START" severity ERROR;

        ------------------------------------------------------------------
        -- 3. Una conversion por cada patron
        ------------------------------------------------------------------
        report "--- 3. Conversiones con 6 patrones ---" severity NOTE;
        for i in 0 to 5 loop
            muestra_adc <= muestras(i);
            wait for 100 ns;
            START_tb <= '1';
            wait for CLK_PERIOD;                        -- START de 1 ciclo
            START_tb <= '0';
            wait for 500 ns;                            -- a mitad de conversion DATA sigue con la muestra anterior
            assert (DATA_tb = anterior) report "Conversion: DATA no puede cambiar hasta que acaba la conversion" severity ERROR;
            wait until rising_edge(DRDY_tb);            -- la conversion ha acabado
            wait for 1 ns;
            assert (DATA_tb = muestras(i))              report "Conversion: DATA distinto de la muestra del ADC" severity ERROR;
            assert (n_sclk = 16)                        report "Conversion: no son 16 flancos de bajada de SCLK" severity ERROR;
            assert (t_sclk1 - t_cs_baja = 70 ns)        report "Conversion: el primer flanco de SCLK tiene que llegar a los 70 ns de bajar CS (3 ciclos de FPORCH + medio periodo)" severity ERROR;
            assert (t_sclk2 - t_sclk1 = 80 ns)          report "Conversion: SCLK tiene que tener periodo de 80 ns (12.5 MHz)" severity ERROR;
            assert (CS_tb = '0')                        report "Conversion: CS tiene que seguir a 0 mientras DRDY = 1" severity ERROR;
            wait until falling_edge(DRDY_tb);
            wait for 1 ns;
            assert (t_drdy_baja - t_drdy_sube = CLK_PERIOD) report "Conversion: DRDY tiene que durar 1 ciclo" severity ERROR;
            assert (CS_tb = '1')                        report "Conversion: CS tiene que volver a 1 al acabar" severity ERROR;
            assert (SCLK_tb = '1')                      report "Conversion: SCLK tiene que quedar en reposo a 1" severity ERROR;
            assert (DATA_tb = muestras(i))              report "Conversion: DATA no se mantiene al acabar" severity ERROR;
            anterior := muestras(i);
            wait for 200 ns;
        end loop;
        assert (n_drdy = 6) report "Tenian que haber salido 6 conversiones" severity ERROR;

        ------------------------------------------------------------------
        -- 4. START en mitad de una conversion: se tiene que ignorar
        ------------------------------------------------------------------
        report "--- 4. START en mitad de una conversion ---" severity NOTE;
        n_ref := n_drdy;
        muestra_adc <= X"3C3";
        wait for 100 ns;
        START_tb <= '1';
        wait for CLK_PERIOD;
        START_tb <= '0';
        wait for 500 ns;                                -- a estas alturas ya esta en SHIFTING
        START_tb <= '1';
        wait for CLK_PERIOD;                            -- segundo START, no debe hacer nada
        START_tb <= '0';
        wait until rising_edge(DRDY_tb);
        wait for 1 ns;
        assert (DATA_tb = X"3C3") report "START en mitad: el dato de la conversion esta mal" severity ERROR;
        wait for 2 us;
        assert (n_drdy = n_ref + 1) report "El START de en medio ha provocado otra conversion" severity ERROR;

        ------------------------------------------------------------------
        -- 5. Reset en mitad de una conversion
        ------------------------------------------------------------------
        report "--- 5. Reset en mitad de una conversion ---" severity NOTE;
        n_ref := n_drdy;
        muestra_adc <= X"F0F";
        wait for 100 ns;
        START_tb <= '1';
        wait for CLK_PERIOD;
        START_tb <= '0';
        wait for 400 ns;                                -- en SHIFTING
        nRST_tb <= '0';
        wait for CLK_PERIOD * 3;
        assert (CS_tb = '1')      report "Reset: CS tiene que volver a 1" severity ERROR;
        assert (SCLK_tb = '1')    report "Reset: SCLK tiene que volver al reposo (1)" severity ERROR;
        assert (DRDY_tb = '0')    report "Reset: DRDY tiene que ser 0" severity ERROR;
        assert (DATA_tb = X"000") report "Reset: DATA tiene que ser 000" severity ERROR;
        nRST_tb <= '1';
        wait for 500 ns;
        assert (n_drdy = n_ref)   report "La conversion cortada por el reset no tenia que acabar" severity ERROR;

        -- Despues del reset tiene que funcionar otra vez
        muestra_adc <= X"7E1";
        wait for 100 ns;
        START_tb <= '1';
        wait for CLK_PERIOD;
        START_tb <= '0';
        wait until rising_edge(DRDY_tb);
        wait for 1 ns;
        assert (DATA_tb = X"7E1") report "Despues del reset la conversion sale mal" severity ERROR;
        assert (n_sclk = 16)      report "Despues del reset no son 16 flancos de SCLK" severity ERROR;

        wait for 200 ns;
        report "--- Fin del testbench ---" severity NOTE;
        fin_tb <= true;
        wait;                                           -- aqui se queda parado
    end process stim_proc;

end Behavioral;
