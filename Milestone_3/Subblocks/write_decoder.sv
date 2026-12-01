module write_decoder #(
    parameter int unsigned BW = 32
)(
    input logic write_dec_en,
    input logic[2:0] func3,
    input logic[1:0] lsb,
    output logic[3:0] write_en
);

always_comb begin 
    write_en = 4'b0000;
    if (write_dec_en) begin
        case (func3)
            3'b000: write_en[lsb] = 1'b1;
            3'b001: begin
                if (lsb[1])
                    write_en = 4'b1100;
                else
                    write_en = 4'b0011;
            end
            3'b010: write_en = 4'b1111;
        endcase
    end
end

endmodule
