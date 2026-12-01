module MEM_block (
    input logic [31:0] ALU_out, pc, rs2,data_in,
    input logic addr_mux_sel, read_dec_en, write_dec_en, write_sel_en,
    input logic [2:0] func3,

    output logic [3:0] write_en,
    output logic [31:0] address, read_dec_out, data_out
);
    
    Mux2to1 #(.BW(32)) addr_mux(
    .in0(ALU_out),
    .in1(pc),
    .sel(addr_mux_sel),
    .out(address)
    );

    logic [1:0] address_lsb;
    assign address_lsb = address[1:0];

    read_decoder #(.BW(32)) read_dec(
        .read_dec_en(read_dec_en),
        .lsb(address_lsb),
        .func3(func3),
        .data_in(data_in),
        .data_out(read_dec_out)
    );

    write_decoder #(.BW(32)) write_dec (
        .write_dec_en(write_dec_en),
        .func3(func3),
        .lsb(address_lsb),
        .write_en(write_en)
    );

    write_select write_sel (
        .write_sel_en(write_sel_en),
        .rs2(rs2),
        .func3(func3),
        .data_out(data_out)
    );
endmodule