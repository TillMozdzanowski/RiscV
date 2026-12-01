`timescale 1ns/1ps

module cpu_tb;
    logic clk = 1'b0;
    logic rst_n = 1'b0;

    always #5 clk = ~clk; // 100 MHz

    top_module dut (
        .clk(clk),
        .rst_n(rst_n)
    );

    initial begin
        repeat (3) @(negedge clk);
        rst_n = 1'b1;

        repeat (200) @(negedge clk);
        $display("CPU simulation completed after 200 clock cycles.");
        $stop;
    end
endmodule
