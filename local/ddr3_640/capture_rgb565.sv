`timescale 1ns/1ps
module capture_rgb565(
 input logic pclk,rst_n,vsync,href,full,
 input logic [7:0] d,
 output logic [129:0] fifo_data,
 output logic fifo_we,fault
);
 logic phase,href_d,armed,bad;
 logic [7:0] first_byte;
 logic [10:0] x;
 logic [9:0] y;
 logic [2:0] lane;
 logic [111:0] pack;
 logic [15:0] word_count;
 always_ff @(posedge pclk or negedge rst_n) begin
  if(!rst_n) begin
   phase<=0;href_d<=0;armed<=0;bad<=1;first_byte<=0;x<=0;y<=0;
   lane<=0;pack<=0;word_count<=0;fifo_data<=0;fifo_we<=0;fault<=0;
  end else begin
   fifo_we<=0;href_d<=href;
   if(vsync) begin
    phase<=0;href_d<=0;armed<=1;bad<=0;x<=0;y<=0;lane<=0;word_count<=0;
   end else if(armed) begin
    if(href) begin
     phase<=~phase;
     if(!phase) first_byte<=d;
     else begin
      if(x<640 && y<480 && !bad) begin
       if(lane==7) begin
        if(full) begin bad<=1;fault<=1;end
        else begin
         fifo_data<={(y==479 && x==639),(word_count==0),first_byte,d,pack};
         fifo_we<=1;word_count<=word_count+1'b1;
        end
        lane<=0;
       end else begin pack[lane*16+:16]<={first_byte,d};lane<=lane+1'b1;end
      end
      if(x<2047) x<=x+1'b1;
     end
    end else begin
     phase<=0;x<=0;
     if(href_d) begin
      if(y<480 && (x!=640 || phase)) begin bad<=1;fault<=1;end
      if(y<1023) y<=y+1'b1;
     end
    end
   end
  end
 end
endmodule
