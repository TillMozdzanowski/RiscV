module datapath (
    input logic clk,rst_n,
    input logic [2:0] RF_write_sel, imm_type_sel,
    input logic [1:0] PC_sel,
    input logic RF_read_en,RF_write_en,PC_load,IR_load,write_sel_en,write_dec_en,read_dec_en,
    input logic alu_inb_sel,mem_addr_sel,
    input logic [3:0] opcode_alu,

    output logic [2:0] flags,
    output logic [5:0] inst_type,
    input logic [31:0] data_in,
    output logic [31:0] address, data_out, pc,
    output logic [3:0] write_en

);
    
    logic [4:0] rs1,rs2,rd;
    logic [31:0] ALU_out,imm_val,mem_data,pc_4,pc_imm,RF_out1,RF_out2;
    logic [2:0] func3;

    RF_block rf_block (
        .clk(clk),
        .res_n(rst_n),
        .read_addr_1(rs1),
        .read_addr_2(rs2),
        .write_addr(rd),
        .ALU_out(ALU_out),
        .imm_val(imm_val),
        .mem_data(mem_data),
        .pc_4(pc_4),
        .pc_imm(pc_imm),
        .mul_sel(RF_write_sel),
        .RF_read_en(RF_read_en),
        .RF_write_en(RF_write_en),
        .RF_out1(RF_out1),
        .RF_out2(RF_out2)
    );
    ALU_block alu_block (
        .RF_out1(RF_out1),
        .RF_out2(RF_out2),
        .imm_val(imm_val),
        .mux_sel(alu_inb_sel),
        .opcode_alu(opcode_alu),
        .flags(flags),
        .ALU_out(ALU_out)
    );

    PC_block pc_block (
        .clk(clk),
        .rst_n(rst_n),
        .ALU_out(ALU_out),
        .imm_val(imm_val),
        .PC_load(PC_load),
        .mux_sel(PC_sel),
        .pc_imm(pc_imm),
        .pc_4(pc_4),
        .pc(pc)
    );

    Decoder_block decoder_block (
        .clk(clk),
        .rst_n(rst_n),
        .mem_data(data_in),
        .imm_type(imm_type_sel),
        .IR_load(IR_load),
        .inst_type(inst_type),
        .func3(func3),
        .imm_val(imm_val),
        .rd(rd),
        .rs2(rs2),
        .rs1(rs1)
    );

    MEM_block mem_block (
        
        .ALU_out(ALU_out),
        .pc(pc),
        .rs2(RF_out2),
        .data_in(data_in),
        .addr_mux_sel(mem_addr_sel),
        .read_dec_en(read_dec_en),
        .write_dec_en(write_dec_en),
        .write_sel_en(write_sel_en),
        .func3(func3),
        .write_en(write_en),
        .address(address),
        .read_dec_out(mem_data),
        .data_out(data_out)
    );
endmodule
