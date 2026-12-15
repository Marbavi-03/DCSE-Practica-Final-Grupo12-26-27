----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 21.11.2026 19:51:03
-- Design Name: 
-- Module Name: AXI_ADC_tb - Behavioral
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

entity AXI_ADC_tb is
end AXI_ADC_tb;

architecture Behavioral of AXI_ADC_tb is

    constant CLK_PERIOD : time := 10 ns;            -- reloj del bus AXI (100 MHz)
    constant T_DATO     : time := 20 ns;            -- lo que tarda el ADC en sacar un bit tras el flanco de bajada

    -- Direcciones de los registros
    constant ADDR_CTRL   : std_logic_vector(3 downto 0) := "0000";     -- 0x00: bit 0 = START
    constant ADDR_ESTADO : std_logic_vector(3 downto 0) := "0100";     -- 0x04: bit 0 = dato_listo
    constant ADDR_DATO   : std_logic_vector(3 downto 0) := "1000";     -- 0x08: muestra de 12 bits
    constant ADDR_LIBRE  : std_logic_vector(3 downto 0) := "1100";     -- 0x0C: sin usar

    -- Componente a probar
    component AXI_ADC_v1_0
        generic (
            C_S00_AXI_DATA_WIDTH : integer := 32;
            C_S00_AXI_ADDR_WIDTH : integer := 4
        );
        port (
            CS              : out std_logic;
            SCLK            : out std_logic;
            D0              : in  std_logic;
            DATO            : out std_logic_vector(11 downto 0);
            DRDY            : out std_logic;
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

    -- Senales del Pmod AD1
    signal CS_tb       : std_logic;
    signal SCLK_tb     : std_logic;
    signal D0_tb       : std_logic := 'Z';          -- el ADC la mueve, en reposo esta en alta impedancia

    -- Patrones de entrada (lo que "mide" el ADC en cada conversion)
    type lista_muestras is array (0 to 4) of std_logic_vector(11 downto 0);
    constant muestras : lista_muestras := (X"000", X"FFF", X"5A3", X"801", X"001");

    -- Salidas hacia el bloque de procesamiento
    signal DATO_tb     : std_logic_vector(11 downto 0);
    signal DRDY_tb     : std_logic;
    signal drdy_ant    : std_logic := '0';          -- DRDY del ciclo anterior
    signal n_drdy      : integer := 0;              -- pulsos de DRDY (uno por conversion acabada)

    -- Senales del modelo del ADC
    signal muestra_adc : std_logic_vector(11 downto 0) := (others => '0');  -- la muestra que va a sacar
    signal trama       : std_logic_vector(15 downto 0);                     -- 4 ceros + la muestra
    signal cont_tx     : integer := 0;                                      -- bits que ha sacado en esta trama

    -- Contadores para comprobar
    signal n_conv      : integer := 0;              -- conversiones empezadas (bajadas de CS)
    signal n_sclk      : integer := 0;              -- flancos de bajada de SCLK en la conversion actual

    signal fin_tb      : boolean := false;          -- para el temporizador de seguridad

begin

    -- Instanciacion del componente
    UUT: AXI_ADC_v1_0
        port map (
            CS              => CS_tb,
            SCLK            => SCLK_tb,
            D0              => D0_tb,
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

    -- Modelo del ADC: con la bajada de CS saca el primer 0 y despues un bit en cada flanco de BAJADA de SCLK
    trama <= "0000" & muestra_adc;

    modelo_adc: process(CS_tb, SCLK_tb)
    begin
        if falling_edge(CS_tb) then                     -- empieza la conversion
            cont_tx <= 1;
            D0_tb   <= trama(15) after T_DATO;          -- primer 0
        elsif falling_edge(SCLK_tb) and CS_tb = '0' then
            if cont_tx < 16 then
                D0_tb <= trama(15 - cont_tx) after T_DATO;  -- siguiente bit (el MSB sale primero)
            else
                D0_tb <= 'Z' after T_DATO;              -- tras el flanco 16 se desconecta
            end if;
            cont_tx <= cont_tx + 1;
        elsif rising_edge(CS_tb) then                   -- acaba la trama
            D0_tb <= 'Z';
        end if;
    end process modelo_adc;

    -- Cuenta las conversiones y los flancos de SCLK de cada una
    cuenta_pines: process(CS_tb, SCLK_tb)
    begin
        if falling_edge(CS_tb) then
            n_conv <= n_conv + 1;
            n_sclk <= 0;
        elsif falling_edge(SCLK_tb) and CS_tb = '0' then
            n_sclk <= n_sclk + 1;
        end if;
    end process cuenta_pines;

    -- Cuenta los pulsos de DRDY y comprueba que duran 1 ciclo
    cuenta_drdy: process(aclk_tb)
    begin
        if rising_edge(aclk_tb) then
            if DRDY_tb = '1' and drdy_ant = '0' then
                n_drdy <= n_drdy + 1;
                assert (DATO_tb = muestra_adc)
                    report "Cuando sale DRDY, DATO tiene que ser ya la muestra nueva" severity ERROR;
            end if;
            assert not (DRDY_tb = '1' and drdy_ant = '1')
                report "DRDY tiene que durar solo 1 ciclo" severity ERROR;
            drdy_ant <= DRDY_tb;
        end if;
    end process cuenta_drdy;

    -- Temporizador de seguridad: si el testbench se queda esperando, da error
    vigilante: process
    begin
        wait until fin_tb for 100 us;
        assert fin_tb report "El testbench no ha terminado (se ha quedado esperando)" severity ERROR;
        wait;
    end process vigilante;

    -- Estimulos
    stim_proc: process
        variable v        : std_logic_vector(31 downto 0);      -- lo que leo por AXI
        variable esperado : std_logic_vector(31 downto 0);      -- lo que tendria que leer
        variable anterior : std_logic_vector(11 downto 0) := (others => '0');   -- muestra de la conversion anterior
        variable n_ref    : integer;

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

        -- Lee el estado una y otra vez hasta que dato_listo = 1 (como haria el software)
        procedure esperar_dato_listo is
            variable lectura  : std_logic_vector(31 downto 0);
            variable intentos : integer := 0;
        begin
            loop
                axi_leer(ADDR_ESTADO, lectura);
                exit when lectura(0) = '1';
                intentos := intentos + 1;
                assert (intentos < 100) report "dato_listo no llega nunca" severity FAILURE;
            end loop;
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
        assert (CS_tb = '1')   report "Tras el reset CS tiene que estar a 1" severity ERROR;
        assert (SCLK_tb = '1') report "Tras el reset SCLK tiene que estar en reposo a 1" severity ERROR;
        axi_leer(ADDR_CTRL, v);
        assert (v = x"00000000") report "El registro de control tiene que valer 0 tras el reset" severity ERROR;
        axi_leer(ADDR_ESTADO, v);
        assert (v = x"00000000") report "El estado tiene que valer 0 tras el reset" severity ERROR;
        axi_leer(ADDR_DATO, v);
        assert (v = x"00000000") report "La muestra tiene que valer 0 tras el reset" severity ERROR;
        axi_leer(ADDR_LIBRE, v);
        assert (v = x"00000000") report "El registro sin usar tiene que valer 0" severity ERROR;
        assert (n_conv = 0)      report "Ha habido una conversion sin dar START" severity ERROR;
        assert (DATO_tb = X"000") report "Tras el reset DATO tiene que valer 0" severity ERROR;
        assert (DRDY_tb = '0')   report "Tras el reset DRDY tiene que valer 0" severity ERROR;
        assert (n_drdy = 0)      report "Ha salido un DRDY sin dar START" severity ERROR;

        ------------------------------------------------------------------
        -- 2. Una conversion con START por AXI
        ------------------------------------------------------------------
        report "--- 2. Una conversion (muestra A5C) ---" severity NOTE;
        muestra_adc <= X"A5C";
        axi_escribir(ADDR_CTRL, x"00000001");           -- bit 0 = START
        axi_leer(ADDR_CTRL, v);
        assert (v = x"00000001") report "El registro de control no devuelve lo escrito" severity ERROR;
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '0') report "dato_listo no puede valer 1 con la conversion en marcha" severity ERROR;
        axi_leer(ADDR_DATO, v);
        assert (v = x"00000000") report "La muestra no puede cambiar hasta que acaba la conversion" severity ERROR;
        esperar_dato_listo;
        axi_leer(ADDR_DATO, v);
        assert (v = x"00000A5C") report "Conversion: la muestra leida por AXI es distinta de A5C" severity ERROR;
        assert (n_conv = 1)      report "Conversion: tenia que haber una sola conversion" severity ERROR;
        assert (DATO_tb = X"A5C") report "Conversion: DATO no es A5C" severity ERROR;
        assert (n_drdy = 1)      report "Conversion: tenia que haber un solo pulso de DRDY" severity ERROR;
        assert (n_sclk = 16)     report "Conversion: no son 16 flancos de bajada de SCLK" severity ERROR;
        assert (CS_tb = '1')     report "Conversion: CS tiene que volver a 1" severity ERROR;
        wait for 500 ns;
        axi_leer(ADDR_ESTADO, v);
        assert (v(0) = '1') report "dato_listo tiene que seguir a 1 hasta el siguiente START" severity ERROR;
        axi_leer(ADDR_DATO, v);
        assert (v = x"00000A5C") report "La muestra tiene que mantenerse" severity ERROR;
        anterior := X"A5C";

        ------------------------------------------------------------------
        -- 3. Varias conversiones seguidas (hay que bajar el bit de START antes de dar otro)
        ------------------------------------------------------------------
        report "--- 3. Conversiones con 5 patrones ---" severity NOTE;
        for i in 0 to 4 loop
            muestra_adc <= muestras(i);
            axi_escribir(ADDR_CTRL, x"00000000");       -- bajo el bit de START
            axi_leer(ADDR_ESTADO, v);
            assert (v(0) = '1') report "Bajar el bit de START no tiene que borrar dato_listo" severity ERROR;
            axi_escribir(ADDR_CTRL, x"00000001");       -- y lo subo: START nuevo
            axi_leer(ADDR_ESTADO, v);
            assert (v(0) = '0') report "dato_listo no se ha borrado al dar un START nuevo" severity ERROR;
            axi_leer(ADDR_DATO, v);
            esperado := x"00000" & anterior;
            assert (v = esperado) report "La muestra ha cambiado antes de acabar la conversion" severity ERROR;
            esperar_dato_listo;
            axi_leer(ADDR_DATO, v);
            esperado := x"00000" & muestras(i);
            assert (v = esperado) report "Conversion: la muestra leida por AXI no es la del ADC" severity ERROR;
            assert (n_sclk = 16)  report "Conversion: no son 16 flancos de bajada de SCLK" severity ERROR;
            assert (DATO_tb = muestras(i)) report "Conversion: DATO no es la muestra del ADC" severity ERROR;
            anterior := muestras(i);
        end loop;
        assert (n_conv = 6) report "Tenian que haber salido 6 conversiones en total" severity ERROR;
        assert (n_drdy = 6) report "Tenian que haber salido 6 pulsos de DRDY en total" severity ERROR;

        ------------------------------------------------------------------
        -- 4. Bit de START mantenido a 1: tiene que hacer UNA sola conversion
        ------------------------------------------------------------------
        report "--- 4. START mantenido a 1 ---" severity NOTE;
        muestra_adc <= X"3C3";
        axi_escribir(ADDR_CTRL, x"00000000");
        n_ref := n_conv;
        axi_escribir(ADDR_CTRL, x"00000001");           -- lo subo y lo dejo a 1
        wait for 5 us;
        assert (n_conv = n_ref + 1) report "Con el bit de START a 1 tiene que haber una sola conversion" severity ERROR;
        assert (DATO_tb = X"3C3")   report "START mantenido: DATO no es 3C3" severity ERROR;
        assert (n_drdy = 7)         report "START mantenido: tenia que haber un solo pulso de DRDY" severity ERROR;
        axi_leer(ADDR_DATO, v);
        assert (v = x"000003C3") report "START mantenido: la muestra esta mal" severity ERROR;

        ------------------------------------------------------------------
        -- 5. Reset en mitad de una conversion
        ------------------------------------------------------------------
        report "--- 5. Reset en mitad de una conversion ---" severity NOTE;
        muestra_adc <= X"F0F";
        axi_escribir(ADDR_CTRL, x"00000000");
        axi_escribir(ADDR_CTRL, x"00000001");
        wait for 400 ns;                                -- en plena conversion
        aresetn_tb <= '0';
        wait for CLK_PERIOD * 3;
        assert (CS_tb = '1')   report "Reset: CS tiene que volver a 1" severity ERROR;
        assert (SCLK_tb = '1') report "Reset: SCLK tiene que volver al reposo (1)" severity ERROR;
        aresetn_tb <= '1';
        wait for 100 ns;
        axi_leer(ADDR_CTRL, v);
        assert (v = x"00000000") report "Reset: el registro de control tiene que ser 0" severity ERROR;
        axi_leer(ADDR_ESTADO, v);
        assert (v = x"00000000") report "Reset: el estado tiene que ser 0" severity ERROR;
        axi_leer(ADDR_DATO, v);
        assert (v = x"00000000") report "Reset: la muestra tiene que ser 0" severity ERROR;
        assert (DATO_tb = X"000") report "Reset: DATO tiene que ser 0" severity ERROR;

        -- Despues del reset tiene que funcionar otra vez
        muestra_adc <= X"7E1";
        axi_escribir(ADDR_CTRL, x"00000001");
        esperar_dato_listo;
        axi_leer(ADDR_DATO, v);
        assert (v = x"000007E1") report "Despues del reset la conversion sale mal" severity ERROR;
        assert (DATO_tb = X"7E1") report "Despues del reset DATO no es 7E1" severity ERROR;

        wait for 200 ns;
        report "--- Fin del testbench ---" severity NOTE;
        fin_tb <= true;
        wait;                                           -- aqui se queda parado
    end process stim_proc;

end Behavioral;
