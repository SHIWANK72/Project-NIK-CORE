module nik_core_miter(
    input clk,
    input rst,
    output mismatch,
    output [7:0] rtl_result,
    output [7:0] gate_result,
    output rtl_zero,
    output gate_zero
);

    processor_top golden (
        .clk(clk),
        .rst(rst),
        .cpu_result(rtl_result),
        .cpu_zero(rtl_zero)
    );

    processor_top_gate revised (
        .clk(clk),
        .rst(rst),
        .cpu_result(gate_result),
        .cpu_zero(gate_zero)
    );

    assign mismatch =
        (rtl_result != gate_result) ||
        (rtl_zero != gate_zero);

endmodule
