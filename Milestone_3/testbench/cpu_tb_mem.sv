`timescale 1ns/1ns

module cpu_tb_mem;
    import cpu_pkg::*;
    logic clk = 0;
    always #5 clk = ~clk;

    logic rst_n = 1;
    logic mem_ready;
    logic [31:0] data_in;
    logic [31:0] address, data_out;
    logic [3:0] write_en;
    logic read_en;
    wire [31:0] register_values [0:31];
    logic [31:0] program_image [0:23];
    int tests = 0;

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

    memsys memory (
        .clk(clk),
        .rst_n(rst_n),
        .read_en(read_en),
        .addr(address),
        .data_in(data_out),
        .write_en(write_en),
        .data_out(data_in),
        .mem_ready(mem_ready)
    );

    defparam memory.sram.inst.C_LOAD_INIT_FILE = 0;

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
        a = (rs1 == 0) ? 32'b0 : dut.datapath.rf_block.REG_FILE.regs[rs1];
        b = (rs2 == 0) ? 32'b0 : dut.datapath.rf_block.REG_FILE.regs[rs2];
        immediate = '0;
        result = '0;
        current_pc = dut.datapath.pc;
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

    task automatic execute_instruction();
        logic [31:0] instruction;
        expected_t expected;
        logic [4:0] rd;
        logic [31:0] memory_data, stored_word;
        int cycles;

        @(negedge clk);
        instruction = memory.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[dut.datapath.pc[15:2]];
        rd = instruction[11:7];
        expected = calc_expected(instruction);
        if (instruction[6:0] inside {7'b0000011, 7'b0100011}) begin
            memory_data = memory.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[expected.mem_address[15:2]];
            expected = calc_expected(instruction, memory_data);
            stored_word = memory_data;
            for (int lane = 0; lane < 4; lane++)
                if (expected.mask[lane])
                    stored_word[8*lane +: 8] = expected.store_data[8*lane +: 8];
        end

        cycles = 0;
        do begin
            @(posedge clk);
            cycles++;
            if (cycles > 1000) $fatal(1, "Instruction completion timeout");
        end while (!(rst_n && dut.PC_load === 1'b1));
        #1;

        if (expected.writes_rd && dut.datapath.rf_block.REG_FILE.regs[rd] !== expected.result)
            $fatal(1, "x%0d=%h expected=%h", rd, dut.datapath.rf_block.REG_FILE.regs[rd], expected.result);
        if (dut.datapath.pc !== expected.pc)
            $fatal(1, "PC=%h expected=%h", dut.datapath.pc, expected.pc);
        if (instruction[6:0] == 7'b0100011 &&
            memory.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[expected.mem_address[15:2]] !== stored_word)
            $fatal(1, "Stored word mismatch");
        $display("PASS instruction=%h PC=%h", instruction, dut.datapath.pc);
        tests++;
    endtask
    initial begin
        #1;
        rst_n = 0;
        #1;
        program_image[0] = 32'h10000093; // ADDI x1, x0, 256
        program_image[1] = 32'hf8000113; // ADDI x2, x0, -128
        program_image[2] = 32'h00300193; // ADDI x3, x0, 3
        program_image[3] = 32'h00000213; // ADDI x4, x0, 0
        program_image[4] = 32'h00320233; // ADD x4, x4, x3
        program_image[5] = 32'hfff18193; // ADDI x3, x3, -1
        program_image[6] = 32'hfe019ce3; // BNE x3, x0, -8
        program_image[7] = 32'h0040a023; // SW x4, 0(x1)
        program_image[8] = 32'h0000a283; // LW x5, 0(x1)
        program_image[9] = 32'h002080a3; // SB x2, 1(x1)
        program_image[10] = 32'h00108303; // LB x6, 1(x1)
        program_image[11] = 32'h0010c383; // LBU x7, 1(x1)
        program_image[12] = 32'h00209123; // SH x2, 2(x1)
        program_image[13] = 32'h00209403; // LH x8, 2(x1)
        program_image[14] = 32'h0020d483; // LHU x9, 2(x1)
        program_image[15] = 32'h0000a503; // LW x10, 0(x1)
        program_image[16] = 32'h008005ef; // JAL x11, +8
        program_image[17] = 32'hfff00213; // Skipped
        program_image[18] = 32'h05800613; // ADDI x12, x0, 88
        program_image[19] = 32'h000606e7; // JALR x13, 0(x12)
        program_image[20] = 32'hfff00213; // Skipped
        program_image[21] = 32'hfff00213; // Skipped
        program_image[22] = 32'h00128713; // ADDI x14, x5, 1
        program_image[23] = 32'h0000006f; // End: JAL x0, 0

        for (int i = 0; i < 16384; i++)
            memory.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[i] = 0;
        for (int i = 0; i < 24; i++)
            memory.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[i] = program_image[i];

        repeat (2) @(negedge clk);
        rst_n = 1;
        while (dut.datapath.pc !== 32'd92) begin
            if (tests >= 100) $fatal(1, "Program did not reach its end");
            execute_instruction();
        end

        if (tests != 26 || register_values[0] !== 0 ||
            register_values[3] !== 0 || register_values[4] !== 6 ||
            register_values[5] !== 6 || register_values[6] !== 32'hffffff80 ||
            register_values[7] !== 128 || register_values[8] !== 32'hffffff80 ||
            register_values[9] !== 32'h0000ff80 || register_values[10] !== 32'hff808006 ||
            register_values[11] !== 68 || register_values[13] !== 80 ||
            register_values[14] !== 7)
            $fatal(1, "Unexpected final program results");
        if (memory.sram.inst.native_mem_module.blk_mem_gen_v8_4_13_inst.memory[64] !== 32'hff808006)
            $fatal(1, "Unexpected final data word");

        $display("PASS: CPU + SRAM program, %0d executed instructions", tests);
        $stop;
    end
endmodule
