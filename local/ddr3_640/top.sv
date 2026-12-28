`timescale 1ns/1ps
// DDR3 full VGA RGB565; SW0 dither, SW2 sensor bars, SW3 gradient.
module top(
 input logic clk,btnC,btnR,
 input logic [3:0] sw,
 output logic [3:0] vga_r,vga_g,vga_b,
 output logic vga_hs,vga_vs,
 input logic ov_pclk,ov_href,ov_vsync,
 input logic [7:0] ov_d,
 output logic ov_xclk,ov_pwdn,ov_reset_n,ov_sioc,
 inout wire ov_siod,
 output logic [3:0] led,
 inout wire [15:0] ddr3_dq,
 inout wire [1:0] ddr3_dqs_n,ddr3_dqs_p,
 output wire [13:0] ddr3_addr,
 output wire [2:0] ddr3_ba,
 output wire ddr3_ras_n,ddr3_cas_n,ddr3_we_n,ddr3_reset_n,
 output wire [0:0] ddr3_ck_p,ddr3_ck_n,ddr3_cke,ddr3_cs_n,ddr3_odt,
 output wire [1:0] ddr3_dm
);
 logic clk_25,locked,rst_n,resend,test_en,cfg_done;
 logic siod_out,siod_oe,write_scl,read_scl,read_oe,verify_done,verify_pass;
 logic pattern_saved;
 logic [4:0] failed_index;
 (* MARK_DEBUG="TRUE" *) logic [183:0] read_values;
 sccb_verify u_verify(.clk(clk_25),.rst_n(rst_n),.enable(cfg_done),.sda(ov_siod),
  .pattern(pattern_saved),.scl(read_scl),.oe(read_oe),.done(verify_done),.pass(verify_pass),
  .failed_index(failed_index),.values(read_values));
 assign ov_sioc=cfg_done?read_scl:write_scl;
 (* ASYNC_REG="TRUE" *) logic [3:0] sw_meta,sw_sync;
 always_ff @(posedge clk_25) if(!cfg_done) pattern_saved<=sw_sync[2];
 wire clk100,clk200,power_reset_n;
 clocks u_clocks(.clk(clk),.clk100(clk100),.clk25(clk_25),.clk200(clk200),
  .locked(locked),.reset_n(power_reset_n));
 assign rst_n=locked;
 always_ff @(posedge clk_25 or negedge rst_n) begin
  if(!rst_n) begin sw_meta<=0;sw_sync<=0;end
  else begin sw_meta<=sw;sw_sync<=sw_meta;end
 end
 debounce u_btn0(.clk(clk_25),.rst_n(rst_n),.btn_in(btnC),.btn_out(),.btn_rise(resend),.btn_fall());
 debounce u_btn1(.clk(clk_25),.rst_n(rst_n),.btn_in(btnR),.btn_out(test_en),.btn_rise(),.btn_fall());
 assign ov_siod=(cfg_done?read_oe:siod_oe) ? 1'b0 : 1'bz;
 ov7670_controller u_cam_ctrl(.clk(clk_25),.rst_n(rst_n),.resend(resend),
  .test_pattern(sw_sync[2]),.cfg_done(cfg_done),.xclk(ov_xclk),.cam_rst_n(ov_reset_n),
  .pwdn(ov_pwdn),.sioc(write_scl),.siod_out(siod_out),.siod_oe(siod_oe));

 wire ui_clk,ui_sync_rst,calib;
 (* ASYNC_REG="TRUE" *) logic ui_meta,ui_reset_n,cam_meta,cam_reset_n,view_meta,view_reset_n;
 wire ready_base=power_reset_n && !ui_sync_rst && calib && cfg_done;
 always_ff @(posedge ui_clk or negedge ready_base) begin
  if(!ready_base) begin ui_meta<=0;ui_reset_n<=0;end
  else begin ui_meta<=1;ui_reset_n<=ui_meta;end
 end
 always_ff @(posedge ov_pclk or negedge ui_reset_n) begin
  if(!ui_reset_n) begin cam_meta<=0;cam_reset_n<=0;end
  else begin cam_meta<=1;cam_reset_n<=cam_meta;end
 end
 always_ff @(posedge clk_25 or negedge ui_reset_n) begin
  if(!ui_reset_n) begin view_meta<=0;view_reset_n<=0;end
  else begin view_meta<=1;view_reset_n<=view_meta;end
 end
 wire [129:0] fifo_in,fifo_out;
 wire fifo_we,fifo_rd,fifo_full,fifo_empty,wr_busy,rd_busy,cap_fault;
 capture_rgb565 cap(.pclk(ov_pclk),.rst_n(cam_reset_n && !wr_busy),
  .vsync(ov_vsync),.href(ov_href),.d(ov_d),.full(fifo_full),
  .fifo_data(fifo_in),.fifo_we(fifo_we),.fault(cap_fault));
 xpm_fifo_async #(.FIFO_MEMORY_TYPE("block"),.FIFO_WRITE_DEPTH(1024),
  .WRITE_DATA_WIDTH(130),.READ_DATA_WIDTH(130),.READ_MODE("fwft"),
  .FIFO_READ_LATENCY(0),.CDC_SYNC_STAGES(2),.DOUT_RESET_VALUE("0"),
  .ECC_MODE("no_ecc"),.USE_ADV_FEATURES("0000"),.WAKEUP_TIME(0)) camera_fifo(
  .rst(!cam_reset_n),.wr_clk(ov_pclk),.rd_clk(ui_clk),.din(fifo_in),
  .wr_en(fifo_we && !wr_busy),.rd_en(fifo_rd && !rd_busy),.dout(fifo_out),
  .full(fifo_full),.empty(fifo_empty),.wr_rst_busy(wr_busy),.rd_rst_busy(rd_busy),
  .sleep(1'b0),.injectsbiterr(1'b0),.injectdbiterr(1'b0));
 wire line_req,line_ack,req_epoch,ack_epoch,ack_good,line_we;
 wire [8:0] req_y,ack_y;
 wire [7:0] line_wa;
 wire [127:0] line_wd;
 wire video_valid,memory_fault,view_fault;
 wire [27:0] awaddr,araddr;
 wire [127:0] wdata,rdata;
 wire awvalid,awready,wvalid,wready,wlast,bvalid,bready;
 wire arvalid,arready,rvalid,rready,rlast;
 wire [1:0] bresp,rresp;
 ddr_video engine(.clk(ui_clk),.rst_n(ui_reset_n),.fifo_data(fifo_out),
  .fifo_empty(fifo_empty || rd_busy),.fifo_rd(fifo_rd),
  .line_req(line_req),.req_y(req_y),.req_epoch(req_epoch),.line_ack(line_ack),
  .ack_good(ack_good),.ack_y(ack_y),.ack_epoch(ack_epoch),
  .line_we(line_we),.line_wa(line_wa),.line_wd(line_wd),
  .video_valid(video_valid),.fault(memory_fault),
  .awaddr(awaddr),.awvalid(awvalid),.awready(awready),
  .wdata(wdata),.wvalid(wvalid),.wlast(wlast),.wready(wready),
  .bvalid(bvalid),.bresp(bresp),.bready(bready),
  .araddr(araddr),.arvalid(arvalid),.arready(arready),
  .rdata(rdata),.rvalid(rvalid),.rlast(rlast),.rresp(rresp),.rready(rready));
 wire hs,vs,active;
 wire [9:0] x,y;
 vga_sync timing(.clk_25(clk_25),.rst_n(rst_n),.h_sync(hs),.v_sync(vs),
  .active(active),.pixel_x(x),.pixel_y(y));
 video_lines display(.clk(clk_25),.rst_n(view_reset_n),.active(active),.hs(hs),.vs(vs),
  .x(x),.y(y),.dither_en(sw_sync[0]),.gradient_en(sw_sync[3]),.bars_en(test_en),
  .video_valid(video_valid),.ui_clk(ui_clk),.line_we(line_we),.line_wa(line_wa),
  .line_wd(line_wd),.line_req(line_req),.req_y(req_y),.req_epoch(req_epoch),
  .line_ack(line_ack),.ack_good(ack_good),.ack_y(ack_y),.ack_epoch(ack_epoch),
  .r(vga_r),.g(vga_g),.b(vga_b),.h_out(vga_hs),.v_out(vga_vs),.fault(view_fault));
 (* ASYNC_REG="TRUE" *) logic [3:0] status_meta,status_sync;
 always_ff @(posedge clk_25 or negedge rst_n) begin
  if(!rst_n) begin status_meta<=0;status_sync<=0;end
  else begin
   status_meta<={cap_fault,memory_fault,video_valid,calib};
   status_sync<=status_meta;
  end
 end
 assign led={status_sync[3]|status_sync[2]|view_fault|(verify_done&&!verify_pass),status_sync[1],status_sync[0],cfg_done};
 ddr3_mig memory(
.ddr3_dq(ddr3_dq),.ddr3_dqs_n(ddr3_dqs_n),.ddr3_dqs_p(ddr3_dqs_p),.ddr3_addr(ddr3_addr),.ddr3_ba(ddr3_ba),.ddr3_ras_n(ddr3_ras_n),.ddr3_cas_n(ddr3_cas_n),.ddr3_we_n(ddr3_we_n),.ddr3_reset_n(ddr3_reset_n),.ddr3_ck_p(ddr3_ck_p),.ddr3_ck_n(ddr3_ck_n),.ddr3_cke(ddr3_cke),.ddr3_cs_n(ddr3_cs_n),.ddr3_dm(ddr3_dm),.ddr3_odt(ddr3_odt),
 .sys_clk_i(clk100),.clk_ref_i(clk200),.sys_rst(power_reset_n),
 .ui_clk(ui_clk),.ui_clk_sync_rst(ui_sync_rst),.init_calib_complete(calib),.aresetn(ui_reset_n),
 .app_sr_req(1'b0),.app_ref_req(1'b0),.app_zq_req(1'b0),
 .s_axi_awid(4'd0),.s_axi_awaddr(awaddr),.s_axi_awlen(8'd15),.s_axi_awsize(3'd4),
 .s_axi_awburst(2'b01),.s_axi_awlock(1'b0),.s_axi_awcache(4'b0011),
 .s_axi_awprot(3'd0),.s_axi_awqos(4'd0),.s_axi_awvalid(awvalid),.s_axi_awready(awready),
 .s_axi_wdata(wdata),.s_axi_wstrb(16'hffff),.s_axi_wlast(wlast),.s_axi_wvalid(wvalid),.s_axi_wready(wready),
 .s_axi_bresp(bresp),.s_axi_bvalid(bvalid),.s_axi_bready(bready),
 .s_axi_arid(4'd1),.s_axi_araddr(araddr),.s_axi_arlen(8'd15),.s_axi_arsize(3'd4),
 .s_axi_arburst(2'b01),.s_axi_arlock(1'b0),.s_axi_arcache(4'b0011),
 .s_axi_arprot(3'd0),.s_axi_arqos(4'd0),.s_axi_arvalid(arvalid),.s_axi_arready(arready),
 .s_axi_rdata(rdata),.s_axi_rresp(rresp),.s_axi_rlast(rlast),.s_axi_rvalid(rvalid),.s_axi_rready(rready)
 );
endmodule
