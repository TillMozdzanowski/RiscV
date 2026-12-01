`timescale 1ns/1ns

module memory_block_manual;
    logic clk = 0;
    always #5 clk = ~clk;

    logic rst_n = 0;
    logic read_en = 0;
    logic [31:0] addr = 0;
    logic [31:0] data_in = 0;
    logic [3:0] write_en = 0;
    logic [31:0] data_out;
    logic mem_ready;

    memsys dut (.*);

    //printing the inside of the memory currently addressed
    wire [31:0] memory_word;
    assign memory_word = dut.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[addr[15:2]];

    //exposing addres 004 and 008 inside the mem to check ready signals
    wire [31:0] memory_at_4, memory_at_8;
    assign memory_at_4 = dut.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[1];
    assign memory_at_8 = dut.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[2];

    task automatic write_mem(input logic [31:0] address, value,
                             input logic [3:0] mask);
        @(negedge clk);
        addr = address;
        data_in = value;
        write_en = mask;
        wait (mem_ready === 1'b1);
        @(negedge clk);
        write_en = 0;
        @(posedge clk); #1;
    endtask

    task automatic read_mem(input logic [31:0] address);
        @(negedge clk);
        addr = address;
        read_en = 1;
        wait (mem_ready === 1'b1);
        @(negedge clk);
        read_en = 0;
        @(posedge clk); #1;
    endtask

    task automatic no_write(input logic [31:0] address, value);
        @(negedge clk);
        addr = address;
        data_in = value;
        read_en = 0;
        write_en = 4'b0000;
        repeat (3) @(negedge clk);
    endtask

    initial begin
        @(posedge clk); #1;
        @(negedge clk);
        rst_n = 1;

        //Read the COE contents: word indices 1 and 2.
        read_mem(32'h00000004);
        read_mem(32'h00000008);

        //Full-word writes to two different addresses.
        write_mem(32'h00000004, 32'h12345678, 4'b1111);
        write_mem(32'h00000008, 32'hAABBCCDD, 4'b1111);
        read_mem(32'h00000004);
        read_mem(32'h00000008);

        // Test all write en combinations at address 4
        for (int mask = 0; mask < 16; mask++) begin
            write_mem(32'h00000004, 32'h12345678, 4'b1111);
            if (mask == 0)
                no_write(32'h00000004, 32'hAABBCCDD);
            else
                write_mem(32'h00000004, 32'hAABBCCDD, 4'(mask));
            read_mem(32'h00000004);
        end

        //The second word should remain AABBCCDD throughout the mask tests.
        read_mem(32'h00000008);

        repeat (3) @(negedge clk);
        $stop;
    end


endmodule

