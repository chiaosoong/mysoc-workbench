/**********************************
* RV32I-NPC Test-Bench TOP
**********************************/
`timescale 1ns/1ps
module TB_TOP
import soc_params::*;
();
    logic        clk, rst;
    logic [15:0] led_o;
    top dut_npc(.*);
    parameter CYCLE = 20;   // Clock cycle 20ns, frequency 50 MHz
    always #(CYCLE/2) clk = !clk;
    initial begin
        clk = 0;
        rst = 1;
        #(5*CYCLE)
        @(posedge clk);
        rst = 0;
        #(2048*CYCLE);
        $finish();
    end
endmodule