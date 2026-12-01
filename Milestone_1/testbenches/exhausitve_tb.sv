`timescale 1ns/1ns

import cpu_pkg::*;

module exhaustive_tb;
    parameter BW = 4;

    logic [BW-1:0] in_a, in_b;
    alu_op opcode;
    logic [BW-1:0] out;
    logic [2:0] flags;
    int tests = 0;
    int errors = 0;

    ALU #(.BW(BW)) dut (
        .in_a(in_a), .in_b(in_b), .opcode(opcode),
        .out(out), .flags(flags)
    );

    typedef struct packed {
    logic [BW-1:0] result;
    logic [2:0] flags;
    } alu_expected_t;

    function automatic alu_expected_t calc_expected(
        input logic [BW-1:0] a, b,
        input alu_op operation
    );
        alu_expected_t expected;
        logic signed [BW:0] full_result;
        logic signed [BW:0] max_value, min_value;

        expected = '0;
        full_result = '0;

        max_value = (2**(BW-1)) - 1;
        min_value = -(2**(BW-1));

        case (operation)
            ADD: begin
                full_result = $signed(a) + $signed(b);
                expected.result = full_result[BW-1:0];
            end
            SUB: begin
                full_result = $signed(a) - $signed(b);
                expected.result = full_result[BW-1:0];
            end
            SLL:  expected.result = a << b[$clog2(BW)-1:0];
            SLT:  expected.result = ($signed(a) < $signed(b));
            SLTU: expected.result = (a < b);
            XOR:  expected.result = a ^ b;
            SRL:  expected.result = a >> b[$clog2(BW)-1:0];
            SRA:  expected.result = $signed(a) >>> b[$clog2(BW)-1:0];
            OR:   expected.result = a | b;
            AND:  expected.result = a & b;
            PASS_B: expected.result = b;
            default: expected.result = '0;
        endcase

        expected.flags[0] = (expected.result == '0);
        expected.flags[1] = expected.result[BW-1];

        expected.flags[2] = 0;
        if (operation == ADD || operation == SUB) begin
            if (full_result > max_value || full_result < min_value)
                expected.flags[2] = 1;
        end

        return expected;
    endfunction
    
    
    task automatic test_case(
        input alu_op operation,
        input logic [BW-1:0] a, b
    );
        alu_expected_t expected;
        expected = calc_expected(a, b, operation);
        opcode = operation;
        in_a = a;
        in_b = b;
        #10;
        tests++;

        $display(
        "Test %0d | %s | A=%0d B=%0d | OUT=%0d EXPECTED=%0d | FLAGS=%b EXPECTED_FLAGS=%b",
        tests,
        operation.name(),
        $signed(a),
        $signed(b),
        $signed(out),
        $signed(expected.result),
        flags,
        expected.flags
);

        if (out !== expected.result || flags !== expected.flags) begin
            errors++;
            $error(
                "%s: A=%h (signed %0d), B=%h (signed %0d) | OUT=%h EXPECTED=%h | FLAGS=%b EXPECTED=%b",
                operation.name(),
                a, $signed(a),
                b, $signed(b),
                out, expected.result,
                flags, expected.flags
            );
        end
    endtask

    initial begin
    alu_op op;

    op = op.first();

    repeat (11) begin
        for (int a = 0; a < 2**BW; a++) begin
            for (int b = 0; b < 2**BW; b++) begin
                test_case(op, BW'(a), BW'(b));
            end
        end

        op = op.next();
    end

    if (errors != 0)
        $fatal(1, "%0d of %0d ALU tests failed", errors, tests);

    $display("PASS: all %0d ALU tests passed", tests);
    $stop;
end


endmodule
