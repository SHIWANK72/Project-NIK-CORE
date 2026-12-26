`timescale 1ns/1ps

module tb_processor_top;

    reg clk;
    reg rst;

    wire [7:0] cpu_result;
    wire cpu_zero;

    integer passed;
    integer failed;
    integer i;

    // Design Under Test
    processor_top dut (
        .clk(clk),
        .rst(rst),
        .cpu_result(cpu_result),
        .cpu_zero(cpu_zero)
    );

    // 10 ns clock period = 100 MHz
    initial clk = 0;
    always #5 clk = ~clk;

    // Waveform generation
    initial begin
        $dumpfile("waveforms/nik_core.vcd");
        $dumpvars(0, tb_processor_top);

        for (integer j = 0; j < 4; j = j + 1)
            $dumpvars(0, dut.u_reg.memory_array[j]);
    end

    // Automatic result checker
    task automatic check_value;
        input [8*60-1:0] test_name;
        input [7:0] actual;
        input [7:0] expected;
        begin
            if (actual === expected) begin
                passed = passed + 1;
                $display("[PASS] %0s | Actual=%0d Expected=%0d",
                         test_name, actual, expected);
            end
            else begin
                failed = failed + 1;
                $display("[FAIL] %0s | Actual=%0d Expected=%0d",
                         test_name, actual, expected);
            end
        end
    endtask

    initial begin

        passed = 0;
        failed = 0;
        rst = 0;

        $display("========================================");
        $display(" NIK-CORE PROCESSOR VERIFICATION");
        $display("========================================");

        // TEST 1: Asynchronous reset
        #2 rst = 1;
        #1;

        check_value("Reset PC", dut.pc_val, 8'd0);
        check_value("Reset R0", dut.u_reg.memory_array[0], 8'd0);
        check_value("Reset R1", dut.u_reg.memory_array[1], 8'd0);
        check_value("Reset R2", dut.u_reg.memory_array[2], 8'd0);
        check_value("Reset R3", dut.u_reg.memory_array[3], 8'd0);

        check_value("Reset ALU result", cpu_result, 8'd0);
        check_value("Reset zero flag", cpu_zero, 8'd1);

        @(negedge clk);
        rst = 0;
        #1;

        // TEST 2: Instruction fetch and decode
        check_value("First instruction", dut.instr, 8'h18);
        check_value("ADD opcode", dut.op, 8'd0);
        check_value("Source register 1", dut.r1, 8'd1);
        check_value("Source register 2", dut.r2, 8'd2);
        check_value("Destination register", dut.wr, 8'd0);
        check_value("Register write enable", dut.reg_we, 8'd1);

        @(posedge clk);
        #1;

        check_value("PC increment", dut.pc_val, 8'd1);
        check_value("Second instruction", dut.instr, 8'h59);
        check_value("SUB opcode", dut.op, 8'd1);
        check_value("SUB destination", dut.wr, 8'd1);

        // TEST 3: Natural processor execution
        $display("---- NATURAL EXECUTION TEST ----");

        for (i = 1; i <= 255; i = i + 1) begin

            if ((dut.pc_val !== i[7:0]) ||
                (cpu_result !== 8'd0) ||
                (cpu_zero !== 1'b1) ||
                (dut.instr !== ((i == 1) ? 8'h59 : 8'h00))) begin

                failed = failed + 1;

                $display("[FAIL] PC=%0d Result=%0d Zero=%b Instr=%h",
                         dut.pc_val, cpu_result,
                         cpu_zero, dut.instr);
            end
            else begin
                passed = passed + 1;
            end

            @(posedge clk);
            #1;
        end

        check_value("PC overflow", dut.pc_val, 8'd0);
        check_value("Natural execution result", cpu_result, 8'd0);
        check_value("Natural execution zero flag", cpu_zero, 8'd1);

        // TEST 4: Controlled operand injection
        $display("---- CONTROLLED DATAPATH TEST ----");

        @(negedge clk);

        dut.u_reg.memory_array[1] = 8'd10;
        dut.u_reg.memory_array[2] = 8'd5;

        #1;

        check_value("Operand A", dut.d1, 8'd10);
        check_value("Operand B", dut.d2, 8'd5);
        check_value("ADD result", cpu_result, 8'd15);
        check_value("ADD zero flag", cpu_zero, 8'd0);

        @(posedge clk);
        #1;

        check_value("ADD write-back R0",
                    dut.u_reg.memory_array[0], 8'd15);

        check_value("SUB result", cpu_result, 8'd5);
        check_value("SUB zero flag", cpu_zero, 8'd0);

        @(posedge clk);
        #1;

        check_value("SUB write-back R1",
                    dut.u_reg.memory_array[1], 8'd5);

        // TEST 5: AND instruction
        // R3 = R0 AND R1 = 15 AND 5 = 5

        @(negedge clk);
        force dut.instr = 8'b10_00_01_11;
        #1;

        check_value("AND result", cpu_result, 8'd5);
        check_value("AND zero flag", cpu_zero, 8'd0);

        @(posedge clk);
        #1;

        check_value("AND write-back R3",
                    dut.u_reg.memory_array[3], 8'd5);

        release dut.instr;

        // TEST 6: Pass-through instruction
        // R2 = R0 = 15

        @(negedge clk);
        force dut.instr = 8'b11_00_00_10;
        #1;

        check_value("Pass-through result",
                    cpu_result, 8'd15);

        @(posedge clk);
        #1;

        check_value("Pass-through write-back R2",
                    dut.u_reg.memory_array[2], 8'd15);

        release dut.instr;

        // TEST 7: Subtract equal operands
        // R3 = R1 - R1 = 0

        @(negedge clk);
        force dut.instr = 8'b01_01_01_11;
        #1;

        check_value("SUB equal operands", cpu_result, 8'd0);
        check_value("Zero flag assertion", cpu_zero, 8'd1);

        @(posedge clk);
        #1;

        check_value("Zero write-back R3",
                    dut.u_reg.memory_array[3], 8'd0);

        release dut.instr;

        // TEST 8: Asynchronous reset during execution

        @(negedge clk);
        #2 rst = 1;
        #1;

        check_value("Async reset PC", dut.pc_val, 8'd0);
        check_value("Async reset R0", dut.u_reg.memory_array[0], 8'd0);
        check_value("Async reset R1", dut.u_reg.memory_array[1], 8'd0);
        check_value("Async reset R2", dut.u_reg.memory_array[2], 8'd0);
        check_value("Async reset R3", dut.u_reg.memory_array[3], 8'd0);

        // Final verification report

        $display("========================================");
        $display(" NIK-CORE VERIFICATION SUMMARY");
        $display("========================================");
        $display(" Total Checks : %0d", passed + failed);
        $display(" Passed       : %0d", passed);
        $display(" Failed       : %0d", failed);

        if (failed == 0) begin
            $display(" FINAL STATUS : PASS");
            $display("========================================");
            $finish;
        end
        else begin
            $display(" FINAL STATUS : FAIL");
            $display("========================================");
            $fatal(1, "Verification failed");
        end

    end

    // Simulation timeout protection
    initial begin
        #10000;
        $fatal(1, "Simulation timeout");
    end

endmodule
