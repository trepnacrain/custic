module top #(
    parameter ENABLE_DAS = 1,
    parameter LED_ACTIVE_LOW = 1,
    parameter GAIN_SHIFT = 5,
    parameter DAS_MIN_ENERGY = 44'd240000,
    parameter DAS_CONF_SHIFT = 5,
    parameter DAS_CONFIRM = 3
)(input BUT1, BUT2, BUT3, BUT4, clk_g,
  input M0, M_DOUT6, M_DOUT9, M_DOUT15, M_DOUT18,
  output LED1, LED2, LED3, LED4, M_CLK,
  output O1,O2,O3,O4,O5,O6,O7,O8);




//////////////////////////POWER-0N RESET
    reg [3:0] rst_cnt = 4'd0;
    wire      rst     = ~&rst_cnt;
    always @(posedge clk_g) if (rst) rst_cnt <= rst_cnt + 4'd1;

////////////////////////// ГЕНЕРАЦИЯ 3.072MHZ 
    reg [2:0] cnt = 3'd0;
    reg       bck = 1'b0;
    always @(posedge clk_g) begin
        cnt <= cnt + 3'd1;
        if (cnt[1:0] == 2'b11) bck <= ~bck;
    end
    wire edge_now = (cnt[1:0] == 2'b11);   
    wire rise_en  = edge_now & ~bck;       
    wire fall_en  = edge_now &  bck;       

    assign M_CLK = bck;

    reg [4:0] pdm_bits = 0;
    reg pdm_ce = 0;


    always @(posedge clk_g) begin
        pdm_ce <= fall_en;
        if (fall_en) pdm_bits <= {M_DOUT18,M_DOUT15,M_DOUT9,M_DOUT6,M0};
    end


    wire [129:0] cic_data;
    wire [4:0] ready;
    wire [119:0] pcm;

    function signed [23:0] to_pcm24;
        input signed [25:0] x;
        reg   signed [25:0] h;
        begin
            h = x >>> 1;
            if (h > 26'sd8388607)       to_pcm24 = 24'sh7FFFFF;
            else if (h < -26'sd8388608) to_pcm24 = 24'sh800000;
            else                        to_pcm24 = h[23:0];
        end
    endfunction

    genvar g;
    generate for(g=0;g<5;g=g+1) begin: channels
        wire signed [1:0] bit_value = pdm_bits[g] ? 2'sd1 : -2'sd1;
        cic #(.IW(2),.OW(26),.R(64),.M(4),.CW(6)) filter_i(
            .i_clk(clk_g),.i_reset(rst),.i_data(bit_value),.i_ready(pdm_ce),
            .o_data(cic_data[g*26+:26]),.o_ready(ready[g]));
        assign pcm[g*24+:24] = to_pcm24(cic_data[g*26+:26]);
    end endgenerate



    wire pcm_valid = &ready;
    reg [3:0] buttons_meta=0, buttons=0;

    always @(posedge clk_g) begin
        buttons_meta <= {BUT4,BUT3,BUT2,BUT1};
        buttons <= buttons_meta;
    end

    wire signed [23:0] selected = buttons[0] ? pcm[47:24] :
        buttons[1] ? pcm[71:48] : buttons[2] ? pcm[95:72] :
        buttons[3] ? pcm[119:96] : pcm[23:0];

    function signed [23:0] gain;
        input signed [23:0] x;
        reg signed [47:0] v;
        begin
            v = x; v = v <<< GAIN_SHIFT;
            if(v > 48'sd8388607) gain=24'sh7fffff;
            else if(v < -48'sd8388608) gain=24'sh800000;
            else gain=v[23:0];
        end
    endfunction


    reg signed [23:0] monitor=0;

    always @(posedge clk_g) if(pcm_valid) monitor <= gain(selected);

    wire signed [23:0] pcm_l=monitor, pcm_r=monitor;
    wire [3:0] direction;
    wire frame_valid;
    wire [175:0] raw_out, smooth_out;
    wire [219:0] mic_out;

    generate if(ENABLE_DAS) begin: das_on
        das4 #(.MIN_ENERGY(DAS_MIN_ENERGY), .CONF_SHIFT(DAS_CONF_SHIFT), .CONFIRM(DAS_CONFIRM)) das_i(.clk(clk_g),.rst(rst),.valid(pcm_valid),.pcm(pcm),.led(direction),.frame_valid(frame_valid),.raw_out(raw_out),.smooth_out(smooth_out),.mic_out(mic_out));
    end else begin: das_off
        assign direction = buttons;
        assign frame_valid=0; assign raw_out=0; assign smooth_out=0; assign mic_out=0;
    end endgenerate

    assign {LED4,LED3,LED2,LED1} = direction ^ {4{LED_ACTIVE_LOW != 0}};


//////////////////////////


    wire lrck, din;

    i2s_tx #(.W(24)) i2s (
        .clk(clk_g), .fall_en(fall_en),
        .data_l(pcm_l), .data_r(pcm_r),
        .lrck(lrck), .sdata(din));

////////////////////////// PINS
    assign O1 = M0;
    assign O2 = M_DOUT6;
    assign O3 = bck;          
    assign O4 = din;        
    assign O5 = lrck;
    assign O6 = pdm_ce;
    assign O7 = pcm_valid;

    wire map_valid;
    wire [703:0] map_raw,map_smooth;

    generate if(ENABLE_DAS) begin: map_on
        das16 map_i(.clk(clk_g),.rst(rst),.valid(pcm_valid),.pcm(pcm),.frame_valid(map_valid),.raw_out(map_raw),.smooth_out(map_smooth));
    end else begin: map_off
        assign map_valid=0; assign map_raw=0; assign map_smooth=0;
    end endgenerate

    uart_packet telemetry(.clk(clk_g),.rst(rst),.frame_valid(map_valid),.raw_out(map_raw),.smooth_out(map_smooth),.mic_out(mic_out),.led(direction),.tx(O8));
endmodule
