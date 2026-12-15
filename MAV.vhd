----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 23.11.2026 21:36:37
-- Design Name: 
-- Module Name: MAV - Behavioral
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

entity MAV is
    Generic (
        N_LOG2 : integer := 14                          -- ventana de 2**N_LOG2 muestras (como mucho 14, el acumulador es de 26 bits)
    );
    Port (
        CLK100  : in  std_logic;                        -- reloj del sistema (100 MHz)
        nRST    : in  std_logic;                        -- reset activo en bajo
        DATO    : in  std_logic_vector(11 downto 0);    -- muestra del ADC
        DRDY    : in  std_logic;                        -- pulso de 1 ciclo: DATO es valido

        MAV_VAL : out std_logic_vector(11 downto 0);    -- valor absoluto medio de la ultima ventana
        MAV_OK  : out std_logic                         -- pulso de 1 ciclo: hay un resultado nuevo
    );
end MAV;

architecture Behavioral of MAV is

    -- Ventana de N muestras (potencia de 2 para dividir desplazando)
    constant N      : integer := 2**N_LOG2;             -- 16384 muestras con N_LOG2 = 14
    constant REF    : integer := 2048;                  -- nivel de referencia (mitad de escala)

    signal dif     : unsigned(11 downto 0);             -- |DATO - REF|
    signal suma    : unsigned(25 downto 0);             -- acumulador + dif (2048*16384 = 2^25 -> 26 bits)
    signal acum    : unsigned(25 downto 0) := (others => '0');
    signal cuenta  : integer range 0 to N-1 := 0;       -- muestras acumuladas en la ventana
    signal mav_reg : std_logic_vector(11 downto 0) := (others => '0');

begin

    ----------------------------------------------------------------------------------
    -- Valor absoluto de DATO - REF
    ----------------------------------------------------------------------------------
    dif <= unsigned(DATO) - to_unsigned(REF, 12) when unsigned(DATO) >= to_unsigned(REF, 12) else
           to_unsigned(REF, 12) - unsigned(DATO);

    suma <= acum + resize(dif, 26);

    ----------------------------------------------------------------------------------
    -- Acumulador: suma |DATO - REF| en cada DRDY y al llegar a N saca la media
    ----------------------------------------------------------------------------------
    acumula_proc: process(CLK100)
    begin
        if rising_edge(CLK100) then
            MAV_OK <= '0';                              -- por defecto no hay resultado nuevo

            if nRST = '0' then
                acum    <= (others => '0');
                cuenta  <= 0;
                mav_reg <= (others => '0');
            elsif DRDY = '1' then
                if cuenta = N-1 then
                    -- ultima muestra de la ventana: media = suma / N (desplazo N_LOG2 bits)
                    mav_reg <= std_logic_vector(suma(N_LOG2+11 downto N_LOG2));
                    MAV_OK  <= '1';
                    acum    <= (others => '0');
                    cuenta  <= 0;
                else
                    acum   <= suma;
                    cuenta <= cuenta + 1;
                end if;
            end if;
        end if;
    end process acumula_proc;

    MAV_VAL <= mav_reg;

end Behavioral;
