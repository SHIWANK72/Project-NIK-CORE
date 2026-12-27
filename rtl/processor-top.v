module processor_top(
    input clk,
    input rst,
    output [7:0] cpu_result,
    output cpu_zero
);
    // Internal Wires (Buses)
    wire [7:0] pc_val, instr, d1, d2;
    wire [1:0] op, r1, r2, wr;
    wire reg_we;

    // Instance: PC
    pc u_pc (.clk(clk), .rst(rst), .pc_out(pc_val));

    // Instance: ROM
    instruction_mem u_rom (.address(pc_val), .instruction(instr));

    // Instance: Control Unit
    control_unit u_cu (.instruction(instr), .opcode(op), .read_reg1(r1), .read_reg2(r2), .write_reg(wr), .reg_write(reg_we));

    // Instance: Register File
    reg_file u_reg (.clk(clk), .rst(rst), .reg_write(reg_we), .read_reg1(r1), .read_reg2(r2), .write_reg(wr), .write_data(cpu_result), .read_data1(d1), .read_data2(d2));

    // Instance: ALU
    alu u_alu (.A(d1), .B(d2), .opcode(op), .result(cpu_result), .zero(cpu_zero));
endmodule
