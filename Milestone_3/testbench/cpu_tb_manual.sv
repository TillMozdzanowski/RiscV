`timescale 1ns/1ps

module cpu_tb_manual;
    import cpu_pkg::*;
    logic clk = 0;
    always #5 clk = ~clk;

    logic rst_n = 1;
    logic mem_ready = 0;
    logic [31:0] data_in = 0;
    logic [31:0] address, data_out;
    logic [3:0] write_en;
    logic read_en;
    logic [31:0] register_values [0:31];

    // Register indices and data entering/leaving the register file.
    logic [4:0] rd, rs1, rs2;
    logic [31:0] rd_in, rs1_value, rs2_value;
    logic [31:0] imm_val;

    //exposing all the important singals of datapath and controller
    assign rd = dut.datapath.rd;
    assign rs1 = dut.datapath.rs1;
    assign rs2 = dut.datapath.rs2;
    assign rd_in = dut.datapath.rf_block.RF_in;
    assign rs1_value = dut.datapath.RF_out1;
    assign rs2_value = dut.datapath.RF_out2;
    assign imm_val = dut.datapath.imm_val;

    
    typedef enum logic [1:0] {
        FETCH = 2'd0,
        EXEC_1 = 2'd1,
        EXEC_2 = 2'd2
    } controller_state_t;
    controller_state_t current_state, next_state;

    inst_type instruction_type;
    alu_op opcode_alu;
    imm_type_t imm_type_sel;
    RF_write_sel register_write_source;
    pc_sel PC_sel;
    alu_inb_sel alu_input_source;
    mem_addr_sel memory_address_source;
    logic RF_read_en, RF_write_en, PC_load, IR_load;
    logic write_sel_en, write_dec_en, read_dec_en;
    logic [2:0] flags;

    assign current_state = controller_state_t'(dut.controller.pstate);
    assign next_state = controller_state_t'(dut.controller.nstate);
    assign instruction_type = inst_type'(dut.inst_type);
    assign opcode_alu = alu_op'(dut.opcode_alu);
    assign imm_type_sel = imm_type_t'(dut.imm_type_sel);
    assign register_write_source = RF_write_sel'(dut.RF_write_sel);
    assign PC_sel = pc_sel'(dut.PC_sel);
    assign alu_input_source = alu_inb_sel'(dut.alu_inb_sel);
    assign memory_address_source = mem_addr_sel'(dut.mem_addr_sel);
    assign RF_read_en = dut.RF_read_en;
    assign RF_write_en = dut.RF_write_en;
    assign PC_load = dut.PC_load;
    assign IR_load = dut.IR_load;
    assign write_sel_en = dut.write_sel_en;
    assign write_dec_en = dut.write_dec_en;
    assign read_dec_en = dut.read_dec_en;
    assign flags = dut.flags;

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

    task automatic execute_instruction(
        input logic [31:0] instruction,
        input logic [31:0] memory_data = 0
    );
        @(negedge clk);
        data_in = instruction;
        mem_ready = 1;
        @(negedge clk);
        mem_ready = 0;
        case (instruction[6:0])
            7'b0000011, 7'b0100011: begin
                repeat (2) @(negedge clk);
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
    endtask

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

        //Loads: x1 = 1. Returned word = 80800101
        //Address 8, LSB 00 positive number
        execute_instruction({12'd7, 5'd1, 3'b000, 5'd3, 7'b0000011}, 32'h80800101);
        execute_instruction({12'd7, 5'd1, 3'b100, 5'd4, 7'b0000011}, 32'h80800101);
        //Address 10, LSB 10, negative number
        execute_instruction({12'd9, 5'd1, 3'b000, 5'd3, 7'b0000011}, 32'h80800101);
        execute_instruction({12'd9, 5'd1, 3'b100, 5'd4, 7'b0000011}, 32'h80800101);
        //Address 8, LSB 00 positive number
        execute_instruction({12'd7, 5'd1, 3'b001, 5'd3, 7'b0000011}, 32'h80800101);
        execute_instruction({12'd7, 5'd1, 3'b101, 5'd4, 7'b0000011}, 32'h80800101);
        //Address 10, LSB 10 negative number
        execute_instruction({12'd9, 5'd1, 3'b001, 5'd3, 7'b0000011}, 32'h80800101);
        execute_instruction({12'd9, 5'd1, 3'b101, 5'd4, 7'b0000011}, 32'h80800101);
        //Aligned LW aligned
        execute_instruction({12'd7, 5'd1, 3'b010, 5'd5, 7'b0000011}, 32'h80800101);
        //Unaligned LW unaligned
        execute_instruction({12'd8, 5'd1, 3'b010, 5'd6, 7'b0000011}, 32'h80800101);

        //store x1 + imm with imm = 7 (aligned address)
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b000, 5'd7, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b001, 5'd7, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b010, 5'd7, 7'b0100011});
        //store x1 + imm with imm = 9 (not aligend address) upper halfword
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b000, 5'd9, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b001, 5'd9, 7'b0100011});
        execute_instruction({7'b0000000, 5'd2, 5'd1, 3'b010, 5'd9, 7'b0100011});

        // Invalid instruction: unrecognized opcode
        execute_instruction(32'hFFFF_FFFF);
        // Invalid instruction: OP_REG with an unsupported funct7 encoding
        execute_instruction({7'b1111111, 5'd2, 5'd1, 3'b000, 5'd3, 7'b0110011});

        $stop;
    end

endmodule





