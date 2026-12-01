module urbana_top (
    input  logic CLK_100MHZ,
    input  logic [15:0] SW,
    output logic [15:0] LED,
    output logic [7:0] D1_SEG,
    output logic [3:0] D1_AN,
    output logic [7:0] D0_SEG,
    output logic [3:0] D0_AN
);
    logic [3:0] a, b, opcode, result;
    logic [2:0] flags;

    assign a = SW[3:0];
    assign b = SW[7:4];
    assign opcode = SW[11:8];

    ALU #(.BW(4)) alu (
        .in_a(a),
        .in_b(b),
        .opcode(opcode),
        .out(result),
        .flags(flags)
    );

    assign LED = {13'b0, flags};

    logic [3:0] a_tens, a_units, b_tens, b_units;
    logic [3:0] result_tens, result_units;
    logic [3:0] opcode_tens, opcode_units;

    logic [3:0] a_mag, b_mag, result_mag;
    logic [3:0] right_dots, left_dots;

    always_comb begin : sign_dec
        a_mag      = (!SW[15] && a[3])      ? -a      : a;
        b_mag      = (!SW[15] && b[3])      ? -b      : b;
        result_mag = (!SW[15] && result[3]) ? -result : result;

        a_tens       = a_mag / 10;
        a_units      = a_mag % 10;
        b_tens       = b_mag / 10;
        b_units      = b_mag % 10;
        result_tens  = result_mag / 10;
        result_units = result_mag % 10;
        opcode_tens  = opcode / 10;
        opcode_units = opcode % 10;

        // Active-low dots: mark the tens digit of each negative number.
        // SW15=0: signed representation; SW15=1: all dots off.
        right_dots = 4'b1111;
        left_dots = 4'b1111;
        if (!SW[15]) begin
            if (a[3]) right_dots[0] = 1'b0;
            if (b[3]) right_dots[2] = 1'b0;
            if (result[3]) left_dots[2] = 1'b0;
        end
    end
  

    kw4281_driver driver_left (
        .rst_n(1'b1),
        .clk(CLK_100MHZ),
        .input_bcd({opcode_tens, opcode_units,result_tens, result_units}),
        .input_dots(left_dots),
        .an(D0_AN),
        .seg(D0_SEG)
    );

    kw4281_driver driver_right (
        .rst_n(1'b1),
        .clk(CLK_100MHZ),
        .input_bcd({b_tens,b_units, a_tens, a_units}),
        .input_dots(right_dots),
        .an(D1_AN),
        .seg(D1_SEG)
    );
endmodule
