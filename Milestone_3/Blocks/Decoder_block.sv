module Decoder_block (
    input logic clk,rst_n,
    input logic [31:0] mem_data,
    input logic[2:0] imm_type,
    input logic  IR_load,

    output logic [5:0] inst_type,
    output logic [2:0] func3,
    output logic [31:0] imm_val,
    output logic [4:0] rd,rs2,rs1
);
    
    logic [31:0] instruction;

    single_register #(.BW(32)) inst_register (
        .clk(clk),
        .rst_n(rst_n),
        .load_en(IR_load),
        .init(1'b0),
        .data_in(mem_data),
        .data_out(instruction)
    );

    inst_decoder #(.BW(32)) inst_decoder(
        .instruction(instruction),
        .inst_out(inst_type),
        .func3(func3),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd)
    );

    imm_decoder imm_decoder(
        .instruction(instruction),
        .imm_type(imm_type),
        .immediate(imm_val)
    );
endmodule