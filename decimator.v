module decimator #(
    parameter W  = 26,
    parameter R  = 64,
    parameter CW = 6
) (
    input  wire                 i_clk,
    input  wire                 i_reset,
    input  wire                 i_ready,
    input  wire signed [W-1:0]  i_data,
    output reg  signed [W-1:0]  o_data,
    output reg                  o_ready
);

    reg [CW-1:0] cnt;

    initial begin cnt = 0; o_data = 0; o_ready = 1'b0; end

    always @(posedge i_clk) begin
        o_ready <= 1'b0;
        if (i_reset) begin
            cnt <= {CW{1'b0}};
        end else if (i_ready) begin
            if (cnt == R-1) begin
                cnt     <= {CW{1'b0}};
                o_data  <= i_data;
                o_ready <= 1'b1;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end
endmodule
