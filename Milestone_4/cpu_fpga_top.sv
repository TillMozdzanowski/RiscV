module cpu_fpga_top (
    input  logic CLK_100MHZ,
    input  logic [15:0] SW,
    output logic [15:0] LED,
    output logic [7:0] D0_SEG, D1_SEG,
    output logic [3:0] D0_AN, D1_AN
);
    logic  cpu_clk, rst_n;
    logic [31:0] data_out, pc;
    logic [3:0] write_en;
    logic read_en, mem_ready;
    logic [15:0] last_write;

 
    clock_divider #(.DIVISOR(1_000_000)) cpu_divider (
        .rst_n(1'b1),
        .clk_in(CLK_100MHZ),
        .clk_out(cpu_clk)
    );

    assign rst_n = SW[0];

    complete_system system_inst (
        .clk(cpu_clk), .rst_n(rst_n),
        .mem_ready(mem_ready), .data_out(data_out), .trap_pc(pc),
        .write_en(write_en), .read_en(read_en)
    );

    // Save the lowest 16 bits when a memory write completes.
    always_ff @(posedge cpu_clk or negedge rst_n)
        if (!rst_n) last_write <= 0;
        else if (mem_ready && (|write_en)) last_write <= data_out[15:0];

    // LED0: clock, LED1: reset released, LED2: read_en, LED3..6: write_en, LED7: ready.
    assign LED = {8'b0, mem_ready, write_en, read_en, rst_n, cpu_clk};

    // Latest written data in hexadecimal.
    kw4281_driver driver_left (
        .rst_n(SW[0]),
        .clk(CLK_100MHZ),
        .input_bcd(last_write),
        .input_dots(4'b1111),
        .an(D0_AN),
        .seg(D0_SEG)
    );

    // Program counter in hexadecimal.
    kw4281_driver driver_right (
        .rst_n(SW[0]),
        .clk(CLK_100MHZ),
        .input_bcd(pc[15:0]),
        .input_dots(4'b1111),
        .an(D1_AN),
        .seg(D1_SEG)
    );
endmodule
