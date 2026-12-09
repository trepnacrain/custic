module cic #(
    parameter IW = 2,
    parameter OW = 26,
    parameter R  = 64,
    parameter M  = 4,
    parameter CW = 6
) (
    input  wire                  i_clk,
    input  wire                  i_reset,
    input  wire signed [IW-1:0]  i_data,
    input  wire                  i_ready,
    output wire signed [OW-1:0]  o_data,
    output wire                  o_ready
);
   
    wire signed [(M+1)*OW-1:0] integ;
    assign integ[0 +: OW] = {{(OW-IW){i_data[IW-1]}}, i_data};

    genvar gi;
    generate
        for (gi = 1; gi <= M; gi = gi + 1) begin : g_int
            integrator #(.IW(OW), .OW(OW)) u (
                .i_clk  (i_clk),
                .i_reset(i_reset),
                .i_ready(i_ready),
                .i_data (integ[(gi-1)*OW +: OW]),
                .o_data (integ[gi*OW +: OW])
            );
        end
    endgenerate

    
    wire signed [OW-1:0] dec_data;
    wire                 dec_ready;

    decimator #(.W(OW), .R(R), .CW(CW)) u_dec (
        .i_clk  (i_clk),
        .i_reset(i_reset),
        .i_ready(i_ready),
        .i_data (integ[M*OW +: OW]),
        .o_data (dec_data),
        .o_ready(dec_ready)
    );

    wire signed [(M+1)*OW-1:0] cmb;
    wire        [M:0]          cmb_rdy;
    assign cmb[0 +: OW] = dec_data;
    assign cmb_rdy[0]   = dec_ready;

    genvar gj;
    generate
        for (gj = 1; gj <= M; gj = gj + 1) begin : g_comb
            comb #(.IW(OW), .OW(OW), .N(1)) u (
                .i_clk  (i_clk),
                .i_reset(i_reset),
                .i_ready(cmb_rdy[gj-1]),
                .i_data (cmb[(gj-1)*OW +: OW]),
                .o_data (cmb[gj*OW +: OW]),
                .o_ready(cmb_rdy[gj])
            );
        end
    endgenerate

    assign o_data  = cmb[M*OW +: OW];
    assign o_ready = cmb_rdy[M];
endmodule
