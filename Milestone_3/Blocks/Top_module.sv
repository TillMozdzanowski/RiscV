module top_module (
    input logic clk, rst_n,
    input logic mem_ready,
    input logic [31:0] data_in,
    output logic [31:0] address, data_out, pc,
    output logic [3:0] write_en,
    output logic read_en
);
    

    logic [2:0] flags;
    logic [5:0] inst_type;

    logic [2:0] RF_write_sel, imm_type_sel;
    logic [1:0] PC_sel;
    logic RF_read_en,RF_write_en,PC_load,IR_load,write_sel_en,write_dec_en,read_dec_en;
    logic alu_inb_sel,mem_addr_sel;
    logic [3:0] opcode_alu;

    controller controller (
        .clk(clk),
        .rst_n(rst_n),
        .flags(flags),
        .inst_type(inst_type),
        .mem_ready(mem_ready),
        .RF_write_sel(RF_write_sel),
        .imm_type_sel(imm_type_sel),
        .PC_sel(PC_sel),
        .RF_read_en(RF_read_en),
        .RF_write_en(RF_write_en),
        .PC_load(PC_load),
        .IR_load(IR_load),
        .write_sel_en(write_sel_en),
        .write_dec_en(write_dec_en),
        .read_dec_en(read_dec_en),
        .read_en(read_en),
        .alu_inb_sel(alu_inb_sel),
        .mem_addr_sel(mem_addr_sel),
        .opcode_alu(opcode_alu)
    );

    datapath datapath (
        .pc(pc),
        .clk(clk),
        .rst_n(rst_n),
        .flags(flags),
        .inst_type(inst_type),
        .data_in(data_in),
        .address(address),
        .data_out(data_out),
        .write_en(write_en),
        .RF_write_sel(RF_write_sel),
        .imm_type_sel(imm_type_sel),
        .PC_sel(PC_sel),
        .RF_read_en(RF_read_en),
        .RF_write_en(RF_write_en),
        .PC_load(PC_load),
        .IR_load(IR_load),
        .write_sel_en(write_sel_en),
        .write_dec_en(write_dec_en),
        .read_dec_en(read_dec_en),
        .alu_inb_sel(alu_inb_sel),
        .mem_addr_sel(mem_addr_sel),
        .opcode_alu(opcode_alu)
    );

endmodule
