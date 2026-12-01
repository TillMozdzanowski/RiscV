module read_decoder #(
    parameter int unsigned BW = 32
)(
    input logic read_dec_en,
    input logic[1:0] lsb,
    input logic [2:0] func3,
    input logic [BW-1:0] data_in,
    output logic [BW-1:0] data_out
);

logic [7:0] selected_byte;
logic [15:0] selected_halfword;

always_comb begin
    selected_byte = '0;
    selected_halfword = '0;
    case (lsb)
        2'b00: selected_byte = data_in[7:0];
        2'b01: selected_byte = data_in[15:8];
        2'b10: selected_byte = data_in[23:16];
        2'b11: selected_byte = data_in[31:24];
    endcase
    case (lsb[1])
        1'b0: selected_halfword = data_in[15:0];
        1'b1: selected_halfword = data_in[31:16];
    endcase
end

always_comb begin
    data_out = '0;
    if (read_dec_en) begin
        case (func3)
            3'b000: data_out = $signed(selected_byte);
            3'b001: data_out = $signed(selected_halfword);
            3'b010: data_out = data_in;
            3'b100: data_out[7:0] = selected_byte;
            3'b101: data_out[15:0] = selected_halfword;
        endcase
    end
end

endmodule
