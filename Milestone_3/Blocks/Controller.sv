import cpu_pkg::*;

module controller (
    input logic [2:0] flags,
    input logic [5:0] inst_type,
    input logic mem_ready,
    input logic clk,rst_n,

    output logic [2:0] RF_write_sel, imm_type_sel,
    output logic [1:0] PC_sel,
    output logic RF_read_en,RF_write_en,PC_load,IR_load,write_sel_en,write_dec_en,read_dec_en,read_en,
    output logic alu_inb_sel,mem_addr_sel,
    output logic [3:0] opcode_alu
);
    
    typedef enum logic [1:0] {  
        FETCH,
        EXEC_1,
        EXEC_2
    } state;

    state pstate, nstate;

    always_comb begin : next_state
        nstate = FETCH;
        case (pstate)
            FETCH: nstate = mem_ready ? EXEC_1 : FETCH;
            EXEC_1: begin
                case (inst_type)
                    INST_LB, INST_LH, INST_LW, INST_LBU, INST_LHU,
                    INST_SB, INST_SH, INST_SW:
                        nstate = EXEC_2;
                    default: nstate = FETCH;
                endcase
            end
            EXEC_2: nstate = mem_ready ? FETCH : EXEC_2; 
        endcase
    end

    always_ff @(posedge clk or negedge rst_n ) begin : state_update 
        if(!rst_n)
            pstate <= FETCH;
        else 
            pstate <= nstate;
    end


    always_comb begin : output_comb
        RF_write_sel = '0;
        imm_type_sel = '0;
        PC_sel = '0;
        RF_read_en = 1'b0;
        RF_write_en = 1'b0;
        PC_load = 1'b0;
        IR_load = 1'b0;
        write_sel_en = 1'b0;
        write_dec_en = 1'b0;
        read_dec_en = 1'b0;
        read_en = 1'b0;
        alu_inb_sel = 1'b0;
        mem_addr_sel = 1'b0;
        opcode_alu = '0;

        case(pstate)
            FETCH: begin
                mem_addr_sel = mem_addr_PC;
                read_en = 1'b1;
                IR_load = mem_ready;
            end
            EXEC_1: begin
                PC_sel = PC_inc_4;
                PC_load = 1'b1;
                case (inst_type)
                    INST_INVAL: begin
                        PC_sel = PC_inc_4;
                        PC_load = 1'b1;
                    end
                    INST_ADD, INST_SUB, INST_SLL, INST_SLT, INST_SLTU,
                    INST_XOR, INST_SRL, INST_SRA, INST_OR, INST_AND: begin
                        RF_read_en = 1'b1;
                        RF_write_en = 1'b1;
                        alu_inb_sel = alu_inb_rs2;
                        case (inst_type)
                            INST_ADD:  opcode_alu = ADD;
                            INST_SUB:  opcode_alu = SUB;
                            INST_SLL:  opcode_alu = SLL;
                            INST_SLT:  opcode_alu = SLT;
                            INST_SLTU: opcode_alu = SLTU;
                            INST_XOR:  opcode_alu = XOR;
                            INST_SRL:  opcode_alu = SRL;
                            INST_SRA:  opcode_alu = SRA;
                            INST_OR:   opcode_alu = OR;
                            INST_AND:  opcode_alu = AND;
                            default:   opcode_alu = ADD;
                        endcase
                        RF_write_sel = rd_write_alu;
                        PC_sel = PC_inc_4; 
                        PC_load = 1'b1;
                    end
                    INST_ADDI, INST_SLTI, INST_SLTIU, INST_XORI,
                    INST_ORI, INST_ANDI, INST_SLLI, INST_SRLI, INST_SRAI: begin
                        RF_read_en = 1'b1;
                        RF_write_en = 1'b1;
                        imm_type_sel = imm_type_I;
                        alu_inb_sel = alu_inb_imm;
                        case (inst_type)
                            INST_ADDI:  opcode_alu = ADD;
                            INST_SLTI:  opcode_alu = SLT;
                            INST_SLTIU: opcode_alu = SLTU;
                            INST_XORI:  opcode_alu = XOR;
                            INST_ORI:   opcode_alu = OR;
                            INST_ANDI:  opcode_alu = AND;
                            INST_SLLI:  opcode_alu = SLL;
                            INST_SRLI:  opcode_alu = SRL;
                            INST_SRAI:  opcode_alu = SRA;
                            default:    opcode_alu = ADD;
                        endcase
                        
                        RF_write_sel = rd_write_alu;
                        PC_sel = PC_inc_4;
                        PC_load = 1'b1;
                    end
                    INST_LUI: begin
                        imm_type_sel = imm_type_U;
                        RF_write_sel = rd_write_imm;
                        RF_write_en = 1'b1;
                        PC_sel = PC_inc_4;
                        PC_load = 1'b1;
                    end
                    INST_AUIPC: begin
                        imm_type_sel = imm_type_U;
                        RF_write_sel = rd_write_pcimm;
                        RF_write_en = 1'b1;
                        PC_sel = PC_inc_4;
                        PC_load = 1'b1;
                    end
                    INST_LB, INST_LH, INST_LW, INST_LBU, INST_LHU: begin
                        PC_load = 1'b0;
                        RF_read_en = 1'b1;
                        imm_type_sel = imm_type_I;
                        alu_inb_sel = alu_inb_imm;
                        opcode_alu = ADD;
                        mem_addr_sel = mem_addr_ALU;
                        read_en = 1'b1;
                        read_dec_en = 1'b1;
                    end
                    INST_SB, INST_SH, INST_SW: begin
                        PC_load = 1'b0;
                        RF_read_en = 1'b1;
                        imm_type_sel = imm_type_S;
                        alu_inb_sel = alu_inb_imm;
                        opcode_alu = ADD;
                        mem_addr_sel = mem_addr_ALU;
                        write_sel_en = 1'b1;
                        write_dec_en = 1'b1;
                    end
                    INST_BEQ, INST_BNE, INST_BLT, INST_BGE,
                    INST_BLTU, INST_BGEU: begin
                        RF_read_en = 1'b1;
                        imm_type_sel = imm_type_SB;
                        alu_inb_sel = alu_inb_rs2;
                        PC_load = 1'b1;

                        case (inst_type)
                            INST_BEQ, INST_BNE: opcode_alu = SUB;
                            INST_BLT, INST_BGE: opcode_alu = SLT;
                            INST_BLTU, INST_BGEU: opcode_alu = SLTU;
                            default: opcode_alu = SUB;
                        endcase

                        case (inst_type)
                            INST_BEQ, INST_BGE, INST_BGEU:
                                PC_sel = flags[0] ? PC_inc_imm : PC_inc_4;
                            INST_BNE, INST_BLT, INST_BLTU:
                                PC_sel = flags[0] ? PC_inc_4 : PC_inc_imm;
                            default: PC_sel = PC_inc_4;
                        endcase
                    end
                    INST_JAL: begin
                        RF_write_en = 1'b1;
                        imm_type_sel = imm_type_UJ;
                        RF_write_sel = rd_write_pc4;
                        PC_sel = PC_inc_imm;
                        PC_load = 1'b1;
                    end
                    INST_JALR: begin
                        RF_read_en = 1'b1;
                        RF_write_en = 1'b1;
                        imm_type_sel = imm_type_I;
                        alu_inb_sel = alu_inb_imm;
                        opcode_alu = ADD;
                        RF_write_sel = rd_write_pc4;
                        PC_sel = PC_alu;
                        PC_load = 1'b1;
                    end
                endcase
            end
            EXEC_2: begin
                //Continue calculating the effective address until completion.
                RF_read_en = 1'b1;
                alu_inb_sel = alu_inb_imm;
                opcode_alu = ADD;
                case (inst_type)
                    INST_LB, INST_LH, INST_LW, INST_LBU, INST_LHU: begin
                        imm_type_sel = imm_type_I;
                        mem_addr_sel = mem_addr_ALU;
                        read_en = 1'b1;
                        read_dec_en = 1'b1;
                        RF_write_sel = rd_write_mem;
                        RF_write_en = mem_ready;
                        PC_sel = PC_inc_4;
                        PC_load = mem_ready;
                    end
                    INST_SB, INST_SH, INST_SW: begin
                        imm_type_sel = imm_type_S;
                        mem_addr_sel = mem_addr_ALU;
                        RF_read_en = 1'b1; 
                        write_sel_en = 1'b1;
                        write_dec_en = 1'b1;
                        PC_sel = PC_inc_4;
                        PC_load = mem_ready;
                    end
                endcase
            end
        endcase
    end
endmodule
