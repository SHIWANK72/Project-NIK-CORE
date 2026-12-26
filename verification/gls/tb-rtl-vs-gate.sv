`timescale 1ns/1ps

module tb_rtl_vs_gate;

    reg clk;
    reg rst;

    wire [7:0] rtl_result;
    wire [7:0] gate_result;

    wire rtl_zero;
    wire gate_zero;

    integer passed;
    integer failed;
    integer i;

    processor_top rtl (
        .clk(clk),
        .rst(rst),
        .cpu_result(rtl_result),
        .cpu_zero(rtl_zero)
    );

    processor_top_gate gate (
        .clk(clk),
        .rst(rst),
        .cpu_result(gate_result),
        .cpu_zero(gate_zero)
    );

    initial clk = 0;

    always #5 clk = ~clk;

    initial begin
        $dumpfile("waveforms/gls/rtl_vs_gate.vcd");
        $dumpvars(1, tb_rtl_vs_gate);
    end

    task automatic compare_outputs;
        begin

            if ((^rtl_result === 1'bx) ||
                (^gate_result === 1'bx) ||
                (rtl_zero !== 1'b0 && rtl_zero !== 1'b1) ||
                (gate_zero !== 1'b0 && gate_zero !== 1'b1)) begin

                failed = failed + 1;
                $display("[FAIL] Unknown output at %0t", $time);

            end

            else if ((rtl_result !== gate_result) ||
                     (rtl_zero !== gate_zero)) begin

                failed = failed + 1;

                $display("[FAIL] Time=%0t RTL=%h Gate=%h RTL_Z=%b Gate_Z=%b",
                         $time, rtl_result, gate_result,
                         rtl_zero, gate_zero);

            end

            else if ((rtl_result !== 8'h00) ||
                     (rtl_zero !== 1'b1)) begin

                failed = failed + 1;

                $display("[FAIL] Unexpected natural execution result at %0t",
                         $time);

            end

            else begin
                passed = passed + 1;
            end

        end
    endtask

    initial begin

        passed = 0;
        failed = 0;

        rst = 0;

        $display("====================================");
        $display("NIK-CORE RTL vs SKY130 GLS");
        $display("====================================");

        // Initial asynchronous reset

        #2 rst = 1;
        #2;

        compare_outputs();

        @(negedge clk);
        rst = 0;

        // Two complete PC cycles

        for (i = 0; i < 512; i = i + 1) begin

            @(posedge clk);
            #2;

            compare_outputs();

            if (i % 64 == 0)
                $display("Cycle=%0d RTL=%h Gate=%h",
                         i, rtl_result, gate_result);

        end

        // Reset during execution

        @(negedge clk);
        #1 rst = 1;
        #2;

        compare_outputs();

        @(negedge clk);
        rst = 0;

        // Additional execution

        for (i = 0; i < 256; i = i + 1) begin

            @(posedge clk);
            #2;

            compare_outputs();

        end

        $display("====================================");
        $display("RTL VS GATE COMPARISON SUMMARY");
        $display("Total checks : %0d", passed + failed);
        $display("Passed       : %0d", passed);
        $display("Failed       : %0d", failed);

        if (failed == 0) begin
            $display("FINAL STATUS : PASS");
            $finish;
        end
        else begin
            $fatal(1, "RTL vs gate comparison failed");
        end

    end

    initial begin
        #10000;
        $fatal(1, "Simulation timeout");
    end

endmodule
