module uart_tx(input clk,rst,start,input [7:0] data,output tx,output reg busy);
  
    reg [9:0] sh;
    reg [7:0] tick;
    reg [3:0] bitnum;
  
    assign tx=busy ? sh[0] : 1'b1;
    always @(posedge clk) begin
        if(rst) begin busy<=0; sh<=10'h3ff; tick<=0; bitnum<=0; end
        else if(!busy) begin
            if(start) begin sh<={1'b1,data,1'b0}; busy<=1; tick<=0; bitnum<=0; end
        end else if(tick==212) begin
            tick<=0; sh<={1'b1,sh[9:1]};
            if(bitnum==9) busy<=0; else bitnum<=bitnum+1'b1;
        end else tick<=tick+1'b1;
    end
endmodule
