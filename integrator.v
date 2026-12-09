module integrator #(
    parameter IW = 26,
    parameter OW = 26
) (
    input  wire                  i_clk,
    input  wire                  i_reset,
    input  wire                  i_ready, 
    input  wire signed [IW-1:0]  i_data,
    output reg  signed [OW-1:0]  o_data
);


    wire signed [OW-1:0] ext = i_data;

    initial o_data = {OW{1'b0}};

    always @(posedge i_clk) begin
        if (i_reset)
            o_data <= {OW{1'b0}};
        else if (i_ready)
            o_data <= o_data + ext; 
    end
endmodule
