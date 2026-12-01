`timescale 1ns/1ns

import cpu_pkg::*;

module ALU_tb;
    parameter BW = 4;

    logic [BW-1:0] in_a, in_b;
    alu_op opcode;
    logic [BW-1:0] out;
    logic [2:0] flags;

    ALU #(.BW(BW)) dut (
        .in_a(in_a), .in_b(in_b), .opcode(opcode),
        .out(out), .flags(flags)
    );

    task automatic check_case(
        input alu_op operation,
        input logic [BW-1:0] a, b, expected_out,
        input logic [2:0] expected_flags
    );
        opcode = operation;
        in_a = a;
        in_b = b;
        #10;
        $display(
            "%s | A=%b (signed %0d, unsigned %0d) B=%b (signed %0d, unsigned %0d) | OUT=%0d EXPECTED=%0d | FLAGS=%b EXPECTED_FLAGS=%b",
            operation.name(), a, $signed(a), $unsigned(a), b, $signed(b), $unsigned(b),
            $signed(out), $signed(expected_out), flags, expected_flags
        );
        if (out !== expected_out || flags !== expected_flags) begin
            $error("%s: result or flags mismatch", operation.name());
        end
    endtask

    initial begin
        // Flags are {overflow, negative, zero}; examples use BW=4.
        // Addition: ordinary result and signed overflow (7 + 1).
        check_case(ADD,    4'd2, 4'd3, 4'd5, 3'b000);
        check_case(ADD,    4'd7, 4'd1, 4'h8, 3'b110);
        // Subtraction: ordinary negative result and signed overflow (-8 - 1).
        check_case(SUB,    4'd2, 4'd3, 4'hf, 3'b010);
        check_case(SUB,    4'h8, 4'd1, 4'h7, 3'b100);

        // Both shift amounts select 2: upper bits of in_b are ignored.
        check_case(SLL,    4'd3, 4'b0010, 4'hc, 3'b010);
        check_case(SLL,    4'd3, 4'b1010, 4'hc, 3'b010);

        // Signed comparisons: less, greater, equal, and mixed signs.
        check_case(SLT,    4'd2, 4'd3, 4'd1, 3'b000);
        check_case(SLT,    4'd3, 4'd2, 4'd0, 3'b001);
        check_case(SLT,    4'd2, 4'd2, 4'd0, 3'b001);
        check_case(SLT,    4'hf, 4'd1, 4'd1, 3'b000);
        check_case(SLT,    4'd1, 4'hf, 4'd0, 3'b001);
        check_case(SLT,    4'h8, 4'hf, 4'd1, 3'b000);
        check_case(SLT,    4'hf, 4'h8, 4'd0, 3'b001);
        check_case(SLT,    4'hf, 4'hf, 4'd0, 3'b001);

        // Same bit patterns interpreted unsigned: F=15 and 8=8.
        check_case(SLTU,   4'd2, 4'd3, 4'd1, 3'b000);
        check_case(SLTU,   4'd3, 4'd2, 4'd0, 3'b001);
        check_case(SLTU,   4'd2, 4'd2, 4'd0, 3'b001);
        check_case(SLTU,   4'hf, 4'd1, 4'd0, 3'b001);
        check_case(SLTU,   4'd1, 4'hf, 4'd1, 3'b000);
        check_case(SLTU,   4'h8, 4'hf, 4'd1, 3'b000);
        check_case(SLTU,   4'hf, 4'h8, 4'd0, 3'b001);
        check_case(SLTU,   4'hf, 4'hf, 4'd0, 3'b001);

        check_case(XOR,    4'hc, 4'ha, 4'h6, 3'b000);
        check_case(SRL,    4'h8, 4'd1, 4'h4, 3'b000);
        // Arithmetic right shift: negative and positive operands.
        check_case(SRA,    4'h8, 4'd1, 4'hc, 3'b010);
        check_case(SRA,    4'd6, 4'd1, 4'd3, 3'b000);
        check_case(OR,     4'ha, 4'h5, 4'hf, 3'b010);
        check_case(AND,    4'ha, 4'h5, 4'h0, 3'b001);
        check_case(PASS_B, 4'd7, 4'h8, 4'h8, 3'b010);

        $stop;
    end
endmodule
