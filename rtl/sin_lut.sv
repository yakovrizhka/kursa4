module sin_lut #(
    parameter int AW = 10,
    parameter int DW = 12
)(
    input  logic          clk,
    input  logic [AW-1:0] addr,
    output logic [DW-1:0] data
);
    localparam int DEPTH = 1 << AW;
    logic [DW-1:0] rom [0:DEPTH-1];

    initial $readmemh("sin_lut_1024x12.mem", rom);

    always_ff @(posedge clk)
        data <= rom[addr];
endmodule