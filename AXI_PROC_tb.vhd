----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 24.11.2026 19:10:42
-- Design Name: 
-- Module Name: AXI_PROC_tb - Behavioral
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

entity AXI_PROC_tb is
end AXI_PROC_tb;

architecture Behavioral of AXI_PROC_tb is

    constant CLK_PERIOD : time := 10 ns;            -- reloj del bus AXI (100 MHz)
    constant N_VENTANA  : integer := 16384;         -- tiene que ser igual que N en MAV.vhd

    -- Direcciones de los registros
    constant ADDR_ESTADO  : std_logic_vector(3 downto 0) := "0000";    -- 0x00: bit 0 = mav_listo, bit 1 = per_listo
    constant ADDR_MAV     : std_logic_vector(3 downto 0) := "0100";    -- 0x04: MAV de la ultima ventana
    constant ADDR_PERIODO : std_logic_vector(3 downto 0) := "1000";    -- 0x08: periodo en ciclos de reloj
    constant ADDR_LIBRE   : std_logic_vector(3 downto 0) := "1100";    -- 0x0C: sin usar

    -- Muestras que uso para las ventanas (el nivel de referencia es 2048)
    constant BAJO1 : std_logic_vector(11 downto 0) := X"60C";           -- 1548: 500 por debajo
    constant ALTO1 : std_logic_vector(11 downto 0) := X"9F4";           -- 2548: 500 por encima
    constant BAJO2 : std_logic_vector(11 downto 0) := X"418";           -- 1048: 1000 por debajo
    constant ALTO2 : std_logic_vector(11 downto 0) := X"BE8";           -- 3048: 1000 por encima
    constant CTE3  : std_logic_vector(11 downto 0) := X"BB8";           -- 3000: siempre por encima (952 de diferencia)

    -- Componente a probar
    component AXI_PROC_v1_0
        generic (
            C_S00_AXI_DATA_WIDTH : integer := 32;
            C_S00_AXI_ADDR_WIDTH : integer := 4
        );
        port (
            DATO            : in  std_logic_vector(11 downto 0);
            DRDY            : in  std_logic;
            s00_axi_aclk    : in  std_logic;
            s00_axi_aresetn : in  std_logic;
            s00_axi_awaddr  : in  std_logic_vector(3 downto 0);
            s00_axi_awprot  : in  std_logic_vector(2 downto 0);
            s00_axi_awvalid : in  std_logic;
            s00_axi_awready : out std_logic;
            s00_axi_wdata   : in  std_logic_vector(31 downto 0);
            s00_axi_wstrb   : in  std_logic_vector(3 downto 0);
            s00_axi_wvalid  : in  std_logic;
            s00_axi_wready  : out std_logic;
            s00_axi_bresp   : out std_logic_vector(1 downto 0);
            s00_axi_bvalid  : out std_logic;
            s00_axi_bready  : in  std_logic;
            s00_axi_araddr  : in  std_logic_vector(3 downto 0);
            s00_axi_arprot  : in  std_logic_vector(2 downto 0);
            s00_axi_arvalid : in  std_logic;
            s00_axi_arready : out std_logic;
            s00_axi_rdata   : out std_logic_vector(31 downto 0);
            s00_axi_rresp   : out std_logic_vector(1 downto 0);
            s00_axi_rvalid  : out std_logic;
            s00_axi_rready  : in  std_logic
        );
    end component;

    -- Senales del bus AXI
    signal aclk_tb     : std_logic := '0';
    signal aresetn_tb  : std_logic := '0';
    signal awaddr_tb   : std_logic_vector(3 downto 0)  := (others => '0');
    signal awprot_tb   : std_logic_vector(2 downto 0)  := (others => '0');
    signal awvalid_tb  : std_logic := '0';
    signal awready_tb  : std_logic;
    signal wdata_tb    : std_logic_vector(31 downto 0) := (others => '0');
    signal wstrb_tb    : std_logic_vector(3 downto 0)  := "1111";      -- escribo los 4 bytes
    signal wvalid_tb   : std_logic := '0';
    signal wready_tb   : std_logic;
    signal bresp_tb    : std_logic_vector(1 downto 0);
    signal bvalid_tb   : std_logic;
    signal bready_tb   : std_logic := '0';
    signal araddr_tb   : std_logic_vector(3 downto 0)  := (others => '0');
    signal arprot_tb   : std_logic_vector(2 downto 0)  := (others => '0');
    signal arvalid_tb  : std_logic := '0';
    signal arready_tb  : std_logic;
    signal rdata_tb    : std_logic_vector(31 downto 0);
    signal rresp_tb    : std_logic_vector(1 downto 0);
    signal rvalid_tb   : std_logic;
    signal rready_tb   : std_logic := '0';

    -- Entradas que vendrian del ADC
    signal DATO_tb     : std_logic_vector(11 downto 0) := (others => '0');
    signal DRDY_tb     : std_logic := '0';

    signal fin_tb      : boolean := false;          -- para el temporizador de seguridad

begin

    -- Instanciacion del componente
    UUT: AXI_PROC_v1_0
        port map (
            DATO            => DATO_tb,
            DRDY            => DRDY_tb,
            s00_axi_aclk    => aclk_tb,
            s00_axi_aresetn => aresetn_tb,
            s00_axi_awaddr  => awaddr_tb,
            s00_axi_awprot  => awprot_tb,
            s00_axi_awvalid => awvalid_tb,
            s00_axi_awready => awready_tb,
            s00_axi_wdata   => wdata_tb,
            s00_axi_wstrb   => wstrb_tb,
            s00_axi_wvalid  => wvalid_tb,
            s00_axi_wready  => wready_tb,
            s00_axi_bresp   => bresp_tb,
            s00_axi_bvalid  => bvalid_tb,
            s00_axi_bready  => bready_tb,
            s00_axi_araddr  => araddr_tb,
            s00_axi_arprot  => arprot_tb,
            s00_axi_arvalid => arvalid_tb,
            s00_axi_arready => arready_tb,
            s00_axi_rdata   => rdata_tb,
            s00_axi_rresp   => rresp_tb,
            s00_axi_rvalid  => rvalid_tb,
            s00_axi_rready  => rready_tb
        );

    -- Reloj de 100 MHz (se para cuando acaba el testbench)
    esti_clk: process
    begin
        while not fin_tb loop
            aclk_tb <= '0';
            wait for CLK_PERIOD / 2;
            aclk_tb <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process esti_clk;

    -- Temporizador de seguridad: si el testbench se queda esperando, da error
    vigilante: process
    begin
        wait until fin_tb for 20 ms;
        assert fin_tb report "El testbench no ha terminado (se ha quedado esperando)" severity ERROR;
        wait;
    end process vigilante;

    -- Estimulos
    stim_proc: process
        variable v : std_logic_vector(31 downto 0);             -- lo que leo por AXI

        -- Escritura AXI-Lite: mando direccion y dato a la vez y espero la respuesta
        procedure axi_escribir(dir : in std_logic_vector(3 downto 0); dato : in std_logic_vector(31 downto 0)) is
        begin
            wait until rising_edge(aclk_tb);
            awaddr_tb  <= dir;
            wdata_tb   <= dato;
            awvalid_tb <= '1';
            wvalid_tb  <= '1';
            bready_tb  <= '1';
            wait until rising_edge(aclk_tb) and bvalid_tb = '1';    -- el esclavo ha respondido
            awvalid_tb <= '0';
            wvalid_tb  <= '0';
            wait until rising_edge(aclk_tb);
            bready_tb  <= '0';
        end procedure;

        -- Lectura AXI-Lite: mando la direccion y espero el dato
        procedure axi_leer(dir : in std_logic_vector(3 downto 0); dato : out std_logic_vector(31 downto 0)) is
        begin
            wait until rising_edge(aclk_tb);
            araddr_tb  <= dir;
            arvalid_tb <= '1';
            rready_tb  <= '1';
            wait until rising_edge(aclk_tb) and rvalid_tb = '1';    -- el dato ya esta en rdata
            dato := rdata_tb;
            arvalid_tb <= '0';
            wait until rising_edge(aclk_tb);
            rready_tb  <= '0';
        end procedure;

        -- Manda una muestra como haria el ADC: DATO y DRDY durante 1 ciclo.
        -- esp es el numero de ciclos entre una muestra y la siguiente
        procedure manda(muestra : in std_logic_vector(11 downto 0); esp : in integer) is
        begin
            DATO_tb <= muestra;
            DRDY_tb <= '1';
            wait until rising_edge(aclk_tb);
            DRDY_tb <= '0';
            for k in 2 to esp loop
                wait until rising_edge(aclk_tb);
            end loop;
        end procedure;

        -- Reset del sistema
        procedure reset_dut is
        begin
            aresetn_tb <= '0';
            wait for CLK_PERIOD * 3;
            aresetn_tb <= '1';
            wait for 100 ns;
        end procedure;

    begin

        ------------------------------------------------------------------
        -- 1. Reset y valores iniciales
        ------------------------------------------------------------------
        report "--- 1. Reset y valores iniciales ---" severity NOTE;
        aresetn_tb <= '0';
        wait for CLK_PERIOD * 5;
        aresetn_tb <= '1';
        wait for 100 ns;
        axi_leer(ADDR_ESTADO, v);
        assert (v = x"00000000") report "El estado tiene que valer 0 tras el reset" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"00000000") report "El MAV tiene que valer 0 tras el reset" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"00000000") report "El periodo tiene que valer 0 tras el reset" severity ERROR;
        axi_leer(ADDR_LIBRE, v);
        assert (v = x"00000000") report "El registro sin usar tiene que valer 0" severity ERROR;

        -- Los registros de resultados son de solo lectura: si escribo no cambian
        axi_escribir(ADDR_ESTADO, x"FFFFFFFF");
        axi_escribir(ADDR_MAV, x"FFFFFFFF");
        axi_escribir(ADDR_PERIODO, x"FFFFFFFF");
        axi_leer(ADDR_ESTADO, v);
        assert (v = x"00000000") report "Escribir en el estado no tiene que cambiarlo" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"00000000") report "Escribir en el registro del MAV no tiene que cambiarlo" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"00000000") report "Escribir en el registro del periodo no tiene que cambiarlo" severity ERROR;
        -- Y el registro sin usar guarda lo que le escribo (compruebo que decodifica bien la direccion)
        axi_escribir(ADDR_LIBRE, x"A5A5A5A5");
        axi_leer(ADDR_LIBRE, v);
        assert (v = x"A5A5A5A5") report "El registro sin usar tiene que guardar lo escrito" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"00000000") report "Escribir en el registro sin usar ha cambiado el MAV" severity ERROR;

        ------------------------------------------------------------------
        -- 2. Primera ventana: bajo, alto, bajo, alto... (MAV 500, una muestra cada 3 ciclos)
        --    Un periodo son 2 muestras = 6 ciclos
        ------------------------------------------------------------------
        report "--- 2. Ventana de 16384 muestras, MAV 500 y periodo 6 ---" severity NOTE;
        for i in 0 to N_VENTANA-1 loop
            if i mod 2 = 0 then
                manda(BAJO1, 3);
            else
                manda(ALTO1, 3);
            end if;

            if i = 1 then
                axi_leer(ADDR_ESTADO, v);
                assert (v(1) = '0') report "2: con un solo cruce todavia no hay periodo" severity ERROR;
            end if;

            if i = 5 then
                axi_leer(ADDR_ESTADO, v);
                assert (v(1) = '1') report "2: con varios cruces tiene que haber periodo (per_listo)" severity ERROR;
                axi_leer(ADDR_PERIODO, v);
                assert (v = x"00000006") report "2: el periodo tiene que ser 6" severity ERROR;
                axi_leer(ADDR_ESTADO, v);
                assert (v(1) = '0') report "2: leer el periodo tiene que borrar per_listo" severity ERROR;
            end if;

            if i = N_VENTANA-5 then
                axi_leer(ADDR_ESTADO, v);
                assert (v(0) = '0') report "2: mav_listo no puede valer 1 antes de acabar la ventana" severity ERROR;
            end if;
        end loop;

        -- Acaba de cerrarse la ventana
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '1') report "2: mav_listo tiene que valer 1 al acabar la ventana" severity ERROR;
        assert (v(1) = '1') report "2: per_listo tiene que valer 1 (ha habido otro cruce)" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"000001F4") report "2: el MAV leido por AXI no es 500" severity ERROR;
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '0') report "2: leer el MAV tiene que borrar mav_listo" severity ERROR;
        assert (v(1) = '1') report "2: leer el MAV no tiene que borrar per_listo" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"00000006") report "2: el periodo tiene que ser 6" severity ERROR;
        axi_leer(ADDR_ESTADO, v);
        assert (v = x"00000000") report "2: los dos flags tienen que estar a 0 tras leer" severity ERROR;
        -- Los valores se mantienen aunque ya los haya leido
        axi_leer(ADDR_MAV, v);
        assert (v = x"000001F4") report "2: el MAV tiene que mantenerse" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"00000006") report "2: el periodo tiene que mantenerse" severity ERROR;

        ------------------------------------------------------------------
        -- 3. Otra ventana con otra amplitud y otra frecuencia (una muestra cada 4 ciclos)
        ------------------------------------------------------------------
        report "--- 3. Otra ventana, MAV 1000 y periodo 8 ---" severity NOTE;
        for i in 0 to N_VENTANA-1 loop
            if i mod 2 = 0 then
                manda(BAJO2, 4);
            else
                manda(ALTO2, 4);
            end if;
        end loop;
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '1' and v(1) = '1') report "3: mav_listo y per_listo tienen que valer 1" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"000003E8") report "3: el MAV leido por AXI no es 1000" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"00000008") report "3: el periodo tiene que ser 8" severity ERROR;
        axi_leer(ADDR_ESTADO, v);
        assert (v = x"00000000") report "3: los dos flags tienen que estar a 0 tras leer" severity ERROR;

        ------------------------------------------------------------------
        -- 4. Ventana sin cruces: sale MAV pero no un periodo nuevo
        ------------------------------------------------------------------
        report "--- 4. Ventana sin cruces (muestra constante 3000) ---" severity NOTE;
        for i in 0 to N_VENTANA-1 loop
            manda(CTE3, 3);
        end loop;
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '1') report "4: mav_listo tiene que valer 1" severity ERROR;
        assert (v(1) = '0') report "4: sin cruces no puede haber periodo nuevo" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"000003B8") report "4: el MAV leido por AXI no es 952" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"00000008") report "4: el periodo tiene que quedarse como estaba (8)" severity ERROR;

        ------------------------------------------------------------------
        -- 5. Reset con resultados sin leer
        ------------------------------------------------------------------
        report "--- 5. Reset con resultados sin leer ---" severity NOTE;
        for i in 0 to N_VENTANA-1 loop
            if i mod 2 = 0 then
                manda(BAJO1, 3);
            else
                manda(ALTO1, 3);
            end if;
        end loop;
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '1' and v(1) = '1') report "5: antes del reset los flags tendrian que valer 1" severity ERROR;
        reset_dut;
        axi_leer(ADDR_ESTADO, v);
        assert (v = x"00000000") report "5: el reset tiene que borrar el estado" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"00000000") report "5: el reset tiene que borrar el MAV" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"00000000") report "5: el reset tiene que borrar el periodo" severity ERROR;

        ------------------------------------------------------------------
        -- 6. Reset en mitad de una ventana: la cuenta tiene que empezar de cero
        ------------------------------------------------------------------
        report "--- 6. Reset en mitad de una ventana ---" severity NOTE;
        for i in 0 to 9 loop                                    -- 10 muestras y reset
            if i mod 2 = 0 then
                manda(BAJO2, 3);
            else
                manda(ALTO2, 3);
            end if;
        end loop;
        reset_dut;
        for i in 0 to N_VENTANA-2 loop                          -- 16383 muestras: todavia falta una
            if i mod 2 = 0 then
                manda(BAJO1, 3);
            else
                manda(ALTO1, 3);
            end if;
        end loop;
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '0') report "6: despues del reset la ventana tiene que empezar de cero (con 16383 muestras no hay MAV)" severity ERROR;
        manda(ALTO1, 3);                                        -- la muestra 16384
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '1') report "6: con 16384 muestras despues del reset tiene que haber MAV" severity ERROR;
        axi_leer(ADDR_MAV, v);
        assert (v = x"000001F4") report "6: el MAV despues del reset no es 500" severity ERROR;

        ------------------------------------------------------------------
        -- 7. Periodo largo (mas de 16 bits), como el de la senal real
        --    Una muestra cada 33000 ciclos: el periodo son 2 muestras = 66000 ciclos
        ------------------------------------------------------------------
        report "--- 7. Periodo largo (66000 ciclos) ---" severity NOTE;
        reset_dut;
        manda(BAJO1, 33000);
        manda(ALTO1, 33000);
        manda(BAJO1, 33000);
        manda(ALTO1, 33000);
        axi_leer(ADDR_ESTADO, v);
        assert (v(1) = '1') report "7: per_listo tiene que valer 1" severity ERROR;
        axi_leer(ADDR_PERIODO, v);
        assert (v = x"000101D0") report "7: el periodo largo leido por AXI tendria que ser 66000 (0x101D0)" severity ERROR;

        wait for 200 ns;
        report "--- Fin del testbench ---" severity NOTE;
        fin_tb <= true;
        wait;                                                   -- aqui se queda parado
    end process stim_proc;

end Behavioral;
