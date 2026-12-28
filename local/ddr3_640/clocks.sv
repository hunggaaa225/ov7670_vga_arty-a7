`timescale 1ns/1ps
module clocks(input wire clk,output wire clk100,clk25,clk200,locked,reset_n);
 wire ci,fb,fbb,c25,c200;
 IBUF ib(.I(clk),.O(ci));
 BUFG bg100(.I(ci),.O(clk100));
 MMCME2_BASE #(.CLKIN1_PERIOD(10.0),.CLKFBOUT_MULT_F(10.0),
  .CLKOUT0_DIVIDE_F(40.0),.CLKOUT1_DIVIDE(5),.DIVCLK_DIVIDE(1)) mm(
  .CLKIN1(clk100),.CLKFBIN(fbb),.RST(1'b0),.PWRDWN(1'b0),
  .CLKFBOUT(fb),.CLKOUT0(c25),.CLKOUT1(c200),.LOCKED(locked));
 BUFG bgfb(.I(fb),.O(fbb));
 BUFG bg25(.I(c25),.O(clk25));
 BUFG bg200(.I(c200),.O(clk200));
 logic [15:0] startup=0;
 always_ff @(posedge clk100) begin
  if(!locked) startup<=0;
  else if(!(&startup)) startup<=startup+1'b1;
 end
 assign reset_n=&startup;
endmodule
