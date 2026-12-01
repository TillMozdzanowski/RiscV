`timescale 1ns/1ns

module firmware_tb;
    logic clk = 0;
    logic rst_n = 1;
    wire [31:0] pc, addr, data_in, data_out;
    wire [3:0] write_en;
    wire read_en, mem_ready;
    logic [31:0] last_write = 0;
    logic [31:0] last_write_addr = 0;
    always #5 clk = ~clk;

    complete_system dut (
        .clk(clk), .rst_n(rst_n),
        .trap_pc(pc), .addr(addr), .data_out(data_out),
        .write_en(write_en), .read_en(read_en), .mem_ready(mem_ready)
    );

    // Memory-to-CPU data is internal to complete_system; expose it for waves.
    assign data_in = dut.data_in;

    // Like the FPGA display, retain the latest completed memory write.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            last_write <= 0;
            last_write_addr <= 0;
        end else if (mem_ready && (|write_en)) begin
            last_write <= data_out;
            last_write_addr <= addr;
            $display("t=%0t PC=0x%08h Write addr=0x%08h Data=%0d (0x%08h) write_en=%04b",
                     $time, pc, addr, data_out, data_out, write_en);
            if (addr == 32'h0000a000) begin
                $display("Final result = %0d (0x%08h)", data_out, data_out);
                // Show the final write and the firmware entering its idle loop.
                repeat (100) @(posedge clk);
                @(negedge clk);
                $stop;
            end
        end
    end

    initial begin
        #1;
        rst_n = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;

    end

endmodule
