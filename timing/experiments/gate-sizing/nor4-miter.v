module nor4_miter(
    input A,
    input B,
    input C,
    input D,
    output mismatch
);

    wire y1;
    wire y2;
    wire y4;
    wire expected;

    sky130_fd_sc_hd__nor4_1 u1 (
        .A(A), .B(B), .C(C), .D(D), .Y(y1)
    );

    sky130_fd_sc_hd__nor4_2 u2 (
        .A(A), .B(B), .C(C), .D(D), .Y(y2)
    );

    sky130_fd_sc_hd__nor4_4 u4 (
        .A(A), .B(B), .C(C), .D(D), .Y(y4)
    );

    assign expected = ~(A | B | C | D);

    assign mismatch =
        (y1 != expected) ||
        (y2 != expected) ||
        (y4 != expected);

endmodule
