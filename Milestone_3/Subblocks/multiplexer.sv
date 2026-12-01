module Mux2to1 #(
    parameter int unsigned BW = 32
)(
    input  logic [BW-1:0] in0, in1,
    input  logic sel,
    output logic [BW-1:0] out
);

    always_comb begin
        case (sel)
            1'b0:    out = in0;
            1'b1:    out = in1;
            default: out = '0;
        endcase
    end

endmodule

module Mux3to1 #(
    parameter int unsigned BW = 32
)(
    input  logic [BW-1:0] in0, in1, in2,
    input  logic [1:0] sel,
    output logic [BW-1:0] out
);

    always_comb begin
        case (sel)
            2'b00:   out = in0;
            2'b01:   out = in1;
            2'b10:   out = in2;
            default: out = '0;
        endcase
    end

endmodule

module Mux5to1 #(
    parameter int unsigned BW = 32
)(
    input  logic [BW-1:0] in0, in1, in2, in3, in4,
    input  logic [2:0] sel,
    output logic [BW-1:0] out
);

    always_comb begin
        out = '0;
        case (sel)
            3'b000:  out = in0;
            3'b001:  out = in1;
            3'b010:  out = in2;
            3'b011:  out = in3;
            3'b100:  out = in4;
        endcase
    end

endmodule

