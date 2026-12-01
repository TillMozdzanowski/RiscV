module Incrementer_4 #(
    parameter int unsigned BW = 32
)(
    input  logic [BW-1:0] in,
    output logic [BW-1:0] out
);

    assign out = in + BW'(4);

endmodule

module Incrementer_imm #(
    parameter int unsigned BW = 32
)(
    input logic [BW-1:0] in, imm,
    output logic [BW-1:0] out
);

assign out = in + imm;

endmodule