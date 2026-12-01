module memsys (
    input  logic        clk,
    input  logic        rst_n,
    input logic         read_en,
    input  logic [31:0] addr,
    input  logic [31:0] data_in,
    input  logic [3:0]  write_en,
    output logic [31:0] data_out,
    output logic        mem_ready
);

    logic [13:0] sram_addr;
    assign sram_addr = addr[15:2];
    logic en_gen;
    logic [3:0] write_en_gen;

    data_sram sram (
        .clka  (clk),
        .ena   (en_gen),
        .wea   (write_en_gen),
        .addra (sram_addr),
        .dina  (data_in),
        .douta (data_out)
    );
 
    typedef enum logic [1:0] {
    IDLE,
    READ,
    WRITE,
    DONE
    } mem_state_t;

    mem_state_t pstate, nstate;
    logic read_count;
    
    always_comb begin : comb_state
        nstate = IDLE;
        case (pstate)
        IDLE: begin
            if (read_en) begin 
                nstate = READ;
            end else if(|write_en) begin
                nstate = WRITE;
            end else nstate = IDLE;
        end
        READ: nstate = rst_n ? (read_count ? DONE : READ) : IDLE;
        WRITE:nstate = rst_n ? DONE : IDLE;
        DONE: nstate = IDLE;
        endcase
    end
    
    always_comb begin : comb_out
        en_gen = 1'b0;
        mem_ready = 1'b0;
        write_en_gen = 4'b0000;
        case(pstate) 
            IDLE: begin
                en_gen = 1'b0;
                mem_ready = 1'b0;
            end
            READ: begin 
                en_gen = 1'b1;
                mem_ready = 1'b0;
            end
            WRITE: begin
                en_gen = 1'b1;
                mem_ready = 1'b0;
                write_en_gen = write_en;
            end
            DONE: begin
                en_gen = 1'b0;
                mem_ready = 1'b1;
            end 
        endcase
    end

    // First READ cycle sets the counter; the second advances to DONE.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            read_count <= 1'b0;
        else if (pstate != READ)
            read_count <= 1'b0;
        else
            read_count <= 1'b1;
    end

    always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        pstate <= IDLE;
    else
        pstate <= nstate;
    end

endmodule