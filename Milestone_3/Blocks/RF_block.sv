module RF_block (
    input logic [4:0] read_addr_1, read_addr_2, write_addr,
    input logic [31:0] ALU_out,imm_val,mem_data,pc_4,pc_imm,
    input logic [2:0] mul_sel,
    input logic RF_write_en, RF_read_en,
    input logic clk, res_n,
    output logic [31:0] RF_out1,RF_out2
);
    logic [31:0] RF_in;

    Mux5to1 #(.BW(32)) input_mux(
        .in0(ALU_out),
        .in1(imm_val),
        .in2(mem_data),
        .in3(pc_4),
        .in4(pc_imm),
        .sel(mul_sel),
        .out(RF_in)
    );

    register #(.BW(32), .DEPTH(32)) REG_FILE (
        .clk  (clk),
        .rst_n (res_n),
        .data_in(RF_in),
        .read_addr_1(read_addr_1),
        .read_addr_2(read_addr_2),
        .write_addr(write_addr),
        .write_en_n(~RF_write_en),
        .chip_en(RF_read_en | RF_write_en),
        .data_out_1(RF_out1),
        .data_out_2(RF_out2)
    );

endmodule
