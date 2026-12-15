----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 15:56:08
-- Design Name: 
-- Module Name: DAC_Controller - Behavioral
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
 
entity DAC_Controller is
    Port (
        CLK100  : in  std_logic;                        -- reloj del sistema (100 MHz)
        nRST    : in  std_logic;                        -- reset activo en bajo
        START   : in  std_logic;                        -- pulso para empezar a mandar un dato
        DATA1   : in  std_logic_vector(11 downto 0);    -- dato de 12 bits (el que sale de la RAM)
 
        nSYNC   : out std_logic;                        -- sincronizacion, a 0 mientras dura la trama
        D1      : out std_logic;                        -- dato serie hacia el DAC
        CLK_OUT : out std_logic;                        -- reloj SCLK del DAC
        DONE    : out std_logic                         -- a 1 cuando ha terminado y esta libre
    );
end DAC_Controller;
 
architecture Behavioral of DAC_Controller is
 
    -- Prescaler
    constant N_DIV    : integer := 4;                   -- clkDiv cambia cada 4 ciclos de CLK100 -> CLK100/8 = 12.5 MHz
    signal cuenta_div : integer range 0 to N_DIV-1 := 0;
    signal clkDiv     : std_logic := '0';
 
    -- Para no perder el pulso de START (dura 1 ciclo de CLK100 y clkDiv es mas lento)
    signal START_ant  : std_logic := '0';
    signal start_mem  : std_logic := '0';
 
    -- FSM
    type estado_tipo is (IDLE, ShiftOut, SyncData);
    signal e_act, e_sig : estado_tipo := IDLE;
    signal LoadData   : std_logic;
    signal enShift    : std_logic;
 
    -- Registro de desplazamiento
    signal shift_reg    : std_logic_vector(15 downto 0) := (others => '0');
    signal ShiftCounter : unsigned(3 downto 0) := (others => '0');
 
begin
 
    ----------------------------------------------------------------------------------
    -- 1. PRESCALER: divide CLK100 entre 8 con ciclo de trabajo del 50%
    ----------------------------------------------------------------------------------
    prescaler_proc: process(CLK100, nRST)
    begin
        if nRST = '0' then
            cuenta_div <= 0;
            clkDiv     <= '0';
        elsif rising_edge(CLK100) then
            if cuenta_div = N_DIV-1 then
                cuenta_div <= 0;
                clkDiv     <= not clkDiv;       -- cambia de nivel cada 4 ciclos -> DC = 50%
            else
                cuenta_div <= cuenta_div + 1;
            end if;
        end if;
    end process prescaler_proc;
 
    CLK_OUT <= clkDiv;                          -- el reloj del DAC es el reloj dividido
 
    ----------------------------------------------------------------------------------
    -- Memoria de START: detecto el flanco de subida en CLK100 y lo guardo
    -- hasta que la FSM arranca (asi no importa lo corto que sea el pulso)
    ----------------------------------------------------------------------------------
    mem_start: process(CLK100, nRST)
    begin
        if nRST = '0' then
            START_ant <= '0';
            start_mem <= '0';
        elsif rising_edge(CLK100) then
            START_ant <= START;
            if START = '1' and START_ant = '0' then
                start_mem <= '1';               -- ha llegado un START, me lo apunto
            elsif e_act = ShiftOut then
                start_mem <= '0';               -- la FSM ya ha empezado, lo borro
            end if;
        end if;
    end process mem_start;
 
    ----------------------------------------------------------------------------------
    -- 2. FSM (Moore, 3 procesos) - va con el reloj dividido
    ----------------------------------------------------------------------------------
 
    -- Proceso A: registro de estado
    fsm_estado: process(clkDiv, nRST)
    begin
        if nRST = '0' then
            e_act <= IDLE;
        elsif rising_edge(clkDiv) then
            e_act <= e_sig;
        end if;
    end process fsm_estado;
 
    -- Proceso B: siguiente estado
    fsm_transicion: process(e_act, start_mem, START, ShiftCounter)
    begin
        e_sig <= e_act;                         -- por defecto me quedo donde estoy
 
        case e_act is
            when IDLE =>
                if start_mem = '1' then         -- llego START -> empiezo a mandar
                    e_sig <= ShiftOut;
                end if;
 
            when ShiftOut =>
                if ShiftCounter = "1111" then   -- ya van los 16 bits
                    e_sig <= SyncData;
                end if;
 
            when SyncData =>
                if START = '0' then             -- espero a que START baje para volver
                    e_sig <= IDLE;
                end if;
 
            when others =>
                e_sig <= IDLE;
        end case;
    end process fsm_transicion;
 
    -- Proceso C: salidas (dependen solo del estado)
    fsm_salidas: process(e_act)
    begin
        case e_act is
            when IDLE =>
                LoadData <= '1';                -- cargo el dato mientras espero
                enShift  <= '0';
                nSYNC    <= '1';
                DONE     <= '1';                -- libre
 
            when ShiftOut =>
                LoadData <= '0';
                enShift  <= '1';                -- desplazo
                nSYNC    <= '0';                -- trama activa
                DONE     <= '0';
 
            when SyncData =>
                LoadData <= '0';
                enShift  <= '0';
                nSYNC    <= '1';                -- nSYNC sube para que el DAC saque el dato
                DONE     <= '0';
 
            when others =>
                LoadData <= '0';
                enShift  <= '0';
                nSYNC    <= '1';
                DONE     <= '0';
        end case;
    end process fsm_salidas;
 
    ----------------------------------------------------------------------------------
    -- 3. SHIFT REGISTER (con el contador de bits)
    ----------------------------------------------------------------------------------
    shift_proc: process(clkDiv, nRST)
    begin
        if nRST = '0' then
            shift_reg    <= (others => '0');
            ShiftCounter <= (others => '0');
        elsif rising_edge(clkDiv) then
            if LoadData = '1' then
                shift_reg    <= "0000" & DATA1; -- X X PD1 PD0 = 0000 (funcionamiento normal) + 12 bits de dato
                ShiftCounter <= (others => '0');
            elsif enShift = '1' then
                shift_reg    <= shift_reg(14 downto 0) & '0';   -- desplazo a la izquierda
                ShiftCounter <= ShiftCounter + 1;
            end if;
        end if;
    end process shift_proc;
 
    D1 <= shift_reg(15);                        -- sale el MSB del registro (el primero en enviarse)
 
end Behavioral;
 