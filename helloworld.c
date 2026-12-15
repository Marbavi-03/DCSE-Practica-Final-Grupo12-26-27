/******************************************************************************
*
* Copyright (C) 2009 - 2014 Xilinx, Inc.  All rights reserved.
*
* Permission is hereby granted, free of charge, to any person obtaining a copy
* of this software and associated documentation files (the "Software"), to deal
* in the Software without restriction, including without limitation the rights
* to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
* copies of the Software, and to permit persons to whom the Software is
* furnished to do so, subject to the following conditions:
*
* The above copyright notice and this permission notice shall be included in
* all copies or substantial portions of the Software.
*
* Use of the Software is limited solely to applications:
* (a) running on a Xilinx device, or
* (b) that interact with a Xilinx device through a bus or interconnect.
*
* THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
* IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
* FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL
* XILINX  BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
* WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF
* OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
* SOFTWARE.
*
* Except as contained in this notice, the name of the Xilinx shall not be used
* in advertising or otherwise to promote the sale, use or other dealings in
* this Software without prior written authorization from Xilinx.
*
******************************************************************************/

/*
 * helloworld.c: simple test application
 *
 * This application configures UART 16550 to baud rate 9600.
 * PS7 UART (Zynq) is not initialized by this application, since
 * bootrom/bsp configures it to baud rate 115200
 *
 * ------------------------------------------------
 * | UART TYPE   BAUD RATE                        |
 * ------------------------------------------------
 *   uartns550   9600
 *   uartlite    Configurable only in HW design
 *   ps7_uart    115200 (configured by bootrom/bsp)
 */

#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include <math.h>

#include "xparameters.h"
#include "xil_io.h"
#include "sleep.h"
#include "AXI_DAC.h"
#include "AXI_ADC.h"
#include "AXI_PROC.h"

#define N_MUESTRAS  16384       // tamanio de la RAM del DAC
#define PI          3.14159265

// Registros del AXI_PROC
#define REG_ESTADO   AXI_PROC_S00_AXI_SLV_REG0_OFFSET   // bit 0: MAV listo, bit 1: periodo listo
#define REG_MAV      AXI_PROC_S00_AXI_SLV_REG1_OFFSET   // resultado del MAV
#define REG_PERIODO  AXI_PROC_S00_AXI_SLV_REG2_OFFSET   // periodo en ciclos de 100 MHz


int main()
{
    init_platform();

    int dato;           // muestra que lee el ADC
    int estado;         // registro de estado del AXI_PROC
    int mav;
    int periodo;        // en ciclos de reloj
    int f;              // frecuencia en decimas de Hz
    int n_ventana = 0;  // cuantos MAV llevo

    print("Hito 4: DAC + ADC + procesamiento\n\r");

    // Pongo wr_en y START del DAC a 0 al principio
    AXI_DAC_mWriteReg(XPAR_AXI_DAC_0_S00_AXI_BASEADDR,
                        AXI_DAC_S00_AXI_SLV_REG0_OFFSET,
                        0);

    AXI_DAC_mWriteReg(XPAR_AXI_DAC_0_S00_AXI_BASEADDR,
                        AXI_DAC_S00_AXI_SLV_REG3_OFFSET,
                        0);

    // Cargo la rampa en la RAM (el dato es de 12 bits: sube de 0 a 4095 y vuelve a 0)
    print("Cargando la RAM...\n\r");

    for ( int i=0; i < N_MUESTRAS; i++ ){

        //dato = i % 4096;
    	dato = (int)(2048 + 2047 * sin(2*PI*i/4096));

        AXI_DAC_mWriteReg(XPAR_AXI_DAC_0_S00_AXI_BASEADDR,
                            AXI_DAC_S00_AXI_SLV_REG1_OFFSET,
                            dato);              // dato

        AXI_DAC_mWriteReg(XPAR_AXI_DAC_0_S00_AXI_BASEADDR,
                            AXI_DAC_S00_AXI_SLV_REG2_OFFSET,
                            i);                 // direccion

        AXI_DAC_mWriteReg(XPAR_AXI_DAC_0_S00_AXI_BASEADDR,
                            AXI_DAC_S00_AXI_SLV_REG0_OFFSET,
                            1);                 // wr_en = 1 -> se escribe en la RAM

        AXI_DAC_mWriteReg(XPAR_AXI_DAC_0_S00_AXI_BASEADDR,
                            AXI_DAC_S00_AXI_SLV_REG0_OFFSET,
                            0);                 // wr_en = 0
    }

    print("RAM cargada\n\r");

    // START del DAC: el bit 0 de REG3 pasa de 0 a 1 y sale un pulso
    AXI_DAC_mWriteReg(XPAR_AXI_DAC_0_S00_AXI_BASEADDR,
                        AXI_DAC_S00_AXI_SLV_REG3_OFFSET,
                        1);

    //print("START del DAC lanzado: la rampa se repite sola\n\r");
    print("START del DAC lanzado: el seno se repite sola\n\r");
    print("Adquiriendo... (un MAV cada 16384 muestras)\n\r");

    // Bucle principal: una conversion detras de otra
    while(1){

        // START del ADC: el bit 0 de REG0 pasa de 0 a 1
        AXI_ADC_mWriteReg(XPAR_AXI_ADC_0_S00_AXI_BASEADDR,
                            AXI_ADC_S00_AXI_SLV_REG0_OFFSET,
                            0);

        AXI_ADC_mWriteReg(XPAR_AXI_ADC_0_S00_AXI_BASEADDR,
                            AXI_ADC_S00_AXI_SLV_REG0_OFFSET,
                            1);

        // Espero a que el dato este listo (bit 0 del registro de estado del ADC)
        while ( (AXI_ADC_mReadReg(XPAR_AXI_ADC_0_S00_AXI_BASEADDR,
                                    AXI_ADC_S00_AXI_SLV_REG1_OFFSET) & 1) == 0 );

        // Leo la muestra
        dato = AXI_ADC_mReadReg(XPAR_AXI_ADC_0_S00_AXI_BASEADDR,
                                    AXI_ADC_S00_AXI_SLV_REG2_OFFSET);

        // Miro si el AXI_PROC ya tiene un MAV nuevo
        estado = AXI_PROC_mReadReg(XPAR_AXI_PROC_0_S00_AXI_BASEADDR, REG_ESTADO);

        if ( (estado & 1) == 1 ){

            // Al leer el MAV se borra su flag
            mav = AXI_PROC_mReadReg(XPAR_AXI_PROC_0_S00_AXI_BASEADDR, REG_MAV);
            n_ventana++;

            if ( (estado & 2) == 2 ){

                // Hay un periodo medido: f = 100 MHz / periodo (en decimas de Hz)
                periodo = AXI_PROC_mReadReg(XPAR_AXI_PROC_0_S00_AXI_BASEADDR, REG_PERIODO);
                f = 1000000000 / periodo;

                xil_printf("Ventana %d: MAV = %d  periodo = %d ciclos  f = %d.%d Hz  (ultima muestra = %d)\n\r",
                            n_ventana, mav, periodo, f/10, f%10, dato);
            }
            else {
                xil_printf("Ventana %d: MAV = %d  (todavia no hay periodo)  (ultima muestra = %d)\n\r",
                            n_ventana, mav, dato);
            }
        }
    }

    cleanup_platform();
    return 0;
}
