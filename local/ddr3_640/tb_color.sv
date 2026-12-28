`timescale 1ns/1ps
module tb_color;
 logic [15:0] pixel;
 logic [1:0] x,y;
 logic enable=1,active=1;
 wire [3:0] r,g,b;
 int matrix[0:15]='{0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5};
 rgb565_dither dut(.*);
 function automatic int expected(input int v,den,t);
  int n,q,rem;
  n=v*15;q=n/den;rem=n%den;
  return q+((rem*32>(2*t+1)*den)?1:0);
 endfunction
 initial begin
  for(int p=0;p<65536;p++) begin
   pixel=16'(p);enable=0;#1;
   if({r,g,b}!=={pixel[15:12],pixel[10:7],pixel[4:1]}) $fatal(1,"bypass");
   enable=1;
   for(int t=0;t<16;t++) begin
    x=2'(t%4);y=2'(t/4);#1;
    if(r!=expected((p>>11)&31,31,matrix[t]) || g!=expected((p>>5)&63,63,matrix[t]) || b!=expected(p&31,31,matrix[t]))
     $fatal(1,"quantization p=%h t=%d got=%h%h%h",pixel,t,r,g,b);
   end
  end
  active=0;#1;if({r,g,b}!==12'd0) $fatal(1,"blanking");
  $display("PASS COLOR: all 65536 RGB565 values at all 16 dither positions, plus bypass/blanking");$finish;
 end
endmodule
