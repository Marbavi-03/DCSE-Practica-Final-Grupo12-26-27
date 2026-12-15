----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 23.11.2026 21:47:26
-- Design Name: 
-- Module Name: Frecuencia - Behavioral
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

entity Frecuencia is
    Port (
        CLK100  : in  std_logic;                        -- reloj del sistema (100 MHz)
        nRST    : in  std_logic;                        -- reset activo en bajo
        DATO    : in  std_logic_vector(11 downto 0);    -- muestra del ADC
        DRDY    : in  std_logic;                        -- pulso de 1 ciclo: DATO es valido

        PERIODO : out std_logic_vector(31 downto 0);    -- ciclos de CLK100 entre los dos ultimos cruces
        PER_OK  : out std_logic                         -- pulso de 1 ciclo: hay un periodo nuevo
    );
end Frecuencia;

architecture Behavioral of Frecuencia is

    -- Umbrales con histeresis alrededor de la referencia (asi el ruido no cuenta cruces falsos)
    constant REF    : integer := 2048;                  -- nivel de referencia (mitad de escala)
    constant HIST   : integer := 64;
    constant SUBIDA : integer := REF + HIST;            -- hay que superar este valor para contar un cruce
    constant BAJADA : integer := REF - HIST;            -- hay que bajar de este valor para volver a armar

    constant CONT_MAX : unsigned(31 downto 0) := (others => '1');

    signal arriba  : std_logic := '1';                  -- 1 si la senal esta por encima (al reset supongo que si)
    signal primero : std_logic := '0';                  -- 1 cuando ya ha habido un cruce
    signal cont    : unsigned(31 downto 0) := (others => '0');      -- ciclos desde el ultimo cruce
    signal per_reg : std_logic_vector(31 downto 0) := (others => '0');

begin

    ----------------------------------------------------------------------------------
    -- Detector de cruces ascendentes y contador de ciclos entre cruces
    ----------------------------------------------------------------------------------
    cruces_proc: process(CLK100)
    begin
        if rising_edge(CLK100) then
            PER_OK <= '0';                              -- por defecto no hay periodo nuevo

            if nRST = '0' then
                arriba  <= '1';
                primero <= '0';
                cont    <= (others => '0');
                per_reg <= (others => '0');
            else
                -- el contador cuenta ciclos de CLK100 (se para si llega al maximo)
                if cont /= CONT_MAX then
                    cont <= cont + 1;
                end if;

                if DRDY = '1' then
                    if arriba = '0' and unsigned(DATO) > to_unsigned(SUBIDA, 12) then
                        -- cruce ascendente
                        arriba  <= '1';
                        cont    <= to_unsigned(1, 32);  -- vuelvo a contar desde este cruce
                        primero <= '1';
                        if primero = '1' then
                            per_reg <= std_logic_vector(cont);      -- periodo = ciclos desde el cruce anterior
                            PER_OK  <= '1';
                        end if;
                    elsif arriba = '1' and unsigned(DATO) < to_unsigned(BAJADA, 12) then
                        arriba <= '0';                  -- ha bajado del todo: vuelve a armarse
                    end if;
                end if;
            end if;
        end if;
    end process cruces_proc;

    PERIODO <= per_reg;

end Behavioral;
