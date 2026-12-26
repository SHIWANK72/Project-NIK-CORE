module control_unit(input [7:0] instruction, output [1:0] opcode, output [1:0] read_reg1, read_reg2, write_reg, output reg_write);
    assign opcode = instruction[7:6];
    assign read_reg1 = instruction[5:4];
    assign read_reg2 = instruction[3:2];
    assign write_reg = instruction[1:0];
    assign reg_write = 1;
endmodule
