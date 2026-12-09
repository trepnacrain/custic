module das16 #(parameter WINDOW=2400)(input clk,rst,valid,input [119:0] pcm,
 output reg frame_valid, output reg [703:0] raw_out,smooth_out);
    
    wire [119:0] filtered;
    genvar ch;
    generate for(ch=0;ch<5;ch=ch+1) begin: dc
        reg signed [32:0] mean_q8;
        wire signed [23:0] x = pcm[ch*24+:24];
        wire signed [32:0] x_q8 = {{1{x[23]}},x,8'b0};
        wire signed [33:0] delta = $signed({x_q8[32],x_q8}) - $signed({mean_q8[32],mean_q8});
        wire signed [33:0] ac = delta >>> 8;
      
        assign filtered[ch*24+:24] = ac > 34'sd8388607 ? 24'h7fffff :
          ac < -34'sd8388608 ? 24'h800000 : ac[23:0];
      
        always @(posedge clk) begin
            if(rst) mean_q8 <= 0;
            else if(valid) mean_q8 <= mean_q8 + (delta >>> 8);
        end
    end endgenerate


    reg signed [23:0] history [0:159];
    reg [11:0] warmup;
    reg [5:0] fill;
    reg [15:0] count;
    reg [3:0] beam_idx;
    reg active, last_sample;
    reg [43:0] energy [0:15], smooth [0:15];
    reg signed [26:0] beam;

    always @* begin
        case(beam_idx)
            4'd0: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[36][23]}},history[36]}) + $signed({{3{history[64][23]}},history[64]}) + $signed({{3{history[100][23]}},history[100]}) + $signed({{3{history[136][23]}},history[136]});
            4'd1: beam = $signed({{3{history[2][23]}},history[2]}) + $signed({{3{history[35][23]}},history[35]}) + $signed({{3{history[64][23]}},history[64]}) + $signed({{3{history[96][23]}},history[96]}) + $signed({{3{history[131][23]}},history[131]});
            4'd2: beam = $signed({{3{history[3][23]}},history[3]}) + $signed({{3{history[38][23]}},history[38]}) + $signed({{3{history[68][23]}},history[68]}) + $signed({{3{history[96][23]}},history[96]}) + $signed({{3{history[130][23]}},history[130]});
            4'd3: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[40][23]}},history[40]}) + $signed({{3{history[72][23]}},history[72]}) + $signed({{3{history[96][23]}},history[96]}) + $signed({{3{history[128][23]}},history[128]});
            4'd4: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[35][23]}},history[35]}) + $signed({{3{history[64][23]}},history[64]}) + $signed({{3{history[101][23]}},history[101]}) + $signed({{3{history[136][23]}},history[136]});
            4'd5: beam = $signed({{3{history[1][23]}},history[1]}) + $signed({{3{history[33][23]}},history[33]}) + $signed({{3{history[64][23]}},history[64]}) + $signed({{3{history[97][23]}},history[97]}) + $signed({{3{history[131][23]}},history[131]});
            4'd6: beam = $signed({{3{history[1][23]}},history[1]}) + $signed({{3{history[35][23]}},history[35]}) + $signed({{3{history[67][23]}},history[67]}) + $signed({{3{history[96][23]}},history[96]}) + $signed({{3{history[128][23]}},history[128]});
            4'd7: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[39][23]}},history[39]}) + $signed({{3{history[72][23]}},history[72]}) + $signed({{3{history[97][23]}},history[97]}) + $signed({{3{history[128][23]}},history[128]});
            4'd8: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[33][23]}},history[33]}) + $signed({{3{history[64][23]}},history[64]}) + $signed({{3{history[103][23]}},history[103]}) + $signed({{3{history[136][23]}},history[136]});
            4'd9: beam = $signed({{3{history[1][23]}},history[1]}) + $signed({{3{history[32][23]}},history[32]}) + $signed({{3{history[64][23]}},history[64]}) + $signed({{3{history[99][23]}},history[99]}) + $signed({{3{history[131][23]}},history[131]});
            4'd10: beam = $signed({{3{history[1][23]}},history[1]}) + $signed({{3{history[33][23]}},history[33]}) + $signed({{3{history[67][23]}},history[67]}) + $signed({{3{history[97][23]}},history[97]}) + $signed({{3{history[128][23]}},history[128]});
            4'd11: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[37][23]}},history[37]}) + $signed({{3{history[72][23]}},history[72]}) + $signed({{3{history[99][23]}},history[99]}) + $signed({{3{history[128][23]}},history[128]});
            4'd12: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[32][23]}},history[32]}) + $signed({{3{history[64][23]}},history[64]}) + $signed({{3{history[104][23]}},history[104]}) + $signed({{3{history[136][23]}},history[136]});
            4'd13: beam = $signed({{3{history[3][23]}},history[3]}) + $signed({{3{history[32][23]}},history[32]}) + $signed({{3{history[66][23]}},history[66]}) + $signed({{3{history[102][23]}},history[102]}) + $signed({{3{history[132][23]}},history[132]});
            4'd14: beam = $signed({{3{history[2][23]}},history[2]}) + $signed({{3{history[32][23]}},history[32]}) + $signed({{3{history[67][23]}},history[67]}) + $signed({{3{history[99][23]}},history[99]}) + $signed({{3{history[128][23]}},history[128]});
            4'd15: beam = $signed({{3{history[4][23]}},history[4]}) + $signed({{3{history[36][23]}},history[36]}) + $signed({{3{history[72][23]}},history[72]}) + $signed({{3{history[100][23]}},history[100]}) + $signed({{3{history[128][23]}},history[128]});
            default: beam=0;
        endcase
    end

    wire signed [15:0] scaled = beam >>> 11;
    wire signed [31:0] square = scaled*scaled;
    wire [43:0] total = energy[beam_idx] + {12'b0,square};
    wire [43:0] next_smooth = smooth[beam_idx] - (smooth[beam_idx] >> 2) + (total >> 2);
    integer i,j;


    always @(posedge clk) begin
        frame_valid<=0;
        if(rst) begin
            raw_out<=0; smooth_out<=0; warmup<=0; fill<=0; count<=0;
            active<=0; beam_idx<=0; last_sample<=0;
            for(i=0;i<16;i=i+1) begin energy[i]<=0; smooth[i]<=0; end
        end else begin
            if(valid) begin
                for(i=0;i<5;i=i+1) begin
                    history[i*32]<=filtered[i*24+:24];
                    for(j=1;j<32;j=j+1) history[i*32+j]<=history[i*32+j-1];
                end
                if(warmup<4095) warmup<=warmup+1'b1;
                else if(fill<32) fill<=fill+1'b1;
                else begin
                    active<=1; beam_idx<=0; last_sample<=(count==WINDOW-1);
                    if(count==WINDOW-1) count<=0; else count<=count+1'b1;
                end
            end else if(active) begin
                if(last_sample) begin
                    raw_out[beam_idx*44+:44]<=total;
                    smooth_out[beam_idx*44+:44]<=next_smooth;
                    smooth[beam_idx]<=next_smooth; energy[beam_idx]<=0;
                end else energy[beam_idx]<=total;
                if(beam_idx==15) begin active<=0; if(last_sample) frame_valid<=1; end
                else beam_idx<=beam_idx+1'b1;
            end
        end
    end

endmodule
