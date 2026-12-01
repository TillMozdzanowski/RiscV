module PC_block (
    input logic clk, rst_n,
    input logic [31:0] ALU_out, imm_val,
    input logic  PC_load,
    input logic [1:0] mux_sel,
    output logic [31:0] pc_imm, pc_4, pc
);
    
    logic [31:0] pc_in;

    Mux3to1 #(.BW(32)) pc_mux (
        .in0(pc_imm),
        .in1(pc_4),
        .in2({ALU_out[31:2], 2'b00}),
        .sel(mux_sel),
        .out(pc_in)
    );

    single_register #(.BW(32)) pc_register (
        .clk(clk),
        .rst_n(rst_n),
        .load_en(PC_load),
        .init(1'b0),
        .data_in(pc_in),
        .data_out(pc)
    );

    Incrementer_4 #(.BW(32)) pc_increment_4 (
        .in(pc),
        .out(pc_4)
    );

    Incrementer_imm #(.BW(32)) pc_increment_imm (
        .in(pc),
        .imm(imm_val),
        .out(pc_imm)
    );
    
endmodule


