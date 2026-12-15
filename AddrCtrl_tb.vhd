----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 16:36:17
-- Design Name: 
-- Module Name: AddrCtrl_tb - Behavioral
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
 
entity AddrCtrl_tb is
end AddrCtrl_tb;
 
architecture Behavioral of AddrCtrl_tb is
 
    constant CLK_PERIOD : time := 10 ns;            -- CLK100
 
    -- Componente a probar
    component AddrCtrl
        Port (
            CLK100  : in  std_logic;
            nRST    : in  std_logic;
            DONE    : in  std_logic;
            addr_rd : out std_logic_vector(13 downto 0);
            START   : out std_logic
        );
    end component;
 
    -- Senales del testbench
    signal CLK100_tb  : std_logic := '0';
    signal nRST_tb    : std_logic := '0';
    signal DONE_tb    : std_logic := '1';           -- empieza libre
    signal addr_rd_tb : std_logic_vector(13 downto 0);
    signal START_tb   : std_logic;
 
    signal n_start    : integer := 0;               -- pulsos de START que han salido en total
 
begin
 
    -- Instanciacion del componente
    UUT: AddrCtrl
        port map (
            CLK100  => CLK100_tb,
            nRST    => nRST_tb,
            DONE    => DONE_tb,
            addr_rd => addr_rd_tb,
            START   => START_tb
        );
 
    -- Reloj de 100 MHz
    esti_clk: process
    begin
        CLK100_tb <= '0';
        wait for CLK_PERIOD / 2;
        CLK100_tb <= '1';
        wait for CLK_PERIOD / 2;
    end process esti_clk;
 
    -- Cuenta los ciclos con START a 1 (como cada pulso dura 1 ciclo, es el numero de pulsos)
    cuenta_start: process(CLK100_tb)
    begin
        if rising_edge(CLK100_tb) then
            if START_tb = '1' then
                n_start <= n_start + 1;
            end if;
        end if;
    end process cuenta_start;
 
    -- Estimulos
    stim_proc: process
    begin
 
        ------------------------------------------------------------------
        -- 1. Reset: no tiene que salir ningun START ni cambiar la direccion
        ------------------------------------------------------------------
        report "--- 1. Reset ---" severity NOTE;
        nRST_tb <= '0';
        DONE_tb <= '1';
        wait for CLK_PERIOD * 5;
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        nRST_tb <= '1';
        wait for CLK_PERIOD * 20;
        assert (n_start = 0) report "Tras el reset ha salido un START sin que nadie lo pida" severity ERROR;
        assert (addr_rd_tb = "00000000000000") report "Tras el reset la direccion tiene que ser 0" severity ERROR;
 
        ------------------------------------------------------------------
        -- 2. Cinco transmisiones: en cada flanco de subida de DONE
        --    sube la direccion y sale un START de 1 ciclo
        ------------------------------------------------------------------
        report "--- 2. Cinco transmisiones ---" severity NOTE;
        for i in 1 to 5 loop
            DONE_tb <= '0';                         -- empieza a transmitir
            wait for CLK_PERIOD * 20;
            DONE_tb <= '1';                         -- termina: flanco de subida de DONE
            wait until rising_edge(CLK100_tb);      -- aqui se detecta el flanco (enCnt)
            wait until rising_edge(CLK100_tb);      -- aqui sube la direccion y sale START
            wait for 1 ns;
            assert (START_tb = '1') report "No ha salido START" severity ERROR;
            assert (addr_rd_tb = std_logic_vector(to_unsigned(i, 14))) report "Direccion mal (deberia ser i)" severity ERROR;
            wait until rising_edge(CLK100_tb);
            wait for 1 ns;
            assert (START_tb = '0') report "START dura mas de 1 ciclo" severity ERROR;
            wait for CLK_PERIOD * 10;               -- DONE se queda a 1 un rato (IDLE)
        end loop;
 
        -- Con DONE a 1 mucho tiempo no tiene que seguir contando
        wait for CLK_PERIOD * 30;
        assert (n_start = 5) report "Han salido STARTs de mas con DONE a 1" severity ERROR;
        assert (addr_rd_tb = "00000000000101") report "La direccion tiene que ser 5" severity ERROR;
 
        ------------------------------------------------------------------
        -- 3. Reset en mitad del funcionamiento: vuelve a la direccion 0
        ------------------------------------------------------------------
        report "--- 3. Reset con la direccion en 5 ---" severity NOTE;
        nRST_tb <= '0';
        wait for CLK_PERIOD * 3;
        assert (addr_rd_tb = "00000000000000") report "El reset no ha puesto la direccion a 0" severity ERROR;
        nRST_tb <= '1';
        wait for CLK_PERIOD * 10;
        assert (n_start = 5) report "Ha salido un START al soltar el reset" severity ERROR;
 
        ------------------------------------------------------------------
        -- 4. Vuelta completa: 16384 transmisiones seguidas (DONE rapido para no alargar la simulacion)
        --    Al llegar a la 16383 tiene que volver a la 0
        ------------------------------------------------------------------
        report "--- 4. Vuelta completa de la memoria (16384 transmisiones) ---" severity NOTE;
        for i in 1 to 16384 loop
            DONE_tb <= '0';
            wait until rising_edge(CLK100_tb);
            wait for 1 ns;
            wait until rising_edge(CLK100_tb);
            wait for 1 ns;
            DONE_tb <= '1';
            wait until rising_edge(CLK100_tb);
            wait until rising_edge(CLK100_tb);
            wait for 1 ns;
            assert (START_tb = '1') report "Vuelta completa: no ha salido START" severity ERROR;
            assert (addr_rd_tb = std_logic_vector(to_unsigned(i mod 16384, 14)))
                report "Vuelta completa: direccion mal" severity ERROR;
        end loop;
 
        wait for CLK_PERIOD * 10;
        assert (n_start = 5 + 16384) report "Numero de STARTs total mal" severity ERROR;
        assert (addr_rd_tb = "00000000000000") report "Tras 16384 transmisiones tiene que estar en la 0" severity ERROR;
 
        report "--- Fin del testbench ---" severity NOTE;
        wait;                                       -- aqui se queda parado
    end process stim_proc;
 
end Behavioral;
 