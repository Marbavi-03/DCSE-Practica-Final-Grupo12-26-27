----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2026 16:53:49
-- Design Name: 
-- Module Name: DAC_Sistema - Behavioral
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
 
entity DAC_Sistema is
    Port (
        CLK100    : in  std_logic;                        -- reloj del sistema (100 MHz)
        nRST      : in  std_logic;                        -- reset activo en bajo
 
        -- Escritura en la RAM
        wr_en     : in  std_logic;                        -- habilitacion de escritura
        data_in   : in  std_logic_vector(11 downto 0);    -- dato a escribir
        addr_wr   : in  std_logic_vector(13 downto 0);    -- direccion de escritura
        START_ext : in  std_logic;                        -- pulso externo para el primer START (1 ciclo)
 
        -- Hacia el Pmod DA2
        nSYNC     : out std_logic;
        D1        : out std_logic;
        CLK_OUT   : out std_logic
    );
end DAC_Sistema;
 
architecture Structural of DAC_Sistema is
 
    -- Componentes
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
 
    component AddrCtrl
        Port (
            CLK100  : in  std_logic;
            nRST    : in  std_logic;
            DONE    : in  std_logic;
            addr_rd : out std_logic_vector(13 downto 0);
            START   : out std_logic
        );
    end component;
 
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
 
    -- Senales para conectar los bloques
    signal s_addr_rd    : std_logic_vector(13 downto 0);    -- AddrCtrl -> RAM
    signal s_data_out   : std_logic_vector(11 downto 0);    -- RAM -> DAC_Controller
    signal s_START_addr : std_logic;                        -- START que genera el AddrCtrl
    signal s_START      : std_logic;                        -- START que le llega al DAC_Controller
    signal s_DONE       : std_logic;                        -- DAC_Controller -> AddrCtrl
 
begin
 
    -- Puerta OR: START puede venir del AddrCtrl o del pulso inicial externo
    s_START <= s_START_addr or START_ext;
 
    -- RAM
    U_RAM: RAM
        port map (
            CLK100   => CLK100,
            wr_en    => wr_en,
            data_in  => data_in,
            addr_wr  => addr_wr,
            addr_rd  => s_addr_rd,
            data_out => s_data_out
        );
 
    -- AddrCtrl
    U_ADDR_CTRL: AddrCtrl
        port map (
            CLK100  => CLK100,
            nRST    => nRST,
            DONE    => s_DONE,
            addr_rd => s_addr_rd,
            START   => s_START_addr
        );
 
    -- DAC_Controller
    U_DAC_CTRL: DAC_Controller
        port map (
            CLK100  => CLK100,
            nRST    => nRST,
            START   => s_START,
            DATA1   => s_data_out,
            nSYNC   => nSYNC,
            D1      => D1,
            CLK_OUT => CLK_OUT,
            DONE    => s_DONE
        );
 
end Structural;
 