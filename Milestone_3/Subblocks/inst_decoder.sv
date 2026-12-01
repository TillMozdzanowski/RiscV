import cpu_pkg::*;

module inst_decoder #( 
    parameter int unsigned BW = 32
)(
    input logic [BW-1:0] instruction,
    output inst_type inst_out,
    output logic[2:0] func3,
    output logic[4:0] rs1,rs2,rd
);

logic[6:0] opcode;
assign opcode = instruction[6:0];
assign func3 = instruction[14:12];
assign rs1 = instruction[19:15];
assign rs2 = instruction[24:20];
assign rd = instruction[11:7];
logic[6:0] func7;
assign func7 = instruction[31:25];

always_comb begin
    inst_out = INST_INVAL;
    case(opcode)
        OP_REG: begin
            case (func7)
                7'b0000000: begin
                    case (func3)
                        3'b000: inst_out = INST_ADD;
                        3'b001: inst_out = INST_SLL;
                        3'b010: inst_out = INST_SLT;
                        3'b011: inst_out = INST_SLTU;
                        3'b100: inst_out = INST_XOR;
                        3'b101: inst_out = INST_SRL;
                        3'b110: inst_out = INST_OR;
                        3'b111: inst_out = INST_AND;
                    endcase
                end
                7'b0100000: begin
                    case (func3)
                        3'b000: inst_out = INST_SUB;
                        3'b101: inst_out = INST_SRA;
                    endcase
                end
            endcase
        end
        OP_IM: begin
            case(func3)
                3'b000: inst_out = INST_ADDI;
                3'b001: begin
                    case (func7)
                        7'b0000000: inst_out = INST_SLLI;
                    endcase
                end
                3'b010: inst_out = INST_SLTI;
                3'b011: inst_out = INST_SLTIU;
                3'b100: inst_out = INST_XORI;
                3'b101: begin
                    case (func7)
                        7'b0000000: inst_out = INST_SRLI;
                        7'b0100000: inst_out = INST_SRAI;
                    endcase
                end
                3'b110: inst_out = INST_ORI;
                3'b111: inst_out = INST_ANDI;
            endcase
        end
        LUI: inst_out = INST_LUI;
        AUIPC: inst_out = INST_AUIPC;
        LOAD: begin
            case (func3)
                3'b000: inst_out = INST_LB;
                3'b001: inst_out = INST_LH;
                3'b010: inst_out = INST_LW;
                3'b100: inst_out = INST_LBU;
                3'b101: inst_out = INST_LHU;
            endcase
        end
        STORE: begin
            case (func3)
                3'b000: inst_out = INST_SB;
                3'b001: inst_out = INST_SH;
                3'b010: inst_out = INST_SW;
            endcase
        end
        BRANCH: begin
            case (func3)
                3'b000: inst_out = INST_BEQ;
                3'b001: inst_out = INST_BNE;
                3'b100: inst_out = INST_BLT;
                3'b101: inst_out = INST_BGE;
                3'b110: inst_out = INST_BLTU;
                3'b111: inst_out = INST_BGEU;
            endcase
        end
        UJUMP: inst_out = INST_JAL;
        IJUMP: begin
            case (func3)
                3'b000: inst_out = INST_JALR;
            endcase
        end
    endcase
end

endmodule
