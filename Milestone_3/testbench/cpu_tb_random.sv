`timescale 1ns/1ns

module cpu_tb_random;
    import cpu_pkg::*;
    logic clk = 0;
    always #5 clk = ~clk;

    logic rst_n = 1;
    logic mem_ready = 0;
    logic [31:0] data_in = 0;
    logic [31:0] address, data_out;
    logic [3:0] write_en;
    logic read_en;
    wire [31:0] register_values [0:31];

    for (genvar i = 0; i < 32; i++) begin : register_connections
        assign register_values[i] = dut.datapath.rf_block.REG_FILE.regs[i];
    end

    top_module dut (
        .clk(clk),
        .rst_n(rst_n),
        .mem_ready(mem_ready),
        .data_in(data_in),
        .address(address),
        .data_out(data_out),
        .write_en(write_en),
        .read_en(read_en)
    );

    logic [31:0] reference_regs [0:31];
    logic [31:0] reference_pc = 0;
    logic [31:0] current_instruction = 0;
    int tests = 0, test_count = 10000, seed = 2234;
    int instruction_hits [0:63] = '{default:0};
    int branch_hits [0:7][0:1] = '{default:'{default:0}};
    int memory_lane_hits [0:1][0:7][0:3] = '{default:'{default:'{default:0}}};
    int fetch_delay_hits [0:5] = '{default:0};
    int data_delay_hits [0:5] = '{default:0};
    int shift_hits [0:31] = '{default:0};
    int zero_destination_hits = 0, overlap_hits = 0;

    typedef struct packed {
        logic [31:0] result;
        logic [31:0] pc;
        logic writes_rd;
        logic [31:0] mem_address;
        logic [31:0] store_data;
        logic [3:0] mask;
    } expected_t;

    function automatic expected_t calc_expected(
        input logic [31:0] instruction,
        input logic [31:0] memory_data = 0
    );
        logic [6:0] opcode, funct7;
        logic [2:0] funct3;
        logic [4:0] rs1, rs2;
        logic [31:0] a, b, immediate, result;
        logic [31:0] current_pc;
        logic taken;
        logic [31:0] selected_data;
        expected_t expected;

        opcode = instruction[6:0];
        funct3 = instruction[14:12];
        funct7 = instruction[31:25];
        rs1 = instruction[19:15];
        rs2 = instruction[24:20];

        //Default values (based on reg reg ALU instructions)
        a = (rs1 == 0) ? 32'b0 : reference_regs[rs1];
        b = (rs2 == 0) ? 32'b0 : reference_regs[rs2];
        immediate = '0;
        result = '0;
        current_pc = reference_pc;
        expected = '0;
        expected.pc = current_pc + 32'd4;
        expected.writes_rd = 1;
        taken = 0;

        //Calculation of immediate based on the instruction
        case (opcode)
            7'b0010011, 7'b0000011, 7'b1100111:
                immediate = {{20{instruction[31]}}, instruction[31:20]};
            7'b0100011:
                immediate = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]};
            7'b1100011:
                immediate = {{19{instruction[31]}}, instruction[31], instruction[7],
                             instruction[30:25], instruction[11:8], 1'b0};
            7'b0110111, 7'b0010111:
                immediate = {instruction[31:12], 12'b0};
            7'b1101111:
                immediate = {{11{instruction[31]}}, instruction[31], instruction[19:12],
                             instruction[20], instruction[30:21], 1'b0};
            default: immediate = '0;
        endcase
        // calculation of result for ALU instructions (reg reg or reg imm)
        case (opcode)
            7'b0110011, 7'b0010011: begin
                if (opcode == 7'b0010011)
                    b = immediate;
                case (funct3)
                    3'b000: result = (opcode == 7'b0110011 && funct7 == 7'b0100000)
                                     ? a - b : a + b;
                    3'b001: result = a << b[4:0];
                    3'b010: result = ($signed(a) < $signed(b));
                    3'b011: result = (a < b);
                    3'b100: result = a ^ b;
                    3'b101: begin
                        if (funct7 == 7'b0100000)
                            result = $signed(a) >>> b[4:0];
                        else
                            result = a >> b[4:0];
                    end
                    3'b110: result = a | b;
                    3'b111: result = a & b;
                endcase
            end
            //LUI
            7'b0110111: result = immediate;
            //AUIPC
            7'b0010111: result = current_pc + immediate;
            //Load instructions: calc of expected address and expected loaded word
            7'b0000011: begin
                expected.mem_address = a + immediate;
                selected_data = memory_data >> (8 * expected.mem_address[1:0]);
                if (funct3 == 3'b001 || funct3 == 3'b101)
                    selected_data = memory_data >> (16 * expected.mem_address[1]);
                case (funct3)
                    3'b000: result = {{24{selected_data[7]}}, selected_data[7:0]};
                    3'b001: result = {{16{selected_data[15]}}, selected_data[15:0]};
                    3'b010: result = memory_data;
                    3'b100: result = {24'b0, selected_data[7:0]};
                    3'b101: result = {16'b0, selected_data[15:0]};
                    default: $fatal(1, "Unsupported load: %h", instruction);
                endcase
            end
            //store instruction: calc of expected write_en, address and data at data_out
            7'b0100011: begin
                expected.writes_rd = 0;
                expected.mem_address = a + immediate;
                case (funct3)
                    3'b000: begin
                        expected.mask = 4'b0001 << expected.mem_address[1:0];
                        expected.store_data = {24'b0, b[7:0]} << (8 * expected.mem_address[1:0]);
                    end
                    3'b001: begin
                        expected.mask = expected.mem_address[1] ? 4'b1100 : 4'b0011;
                        expected.store_data = {16'b0, b[15:0]} << (16 * expected.mem_address[1]);
                    end
                    3'b010: begin
                        expected.mask = 4'b1111;
                        expected.store_data = b;
                    end
                    default: $fatal(1, "Unsupported store: %h", instruction);
                endcase
            end
            //branch isntrucion: no data written to reg. PC calc if branch taken
            7'b1100011: begin
                expected.writes_rd = 0;
                case (funct3)
                    3'b000: taken = (a == b);
                    3'b001: taken = (a != b);
                    3'b100: taken = ($signed(a) < $signed(b));
                    3'b101: taken = ($signed(a) >= $signed(b));
                    3'b110: taken = (a < b);
                    3'b111: taken = (a >= b);
                    default: $fatal(1, "Unsupported branch: %h", instruction);
                endcase
                if (taken)
                    expected.pc = current_pc + immediate;
            end
            //JAL
            7'b1101111: begin
                result = current_pc + 32'd4;
                expected.pc = current_pc + immediate;
            end
            //JALR
            7'b1100111: begin
                result = current_pc + 32'd4;
                expected.pc = (a + immediate) & 32'hfffffffc;
            end
            default: $fatal(1, "Unsupported instruction for register-result check: %h", instruction);
        endcase

        expected.result = (instruction[11:7] == 0) ? 32'b0 : result;
        return expected;
    endfunction


    task automatic check_registers;
        for (int i = 0; i < 32; i++)
            if (dut.datapath.rf_block.REG_FILE.regs[i] !== reference_regs[i])
                $fatal(1, "Test %0d instruction=%h x%0d=%h expected=%h",
                       tests, current_instruction, i,
                       dut.datapath.rf_block.REG_FILE.regs[i], reference_regs[i]);
    endtask

    task automatic execute_instruction(
        input logic [31:0] instruction,
        input logic [31:0] memory_data = 0
    );
        expected_t expected;
        logic [6:0] opcode;
        logic [4:0] rd;
        int fetch_delay, data_delay;
        opcode = instruction[6:0];
        rd = instruction[11:7];
        current_instruction = instruction;
        tests++;
        expected = calc_expected(instruction, memory_data);
        if (instruction[14:12] inside {3'b001, 3'b101}) begin
            if (opcode == 7'b0110011)
                shift_hits[reference_regs[instruction[24:20]][4:0]]++;
            if (opcode == 7'b0010011)
                shift_hits[instruction[24:20]]++;
        end
        fetch_delay = $urandom_range(0, 5);
        data_delay = $urandom_range(0, 5);
        fetch_delay_hits[fetch_delay]++;

        @(negedge clk);
        mem_ready = 0;
        for (int wait_cycle = 0; wait_cycle <= fetch_delay; wait_cycle++) begin
            data_in = $urandom;
            if (address !== reference_pc || read_en !== 1'b1 || write_en !== 0)
                $fatal(1, "Test %0d: wrong fetch request,", tests);
            if (dut.datapath.pc !== reference_pc)
                $fatal(1, "Test %0d: PC changed during fetch wait", tests);
            check_registers();
            if (wait_cycle < fetch_delay) @(negedge clk);
        end
        data_in = instruction;
        mem_ready = 1;
        @(negedge clk);
        mem_ready = 0;
        check_registers();
        if (dut.datapath.pc !== reference_pc)
            $fatal(1, "Test %0d: PC changed before execution", tests);

        case (opcode)
            7'b0000011, 7'b0100011: begin
                data_delay_hits[data_delay]++;
                for (int wait_cycle = 0; wait_cycle <= data_delay; wait_cycle++) begin
                    @(negedge clk);
                    if (address !== expected.mem_address || write_en !== expected.mask ||
                        read_en !== (opcode == 7'b0000011))
                        $fatal(1, "Test %0d instruction=%h: wrong memory request address=%h expected=%h mask=%b expected=%b",
                               tests, instruction, address, expected.mem_address, write_en, expected.mask);
                    if (dut.datapath.pc !== reference_pc)
                        $fatal(1, "Test %0d: CPU advanced before memory ready", tests);
                    check_registers();
                    for (int lane = 0; lane < 4; lane++)
                        if (expected.mask[lane] &&
                            data_out[8*lane +: 8] !== expected.store_data[8*lane +: 8])
                            $fatal(1, "Test %0d: wrong store byte lane %0d", tests, lane);
                    data_in = $urandom;
                end
                memory_lane_hits[opcode == 7'b0100011][instruction[14:12]][expected.mem_address[1:0]]++;
                data_in = memory_data;
                mem_ready = 1;
                @(negedge clk);
                mem_ready = 0;
            end
            default: begin
                repeat (3) @(posedge clk);
                @(negedge clk);
            end
        endcase

        if (opcode == 7'b1100011)
            branch_hits[instruction[14:12]][expected.pc != reference_pc + 32'd4]++;
        if (expected.writes_rd) begin
            if (rd == 0) zero_destination_hits++;
            if (rd == instruction[19:15] &&
                opcode inside {7'b0110011, 7'b0010011, 7'b0000011, 7'b1100111})
                overlap_hits++;
            reference_regs[rd] = expected.result;
        end
        reference_pc = expected.pc;
        check_registers();
        if (dut.datapath.pc !== reference_pc || address !== reference_pc ||
            read_en !== 1'b1 || write_en !== 0)
            $fatal(1, "Test %0d instruction=%h PC=%h expected=%h",
                   tests, instruction, dut.datapath.pc, reference_pc);
        if (tests % 1000 == 0) $display("Checked %0d randomized instructions", tests);
    endtask

    class random_instruction;
        rand inst_type kind;
        rand bit [4:0] rd, rs1, rs2;
        rand bit signed [31:0] immediate;
        rand bit [31:0] memory_data;
        rand bit equal_sources;

        constraint valid_instruction {
            kind inside {[INST_ADD:INST_JALR]};
            solve kind before rd, rs1, rs2, immediate, equal_sources;
            if (kind inside {[INST_ADD:INST_AND]})
                immediate == 0;
            else if (kind inside {INST_SLLI, INST_SRLI, INST_SRAI})
                immediate inside {[0:31]};
            else if (kind inside {INST_LUI, INST_AUIPC})
                immediate[11:0] == 0;
            else if (kind inside {[INST_BEQ:INST_BGEU]}) {
                immediate inside {[-4096:4095]};
                immediate[1:0] == 0;
                immediate != 4;
                if (equal_sources) rs2 == rs1;
            }
            else if (kind == INST_JAL) {
                immediate inside {[-1048576:1048575]};
                immediate[1:0] == 0;
            }
            else
                immediate inside {[-2048:2047]};
        }

        function bit [31:0] encode();
            case (kind)
                INST_ADD: return {7'd0, rs2, rs1, 3'd0, rd, 7'b0110011};
                INST_SUB: return {7'd32, rs2, rs1, 3'd0, rd, 7'b0110011};
                INST_SLT: return {7'd0, rs2, rs1, 3'd2, rd, 7'b0110011};
                INST_SLTU: return {7'd0, rs2, rs1, 3'd3, rd, 7'b0110011};
                INST_XOR: return {7'd0, rs2, rs1, 3'd4, rd, 7'b0110011};
                INST_SLL: return {7'd0, rs2, rs1, 3'd1, rd, 7'b0110011};
                INST_SRL: return {7'd0, rs2, rs1, 3'd5, rd, 7'b0110011};
                INST_SRA: return {7'd32, rs2, rs1, 3'd5, rd, 7'b0110011};
                INST_OR: return {7'd0, rs2, rs1, 3'd6, rd, 7'b0110011};
                INST_AND: return {7'd0, rs2, rs1, 3'd7, rd, 7'b0110011};
                INST_ADDI: return {immediate[11:0], rs1, 3'd0, rd, 7'b0010011};
                INST_SLTI: return {immediate[11:0], rs1, 3'd2, rd, 7'b0010011};
                INST_SLTIU: return {immediate[11:0], rs1, 3'd3, rd, 7'b0010011};
                INST_XORI: return {immediate[11:0], rs1, 3'd4, rd, 7'b0010011};
                INST_ORI: return {immediate[11:0], rs1, 3'd6, rd, 7'b0010011};
                INST_ANDI: return {immediate[11:0], rs1, 3'd7, rd, 7'b0010011};
                INST_SLLI: return {7'd0, immediate[4:0], rs1, 3'd1, rd, 7'b0010011};
                INST_SRLI: return {7'd0, immediate[4:0], rs1, 3'd5, rd, 7'b0010011};
                INST_SRAI: return {7'd32, immediate[4:0], rs1, 3'd5, rd, 7'b0010011};
                INST_LB: return {immediate[11:0], rs1, 3'd0, rd, 7'b0000011};
                INST_LH: return {immediate[11:0], rs1, 3'd1, rd, 7'b0000011};
                INST_LW: return {immediate[11:0], rs1, 3'd2, rd, 7'b0000011};
                INST_LBU: return {immediate[11:0], rs1, 3'd4, rd, 7'b0000011};
                INST_LHU: return {immediate[11:0], rs1, 3'd5, rd, 7'b0000011};
                INST_SB: return {immediate[11:5], rs2, rs1, 3'd0, immediate[4:0], 7'b0100011};
                INST_SH: return {immediate[11:5], rs2, rs1, 3'd1, immediate[4:0], 7'b0100011};
                INST_SW: return {immediate[11:5], rs2, rs1, 3'd2, immediate[4:0], 7'b0100011};
                INST_BEQ: return {immediate[12], immediate[10:5], rs2, rs1, 3'd0, immediate[4:1], immediate[11], 7'b1100011};
                INST_BNE: return {immediate[12], immediate[10:5], rs2, rs1, 3'd1, immediate[4:1], immediate[11], 7'b1100011};
                INST_BLT: return {immediate[12], immediate[10:5], rs2, rs1, 3'd4, immediate[4:1], immediate[11], 7'b1100011};
                INST_BGE: return {immediate[12], immediate[10:5], rs2, rs1, 3'd5, immediate[4:1], immediate[11], 7'b1100011};
                INST_BLTU: return {immediate[12], immediate[10:5], rs2, rs1, 3'd6, immediate[4:1], immediate[11], 7'b1100011};
                INST_BGEU: return {immediate[12], immediate[10:5], rs2, rs1, 3'd7, immediate[4:1], immediate[11], 7'b1100011};
                INST_LUI: return {immediate[31:12], rd, 7'b0110111};
                INST_AUIPC: return {immediate[31:12], rd, 7'b0010111};
                INST_JAL: return {immediate[20], immediate[10:1], immediate[11], immediate[19:12], rd, 7'b1101111};
                INST_JALR: return {immediate[11:0], rs1, 3'b000, rd, 7'b1100111};
                default: return '0;
            endcase
        endfunction
    endclass

    initial begin
        random_instruction item;
        item = new();

        #1;
        rst_n = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        reference_pc = 0;

        reference_regs[0] = 0;
        dut.datapath.rf_block.REG_FILE.regs[0] = 0;
        for (int i = 1; i < 32; i++) begin
            reference_regs[i] = $urandom;
            dut.datapath.rf_block.REG_FILE.regs[i] = reference_regs[i];
        end

        repeat (10000) begin
            if (!item.randomize())
                $fatal(1, "Instruction randomization failed");
            execute_instruction(item.encode(), item.memory_data);
        end

        $display("PASS: all 10000 randomized instructions passed");
        $stop;
    end
endmodule

