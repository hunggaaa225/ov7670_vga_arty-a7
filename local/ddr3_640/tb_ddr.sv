`timescale 1ns/1ps
module tb_ddr;
 logic clk=0,pixel_clk=0,rst_n=0;
 always #6 clk=~clk;
 always #20 pixel_clk=~pixel_clk;
 logic [129:0] fifo_data=0;
 logic fifo_empty=1;
 wire fifo_rd;
 wire line_req,line_ack,req_epoch,ack_epoch,ack_good,line_we;
 wire [8:0] req_y,ack_y;
 wire [7:0] line_wa;
 wire [127:0] line_wd;
 wire video_valid,fault;
 wire [27:0] awaddr,araddr;
 wire awvalid,wvalid,wlast,bready,arvalid,rready;
 logic awready=0,wready=0,bvalid=0,arready=0,rvalid=0,rlast=0;
 logic [1:0] bresp=0,rresp=0;
 wire [127:0] wdata;
 logic [127:0] rdata=0;
 wire hs,vs,active;
 wire [9:0] x,y;
 wire [3:0] r,g,b;
 wire ho,vo,view_fault;
 ddr_video dut(.*);
 vga_sync timing(.clk_25(pixel_clk),.rst_n(rst_n),.h_sync(hs),.v_sync(vs),.active(active),.pixel_x(x),.pixel_y(y));
 video_lines display(.clk(pixel_clk),.rst_n(rst_n),.active(active),.hs(hs),.vs(vs),.x(x),.y(y),
  .dither_en(1'b0),.gradient_en(1'b0),.bars_en(1'b0),.video_valid(video_valid),
  .ui_clk(clk),.line_we(line_we),.line_wa(line_wa),.line_wd(line_wd),
  .line_req(line_req),.req_y(req_y),.req_epoch(req_epoch),.line_ack(line_ack),
  .ack_good(ack_good),.ack_y(ack_y),.ack_epoch(ack_epoch),
  .r(r),.g(g),.b(b),.h_out(ho),.v_out(vo),.fault(view_fault));
 logic [127:0] memory[0:196607];
 int seeds[0:2]='{0,0,0};
 int wi,ri,wb,rb,wbeats=0,rbeats=0;
 bit wbusy=0,rbusy=0;
 int write_checks=0,read_checks=0,pixel_checks=0,commits=0;
 bit allow_fault=0;
 function automatic logic [15:0] source_pixel(input int xx,yy,seed);
  return {5'(xx^seed),6'(yy^(seed*7)),5'(xx+yy+seed*3)};
 endfunction
 function automatic logic [127:0] source_word(input int word_index,seed);
  logic [127:0] v;
  int index;
  for(int j=0;j<8;j++) begin
   index=word_index*8+j;v[j*16+:16]=source_pixel(index%640,index/640,seed);
  end
  return v;
 endfunction
 // AXI memory model with randomized independent AW/W/AR and R gaps. Every
 // write is checked against source coordinates, not against the DUT address math.
 always @(posedge clk) if(rst_n) begin
  if(dut.commit) commits++;
  if(awvalid && awready) begin
   if(wbusy || bvalid) $fatal(1,"overlapping write transaction");
   if(awaddr[7:0]!=0 || awaddr>=28'h300000 || awaddr[19:0]>=614400) $fatal(1,"bad AW address %h",awaddr);
   wi=awaddr>>4;wb=awaddr>>20;wbeats=0;wbusy=1;
  end
  if(wvalid && wready) begin
   if(!wbusy || wlast!=(wbeats==15)) $fatal(1,"write protocol");
   if(video_valid && wb==dut.display_bank) $fatal(1,"overwriting displayed frame");
   if(dut.pending_valid && wb==dut.pending_bank) $fatal(1,"overwriting pending frame");
   if((wi%65536)==0) seeds[wb]=wdata[15:11];
   if(wdata!==source_word(wi%65536,seeds[wb])) $fatal(1,"write pixel data mismatch at %h",wi);
   memory[wi]=wdata;wi++;wbeats++;write_checks++;
   if(wlast) begin wbusy=0;bvalid<=1;end
  end
  if(bvalid && bready) bvalid<=0;
  if(arvalid && arready) begin
   if(rbusy || rvalid) $fatal(1,"overlapping read transaction");
   if(araddr[7:0]!=0 || araddr>=28'h300000 || araddr[19:0]>=614400) $fatal(1,"bad AR address");
   ri=araddr>>4;rb=araddr>>20;rbeats=0;rbusy=1;
  end
  if(rvalid && rready) begin
   rvalid<=0;read_checks++;ri++;rbeats++;
   if(rlast) rbusy=0;
  end
 end
 always @(negedge clk) if(rst_n) begin
  awready<=!wbusy && !bvalid && $urandom_range(0,1);
  wready<=wbusy && $urandom_range(0,1);
  arready<=!rbusy && !rvalid && $urandom_range(0,1);
  if(rbusy && !rvalid && $urandom_range(0,2)!=0) begin
   rdata<=memory[ri];rlast<=(rbeats==15);rvalid<=1;
  end
 end
 task automatic offer(input logic [129:0] word_data);
  @(negedge clk);fifo_data=word_data;fifo_empty=0;
  do @(posedge clk);while(!fifo_rd);
  @(negedge clk);fifo_empty=1;
 endtask
 task automatic send_frame(input int seed);
  for(int i=0;i<38400;i++) offer({(i==38399),(i==0),source_word(i,seed)});
 endtask
 logic expected_active=0,expected_h=1,expected_v=1;
 logic [15:0] expected_pixel=0;
 int display_seed=0;
 bit checking_video=0;
 // Predict output using incoming raster coordinates and the frame selected at
 // the beginning of each active frame; any mid-frame change is detected.
 always @(posedge pixel_clk) begin
  if(rst_n) begin
   #1;
   if(expected_active && checking_video) begin
    if({r,g,b}!=={expected_pixel[15:12],expected_pixel[10:7],expected_pixel[4:1]})
     $fatal(1,"display mismatch check %d got %h expected %h",pixel_checks,{r,g,b},{expected_pixel[15:12],expected_pixel[10:7],expected_pixel[4:1]});
    pixel_checks++;
   end
   if(!allow_fault && (view_fault || fault)) $fatal(1,"unexpected stream fault");
  end
 end
 // View input is sampled before NBA updates from vga_sync. Output is two
 // registers from that point; retain one previous sample for post-edge checking.
 logic stage_active=0;
 logic [15:0] stage_pixel=0;
 always @(posedge pixel_clk) if(rst_n) begin
  if(active && x==0 && y==0) begin
   display_seed=video_valid?seeds[dut.display_bank]:0;
   checking_video=(display_seed!=0);
  end
  expected_active=stage_active;
  expected_pixel=stage_pixel;
  stage_active=active;
  stage_pixel=source_pixel(x,y,display_seed);
 end
 initial begin
  #101;rst_n=1;
  // A truncated unpublished frame is followed by a new SOF: recover without
  // publishing incomplete data, including a partial 16-beat burst.
  for(int i=0;i<37;i++) offer({1'b0,(i==0),source_word(i,1)});
  send_frame(2);
  wait(commits==1);
  wait(video_valid);
  // Write newer frames while the first remains displayed; old pending frames
  // may be replaced, but the displayed frame must remain immutable.
  send_frame(3);send_frame(4);send_frame(5);
  wait(commits==4);
  wait(pixel_checks>=614400);
  allow_fault=1;bresp=2;
  send_frame(6);
  wait(!dut.writing && dut.ws==0);
  repeat(10) @(posedge clk);
  if(commits!=4 || !fault) $fatal(1,"bad write response published a frame or lost error");
  bresp=0;send_frame(7);wait(commits==5);
  // Invalid read responses must invalidate the complete line, not display it.
  checking_video=0;rresp=2;
  wait(dut.rs==0);wait(dut.rs==1);wait(dut.rs==2);wait(dut.rs==0);
  #1;if(ack_good || !fault) $fatal(1,"read error not reported");
  $display("PASS DDR: %d write beats, %d read beats, %d display pixels; complete-frame ownership and stalled AXI",write_checks,read_checks,pixel_checks);
  $display("PASS DDR FAULTS: AXI write error does not publish, next frame recovers, read error invalidates line");
  $finish;
 end
 initial begin #90000000;$fatal(1,"timeout");end
endmodule
