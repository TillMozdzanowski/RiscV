`timescale 1ns/1ns

module cpu_tb_simple;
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
        $display("PASS %s instruction=%h | PC=%h -> %h expected=%h",
                 instruction_name.name(), instruction, old_pc, dut.datapath.pc, expected.pc);
        
        case (opcode)
            //reg reg and branch instruction print both rs1 and rs2
            7'b0110011, 7'b1100011:
                $display("  rs1=x%0d value=%0d (%h) | rs2=x%0d value=%0d (%h)",
                         rs1, $signed(source1), source1, rs2, $signed(source2), source2);
            //isntrcutions that only use rs1
            7'b0010011, 7'b0000011, 7'b1100111, 7'b0100011:
                $display("  rs1=x%0d value=%0d (%h)", rs1, $signed(source1), source1);
        endcase
        //instrcutions that use the immediate
        if (opcode != 7'b0110011)
            $display("  immediate=%0d (%h)", $signed(immediate), immediate);
        //instructions that write to rd
        if (expected.writes_rd)
            $display("  rd=x%0d result=%0d (%h) expected=%0d (%h)", rd,
                     $signed(dut.datapath.rf_block.REG_FILE.regs[rd]),
                     dut.datapath.rf_block.REG_FILE.regs[rd], $signed(expected.result), expected.result);
        //loads, print address and the data given by the memory
        if (opcode == 7'b0000011)
            $display("  load address=%h expected=%h memory_data=%h",
                     request_address, expected.mem_address, memory_data);
        //store instructions print hte calculated address and stored value
        if (opcode == 7'b0100011)
            $display("  rs2=x%0d value=%0d (%h) | store address=%h expected=%h data=%h expected_active_bytes=%h mask=%b expected=%b",
                     rs2, $signed(source2), source2, request_address, expected.mem_address,
                     request_data, expected.store_data, request_mask, expected.mask);
    endtask

    //now the task can run. in this case still manually defined, but task is made for automated testing
    initial begin
        #1;
        rst_n = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;

        dut.datapath.rf_block.REG_FILE.regs[0] = 0;
        for (int i = 1; i < 32; i++)
            dut.datapath.rf_block.REG_FILE.regs[i] = i;

        // register register intructions (x1 x2 operands -> x3,x4,x5... result register)
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b000, 5'd3, 7'b0110011});
        execute_instruction({7'b0100000, 5'd2, 5'd1, 3'b000, 5'd4, 7'b0110011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b001, 5'd5, 7'b0110011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b010, 5'd6, 7'b0110011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b011, 5'd7, 7'b0110011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b100, 5'd8, 7'b0110011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b101, 5'd9, 7'b0110011});
        execute_instruction({7'b0100000, 5'd2, 5'd1, 3'b101, 5'd10, 7'b0110011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b110, 5'd11, 7'b0110011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b111, 5'd12, 7'b0110011});

        // regsiter immediate instructions (x2 and random immediate, x3,x4,x5 result registers)
        execute_instruction({12'($urandom), 5'd2, 3'b000, 5'd3, 7'b0010011});
        execute_instruction({12'($urandom), 5'd2, 3'b010, 5'd4, 7'b0010011});
        execute_instruction({12'($urandom), 5'd2, 3'b011, 5'd5, 7'b0010011});
        execute_instruction({12'($urandom), 5'd2, 3'b100, 5'd6, 7'b0010011});
        execute_instruction({12'($urandom), 5'd2, 3'b110, 5'd7, 7'b0010011});
        execute_instruction({12'($urandom), 5'd2, 3'b111, 5'd8, 7'b0010011});
        execute_instruction({7'b0000000, 5'($urandom), 5'd2, 3'b001, 5'd9, 7'b0010011});
        execute_instruction({7'b0000000, 5'($urandom), 5'd2, 3'b101, 5'd10, 7'b0010011});
        execute_instruction({7'b0100000, 5'($urandom), 5'd2, 3'b101, 5'd11, 7'b0010011});

        //LUI
        execute_instruction({20'h12345, 5'd3, 7'b0110111});
        //AUIPC
        execute_instruction({20'h00001, 5'd4, 7'b0010111});

        //Branches rs1=x1, rs2=x2, offset +8
        execute_instruction({1'b0, 6'b000000, 5'd2, 5'd1, 3'b000, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd2, 5'd1, 3'b001, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd2, 5'd1, 3'b100, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd2, 5'd1, 3'b101, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd2, 5'd1, 3'b110, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd2, 5'd1, 3'b111, 4'b0100, 1'b0, 7'b1100011});

        //Branches rs1=x2, rs2=x1, offset +8
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd2, 3'b000, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd2, 3'b001, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd2, 3'b100, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd2, 3'b101, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd2, 3'b110, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd2, 3'b111, 4'b0100, 1'b0, 7'b1100011});

        // Equal operands (x1,x1): BEQ taken, BNE not taken, offset +8
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd1, 3'b000, 4'b0100, 1'b0, 7'b1100011});
        execute_instruction({1'b0, 6'b000000, 5'd1, 5'd1, 3'b001, 4'b0100, 1'b0, 7'b1100011});

        //JAL
        execute_instruction({1'b0, 10'b0000000100, 1'b0, 8'b00000000, 5'd3, 7'b1101111});

        //JARL (x2, Imm = 8)
        execute_instruction({12'd8, 5'd2, 3'b000, 5'd4, 7'b1100111});

        //load instructions x1 + imm, with imm = 7 to x2
        execute_instruction({12'd7, 5'd1, 3'b000, 5'd3, 7'b0000011}, 32'd8);
        execute_instruction({12'd7, 5'd1, 3'b001, 5'd3, 7'b0000011}, 32'd8);
        execute_instruction({12'd7, 5'd1, 3'b010, 5'd3, 7'b0000011}, 32'd8);
        execute_instruction({12'd7, 5'd1, 3'b100, 5'd3, 7'b0000011}, 32'd8);
        execute_instruction({12'd7, 5'd1, 3'b101, 5'd3, 7'b0000011}, 32'd8);

        //store x1 + imm with imm = 7 (aligned address)
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b000, 5'd7, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b001, 5'd7, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b010, 5'd7, 7'b0100011});
        
        //store x1 + imm with imm = 8 (not aligend address)
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b000, 5'd8, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b001, 5'd8, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b010, 5'd8, 7'b0100011});

        $stop;
    end

endmodule




