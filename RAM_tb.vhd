----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 16:21:25
-- Design Name: 
-- Module Name: RAM_tb - Behavioral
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
 
entity RAM_tb is
end RAM_tb;
 
architecture Behavioral of RAM_tb is
 
    constant CLK_PERIOD : time := 10 ns;            -- CLK100
 
    -- Componente a probar
    component RAM
        Port (
            CLK100   : in  std_logic;
            wr_en    : in  std_logic;
            data_in  : in  std_logic_vector(11 downto 0);
            addr_wr  : in  std_logic_vector(13 downto 0);
            addr_rd  : in  std_logic_vector(13 downto 0);
            data_out : out std_logic_vector(11 downto 0)
        );
    end component;
 
    -- Senales del testbench
    signal CLK100_tb   : std_logic := '0';
    signal wr_en_tb    : std_logic := '0';
    signal data_in_tb  : std_logic_vector(11 downto 0) := (others => '0');
    signal addr_wr_tb  : std_logic_vector(13 downto 0) := (others => '0');
    signal addr_rd_tb  : std_logic_vector(13 downto 0) := (others => '0');
    signal data_out_tb : std_logic_vector(11 downto 0);
 
begin
 
    -- Instanciacion del componente
    UUT: RAM
        port map (
            CLK100   => CLK100_tb,
            wr_en    => wr_en_tb,
            data_in  => data_in_tb,
            addr_wr  => addr_wr_tb,
            addr_rd  => addr_rd_tb,
            data_out => data_out_tb
        );
 
    -- Reloj de 100 MHz
    esti_clk: process
    begin
        CLK100_tb <= '0';
        wait for CLK_PERIOD / 2;
        CLK100_tb <= '1';
        wait for CLK_PERIOD / 2;
    end process esti_clk;
 
    -- Estimulos
    stim_proc: process
    begin
 
        wait for CLK_PERIOD * 5;
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;                              -- a partir de aqui cambio todo 1 ns despues del flanco
 
        ------------------------------------------------------------------
        -- 1. La memoria empieza a 0
        ------------------------------------------------------------------
        report "--- 1. Lectura inicial (sin escribir nada) ---" severity NOTE;
        addr_rd_tb <= std_logic_vector(to_unsigned(0, 14));
        wait until rising_edge(CLK100_tb);          -- la RAM coge la direccion
        wait for 1 ns;                              -- y 1 ns despues ya esta el dato
        assert (data_out_tb = X"000") report "Lectura inicial: deberia ser 000" severity ERROR;
 
        ------------------------------------------------------------------
        -- 2. Escritura de datos (incluyo la primera y la ultima direccion)
        ------------------------------------------------------------------
        report "--- 2. Escrituras ---" severity NOTE;
 
        -- Dir 0 = 00A
        addr_wr_tb <= std_logic_vector(to_unsigned(0, 14));
        data_in_tb <= X"00A";
        wr_en_tb   <= '1';
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
 
        -- Dir 1 = 014
        addr_wr_tb <= std_logic_vector(to_unsigned(1, 14));
        data_in_tb <= X"014";
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
 
        -- Dir 4096 = ABC
        addr_wr_tb <= std_logic_vector(to_unsigned(4096, 14));
        data_in_tb <= X"ABC";
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
 
        -- Dir 16383 (la ultima) = FFF
        addr_wr_tb <= std_logic_vector(to_unsigned(16383, 14));
        data_in_tb <= X"FFF";
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
 
        wr_en_tb <= '0';                            -- dejo de escribir
        wait for CLK_PERIOD * 3;
 
        ------------------------------------------------------------------
        -- 3. Lectura de lo escrito
        ------------------------------------------------------------------
        report "--- 3. Lecturas ---" severity NOTE;
 
        addr_rd_tb <= std_logic_vector(to_unsigned(0, 14));
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        assert (data_out_tb = X"00A") report "Dir 0: deberia ser 00A" severity ERROR;
 
        addr_rd_tb <= std_logic_vector(to_unsigned(1, 14));
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        assert (data_out_tb = X"014") report "Dir 1: deberia ser 014" severity ERROR;
 
        addr_rd_tb <= std_logic_vector(to_unsigned(4096, 14));
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        assert (data_out_tb = X"ABC") report "Dir 4096: deberia ser ABC" severity ERROR;
 
        addr_rd_tb <= std_logic_vector(to_unsigned(16383, 14));
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        assert (data_out_tb = X"FFF") report "Dir 16383: deberia ser FFF" severity ERROR;
 
        ------------------------------------------------------------------
        -- 4. Con wr_en = 0 no se debe escribir
        ------------------------------------------------------------------
        report "--- 4. wr_en = 0 no escribe ---" severity NOTE;
        addr_wr_tb <= std_logic_vector(to_unsigned(0, 14));
        data_in_tb <= X"555";                       -- intento pisar la dir 0
        wr_en_tb   <= '0';
        addr_rd_tb <= std_logic_vector(to_unsigned(0, 14));
        wait for CLK_PERIOD * 3;
        assert (data_out_tb = X"00A") report "Con wr_en = 0 se ha escrito en la RAM" severity ERROR;
 
        ------------------------------------------------------------------
        -- 5. Escribir y leer a la vez (direcciones distintas)
        ------------------------------------------------------------------
        report "--- 5. Escritura y lectura a la vez ---" severity NOTE;
        addr_wr_tb <= std_logic_vector(to_unsigned(2, 14));
        data_in_tb <= X"123";
        wr_en_tb   <= '1';
        addr_rd_tb <= std_logic_vector(to_unsigned(1, 14));     -- leo la dir 1 mientras escribo la 2
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        wr_en_tb   <= '0';
        assert (data_out_tb = X"014") report "Lectura a la vez que escritura: deberia ser 014" severity ERROR;
        addr_rd_tb <= std_logic_vector(to_unsigned(2, 14));     -- ahora compruebo lo que he escrito
        wait until rising_edge(CLK100_tb);
        wait for 1 ns;
        assert (data_out_tb = X"123") report "Dir 2: deberia ser 123" severity ERROR;
 
        ------------------------------------------------------------------
        -- 6. Bucle: escribo 16 datos seguidos (i*100) y los leo
        ------------------------------------------------------------------
        report "--- 6. Bucle de 16 datos (direcciones 100 a 115) ---" severity NOTE;
        wr_en_tb <= '1';
        for i in 0 to 15 loop
            addr_wr_tb <= std_logic_vector(to_unsigned(100 + i, 14));
            data_in_tb <= std_logic_vector(to_unsigned(i * 100, 12));
            wait until rising_edge(CLK100_tb);
            wait for 1 ns;
        end loop;
        wr_en_tb <= '0';
 
        for i in 0 to 15 loop
            addr_rd_tb <= std_logic_vector(to_unsigned(100 + i, 14));
            wait until rising_edge(CLK100_tb);
            wait for 1 ns;
            assert (data_out_tb = std_logic_vector(to_unsigned(i * 100, 12)))
                report "Bucle: dato mal leido" severity ERROR;
        end loop;
 
        wait for CLK_PERIOD * 5;
        report "--- Fin del testbench ---" severity NOTE;
        wait;                                       -- aqui se queda parado
    end process stim_proc;
 
end Behavioral;
