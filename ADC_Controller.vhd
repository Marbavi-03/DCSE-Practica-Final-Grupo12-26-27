----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 21.11.2026 18:21:51
-- Design Name: 
-- Module Name: ADC_Controller - Behavioral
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

entity ADC_Controller is
    Port (
        CLK100  : in  std_logic;                        -- reloj del sistema (100 MHz)
        nRST    : in  std_logic;                        -- reset activo en bajo
        START   : in  std_logic;                        -- pulso para empezar una conversion
        D0      : in  std_logic;                        -- dato serie que viene del ADC (canal 0)

        CS      : out std_logic;                        -- chip select, a 0 mientras dura la trama
        SCLK    : out std_logic;                        -- reloj serie del ADC
        DRDY    : out std_logic;                        -- pulso de 1 ciclo: dato listo
        DATA    : out std_logic_vector(11 downto 0)     -- muestra de 12 bits
    );
end ADC_Controller;

architecture Behavioral of ADC_Controller is

    -- Prescaler
    constant N_DIV    : integer := 4;                   -- SCLK cambia cada 4 ciclos de CLK100 -> CLK100/8 = 12.5 MHz
    signal cuenta_div : integer range 0 to N_DIV-1 := 0;
    signal clkDiv     : std_logic := '1';               -- SCLK interno, en reposo vale 1

    -- Duracion de los porches (en ciclos de CLK100)
    constant T_FPORCH : integer := 3;
    constant T_BPORCH : integer := 1;

    -- FSM
    type estado_tipo is (HOLD, FPORCH, SHIFTING, BPORCH);
    signal e_act, e_sig : estado_tipo := HOLD;
    signal cnt        : integer range 0 to 3  := 0;     -- cuenta ciclos de CLK100 en los porches
    signal cntData    : integer range 0 to 16 := 0;     -- cuenta ciclos de SCLK (bits recibidos)

    -- Registro de desplazamiento y registro de la muestra
    signal shift_reg  : std_logic_vector(15 downto 0) := (others => '0');
    signal dato_reg   : std_logic_vector(11 downto 0) := (others => '0');

begin

    ----------------------------------------------------------------------------------
    -- 1. PRESCALER: genera SCLK a partir de CLK100 (solo corre en SHIFTING)
    ----------------------------------------------------------------------------------
    prescaler_proc: process(CLK100, nRST)
    begin
        if nRST = '0' then
            cuenta_div <= 0;
            clkDiv     <= '1';
        elsif rising_edge(CLK100) then
            if e_act = SHIFTING then
                if cuenta_div = N_DIV-1 then
                    cuenta_div <= 0;
                    clkDiv     <= not clkDiv;           -- cambia de nivel cada 4 ciclos -> DC = 50%
                else
                    cuenta_div <= cuenta_div + 1;
                end if;
            else
                cuenta_div <= 0;                        -- fuera de SHIFTING el reloj esta parado
                clkDiv     <= '1';                      -- y en reposo a 1
            end if;
        end if;
    end process prescaler_proc;

    SCLK <= clkDiv;

    ----------------------------------------------------------------------------------
    -- 2. FSM (Moore, 3 procesos) - va con CLK100
    ----------------------------------------------------------------------------------

    -- Proceso A: registro de estado
    fsm_estado: process(CLK100, nRST)
    begin
        if nRST = '0' then
            e_act <= HOLD;
        elsif rising_edge(CLK100) then
            e_act <= e_sig;
        end if;
    end process fsm_estado;

    -- Proceso B: siguiente estado
    fsm_transicion: process(e_act, START, cnt, cntData)
    begin
        e_sig <= e_act;                                 -- por defecto me quedo donde estoy

        case e_act is
            when HOLD =>
                if START = '1' then                     -- llego START -> empiezo la conversion
                    e_sig <= FPORCH;
                end if;

            when FPORCH =>
                if cnt = T_FPORCH-1 then                -- ya han pasado los 3 ciclos (cnt = 0, 1, 2)
                    e_sig <= SHIFTING;
                end if;

            when SHIFTING =>
                if cntData = 16 then                    -- ya van los 16 ciclos de SCLK
                    e_sig <= BPORCH;
                end if;

            when BPORCH =>
                if cnt = T_BPORCH-1 then                -- 1 ciclo y vuelvo a HOLD
                    e_sig <= HOLD;
                end if;

            when others =>
                e_sig <= HOLD;
        end case;
    end process fsm_transicion;

    -- Proceso C: salidas (dependen solo del estado)
    fsm_salidas: process(e_act)
    begin
        case e_act is
            when HOLD =>
                CS   <= '1';
                DRDY <= '0';

            when FPORCH =>
                CS   <= '0';                            -- CS baja antes de dar reloj
                DRDY <= '0';

            when SHIFTING =>
                CS   <= '0';
                DRDY <= '0';                            -- SCLK va por su cuenta (prescaler)

            when BPORCH =>
                CS   <= '0';
                DRDY <= '1';                            -- dato listo (dura 1 ciclo)

            when others =>
                CS   <= '1';
                DRDY <= '0';
        end case;
    end process fsm_salidas;

    ----------------------------------------------------------------------------------
    -- 3. CONTADOR cnt: cuenta ciclos de CLK100 en los porches
    ----------------------------------------------------------------------------------
    contador_cnt: process(CLK100, nRST)
    begin
        if nRST = '0' then
            cnt <= 0;
        elsif rising_edge(CLK100) then
            if e_act = FPORCH or e_act = BPORCH then
                cnt <= cnt + 1;
            else
                cnt <= 0;                               -- en el resto de estados lo dejo a 0
            end if;
        end if;
    end process contador_cnt;

    ----------------------------------------------------------------------------------
    -- 4. SHIFT REGISTER (con el contador de bits cntData)
    ----------------------------------------------------------------------------------
    shift_proc: process(CLK100, nRST)
    begin
        if nRST = '0' then
            shift_reg <= (others => '0');
            cntData   <= 0;
            dato_reg  <= (others => '0');
        elsif rising_edge(CLK100) then
            if e_act = SHIFTING then
                if cuenta_div = N_DIV-1 then
                    if clkDiv = '1' then                -- SCLK esta a punto de bajar: leo el bit
                        shift_reg <= shift_reg(14 downto 0) & D0;   -- entra por la derecha, el MSB llega primero
                    else                                -- SCLK esta a punto de subir: acaba un ciclo
                        cntData <= cntData + 1;
                    end if;
                end if;

                if cntData = 16 then                    -- ya estan los 16 bits (4 ceros + 12 de dato)
                    dato_reg <= shift_reg(11 downto 0); -- me quedo con los 12 de abajo
                end if;
            else
                cntData <= 0;                           -- listo para la siguiente conversion
            end if;
        end if;
    end process shift_proc;

    DATA <= dato_reg;                                   -- la muestra solo cambia al acabar la conversion

end Behavioral;
