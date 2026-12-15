----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 16:34:53
-- Design Name: 
-- Module Name: AddrCtrl - Behavioral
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
 
entity AddrCtrl is
    Port (
        CLK100  : in  std_logic;                        -- reloj del sistema (100 MHz)
        nRST    : in  std_logic;                        -- reset activo en bajo
        DONE    : in  std_logic;                        -- viene del DAC_Controller (1 = ha terminado)
 
        addr_rd : out std_logic_vector(13 downto 0);    -- direccion de lectura hacia la RAM
        START   : out std_logic                         -- pulso hacia el DAC_Controller
    );
end AddrCtrl;
 
architecture Behavioral of AddrCtrl is
 
    signal done_ant : std_logic := '1';                 -- valor anterior de DONE
    signal enCnt    : std_logic := '0';                 -- pulso de 1 ciclo cuando DONE sube
    signal cuenta   : unsigned(13 downto 0) := (others => '0');   -- direccion actual
 
begin
 
    ----------------------------------------------------------------------------------
    -- 1. DetFlanco: detecta el flanco de subida de DONE
    ----------------------------------------------------------------------------------
    det_flanco: process(CLK100, nRST)
    begin
        if nRST = '0' then
            done_ant <= '1';                            -- tras el reset DONE vale 1, asi no detecta un flanco falso
            enCnt    <= '0';
        elsif rising_edge(CLK100) then
            done_ant <= DONE;                           -- me guardo el DONE de este ciclo
            if DONE = '1' and done_ant = '0' then       -- antes 0 y ahora 1 -> flanco de subida
                enCnt <= '1';
            else
                enCnt <= '0';
            end if;
        end if;
    end process det_flanco;
 
    ----------------------------------------------------------------------------------
    -- 2. Counter: cuenta las direcciones (0 a 16383)
    ----------------------------------------------------------------------------------
    contador: process(CLK100, nRST)
    begin
        if nRST = '0' then
            cuenta <= (others => '0');                  -- empiezo en la direccion 0
        elsif rising_edge(CLK100) then
            if enCnt = '1' then
                cuenta <= cuenta + 1;                   -- siguiente direccion (tras la 16383 vuelve a 0 solo)
            end if;
        end if;
    end process contador;
 
    addr_rd <= std_logic_vector(cuenta);
 
    ----------------------------------------------------------------------------------
    -- 3. Register: START es enCnt retrasado 1 ciclo
    -- Asi START sale a la vez que cambia la direccion y a la RAM le da tiempo a sacar el dato nuevo
    ----------------------------------------------------------------------------------
    registro: process(CLK100, nRST)
    begin
        if nRST = '0' then
            START <= '0';
        elsif rising_edge(CLK100) then
            START <= enCnt;
        end if;
    end process registro;
 
end Behavioral;
 