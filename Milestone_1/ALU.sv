import cpu_pkg::*;

module ALU #(
parameter BW
)(
    input logic [BW-1:0] in_a, in_b,
    input [3:0] opcode,
    output logic [BW-1:0] out,
    output logic [2:0] flags
);
logic overflow,negative,zero;
logic [$clog2(BW)-1:0] shamt;
assign shamt = in_b [$clog2(BW)-1:0];

always_comb begin : alu_op
    overflow = 1'b0;
    out = '0;
    case(opcode)
        ADD:
        begin
                out = in_a+in_b;
                overflow = (~(in_a[BW-1] ^ in_b[BW-1])) & (out[BW-1] ^ in_a[BW-1]);
        end
        SUB: 
        begin   
                out = in_a-in_b;
                overflow = (in_a[BW-1] ^ in_b[BW-1]) &(out[BW-1] ^ in_a[BW-1]);
        end
        SLL:    out = in_a << shamt;
        SLT:    out = ($signed(in_a) < $signed(in_b)) ? 1:0;
        SLTU:   out = ($unsigned(in_a) < $unsigned(in_b)) ? 1:0;
        XOR:    out = in_a^in_b;
        SRL:    out = $unsigned(in_a) >> shamt;
        SRA:    out = $signed(in_a) >>> shamt;
        OR:     out = in_a | in_b;
        AND:    out = in_a & in_b;
        PASS_B: out = in_b;
    endcase
end

    assign negative =  out[BW-1] ? 1:0;
    assign zero = ~|out;
    assign flags = {overflow,negative,zero};   

endmodule