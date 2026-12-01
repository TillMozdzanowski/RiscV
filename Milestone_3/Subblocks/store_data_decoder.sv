module store_data_decoder #(
    parameter int unsigned BW = 32
)(
    input logic [2:0] func3,
    input logic [1:0] lsb,
    input logic [BW-1:0] data_in,
    output logic [BW-1:0] data_out
);

always_comb begin
    data_out = '0;
    case (func3)
        3'b000: begin 
            case (lsb)
                2'b00: data_out[7:0] = data_in[7:0];
                2'b01: data_out[15:8] = data_in[7:0];
                2'b10: data_out[23:16] = data_in[7:0];
                2'b11: data_out[31:24] = data_in[7:0];
            endcase
        end
        3'b001: begin 
            case (lsb[1])
                1'b0: data_out[15:0] = data_in[15:0];
                1'b1: data_out[31:16] = data_in[15:0];
            endcase
        end
        3'b010: data_out = data_in;
    endcase
end

endmodule
