`timescale 1ns/1ps
// Spatial ordered dithering; no temporal flashing. LUTs preserve black/white
// and approximate the normalized RGB565 intensity on a 4-bit DAC.
module rgb565_dither(input logic [15:0] pixel,input logic [1:0] x,y,
 input logic enable,active,output logic [3:0] r,g,b);
 logic [3:0] threshold;
 logic [8:0] qr,qg,qb;
 always_comb begin
  case({y,x})
   4'd0: threshold=4'd0;
   4'd1: threshold=4'd8;
   4'd2: threshold=4'd2;
   4'd3: threshold=4'd10;
   4'd4: threshold=4'd12;
   4'd5: threshold=4'd4;
   4'd6: threshold=4'd14;
   4'd7: threshold=4'd6;
   4'd8: threshold=4'd3;
   4'd9: threshold=4'd11;
   4'd10: threshold=4'd1;
   4'd11: threshold=4'd9;
   4'd12: threshold=4'd15;
   4'd13: threshold=4'd7;
   4'd14: threshold=4'd13;
   4'd15: threshold=4'd5;
  endcase
 end
 function automatic logic [8:0] q5(input logic [4:0] v);
  case(v)
   5'd0: q5=9'd0;
   5'd1: q5=9'd8;
   5'd2: q5=9'd15;
   5'd3: q5=9'd39;
   5'd4: q5=9'd47;
   5'd5: q5=9'd71;
   5'd6: q5=9'd78;
   5'd7: q5=9'd102;
   5'd8: q5=9'd110;
   5'd9: q5=9'd134;
   5'd10: q5=9'd141;
   5'd11: q5=9'd165;
   5'd12: q5=9'd173;
   5'd13: q5=9'd197;
   5'd14: q5=9'd204;
   5'd15: q5=9'd228;
   5'd16: q5=9'd236;
   5'd17: q5=9'd260;
   5'd18: q5=9'd267;
   5'd19: q5=9'd291;
   5'd20: q5=9'd299;
   5'd21: q5=9'd323;
   5'd22: q5=9'd330;
   5'd23: q5=9'd354;
   5'd24: q5=9'd362;
   5'd25: q5=9'd386;
   5'd26: q5=9'd393;
   5'd27: q5=9'd417;
   5'd28: q5=9'd425;
   5'd29: q5=9'd449;
   5'd30: q5=9'd456;
   5'd31: q5=9'd480;
   default:q5=0;
  endcase
 endfunction
 function automatic logic [8:0] q6(input logic [5:0] v);
  case(v)
   6'd0: q6=9'd0;
   6'd1: q6=9'd4;
   6'd2: q6=9'd8;
   6'd3: q6=9'd11;
   6'd4: q6=9'd15;
   6'd5: q6=9'd35;
   6'd6: q6=9'd39;
   6'd7: q6=9'd43;
   6'd8: q6=9'd46;
   6'd9: q6=9'd66;
   6'd10: q6=9'd70;
   6'd11: q6=9'd74;
   6'd12: q6=9'd78;
   6'd13: q6=9'd98;
   6'd14: q6=9'd101;
   6'd15: q6=9'd105;
   6'd16: q6=9'd109;
   6'd17: q6=9'd129;
   6'd18: q6=9'd133;
   6'd19: q6=9'd136;
   6'd20: q6=9'd140;
   6'd21: q6=9'd160;
   6'd22: q6=9'd164;
   6'd23: q6=9'd168;
   6'd24: q6=9'd171;
   6'd25: q6=9'd175;
   6'd26: q6=9'd195;
   6'd27: q6=9'd199;
   6'd28: q6=9'd203;
   6'd29: q6=9'd206;
   6'd30: q6=9'd226;
   6'd31: q6=9'd230;
   6'd32: q6=9'd234;
   6'd33: q6=9'd238;
   6'd34: q6=9'd258;
   6'd35: q6=9'd261;
   6'd36: q6=9'd265;
   6'd37: q6=9'd269;
   6'd38: q6=9'd289;
   6'd39: q6=9'd293;
   6'd40: q6=9'd296;
   6'd41: q6=9'd300;
   6'd42: q6=9'd320;
   6'd43: q6=9'd324;
   6'd44: q6=9'd328;
   6'd45: q6=9'd331;
   6'd46: q6=9'd335;
   6'd47: q6=9'd355;
   6'd48: q6=9'd359;
   6'd49: q6=9'd363;
   6'd50: q6=9'd366;
   6'd51: q6=9'd386;
   6'd52: q6=9'd390;
   6'd53: q6=9'd394;
   6'd54: q6=9'd398;
   6'd55: q6=9'd418;
   6'd56: q6=9'd421;
   6'd57: q6=9'd425;
   6'd58: q6=9'd429;
   6'd59: q6=9'd449;
   6'd60: q6=9'd453;
   6'd61: q6=9'd456;
   6'd62: q6=9'd460;
   6'd63: q6=9'd480;
   default:q6=0;
  endcase
 endfunction
 always_comb begin
  qr=q5(pixel[15:11]);qg=q6(pixel[10:5]);qb=q5(pixel[4:0]);
  {r,g,b}=0;
  if(active) begin
   if(enable) begin
    r=qr[8:5]+4'({1'b0,threshold}<qr[4:0]);
    g=qg[8:5]+4'({1'b0,threshold}<qg[4:0]);
    b=qb[8:5]+4'({1'b0,threshold}<qb[4:0]);
   end else {r,g,b}={pixel[15:12],pixel[10:7],pixel[4:1]};
  end
 end
endmodule