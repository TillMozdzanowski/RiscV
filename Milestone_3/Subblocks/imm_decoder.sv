import cpu_pkg::*;

module imm_decoder (
    input logic [31:0] instruction,
    input logic [2:0] imm_type,
    output logic [31:0] immediate
);
    
always_comb begin
    immediate = '0;
    case(imm_type) 
      imm_type_I: immediate = $signed(instruction[31:20]);
      imm_type_S: immediate = $signed({instruction[31:25],instruction[11:7]});
      imm_type_SB: immediate = $signed({instruction[31],instruction[7],instruction[30:25],instruction[11:8],1'b0});
      imm_type_U: immediate = {instruction[31:12],12'd0};
      imm_type_UJ: immediate = $signed({instruction[31],instruction[19:12],instruction[20],instruction[30:21],1'b0});
    endcase 
end

endmodule
