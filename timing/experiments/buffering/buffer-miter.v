module buffer_miter(
    input A,
    output mismatch
);

    wire y1;
    wire y2;
    wire y4;

    sky130_fd_sc_hd__buf_1 u1 (
        .A(A),
        .X(y1)
    );

    sky130_fd_sc_hd__buf_2 u2 (
        .A(A),
        .X(y2)
    );

    sky130_fd_sc_hd__buf_4 u4 (
        .A(A),
        .X(y4)
    );

    assign mismatch =
        (y1 != A) ||
        (y2 != A) ||
        (y4 != A);

endmodule
