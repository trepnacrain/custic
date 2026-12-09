module uart_packet(input clk,rst,frame_valid,input [703:0] raw_out,smooth_out,input [219:0] mic_out,input [3:0] led,output tx);
  
    reg [1775:0] payload;
    reg [15:0] seq, frame_seq, crc;
    reg [3:0] frame_led;
    reg [7:0] idx;
    reg [1:0] state;
    reg [7:0] data;
    reg start;
    wire busy;
  
    uart_tx u(.clk(clk),.rst(rst),.start(start),.data(data),.tx(tx),.busy(busy));
  
    function [15:0] crc_byte;
        input [15:0] c; input [7:0] d;
        reg [15:0] v; integer j;
        begin v=c ^ {d,8'b0}; for(j=0;j<8;j=j+1) v=v[15] ? (v<<1)^16'h1021 : v<<1; crc_byte=v; end
    endfunction
  
    reg [7:0] next_byte;
  
    always @* begin
        case(idx)
            0: next_byte=8'ha5;
            1: next_byte=8'h5a;
            2: next_byte=8'h06;
            3: next_byte=frame_seq[7:0];
            4: next_byte=frame_seq[15:8];
            5: next_byte={4'b0,frame_led};
            228: next_byte=crc[7:0];
            229: next_byte=crc[15:8];
            default: next_byte=payload[7:0];
        endcase
    end
  
    integer i;
  
    always @(posedge clk) begin
        if(rst) begin 
             state<=0; seq<=0; frame_seq<=0; frame_led<=0; idx<=0; crc<=16'hffff; start<=0; data<=0; payload<=0; 
        end
        else begin
            start<=0;
            if(frame_valid) seq<=seq+1'b1;
            case(state)
                0: if(frame_valid) begin
                    frame_seq<=seq; frame_led<=led; idx<=0; crc<=16'hffff;
                    for(i=0;i<16;i=i+1) begin
                        payload[i*48+:48]<={4'b0,raw_out[i*44+:44]};
                        payload[(i+16)*48+:48]<={4'b0,smooth_out[i*44+:44]};
                    end
                    for(i=0;i<5;i=i+1) payload[(i+32)*48+:48]<={4'b0,mic_out[i*44+:44]};
                    state<=1;
                end
                1: if(!busy) begin
                    data<=next_byte; start<=1; state<=2;
                    if(idx>=2 && idx<=227) crc<=crc_byte(crc,next_byte);
                    if(idx>=6 && idx<=227) payload<=payload>>8;
                end
                2: if(busy) state<=3;
                3: if(!busy) begin if(idx==229) state<=0; else begin idx<=idx+1'b1; state<=1; end end
            endcase
        end
    end
endmodule
