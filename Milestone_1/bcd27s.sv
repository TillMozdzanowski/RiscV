
module bcd27s (
    input  logic [3:0] bcd,
    output logic [6:0] seg
);

  always_comb begin
    case (bcd)
      4'b0000: seg = 7'b1000000;
      4'b0001: seg = 7'b1111001;
      4'b0010: seg = 7'b0100100;
      4'b0011: seg = 7'b0110000;
      4'b0100: seg = 7'b0011001;
      4'b0101: seg = 7'b0010010;
      4'b0110: seg = 7'b0000010;
      4'b0111: seg = 7'b1111000;
      4'b1000: seg = 7'b0000000;
      4'b1001: seg = 7'b0010000;
      //hex
      4'b1010: seg = 7'b0001000;
      4'b1011: seg = 7'b0000011;
      4'b1100: seg = 7'b1000110;
      4'b1101: seg = 7'b0100001;
      4'b1110: seg = 7'b0000110;
      4'b1111: seg = 7'b0001110;
      default: seg = 7'b1111111;
    endcase
  end
endmodule

module clock_divider #(
    parameter DIVISOR = 2
) (
    input  logic rst_n,
    input  logic clk_in,
    output logic clk_out
);

  logic [$clog2(DIVISOR)-1:0] counter;

  always_ff @(posedge clk_in or negedge rst_n) begin
    if (!rst_n) begin
      counter <= DIVISOR;
      clk_out <= 0;
    end else begin
      if (counter == 0) begin
        counter <= DIVISOR;
        clk_out <= ~clk_out;
      end else begin
        counter <= counter - 1;
      end
    end
  end
endmodule

module kw4281_driver #(
    parameter int CLOCK_FREQUENCY = 100000000
) (
    input logic rst_n,
    input logic clk,
    input logic [3:0][3:0] input_bcd,
    input logic [3:0] input_dots,
    output logic [3:0] an,
    output logic [7:0] seg
);
  // We want to multiplex the 4 digits at 1kHz so first we need to divide the clock
  logic clk_1000hz;
  clock_divider #(
      .DIVISOR(CLOCK_FREQUENCY / 1000)
  ) clock_divider_0 (
      .rst_n  (rst_n),
      .clk_in (clk),
      .clk_out(clk_1000hz)
  );

  // 0 to 3 counter to generate the digit select signal (AN)
  logic [1:0] counter;
  always_ff @(posedge clk_1000hz or negedge rst_n) begin
    if (!rst_n) begin
      counter <= 0;
    end else if (counter == 3) begin
      counter <= 0;
    end else begin
      counter <= counter + 1;
    end
  end

  // generate AN one-hot signal (active low)
  always_comb begin
    case (counter)
      2'b11:   an = 4'b1110;
      2'b10:   an = 4'b1101;
      2'b01:   an = 4'b1011;
      2'b00:   an = 4'b0111;
      default: an = 4'b1111;
    endcase
  end

  // bcd to 7 segment decoder
  bcd27s bcd27s_0 (
      .bcd(input_bcd[counter]),
      .seg(seg[6:0])
  );
  assign seg[7] = input_dots[counter];
endmodule