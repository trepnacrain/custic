module das4 #(parameter WINDOW=2400, parameter MIN_ENERGY=44'd240000, parameter CONF_SHIFT=5, parameter CONFIRM=3)(
    input clk,rst,valid, input [119:0] pcm, output reg [3:0] led, output reg frame_valid, output reg [175:0] raw_out, smooth_out, output reg [219:0] mic_out);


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



    reg [11:0] warmup;
    reg [43:0] smooth [0:3];
    wire [43:0] next_smooth [0:3];
    reg [3:0] candidate;
    reg [7:0] streak;
    reg [43:0] best, second;
    reg [3:0] winner;
    
    integer k;

    always @* begin
        best=0; second=0; winner=0;
        for(k=0;k<4;k=k+1) begin
            if(next_smooth[k]>best) begin
                second=best; best=next_smooth[k]; winner=4'b0001 << k;
            end else if(next_smooth[k]>second) second=next_smooth[k];
        end
    end

    wire confident = (best > MIN_ENERGY) && ((best-second) > (best >> CONF_SHIFT));
    reg signed [23:0] history [0:159];
    reg [5:0] fill;
    reg [15:0] count;
    reg [43:0] energy [0:3];
    wire signed [26:0] beam [0:3];
    wire signed [15:0] scaled [0:3];
    wire signed [31:0] square [0:3];
    wire [43:0] total [0:3];


    assign beam[0] = $signed({{3{history[2][23]}},history[2]}) + $signed({{3{history[37][23]}},history[37]}) + $signed({{3{history[69][23]}},history[69]}) + $signed({{3{filtered[95]}},filtered[72+:24]}) + $signed({{3{filtered[119]}},filtered[96+:24]});
    assign beam[1] = $signed({{3{history[2][23]}},history[2]}) + $signed({{3{history[34][23]}},history[34]}) + $signed({{3{filtered[71]}},filtered[48+:24]}) + $signed({{3{history[98][23]}},history[98]}) + $signed({{3{history[132][23]}},history[132]});
    assign beam[2] = $signed({{3{history[2][23]}},history[2]}) + $signed({{3{filtered[47]}},filtered[24+:24]}) + $signed({{3{filtered[71]}},filtered[48+:24]}) + $signed({{3{history[101][23]}},history[101]}) + $signed({{3{history[133][23]}},history[133]});
    assign beam[3] = $signed({{3{history[2][23]}},history[2]}) + $signed({{3{history[34][23]}},history[34]}) + $signed({{3{history[68][23]}},history[68]}) + $signed({{3{history[98][23]}},history[98]}) + $signed({{3{filtered[119]}},filtered[96+:24]});

    genvar b;
    generate for(b=0;b<4;b=b+1) begin: powers
        assign scaled[b] = beam[b] >>> 11;
        assign square[b] = scaled[b]*scaled[b];
        assign total[b] = energy[b] + {12'b0,square[b]};
        assign next_smooth[b] = smooth[b] - (smooth[b] >> 2) + (total[b] >> 2);
    end endgenerate


    reg [43:0] mic_energy [0:4];
    wire [43:0] mic_total [0:4];
    genvar q;
    generate for(q=0;q<5;q=q+1) begin: mic_power
        wire signed [15:0] v = $signed(filtered[q*24+:24]) >>> 11;
        wire signed [31:0] sq = v*v;
        assign mic_total[q] = mic_energy[q] + {12'b0,sq};
    end endgenerate

    integer i,j;
    always @(posedge clk) begin
        frame_valid <= 0;

        if(rst) begin
            raw_out<=0; smooth_out<=0; mic_out<=0;
            for(i=0;i<5;i=i+1) mic_energy[i]<=0;
            fill<=0; count<=0; led<=0; warmup<=0; candidate<=0; streak<=0;
            for(i=0;i<4;i=i+1) begin energy[i]<=0; smooth[i]<=0; end

        end else if(valid) begin
            for(i=0;i<5;i=i+1) begin
                history[i*32]<=filtered[i*24+:24];
                for(j=1;j<32;j=j+1) history[i*32+j]<=history[i*32+j-1];
            end

            if(warmup<4095) warmup<=warmup+1'b1;
            else if(fill<32) fill<=fill+1'b1;
            else if(count==WINDOW-1) begin
                count<=0;
                frame_valid<=1;

                for(i=0;i<4;i=i+1) begin
                    raw_out[i*44+:44]<=total[i];
                    smooth_out[i*44+:44]<=next_smooth[i];
                end

                for(i=0;i<5;i=i+1) begin
                    mic_out[i*44+:44]<=mic_total[i]; mic_energy[i]<=0;
                end

                for(i=0;i<4;i=i+1) energy[i]<=0;
                for(i=0;i<4;i=i+1) smooth[i]<=next_smooth[i];
                
                if((total[0]<=MIN_ENERGY && total[1]<=MIN_ENERGY &&
                    total[2]<=MIN_ENERGY && total[3]<=MIN_ENERGY) || !confident) begin
                    led<=0; candidate<=0; streak<=0;
                end else if(winner != candidate) begin
                    candidate<=winner; streak<=1;
                    if(CONFIRM<=1) led<=winner;
                end else begin
                    if(streak<255) streak<=streak+1'b1;
                    if(streak>=CONFIRM-1) led<=winner;
                end
            end else begin
                count<=count+1'b1;
                for(i=0;i<5;i=i+1) mic_energy[i]<=mic_total[i];
                for(i=0;i<4;i=i+1) energy[i]<=total[i];
            end
        end
    end

endmodule
