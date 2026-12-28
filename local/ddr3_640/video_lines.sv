`timescale 1ns/1ps
module video_lines(
 input logic clk,rst_n,active,hs,vs,
 input logic [9:0] x,y,
 input logic dither_en,gradient_en,bars_en,video_valid,
 input logic ui_clk,line_we,
 input logic [7:0] line_wa,
 input logic [127:0] line_wd,
 output logic line_req,
 output logic [8:0] req_y,
 output logic req_epoch,
 input logic line_ack,ack_good,
 input logic [8:0] ack_y,
 input logic ack_epoch,
 output logic [3:0] r,g,b,
 output logic h_out,v_out,fault
);
 (* ram_style="block" *) logic [127:0] mem[0:159];
 logic [7:0] ra;
 logic [127:0] rd;
 always_ff @(posedge ui_clk) if(line_we) mem[line_wa]<=line_wd;
 always_ff @(posedge clk) rd<=mem[ra];
 (* ASYNC_REG="TRUE" *) logic ack_meta,ack_sync,vid_meta,vid_sync;
 logic ack_seen,vs_d,epoch;
 logic [8:0] tag_y[0:1];
 logic [1:0] tag_epoch,tag_valid;
 wire have_line=tag_valid[y[0]] && tag_y[y[0]]==y[8:0] && tag_epoch[y[0]]==epoch;
 logic [2:0] lane1,lane2;
 logic [9:0] x1,x2,y1,y2;
 logic [1:0] ap,hp,vp,goodp,dp,gp,bp;
 logic [15:0] pixel;
 logic [5:0] ramp;
 always_ff @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
   ack_meta<=0;ack_sync<=0;vid_meta<=0;vid_sync<=0;ack_seen<=0;
   line_req<=0;req_y<=0;req_epoch<=0;vs_d<=1;epoch<=0;
   tag_valid<=0;tag_epoch<=0;tag_y[0]<=0;tag_y[1]<=0;fault<=0;
   ra<=0;lane1<=0;lane2<=0;x1<=0;x2<=0;y1<=0;y2<=0;
   ap<=0;hp<=3;vp<=3;goodp<=0;dp<=0;gp<=0;bp<=0;
  end else begin
   ack_meta<=line_ack;ack_sync<=ack_meta;vid_meta<=video_valid;vid_sync<=vid_meta;vs_d<=vs;
   if(ack_sync!=ack_seen) begin
    ack_seen<=ack_sync;tag_y[ack_y[0]]<=ack_y;tag_epoch[ack_y[0]]<=ack_epoch;
    tag_valid[ack_y[0]]<=ack_good;
   end
   if(vs_d && !vs) begin
    epoch<=~epoch;tag_valid<=0;
    if(ack_sync==line_req) begin req_y<=0;req_epoch<=~epoch;line_req<=~line_req;end
    else if(vid_sync) fault<=1;
   end else if(active && x==0 && y<479) begin
    if(ack_sync==line_req) begin req_y<=y[8:0]+1'b1;req_epoch<=epoch;line_req<=~line_req;end
    else if(vid_sync) fault<=1;
   end
   if(active && !have_line && vid_sync) fault<=1;
   ra<=active ? ((y[0]?8'd80:8'd0)+8'(x>>3)) : 8'd0;
   lane1<=x[2:0];lane2<=lane1;x1<=x;x2<=x1;y1<=y;y2<=y1;
   ap<={ap[0],active};hp<={hp[0],hs};vp<={vp[0],vs};goodp<={goodp[0],have_line};
   dp<={dp[0],dither_en};gp<={gp[0],gradient_en};bp<={bp[0],bars_en};
  end
 end
 always_comb begin
  pixel=goodp[1]?rd[lane2*16+:16]:16'h0000;
  ramp=(x2<512)?x2[8:3]:6'd63;
  if(gp[1]) begin
   if(y2<120) pixel={ramp[5:1],11'd0};
   else if(y2<240) pixel={5'd0,ramp,5'd0};
   else if(y2<360) pixel={11'd0,ramp[5:1]};
   else pixel={ramp[5:1],ramp,ramp[5:1]};
  end
  if(bp[1]) begin
   if(x2<80) pixel=16'hffff;
   else if(x2<160) pixel=16'hffe0;
   else if(x2<240) pixel=16'h07ff;
   else if(x2<320) pixel=16'h07e0;
   else if(x2<400) pixel=16'hf81f;
   else if(x2<480) pixel=16'hf800;
   else if(x2<560) pixel=16'h001f;
   else pixel=0;
  end
 end
 rgb565_dither color(.pixel(pixel),.x(x2[1:0]),.y(y2[1:0]),.enable(dp[1]),
  .active(ap[1]),.r(r),.g(g),.b(b));
 assign h_out=hp[1];
 assign v_out=vp[1];
endmodule
