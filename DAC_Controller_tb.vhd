----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 15:58:44
-- Design Name: 
-- Module Name: DAC_Controller_tb - Behavioral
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
 
entity DAC_Controller_tb is
end DAC_Controller_tb;
 
architecture Behavioral of DAC_Controller_tb is
 
    constant CLK_PERIOD : time := 10 ns;            -- CLK100
 
    -- Componente a probar
    component DAC_Controller
        Port (
            CLK100  : in  std_logic;
            nRST    : in  std_logic;
            START   : in  std_logic;
            DATA1   : in  std_logic_vector(11 downto 0);
            nSYNC   : out std_logic;
            D1      : out std_logic;
            CLK_OUT : out std_logic;
            DONE    : out std_logic
        );
    end component;
 
    -- Senales del testbench
    signal CLK100_tb  : std_logic := '0';
    signal nRST_tb    : std_logic := '0';
    signal START_tb   : std_logic := '0';
    signal DATA1_tb   : std_logic_vector(11 downto 0) := (others => '0');
 
    signal nSYNC_tb   : std_logic;
    signal D1_tb      : std_logic;
    signal CLK_OUT_tb : std_logic;
    signal DONE_tb    : std_logic;
 
    -- Senales del modelo del DAC
    signal dato_rx    : std_logic_vector(15 downto 0) := (others => '0');   -- lo que va recibiendo
    signal cont_rx    : integer := 0;                                       -- bits recibidos en la trama
    signal dato_ok    : std_logic_vector(15 downto 0) := (others => '0');   -- trama completa recibida
    signal n_ok       : integer := 0;                                       -- bits que tenia la trama
    signal n_tramas   : integer := 0;                                       -- tramas recibidas en total
 
begin
 
    -- Instanciacion del componente
    UUT: DAC_Controller
        port map (
            CLK100  => CLK100_tb,
            nRST    => nRST_tb,
            START   => START_tb,
            DATA1   => DATA1_tb,
            nSYNC   => nSYNC_tb,
            D1      => D1_tb,
            CLK_OUT => CLK_OUT_tb,
            DONE    => DONE_tb
        );
 
    -- Reloj de 100 MHz
    esti_clk: process
    begin
        CLK100_tb <= '0';
        wait for CLK_PERIOD / 2;
        CLK100_tb <= '1';
        wait for CLK_PERIOD / 2;
    end process esti_clk;
 
    -- Modelo del DAC: el dato se coge en el flanco de BAJADA de CLK_OUT con nSYNC = 0
    modelo_dac: process(CLK_OUT_tb, nSYNC_tb)
    begin
        if falling_edge(nSYNC_tb) then              -- empieza una trama
            cont_rx <= 0;
            dato_rx <= (others => '0');
        elsif falling_edge(CLK_OUT_tb) and nSYNC_tb = '0' then
            dato_rx <= dato_rx(14 downto 0) & D1_tb;    -- el primero que llega es el MSB
            cont_rx <= cont_rx + 1;
        elsif rising_edge(nSYNC_tb) then            -- acaba la trama, el DAC "saca" el dato
            dato_ok  <= dato_rx;
            n_ok     <= cont_rx;
            n_tramas <= n_tramas + 1;
        end if;
    end process modelo_dac;
 
    -- Estimulos
    stim_proc: process
    begin
 
        -- Reset
        report "--- Reset ---" severity NOTE;
        nRST_tb  <= '0';
        START_tb <= '0';
        DATA1_tb <= (others => '0');
        wait for CLK_PERIOD * 5;
        nRST_tb  <= '1';
        wait for 333 ns;                            -- un rato en IDLE
 
        -- Trama 1: START de 1 ciclo de CLK100
        report "--- Trama 1: DATA1 = A5C ---" severity NOTE;
        DATA1_tb <= X"A5C";                         -- 1010 0101 1100
        wait for 100 ns;
        START_tb <= '1';
        wait for CLK_PERIOD;                        -- pulso de 10 ns
        START_tb <= '0';
        wait until rising_edge(DONE_tb);
        assert (dato_ok = ("0000" & DATA1_tb)) report "Trama 1: el DAC ha recibido un dato distinto" severity ERROR;
        assert (n_ok = 16) report "Trama 1: no son 16 bits" severity ERROR;
 
        -- Trama 2: otro dato y el START en otro momento
        report "--- Trama 2: DATA1 = 5A3 ---" severity NOTE;
        DATA1_tb <= X"5A3";                         -- 0101 1010 0011
        wait for 157 ns;
        START_tb <= '1';
        wait for CLK_PERIOD;
        START_tb <= '0';
        wait until rising_edge(DONE_tb);
        assert (dato_ok = ("0000" & DATA1_tb)) report "Trama 2: el DAC ha recibido un dato distinto" severity ERROR;
        assert (n_ok = 16) report "Trama 2: no son 16 bits" severity ERROR;
 
        -- Trama 3: valores extremos
        report "--- Trama 3: DATA1 = FFF ---" severity NOTE;
        DATA1_tb <= X"FFF";
        wait for 61 ns;
        START_tb <= '1';
        wait for CLK_PERIOD;
        START_tb <= '0';
        wait until rising_edge(DONE_tb);
        assert (dato_ok = ("0000" & DATA1_tb)) report "Trama 3: el DAC ha recibido un dato distinto" severity ERROR;
        assert (n_ok = 16) report "Trama 3: no son 16 bits" severity ERROR;
 
        -- Trama 4: START mantenido mucho tiempo, tiene que mandar UNA sola trama
        report "--- Trama 4: DATA1 = 801 con START largo ---" severity NOTE;
        DATA1_tb <= X"801";                         -- 1000 0000 0001
        wait for 100 ns;
        START_tb <= '1';
        wait for 2 us;                              -- mas que lo que dura una trama
        START_tb <= '0';
        wait until rising_edge(DONE_tb);
        assert (dato_ok = ("0000" & DATA1_tb)) report "Trama 4: el DAC ha recibido un dato distinto" severity ERROR;
        assert (n_ok = 16) report "Trama 4: no son 16 bits" severity ERROR;
 
        -- Compruebo que no se ha mandado ninguna trama de mas
        wait for 1 us;
        assert (n_tramas = 4) report "Se han mandado tramas de mas o de menos" severity ERROR;
 
        report "--- Fin del testbench ---" severity NOTE;
        wait;                                       -- aqui se queda parado
    end process stim_proc;
 
end Behavioral;
 