module register #(
    parameter BW = 8,
    parameter DEPTH = 2
)(
    input logic clk,
    input logic rst_n,
    input logic [BW-1:0] data_in,
    input logic [$clog2(DEPTH)-1:0] read_addr_1,read_addr_2,write_addr,
    input logic write_en_n,
    input logic chip_en,
    output logic [BW-1:0] data_out_1,data_out_2
);

logic [BW-1:0] regs [DEPTH];

always_comb begin
    if(!chip_en || !rst_n)begin  
        data_out_1='0;
        data_out_2='0;
    end else begin 
        if (read_addr_1==0)data_out_1='0;
        else data_out_1=regs[read_addr_1];
        if (read_addr_2==0)data_out_2='0;
        else data_out_2=regs[read_addr_2];
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        for(int i = 0;i <DEPTH; i++) begin
            regs[i] <= '0;
        end
    end else if (chip_en && !write_en_n)
        if (write_addr != 0) begin
            regs[write_addr] <= data_in;
        end
end

endmodule