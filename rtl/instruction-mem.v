module instruction_mem(input [7:0] address, output reg [7:0] instruction);
    always @(*) begin
        case(address)
            8'd0: instruction = 8'b00_01_10_00; // ADD R1, R2
            8'd1: instruction = 8'b01_01_10_01; // SUB R1, R2
            default: instruction = 8'b00_00_00_00;
        endcase
    end
endmodule
