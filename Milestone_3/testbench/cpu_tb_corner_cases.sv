`timescale 1ns/1ns

module cpu_tb_corner_cases;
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

    task automatic execute_instruction(
        input logic [31:0] instruction,
        input logic [31:0] memory_data = 0
    );
        logic [4:0] rd;
        expected_t expected;
        logic [6:0] opcode;
        logic [31:0] old_pc, old_rd;
        logic [4:0] rs1, rs2;
        logic [31:0] source1, source2, immediate;
        logic [31:0] request_address, request_data;
        logic [3:0] request_mask;
        inst_type instruction_name;
        //calc of all necessary values like addresses immediate etc.
        rd = instruction[11:7];
        rs1 = instruction[19:15];
        rs2 = instruction[24:20];
        opcode = instruction[6:0];
        @(negedge clk);
        source1 = (rs1 == 0) ? 32'b0 : dut.datapath.rf_block.REG_FILE.regs[rs1];
        source2 = (rs2 == 0) ? 32'b0 : dut.datapath.rf_block.REG_FILE.regs[rs2];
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
            default: immediate = 0;
        endcase
        if (opcode == 7'b0010011 && instruction[14:12] inside {3'b001, 3'b101})
            immediate = {27'b0, instruction[24:20]};
        // calculation of expected values
        expected = calc_expected(instruction, memory_data);
        // calc of relevant register values
        old_pc = dut.datapath.pc;
        old_rd = dut.datapath.rf_block.REG_FILE.regs[rd];
        //feeding instruction the leave fetch and move to exec1
        data_in = instruction;
        mem_ready = 1;
        @(negedge clk);
        //entering exec1
        mem_ready = 0;
        instruction_name = inst_type'(dut.inst_type); //for later printing of instruction
        //different handling of load and store instructions due to exec1 and exec2
        case (opcode)
            7'b0000011, 7'b0100011: begin
                repeat (2) begin
                    @(negedge clk);
                    if (address !== expected.mem_address || write_en !== expected.mask ||
                        read_en !== (opcode == 7'b0000011))
                        $fatal(1, "Wrong memory request in EXEC_2: address=%h mask=%b read=%b", address, write_en, read_en);
                    if (dut.datapath.pc !== old_pc)
                        $fatal(1, "CPU advanced before memory was ready");
                    //only for loads as writes_rd = 0 for store
                    if (expected.writes_rd && dut.datapath.rf_block.REG_FILE.regs[rd] !== old_rd)
                        $fatal(1, "Load changed x%0d before memory was ready", rd);
                    //checking of mask for stores
                    for (int lane = 0; lane < 4; lane++)
                        if (expected.mask[lane] && data_out[8*lane +: 8] !== expected.store_data[8*lane +: 8])
                            $fatal(1, "Wrong store data in byte lane %0d", lane);
                end
                //saving these values for later display when instruction is finished
                request_address = address;
                request_data = data_out;
                request_mask = write_en;
                data_in = memory_data;
                //mem_ready asserted to finsih instruction and move back to fetch
                mem_ready = 1;
                @(negedge clk);
                //cpu back in fetch state
                mem_ready = 0;
            end
            //other values just need a few clocks to calc and settle and are back in fetch
            default: begin
                repeat (3) @(posedge clk);
                @(negedge clk);
            end
        endcase
        //testing all expected values depending on the instruction 
        //if the instruction wrote to a register checking if it carries the riht value
        if (expected.writes_rd) begin
            if (dut.datapath.rf_block.REG_FILE.regs[rd] !== expected.result)
                $fatal(1, "x%0d=%h expected=%h",
                       rd, dut.datapath.rf_block.REG_FILE.regs[rd], expected.result);
        end
        //checking wether the pc was updated (either +4 or jump)
        if (dut.datapath.pc !== expected.pc)
            $fatal(1, "PC=%h expected=%h", dut.datapath.pc, expected.pc);

        //if all passed, print all relevant values to check in console again
    endtask

    //now the task can run. in this case still manually defined, but task is made for automated testing
    initial begin
        #1; rst_n = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (int i = 0; i < 32; i++) dut.datapath.rf_block.REG_FILE.regs[i] = 0;

        $display("--- Arithmetic boundaries ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h00000000;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000000;
        execute_instruction(32'h002081b3);
        execute_instruction(32'h402081b3);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'hffffffff;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000001;
        execute_instruction(32'h002081b3);
        execute_instruction(32'h402081b3);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h7fffffff;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000001;
        execute_instruction(32'h002081b3);
        execute_instruction(32'h402081b3);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h80000000;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'hffffffff;
        execute_instruction(32'h002081b3);
        execute_instruction(32'h402081b3);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h80000000;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000001;
        execute_instruction(32'h002081b3);
        execute_instruction(32'h402081b3);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h7fffffff;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'hffffffff;
        execute_instruction(32'h002081b3);
        execute_instruction(32'h402081b3);

        $display("--- Signed and unsigned comparisons ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'hffffffff;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000001;
        execute_instruction(32'h0020a1b3);
        execute_instruction(32'h0020b1b3);
        execute_instruction(32'hfff0a193);
        execute_instruction(32'hfff0b193);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h80000000;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h7fffffff;
        execute_instruction(32'h0020a1b3);
        execute_instruction(32'h0020b1b3);
        execute_instruction(32'hfff0a193);
        execute_instruction(32'hfff0b193);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h00000005;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000005;
        execute_instruction(32'h0020a1b3);
        execute_instruction(32'h0020b1b3);
        execute_instruction(32'hfff0a193);
        execute_instruction(32'hfff0b193);

        $display("--- Logical patterns ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'haaaaaaaa;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h55555555;
        execute_instruction(32'h0020c1b3);
        execute_instruction(32'h0020e1b3);
        execute_instruction(32'h0020f1b3);
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'haaaaaaaa;
        execute_instruction(32'h0020c1b3);
        execute_instruction(32'h0020e1b3);
        execute_instruction(32'h0020f1b3);

        $display("--- Immediate boundaries ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h7fffffff;
        execute_instruction(32'h00008193);
        execute_instruction(32'h7ff08193);
        execute_instruction(32'h80008193);
        execute_instruction(32'hfff08193);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'haaaaaaaa;
        execute_instruction(32'h0000c193);
        execute_instruction(32'hfff0c193);
        execute_instruction(32'h0000e193);
        execute_instruction(32'hfff0e193);
        execute_instruction(32'h0000f193);
        execute_instruction(32'hfff0f193);

        $display("--- Shift boundaries ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h80000001;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000000;
        execute_instruction(32'h002091b3);
        execute_instruction(32'h0020d1b3);
        execute_instruction(32'h4020d1b3);
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000001;
        execute_instruction(32'h002091b3);
        execute_instruction(32'h0020d1b3);
        execute_instruction(32'h4020d1b3);
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h0000001f;
        execute_instruction(32'h002091b3);
        execute_instruction(32'h0020d1b3);
        execute_instruction(32'h4020d1b3);
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000020;
        execute_instruction(32'h002091b3);
        execute_instruction(32'h0020d1b3);
        execute_instruction(32'h4020d1b3);
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h0000003f;
        execute_instruction(32'h002091b3);
        execute_instruction(32'h0020d1b3);
        execute_instruction(32'h4020d1b3);
        execute_instruction(32'h00009193);
        execute_instruction(32'h0000d193);
        execute_instruction(32'h4000d193);
        execute_instruction(32'h00109193);
        execute_instruction(32'h0010d193);
        execute_instruction(32'h4010d193);
        execute_instruction(32'h01f09193);
        execute_instruction(32'h01f0d193);
        execute_instruction(32'h41f0d193);

        $display("--- x0 and register overlap ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h00000005;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000003;
        execute_instruction(32'h00208033);
        execute_instruction(32'h00708013);
        execute_instruction(32'h002001b3);
        execute_instruction(32'h002080b3);
        execute_instruction(32'h40208133);
        execute_instruction(32'hfff08093);

        $display("--- Upper immediates ---");
        execute_instruction(32'h000001b7);
        execute_instruction(32'h00000217);
        execute_instruction(32'h800001b7);
        execute_instruction(32'h80000217);
        execute_instruction(32'hfffff1b7);
        execute_instruction(32'hfffff217);

        $display("--- Branch outcomes, signed differences and backward offsets ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'hffffffff;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000001;
        execute_instruction(32'h00208463);
        execute_instruction(32'hfe110ce3);
        execute_instruction(32'h00209463);
        execute_instruction(32'hfe111ce3);
        execute_instruction(32'h0020c463);
        execute_instruction(32'hfe114ce3);
        execute_instruction(32'h0020d463);
        execute_instruction(32'hfe115ce3);
        execute_instruction(32'h0020e463);
        execute_instruction(32'hfe116ce3);
        execute_instruction(32'h0020f463);
        execute_instruction(32'hfe117ce3);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h00000005;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h00000005;
        execute_instruction(32'hfe208ce3);
        execute_instruction(32'hfe209ce3);
        execute_instruction(32'hfe20cce3);
        execute_instruction(32'hfe20dce3);
        execute_instruction(32'hfe20ece3);
        execute_instruction(32'hfe20fce3);

        $display("--- Jumps and link overlap ---");
        execute_instruction(32'h008001ef);
        execute_instruction(32'hff9ff26f);
        execute_instruction(32'h0080006f);
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h00000103;
        execute_instruction(32'h000081e7);
        execute_instruction(32'hffc08267);
        execute_instruction(32'h00808067);
        execute_instruction(32'h000080e7);

        $display("--- Byte loads all lanes and sign extension ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h00000100;
        execute_instruction(32'h00008183, 32'h807fff80);
        execute_instruction(32'h0000c183, 32'h807fff80);
        execute_instruction(32'h00108183, 32'h807fff80);
        execute_instruction(32'h0010c183, 32'h807fff80);
        execute_instruction(32'h00208183, 32'h807fff80);
        execute_instruction(32'h0020c183, 32'h807fff80);
        execute_instruction(32'h00308183, 32'h807fff80);
        execute_instruction(32'h0030c183, 32'h807fff80);

        $display("--- Halfword loads and ignored low address bit ---");
        execute_instruction(32'h00009183, 32'h800180ff);
        execute_instruction(32'h0000d183, 32'h800180ff);
        execute_instruction(32'h00109183, 32'h800180ff);
        execute_instruction(32'h0010d183, 32'h800180ff);
        execute_instruction(32'h00209183, 32'h800180ff);
        execute_instruction(32'h0020d183, 32'h800180ff);
        execute_instruction(32'h00309183, 32'h800180ff);
        execute_instruction(32'h0030d183, 32'h800180ff);

        $display("--- Word loads, x0 and base overlap ---");
        execute_instruction(32'h0000a183, 32'h89abcdef);
        execute_instruction(32'h0010a183, 32'h89abcdef);
        execute_instruction(32'h0020a183, 32'h89abcdef);
        execute_instruction(32'h0030a183, 32'h89abcdef);
        execute_instruction(32'hffc0a183, 32'h12345678);
        execute_instruction(32'h0000a003, 32'hffffffff);
        execute_instruction(32'h0000a083, 32'h12345678);

        $display("--- Store sizes, lanes and ignored address bits ---");
        dut.datapath.rf_block.REG_FILE.regs[1] = 32'h00000100;
        dut.datapath.rf_block.REG_FILE.regs[2] = 32'h89abcdef;
        execute_instruction(32'h00208023);
        execute_instruction(32'h002080a3);
        execute_instruction(32'h00208123);
        execute_instruction(32'h002081a3);
        execute_instruction(32'h00209023);
        execute_instruction(32'h002090a3);
        execute_instruction(32'h00209123);
        execute_instruction(32'h002091a3);
        execute_instruction(32'h0020a023);
        execute_instruction(32'h0020a0a3);
        execute_instruction(32'h0020a123);
        execute_instruction(32'h0020a1a3);
        execute_instruction(32'hfe20ae23);
        execute_instruction(32'h0000a023);

        $display("PASS: 138 directed corner-case instructions");
        $stop;
    end
endmodule


