module ALU_block (
    input logic [31:0] RF_out1,RF_out2,imm_val,
    input logic mux_sel,
    input logic [3:0] opcode_alu,
    output logic [2:0] flags,
    output logic [31:0] ALU_out
);
    
    logic [31:0] inb;

    Mux2to1 #(.BW(32)) input_mux (
        .in0(RF_out2),
        .in1(imm_val),
        .sel(mux_sel),
        .out(inb)
    );

    ALU #(.BW(32)) ALU (
        .in_a(RF_out1),
        .in_b(inb),
        .opcode(opcode_alu),
        .flags(flags),
        .out(ALU_out)
   ); 

endmodule


