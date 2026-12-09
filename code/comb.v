module comb #(
    parameter IW = 26,
    parameter OW = 26,
    parameter N  = 1
) (
    input  wire                 i_clk,
    input  wire                 i_reset,
    input  wire                 i_ready,
    input  wire signed [IW-1:0] i_data,
    output reg  signed [OW-1:0] o_data,
    output reg                  o_ready
);

    reg signed [IW-1:0] delay_line [0:N-1];
    integer i;

    initial begin
        o_data = 0; o_ready = 1'b0;
        for (i = 0; i < N; i = i + 1) delay_line[i] = 0;
    end

    always @(posedge i_clk) begin
        o_ready <= 1'b0;
        if (i_reset) begin
            o_data <= {OW{1'b0}};
            for (i = 0; i < N; i = i + 1) delay_line[i] <= {IW{1'b0}};
        end else if (i_ready) begin
            delay_line[0] <= i_data;
            for (i = 1; i < N; i = i + 1) delay_line[i] <= delay_line[i-1];
            o_data  <= i_data - delay_line[N-1];
            o_ready <= 1'b1;
        end
    end
endmodule
