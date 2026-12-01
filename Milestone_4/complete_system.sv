module complete_system (
    input logic clk,
    input logic rst_n,
    output logic [31:0] trap_pc,
    output logic [31:0] addr,
    output logic [31:0] data_out,
    output logic [3:0] write_en,
    output logic read_en,
    output logic mem_ready
);
    logic [31:0] data_in;

    top_module cpu (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .mem_ready(mem_ready),
        .address(addr),
        .pc(trap_pc),
        .data_out(data_out),
        .write_en(write_en),
        .read_en(read_en)
    );

    memsys memory (
        .clk(clk),
        .rst_n(rst_n),
        .addr(addr),
        .data_in(data_out),
        .data_out(data_in),
        .write_en(write_en),
        .read_en(read_en),
        .mem_ready(mem_ready)
    );
endmodule
