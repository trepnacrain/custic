module i2s_tx #(
    parameter W = 24
) (
    input  wire                 clk,
    input  wire                 fall_en,   ///bck 1 -> 0 
    input  wire signed [W-1:0]  data_l,
    input  wire signed [W-1:0]  data_r,
    output reg                  lrck,
    output reg                  sdata
);
    reg [5:0]   p;                 
    reg [W-1:0] l_hold, r_hold;

    initial begin p = 0; lrck = 0; sdata = 0; l_hold = 0; r_hold = 0; end

    always @(posedge clk) begin
        if (fall_en) begin
            p    <= p + 6'd1;      
            lrck <= p[5];          

            if (p == 6'd0) begin   
                l_hold <= data_l;
                r_hold <= data_r;
            end

            if (p >= 6'd1 && p <= W)                       
                sdata <= l_hold[W - p];
            else if (p >= 6'd33 && p <= 6'd32 + W)
                sdata <= r_hold[W + 32 - p];
            else
                sdata <= 1'b0;
        end
    end
endmodule
