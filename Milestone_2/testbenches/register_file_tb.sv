`timescale 1ns/1ns
module register_file_tb;
    localparam int BW = 32, DEPTH = 32, AW = $clog2(DEPTH);
    logic clk = 0;
    always #5 clk = ~clk;
    logic rst_n = 1, chip_en = 1, write_en_n = 1;
    logic [BW-1:0] data_in = 0, data_out_1, data_out_2;
    logic [AW-1:0] read_addr_1 = 0, read_addr_2 = 0, write_addr = 0;
    logic [BW-1:0] expected [0:DEPTH-1];

    register #(.BW(BW), .DEPTH(DEPTH)) dut (.*);

    //connect registers to signals to check
    logic [BW-1:0] actual_regs [0:DEPTH-1];
    for (genvar i = 0; i < DEPTH; i++) begin : expose_regs
        assign actual_regs[i] = dut.regs[i];
    end

    task automatic check_outputs();
        logic [BW-1:0] e1, e2;
        //defining the expected outputs
        e1 = (!rst_n || !chip_en || read_addr_1 == 0) ? '0 : expected[read_addr_1];
        e2 = (!rst_n || !chip_en || read_addr_2 == 0) ? '0 : expected[read_addr_2];
        //comparing actual to expected outputs
        if (data_out_1 !== e1 || data_out_2 !== e2) begin
            $fatal(1, "FAIL @%0t: r%0d=%h expected=%h; r%0d=%h expected=%h",
                     $time, read_addr_1, data_out_1, e1,
                     read_addr_2, data_out_2, e2);
        end
    endtask

    task automatic cycle(input bit ce, input bit wen_n,
                         input logic [AW-1:0] wa, ra1, ra2,
                         input logic [BW-1:0] value);
        @(negedge clk);
        //changing inputs between positive edges
        chip_en = ce; write_en_n = wen_n; write_addr = wa;
        read_addr_1 = ra1; read_addr_2 = ra2; data_in = value;
        // checking outputs before positive edge -> not yet updated
        #1; check_outputs();
        @(posedge clk);
        //updating expected register values and comparing to values after clock edge
        if (ce && !wen_n && wa != 0) expected[wa] = value;
        #1; check_outputs();
    endtask

    task automatic reset_registers;
        @(negedge clk);
        //resetting asynchronously with chip disabled
        chip_en = 0;
        write_en_n = 1;
        #2;
        rst_n = 0;
        //updating expected regsiter
        foreach (expected[i]) expected[i] = '0;
        @(negedge clk);
        // checking wether every register is actually resetted
        rst_n = 1;
        for (int i = 0; i < DEPTH; i++)
            cycle(1, 1, 0, AW'(i), AW'(DEPTH-1-i), 0);
    endtask

    initial begin
        $display("Register file test: BW=%0d DEPTH=%0d", BW, DEPTH);
        reset_registers();
        //writing to every single register once and checking the outputs
        for (int i = 1; i < DEPTH; i++)
            cycle(1, 0, AW'(i), AW'(i), AW'(i-1), i); //instead of writing i input data can be $urandom. i is more readble in waveform

        //testing special cases: writing to address zero, writing without w_en, writing with chip disabled
        cycle(1, 0, 0, 0, 1, '1);       
        cycle(1, 1, 1, 1, 2, '1);       
        cycle(0, 0, 1, 1, 2, '1);       
        //read register 1 with chip enabled to verify the disabled write was ignored
        cycle(1, 1, 0, 1, 1, 0);
        //final output reading of each register address
        for (int unsigned i = 0; i < DEPTH; i++) begin
            cycle(1, 1, 0, AW'(i), AW'(DEPTH-1-i), 0);
            $display("r%0d = %h (expected %h)", i, data_out_1, expected[i]);
        end
        //testing the functionality of reset
        reset_registers();
        //final output whether test was passed
        $display("PASS: register file");
        $finish;
    end
endmodule
