package cpu_pkg;

    typedef enum logic [2:0] {
        imm_type_I = 3'b000,
        imm_type_S = 3'b001,
        imm_type_SB = 3'b010,
        imm_type_U = 3'b011,
        imm_type_UJ = 3'b100
    } imm_type_t;

    typedef enum logic [3:0] {
       ADD    = 4'b0000,
        SUB    = 4'b0001,
        SLL    = 4'b0010,
        SLT    = 4'b0100,
        SLTU   = 4'b0110,
        XOR    = 4'b1000,
        SRL    = 4'b1010,
        SRA    = 4'b1011,
        OR     = 4'b1100,
        AND    = 4'b1110,
        PASS_B = 4'b1111
    } alu_op;

    typedef enum logic [6:0] {
        OP_REG  = 7'b0110011,
        OP_IM    = 7'b0010011,
        LUI     = 7'b0110111,
        AUIPC   = 7'b0010111,
        LOAD    = 7'b0000011,
        STORE   = 7'b0100011,
        BRANCH  = 7'b1100011,
        UJUMP   = 7'b1101111,
        IJUMP   = 7'b1100111
    } inst_opcode;

    // Decoded instructions supported by Milestone 3 (not raw opcode values).
    typedef enum logic [5:0] {

        INST_INVAL,
        // Register-to-register ALU instructions
        INST_ADD,
        INST_SUB,
        INST_SLT,
        INST_SLTU,
        INST_XOR,
        INST_SLL,
        INST_SRL,
        INST_SRA,
        INST_OR,
        INST_AND,
        // Immediate ALU instructions
        INST_ADDI,
        INST_SLTI,
        INST_SLTIU,
        INST_XORI,
        INST_ORI,
        INST_ANDI,
        INST_SLLI,
        INST_SRLI,
        INST_SRAI,
        // Upper-immediate instructions
        INST_LUI,
        INST_AUIPC,
        // Loads
        INST_LB,
        INST_LH,
        INST_LW,
        INST_LBU,
        INST_LHU,
        // Stores
        INST_SB,
        INST_SH,
        INST_SW,
        // Conditional branches
        INST_BEQ,
        INST_BNE,
        INST_BLT,
        INST_BGE,
        INST_BLTU,
        INST_BGEU,
        // Jumps
        INST_JAL,
        INST_JALR
    } inst_type;

    typedef enum logic {
        mem_addr_ALU = 1'b0,
        mem_addr_PC = 1'b1
    } mem_addr_sel;

    typedef enum logic {
        alu_inb_rs2 = 1'b0,
        alu_inb_imm = 1'b1
    } alu_inb_sel;

    typedef enum logic[2:0] {
        rd_write_alu = 3'b000,
        rd_write_imm = 3'b001,
        rd_write_mem = 3'b010,
        rd_write_pc4 = 3'b011,
        rd_write_pcimm = 3'b100
    } RF_write_sel;

    typedef enum logic [1:0] {
    PC_inc_imm = 2'b00,
    PC_inc_4   = 2'b01,
    PC_alu     = 2'b10
    } pc_sel;

endpackage
