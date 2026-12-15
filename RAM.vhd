----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 16:19:35
-- Design Name: 
-- Module Name: RAM - Behavioral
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
 
entity RAM is
    Port (
        CLK100   : in  std_logic;                        -- reloj del sistema (100 MHz)
        wr_en    : in  std_logic;                        -- habilitacion de escritura
        data_in  : in  std_logic_vector(11 downto 0);    -- dato que se escribe (12 bits)
        addr_wr  : in  std_logic_vector(13 downto 0);    -- direccion de escritura (14 bits = 16384 posiciones)
        addr_rd  : in  std_logic_vector(13 downto 0);    -- direccion de lectura
        data_out : out std_logic_vector(11 downto 0)     -- dato leido
    );
end RAM;
 
architecture Behavioral of RAM is
 
    -- Memoria: 16384 posiciones de 12 bits
    type memoria is array (0 to 16383) of std_logic_vector(11 downto 0);
 
    -- La inicio a 0 para que si leo una posicion que no he escrito salga 0 y no 'U'
    signal mem : memoria := (others => (others => '0'));
 
begin
 
    -- Todo va con el mismo reloj, asi Vivado la mete en una Block RAM
    ram_proc: process(CLK100)
    begin
        if rising_edge(CLK100) then
 
            -- Escritura: solo si wr_en = 1, en la direccion addr_wr
            if wr_en = '1' then
                mem(to_integer(unsigned(addr_wr))) <= data_in;
            end if;
 
            -- Lectura: el dato sale registrado, es decir, 1 ciclo despues de poner addr_rd
            data_out <= mem(to_integer(unsigned(addr_rd)));
 
        end if;
    end process ram_proc;
 
end Behavioral;
 