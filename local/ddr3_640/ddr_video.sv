`timescale 1ns/1ps
// Three frame slots, 1 MiB apart. Only complete, successful AXI writes are
// published; the display owns one slot for an entire VGA frame.
module ddr_video(
 input logic clk,rst_n,
 input logic [129:0] fifo_data,
 input logic fifo_empty,
 output logic fifo_rd,
 input logic line_req,
 input logic [8:0] req_y,
 input logic req_epoch,
 output logic line_ack,ack_good,
 output logic [8:0] ack_y,
 output logic ack_epoch,
 output logic line_we,
 output logic [7:0] line_wa,
 output logic [127:0] line_wd,
 output logic video_valid,fault,
 output logic [27:0] awaddr,
 output logic awvalid,
 input logic awready,
 output logic [127:0] wdata,
 output logic wvalid,wlast,
 input logic wready,
 input logic bvalid,
 input logic [1:0] bresp,
 output logic bready,
 output logic [27:0] araddr,
 output logic arvalid,
 input logic arready,
 input logic [127:0] rdata,
 input logic rvalid,rlast,
 input logic [1:0] rresp,
 output logic rready
);
 typedef enum logic [1:0] {COLLECT,WADDR,WDATA,WRESP} wstate_t;
 typedef enum logic [1:0] {RIDLE,RADDR,RDATA} rstate_t;
 wstate_t ws;
 rstate_t rs;
 logic [127:0] burst [0:15];
 logic [3:0] fill_count,send_count;
 logic [15:0] frame_words;
 logic [19:0] write_offset;
 logic writing,block_last,frame_bad,write_fault,read_fault,commit;
 logic [1:0] write_bank,display_bank,pending_bank;
 logic pending_valid;
 (* ASYNC_REG="TRUE" *) logic req_meta,req_sync;
 logic [1:0] read_bank;
 logic [8:0] read_y;
 logic read_epoch,request_saved,line_bad;
 logic [6:0] read_count;
 logic [3:0] burst_read;
 logic [19:0] read_offset;
 wire adopt=(rs==RIDLE && req_sync!=line_ack && req_y==0);
 function automatic logic [1:0] free_bank(input logic [1:0] disp,pend,input logic pv);
  if(disp!=0 && (!pv || pend!=0)) free_bank=0;
  else if(disp!=1 && (!pv || pend!=1)) free_bank=1;
  else free_bank=2;
 endfunction
 assign fault=write_fault|read_fault;
 // commit is a one-cycle mailbox to the ownership manager. Do not accept
 // the next SOF until that mailbox has updated the pending slot.
 assign fifo_rd=(ws==COLLECT && !fifo_empty && !commit);
 assign awaddr={6'd0,write_bank,write_offset};
 assign awvalid=(ws==WADDR);
 assign wdata=burst[send_count];
 assign wvalid=(ws==WDATA);
 assign wlast=(send_count==15);
 assign bready=(ws==WRESP);
 assign araddr={6'd0,read_bank,read_offset};
 assign arvalid=(rs==RADDR);
 assign rready=(rs==RDATA);
 always_ff @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin req_meta<=0;req_sync<=0;end
  else begin req_meta<=line_req;req_sync<=req_meta;end
 end
 always_ff @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin display_bank<=1;pending_bank<=2;pending_valid<=0;video_valid<=0;end
  else begin
   if(adopt && pending_valid) begin
    display_bank<=pending_bank;pending_valid<=0;video_valid<=1;
   end
   // If adoption and publication coincide, display the older complete frame
   // and retain the new complete frame for the next VGA frame boundary.
   if(commit) begin pending_bank<=write_bank;pending_valid<=1;end
  end
 end
 always_ff @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
   ws<=COLLECT;fill_count<=0;send_count<=0;frame_words<=0;write_offset<=0;
   writing<=0;block_last<=0;frame_bad<=0;write_fault<=0;commit<=0;write_bank<=0;
  end else begin
   commit<=0;
   case(ws)
    COLLECT: if(fifo_rd) begin
     if(fifo_data[128]) begin
      write_bank<=free_bank(display_bank,pending_bank,pending_valid);
      write_offset<=0;frame_words<=1;writing<=1;frame_bad<=0;
      burst[0]<=fifo_data[127:0];fill_count<=1;block_last<=0;
      if(fifo_data[129]) begin writing<=0;write_fault<=1;end
     end else if(writing) begin
      if(fifo_data[129]!=(frame_words==38399) || frame_words>=38400) begin
       writing<=0;fill_count<=0;write_fault<=1;
      end else begin
       burst[fill_count]<=fifo_data[127:0];frame_words<=frame_words+1'b1;
       if(fill_count==15) begin
        fill_count<=0;send_count<=0;block_last<=fifo_data[129];ws<=WADDR;
       end else fill_count<=fill_count+1'b1;
      end
     end
    end
    WADDR: if(awready) ws<=WDATA;
    WDATA: if(wready) begin
     if(send_count==15) ws<=WRESP;
     else send_count<=send_count+1'b1;
    end
    WRESP: if(bvalid) begin
     if(bresp!=0) begin frame_bad<=1;write_fault<=1;end
     if(block_last) begin
      if(!frame_bad && bresp==0) commit<=1;
      writing<=0;
     end
     write_offset<=write_offset+20'd256;ws<=COLLECT;
    end
   endcase
  end
 end
 always_ff @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
   rs<=RIDLE;line_ack<=0;ack_good<=0;ack_y<=0;ack_epoch<=0;
   read_bank<=0;read_y<=0;read_epoch<=0;request_saved<=0;
   read_count<=0;burst_read<=0;read_offset<=0;line_bad<=0;read_fault<=0;
   line_we<=0;line_wa<=0;line_wd<=0;
  end else begin
   line_we<=0;
   case(rs)
    RIDLE: if(req_sync!=line_ack) begin
     read_y<=req_y;read_epoch<=req_epoch;request_saved<=req_sync;
     read_bank<=(req_y==0 && pending_valid)?pending_bank:display_bank;
     read_offset<=20'(req_y)*20'd1280;read_count<=0;burst_read<=0;line_bad<=0;
     if(req_y<480 && (video_valid || (req_y==0 && pending_valid))) rs<=RADDR;
     else begin line_ack<=req_sync;ack_good<=0;ack_y<=req_y;ack_epoch<=req_epoch;end
    end
    RADDR: if(arready) rs<=RDATA;
    RDATA: if(rvalid) begin
     line_we<=1;line_wa<=(read_y[0]?8'd80:8'd0)+8'(read_count);line_wd<=rdata;
     if(rresp!=0 || rlast!=(burst_read==15)) begin line_bad<=1;read_fault<=1;end
     if(burst_read==15) begin
      burst_read<=0;
      if(read_count==79) begin
       rs<=RIDLE;line_ack<=request_saved;ack_y<=read_y;ack_epoch<=read_epoch;
       ack_good<=!line_bad && rresp==0 && rlast;
      end else begin read_offset<=read_offset+20'd256;rs<=RADDR;end
     end else burst_read<=burst_read+1'b1;
     read_count<=read_count+1'b1;
    end
   endcase
  end
 end
endmodule
