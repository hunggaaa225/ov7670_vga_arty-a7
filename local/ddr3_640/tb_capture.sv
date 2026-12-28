`timescale 1ns/1ps
module tb_capture;
 logic pclk=0,ui_clk=0,rst_n=0,vsync=0,href=0;
 logic [7:0] d=0;
 wire [129:0] din,dout;
 wire we,full,empty,wr_busy,rd_busy,fault;
 logic drain=1;
 wire rd_en=drain && !empty && !rd_busy;
 int received=0,seed=1;
 bit check_data=1;
 always #14 pclk=~pclk;
 always #6 ui_clk=~ui_clk;
 capture_rgb565 cap(.pclk(pclk),.rst_n(rst_n && !wr_busy),.vsync(vsync),.href(href),
  .d(d),.full(full),.fifo_data(din),.fifo_we(we),.fault(fault));
 xpm_fifo_async #(.FIFO_MEMORY_TYPE("block"),.FIFO_WRITE_DEPTH(1024),
  .WRITE_DATA_WIDTH(130),.READ_DATA_WIDTH(130),.READ_MODE("fwft"),.FIFO_READ_LATENCY(0),
  .CDC_SYNC_STAGES(2),.DOUT_RESET_VALUE("0"),.ECC_MODE("no_ecc"),.USE_ADV_FEATURES("0000")) fifo(
  .rst(!rst_n),.wr_clk(pclk),.rd_clk(ui_clk),.din(din),.wr_en(we && !wr_busy),
  .rd_en(rd_en),.dout(dout),.full(full),.empty(empty),.wr_rst_busy(wr_busy),.rd_rst_busy(rd_busy),
  .sleep(1'b0),.injectsbiterr(1'b0),.injectdbiterr(1'b0));
 function automatic logic [15:0] pixel(input int xx,yy);
  return 16'((xx*73)^(yy*619)^(xx*yy*3)^(seed*16'h9e37));
 endfunction
 always @(posedge ui_clk) if(rd_en) begin
  if(check_data) begin
   if(dout[128]!=(received==0) || dout[129]!=(received==38399)) $fatal(1,"frame tags");
   for(int j=0;j<8;j++)
    if(dout[j*16+:16]!==pixel((received*8+j)%640,(received*8+j)/640)) $fatal(1,"capture/FIFO pixel mismatch %d",received*8+j);
  end
  received++;
 end
 task automatic tick(input bit vv,hh,input logic [7:0] dd);
  @(negedge pclk);vsync=vv;href=hh;d=dd;
 endtask
 task automatic line(input int yy,input int count=640);
  logic [15:0] v;
  for(int xx=0;xx<count;xx++) begin v=pixel(xx,yy);tick(0,1,v[15:8]);tick(0,1,v[7:0]);end
  tick(0,0,0);tick(0,0,0);
 endtask
 task automatic frame_start;
  tick(1,0,0);tick(1,0,0);tick(0,0,0);
 endtask
 initial begin
  repeat(30) @(negedge pclk);rst_n=1;
  wait(!wr_busy && !rd_busy);repeat(30) @(negedge pclk);
  line(0);repeat(10) @(negedge pclk);if(received!=0) $fatal(1,"writes before first frame");
  frame_start();for(int yy=0;yy<480;yy++) line(yy);
  wait(received==38400);if(fault) $fatal(1,"unexpected fault");
  // Force overflow: it must latch a fault, abandon the rest of the frame,
  // and recover cleanly from the next frame after the FIFO has drained.
  check_data=0;drain=0;frame_start();for(int yy=0;yy<20;yy++) line(yy);
  if(!fault) $fatal(1,"overflow not reported");
  drain=1;wait(empty);repeat(50) @(negedge pclk);
  received=0;check_data=1;seed=2;
  frame_start();for(int yy=0;yy<480;yy++) line(yy);
  wait(received==38400);
  check_data=0;frame_start();line(0,639);repeat(10) @(negedge pclk);
  if(!cap.bad) $fatal(1,"short line accepted");
  $display("PASS CAPTURE: 614400 source pixels through vendor asynchronous FIFO; overflow recovery and malformed line rejection");$finish;
 end
 initial begin #60000000;$fatal(1,"timeout");end
endmodule
