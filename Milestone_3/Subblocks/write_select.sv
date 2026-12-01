module write_select (
    input logic write_sel_en,
    input logic [31:0] rs2,
    input logic [2:0] func3,
    output logic [31:0] data_out
);

always_comb begin
    data_out = '0;
    if (write_sel_en) begin
        case (func3)
            3'b000: data_out = {4{rs2[7:0]}};
            3'b001: data_out = {2{rs2[15:0]}};
            3'b010: data_out = rs2;
        endcase
    end
end
endmodule
