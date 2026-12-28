`timescale 1ns/1ps
// Two SCCB transfers separated by STOP: 42, register; 43, read byte.
// Released ninth bits follow SCCB don't-care / NA convention.
module sccb_verify #(parameter integer HALF_PERIOD=1250)(
 input logic clk, rst_n, enable, sda,
 input logic pattern,
 output logic scl, oe, done, pass,
 output logic [4:0] failed_index,
 output logic [183:0] values
);
 localparam integer CW=$clog2(HALF_PERIOD+1);
 logic [CW-1:0] count;
 typedef enum logic [3:0] {IDLE,START_H,START_L,LOW,HIGH,STOP_L,STOP_H,STOP_END,GAP,NEXT,FINISH} state_t;
 state_t state;
 logic reading;
 logic [4:0] idx;
 logic [3:0] bitnum;
 logic bytenum;
 logic [7:0] rx,tx;
 logic good;
 logic [1:0] sda_sync;
 function automatic [7:0] addr(input [4:0] n);
  case(n)
   0:addr=8'h0a;
   1:addr=8'h0b;
   2:addr=8'h12;
   3:addr=8'h40;
   4:addr=8'h8c;
   5:addr=8'h11;
   6:addr=8'h6b;
   7:addr=8'h13;
   8:addr=8'h41;
   9:addr=8'h42;
   10:addr=8'h3d;
   11:addr=8'h4f;
   12:addr=8'h50;
   13:addr=8'h51;
   14:addr=8'h52;
   15:addr=8'h53;
   16:addr=8'h54;
   17:addr=8'h58;
   18:addr=8'h3a;
   19:addr=8'h69;
   20:addr=8'h14;
   21:addr=8'hb1;
   22:addr=8'hb3;
   default:addr=0;
  endcase
 endfunction
 function automatic [7:0] expected(input [4:0] n);
  case(n)
   0:expected=8'h76;
   1:expected=8'h73;
   2:expected=8'h04;
   3:expected=8'hd0;
   4:expected=8'h00;
   5:expected=8'h83;
   6:expected=8'h0a;
   7:expected=pattern?8'he0:8'he7;
   8:expected=pattern?8'h30:8'h38;
   9:expected=pattern?8'h08:8'h00;
   10:expected=pattern?8'h80:8'hc0;
   11:expected=8'hb3;
   12:expected=8'hb3;
   13:expected=8'h00;
   14:expected=8'h3d;
   15:expected=8'ha7;
   16:expected=8'he4;
   17:expected=8'h9e;
   18:expected=8'h04;
   19:expected=8'h00;
   20:expected=8'h38;
   21:expected=8'h0c;
   22:expected=8'h82;
   default:expected=0;
  endcase
 endfunction
 always_comb begin
  tx=bytenum ? addr(idx) : (reading?8'h43:8'h42);
  scl=1;oe=0;
  case(state)
   START_L:oe=1;
   LOW,HIGH:begin
    scl=(state==HIGH);
    if(bitnum<8 && !(reading&&bytenum)) oe=~tx[7-bitnum];
   end
   STOP_L:begin scl=0;oe=1;end
   STOP_H:oe=1;
   default:begin end
  endcase
 end
 always_ff @(posedge clk or negedge rst_n) begin
  if(!rst_n) sda_sync<=3;
  else sda_sync<={sda_sync[0],sda};
 end
 always_ff @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
   count<=0;state<=IDLE;reading<=0;idx<=0;bitnum<=0;bytenum<=0;
   rx<=0;good<=1;done<=0;pass<=0;failed_index<=31;values<=0;
  end else if(!enable) begin
   count<=0;state<=IDLE;reading<=0;idx<=0;bitnum<=0;bytenum<=0;
   rx<=0;good<=1;done<=0;pass<=0;failed_index<=31;values<=0;
  end else if(count==HALF_PERIOD-1) begin
   count<=0;
   case(state)
    IDLE:state<=START_H;
    START_H:state<=START_L;
    START_L:state<=LOW;
    LOW:state<=HIGH;
    HIGH:begin
     if(reading&&bytenum&&bitnum<8) rx<={rx[6:0],sda_sync[1]};
     if(bitnum==8) begin
      bitnum<=0;
      if(bytenum) state<=STOP_L;
      else begin bytenum<=1;state<=LOW;end
     end else begin bitnum<=bitnum+1;state<=LOW;end
    end
    STOP_L:state<=STOP_H;
    STOP_H:state<=STOP_END;
    STOP_END:state<=GAP;
    GAP:begin
     bytenum<=0;
     if(!reading) begin reading<=1;state<=START_H;end
     else state<=NEXT;
    end
    NEXT:begin
     values[idx*8+:8]<=rx;
     if(rx!==expected(idx)) begin good<=0;if(good)failed_index<=idx;end
     reading<=0;rx<=0;
     if(idx==22)state<=FINISH;
     else begin idx<=idx+1;state<=START_H;end
    end
    FINISH:begin done<=1;pass<=good;end
    default:state<=IDLE;
   endcase
  end else count<=count+1'b1;
 end
endmodule
