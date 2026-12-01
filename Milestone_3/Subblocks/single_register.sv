module single_register #(
    parameter int unsigned BW = 32
)(
    input logic clk,
    input logic rst_n,
    input logic init,
    input logic load_en,
    input logic [BW-1:0] data_in,
    output logic [BW-1:0] data_out
);

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        data_out <= '0;
    end else if (init) begin
        data_out <= '0;
    end else if (load_en) begin
        data_out <= data_in;
    end
end

endmodule
