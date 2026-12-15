----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 16:55:38
-- Design Name: 
-- Module Name: DAC_Sistema_tb - Behavioral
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
 
entity DAC_Sistema_tb is
end DAC_Sistema_tb;
 
architecture Behavioral of DAC_Sistema_tb is
 
    constant CLK_PERIOD : time := 10 ns;            -- CLK100
 
    -- Componente a probar
    component DAC_Sistema
        Port (
            CLK100    : in  std_logic;
            nRST      : in  std_logic;
            wr_en     : in  std_logic;
            data_in   : in  std_logic_vector(11 downto 0);
            addr_wr   : in  std_logic_vector(13 downto 0);
            START_ext : in  std_logic;
            nSYNC     : out std_logic;
            D1        : out std_logic;
            CLK_OUT   : out std_logic
        );
    end component;
 
    -- Senales del testbench
    signal CLK100_tb     : std_logic := '0';
    signal nRST_tb       : std_logic := '0';
    signal wr_en_tb      : std_logic := '0';
    signal data_in_tb    : std_logic_vector(11 downto 0) := (others => '0');
    signal addr_wr_tb    : std_logic_vector(13 downto 0) := (others => '0');
    signal START_ext_tb  : std_logic := '0';
 
    signal nSYNC_tb      : std_logic;
    signal D1_tb         : std_logic;
    signal CLK_OUT_tb    : std_logic;
 
    -- Senales del modelo del DAC
    signal dato_rx    : std_logic_vector(15 downto 0) := (others => '0');   -- lo que va recibiendo
    signal cont_rx    : integer := 0;                                       -- bits recibidos en la trama
    signal dato_ok    : std_logic_vector(15 downto 0) := (others => '0');   -- ultima trama completa
    signal n_ok       : integer := 0;                                       -- bits que tenia esa trama
    signal n_tramas   : integer := 0;                                       -- tramas recibidas en total
 
    signal fin_tb     : boolean := false;                                   -- para el temporizador de seguridad
 
begin
 
    -- Instanciacion del componente
    UUT: DAC_Sistema
        port map (
            CLK100    => CLK100_tb,
            nRST      => nRST_tb,
            wr_en     => wr_en_tb,
            data_in   => data_in_tb,
            addr_wr   => addr_wr_tb,
            START_ext => START_ext_tb,
            nSYNC     => nSYNC_tb,
            D1        => D1_tb,
            CLK_OUT   => CLK_OUT_tb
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
 
    -- Temporizador de seguridad: si el testbench se queda esperando, da error
    vigilante: process
    begin
        wait until fin_tb for 100 us;
        assert fin_tb report "El testbench no ha terminado (se ha quedado esperando una trama)" severity ERROR;
        wait;
    end process vigilante;
 
    -- Estimulos
    stim_proc: process
        variable esp   : std_logic_vector(11 downto 0);     -- dato que espero en cada trama
        variable n_ref : integer;
    begin
 
        ------------------------------------------------------------------
        -- Reset
        ------------------------------------------------------------------
        report "--- Reset ---" severity NOTE;
        nRST_tb <= '0';
        wait for CLK_PERIOD * 5;
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        nRST_tb <= '1';
        wait for CLK_PERIOD * 5;
 
        ------------------------------------------------------------------
        -- 1. Cargo 16 muestras en la RAM: muestra k = 200 + k*250
        ------------------------------------------------------------------
        report "--- 1. Cargando 16 muestras en la RAM ---" severity NOTE;
        wr_en_tb <= '1';
        for k in 0 to 15 loop
            addr_wr_tb <= std_logic_vector(to_unsigned(k, 14));
            data_in_tb <= std_logic_vector(to_unsigned(200 + k * 250, 12));
            wait until rising_edge(CLK100_tb);
            wait for 1 ns;
        end loop;
        wr_en_tb <= '0';
 
        ------------------------------------------------------------------
        -- 2. Sin START no tiene que salir nada
        ------------------------------------------------------------------
        report "--- 2. Sin START no sale nada ---" severity NOTE;
        wait for 3 us;
        assert (n_tramas = 0) report "Han salido tramas sin dar el START inicial" severity ERROR;
 
        ------------------------------------------------------------------
        -- 3. START inicial y comprobacion de 20 tramas seguidas
        --    (de la 0 a la 15 las muestras; la 16 no se ha escrito -> 000;
        --     en la 17 escribo ABC mientras esta funcionando)
        ------------------------------------------------------------------
        report "--- 3. START inicial y 20 tramas ---" severity NOTE;
        START_ext_tb <= '1';
        wait for CLK_PERIOD;                        -- pulso de 1 ciclo
        START_ext_tb <= '0';
 
        for k in 0 to 19 loop
            wait until rising_edge(nSYNC_tb);       -- acaba una trama
            wait for 1 ns;
 
            if k < 16 then
                esp := std_logic_vector(to_unsigned(200 + k * 250, 12));
            elsif k = 17 then
                esp := X"ABC";
            else
                esp := X"000";
            end if;
 
            assert (dato_ok = ("0000" & esp)) report "Trama mal: el DAC no ha recibido el dato esperado" severity ERROR;
            assert (n_ok = 16) report "Trama mal: no son 16 bits" severity ERROR;
 
            if k = 5 then                           -- escribo en la direccion 17 con el sistema funcionando
                addr_wr_tb <= std_logic_vector(to_unsigned(17, 14));
                data_in_tb <= X"ABC";
                wr_en_tb   <= '1';
                wait until rising_edge(CLK100_tb);
                wait for 1 ns;
                wr_en_tb   <= '0';
            end if;
        end loop;
 
        ------------------------------------------------------------------
        -- 4. Reset: se para y al dar otro START empieza otra vez por la direccion 0
        ------------------------------------------------------------------
        report "--- 4. Reset y volver a empezar ---" severity NOTE;
        nRST_tb <= '0';
        wait for CLK_PERIOD * 5;
        nRST_tb <= '1';
        n_ref := n_tramas;
        wait for 5 us;
        assert (n_tramas = n_ref) report "Despues del reset han salido tramas sin dar START" severity ERROR;
 
        START_ext_tb <= '1';
        wait for CLK_PERIOD;
        START_ext_tb <= '0';
        wait until rising_edge(nSYNC_tb);
        wait for 1 ns;
        assert (dato_ok = X"00C8") report "Despues del reset tiene que mandar la muestra de la direccion 0 (0C8)" severity ERROR;
 
        report "--- Fin del testbench ---" severity NOTE;
        fin_tb <= true;
        wait;                                       -- aqui se queda parado
    end process stim_proc;
 
end Behavioral;
 