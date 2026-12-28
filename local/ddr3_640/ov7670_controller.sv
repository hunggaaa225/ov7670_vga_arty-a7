`timescale 1ns/1ps
// =============================================================================
// ov7670_controller.sv  -  Camera initialisation FSM + Register ROM
// =============================================================================
// Chuc nang:
//   1. Giu camera reset trong INIT_DELAY chu ky sau power-on.
//   2. Gui tung entry trong register ROM qua sccb_master.
//   3. Sau soft-reset (reg 0x12=0x80) cho them RESET_DELAY.
//   4. Giua cac register cho INTER_DELAY.
//   5. Phat `cfg_done` khi xong toan bo.
//
// Fix Vivado 2022: khong duoc viet rom(x)[15:8] truc tiep trong always_ff.
// Giai phap: dung wire rom_out lay ket qua combinational, roi assign vao FF.
// =============================================================================
module ov7670_controller #(
    parameter int INIT_DELAY  = 500_000,
    parameter int RESET_DELAY = 125_000,
    parameter int INTER_DELAY = 5_000
) (
    input  logic clk,
    input  logic rst_n,
    input  logic resend,
    input logic test_pattern,
    output logic cfg_done,
    output logic xclk,
    output logic cam_rst_n,
    output logic pwdn,
    output logic sioc,
    output logic siod_out,
    output logic siod_oe
);

    // =========================================================================
    // Register ROM
    // =========================================================================
    localparam int NUM_ENTRIES = 174;

    logic pattern_latched;
    // Reference VGA initialization, then explicit RGB565 format override.
    // Automatic processing is enabled only after the complete table.
    function automatic logic [15:0] rom(input logic [7:0] i);
        case(i)
            8'd0: return 16'h1280;
            8'd1: return 16'h1183;
            8'd2: return 16'h3A04;
            8'd3: return 16'h1200;
            8'd4: return 16'h1713;
            8'd5: return 16'h1801;
            8'd6: return 16'h32B6;
            8'd7: return 16'h1902;
            8'd8: return 16'h1A7A;
            8'd9: return 16'h030A;
            8'd10: return 16'h0C00;
            8'd11: return 16'h3E00;
            8'd12: return 16'h703A;
            8'd13: return 16'h7135;
            8'd14: return 16'h7211;
            8'd15: return 16'h73F0;
            8'd16: return 16'hA202;
            8'd17: return 16'h1500;
            8'd18: return 16'h7A20;
            8'd19: return 16'h7B10;
            8'd20: return 16'h7C1E;
            8'd21: return 16'h7D35;
            8'd22: return 16'h7E5A;
            8'd23: return 16'h7F69;
            8'd24: return 16'h8076;
            8'd25: return 16'h8180;
            8'd26: return 16'h8288;
            8'd27: return 16'h838F;
            8'd28: return 16'h8496;
            8'd29: return 16'h85A3;
            8'd30: return 16'h86AF;
            8'd31: return 16'h87C4;
            8'd32: return 16'h88D7;
            8'd33: return 16'h89E8;
            8'd34: return 16'h13E0;
            8'd35: return 16'h0000;
            8'd36: return 16'h1000;
            8'd37: return 16'h0D40;
            8'd38: return 16'h1418;
            8'd39: return 16'hA505;
            8'd40: return 16'hAB07;
            8'd41: return 16'h2495;
            8'd42: return 16'h2533;
            8'd43: return 16'h26E3;
            8'd44: return 16'h9F78;
            8'd45: return 16'hA068;
            8'd46: return 16'hA103;
            8'd47: return 16'hA6D8;
            8'd48: return 16'hA7D8;
            8'd49: return 16'hA8F0;
            8'd50: return 16'hA990;
            8'd51: return 16'hAA94;
            8'd52: return 16'h13E0;
            8'd53: return 16'h0E61;
            8'd54: return 16'h0F4B;
            8'd55: return 16'h1602;
            8'd56: return 16'h1E07;
            8'd57: return 16'h2102;
            8'd58: return 16'h2291;
            8'd59: return 16'h2907;
            8'd60: return 16'h330B;
            8'd61: return 16'h350B;
            8'd62: return 16'h371D;
            8'd63: return 16'h3871;
            8'd64: return 16'h392A;
            8'd65: return 16'h3C78;
            8'd66: return 16'h4D40;
            8'd67: return 16'h4E20;
            8'd68: return 16'h6900;
            8'd69: return 16'h6B0A;
            8'd70: return 16'h7410;
            8'd71: return 16'h8D4F;
            8'd72: return 16'h8E00;
            8'd73: return 16'h8F00;
            8'd74: return 16'h9000;
            8'd75: return 16'h9100;
            8'd76: return 16'h9600;
            8'd77: return 16'h9A00;
            8'd78: return 16'hB084;
            8'd79: return 16'hB10C;
            8'd80: return 16'hB20E;
            8'd81: return 16'hB382;
            8'd82: return 16'hB80A;
            8'd83: return 16'h430A;
            8'd84: return 16'h44F0;
            8'd85: return 16'h4534;
            8'd86: return 16'h4658;
            8'd87: return 16'h4728;
            8'd88: return 16'h483A;
            8'd89: return 16'h5988;
            8'd90: return 16'h5A88;
            8'd91: return 16'h5B44;
            8'd92: return 16'h5C67;
            8'd93: return 16'h5D49;
            8'd94: return 16'h5E0E;
            8'd95: return 16'h6C0A;
            8'd96: return 16'h6D55;
            8'd97: return 16'h6E11;
            8'd98: return 16'h6F9F;
            8'd99: return 16'h6A40;
            8'd100: return 16'h0140;
            8'd101: return 16'h0260;
            8'd102: return 16'h13E0;
            8'd103: return 16'h4F80;
            8'd104: return 16'h5080;
            8'd105: return 16'h5100;
            8'd106: return 16'h5222;
            8'd107: return 16'h535E;
            8'd108: return 16'h5480;
            8'd109: return 16'h589E;
            8'd110: return 16'h4108;
            8'd111: return 16'h3F00;
            8'd112: return 16'h7505;
            8'd113: return 16'h76E1;
            8'd114: return 16'h4C00;
            8'd115: return 16'h7701;
            8'd116: return 16'h3DC3;
            8'd117: return 16'h4B09;
            8'd118: return 16'hC960;
            8'd119: return 16'h4138;
            8'd120: return 16'h5640;
            8'd121: return 16'h3411;
            8'd122: return 16'h3B12;
            8'd123: return 16'hA488;
            8'd124: return 16'h9600;
            8'd125: return 16'h9730;
            8'd126: return 16'h9820;
            8'd127: return 16'h9930;
            8'd128: return 16'h9A84;
            8'd129: return 16'h9B29;
            8'd130: return 16'h9C03;
            8'd131: return 16'h9D4C;
            8'd132: return 16'h9E3F;
            8'd133: return 16'h7804;
            8'd134: return 16'h7901;
            8'd135: return 16'hC8F0;
            8'd136: return 16'h790F;
            8'd137: return 16'hC800;
            8'd138: return 16'h7910;
            8'd139: return 16'hC87E;
            8'd140: return 16'h790A;
            8'd141: return 16'hC880;
            8'd142: return 16'h790B;
            8'd143: return 16'hC801;
            8'd144: return 16'h790C;
            8'd145: return 16'hC80F;
            8'd146: return 16'h790D;
            8'd147: return 16'hC820;
            8'd148: return 16'h7909;
            8'd149: return 16'hC880;
            8'd150: return 16'h7902;
            8'd151: return 16'hC8C0;
            8'd152: return 16'h7903;
            8'd153: return 16'hC840;
            8'd154: return 16'h7905;
            8'd155: return 16'hC830;
            8'd156: return 16'h7926;
            8'd157: return 16'h1204;
            8'd158: return 16'h8C00;
            8'd159: return 16'h0400;
            8'd160: return 16'h40D0;
            8'd161: return 16'h1438;
            8'd162: return 16'h4FB3;
            8'd163: return 16'h50B3;
            8'd164: return 16'h5100;
            8'd165: return 16'h523D;
            8'd166: return 16'h53A7;
            8'd167: return 16'h54E4;
            8'd168: return 16'h589E;
            8'd169: return pattern_latched ? 16'h3D80 : 16'h3DC0;
            8'd170: return pattern_latched ? 16'h4130 : 16'h4138;
            8'd171: return pattern_latched ? 16'h13E0 : 16'h13E7;
            8'd172: return pattern_latched ? 16'h4208 : 16'h4200;
            8'd173: return 16'hFFFF;
            default: return 16'hFFFF;
        endcase
    endfunction

    // =========================================================================
    // FIX: wire combinational lay ket qua rom() TRUOC khi vao FF
    // Vivado 2022 khong chap nhan rom(x)[15:8] truc tiep trong always_ff.
    // rom_out la combinational (cap nhat ngay lap tuc theo reg_idx),
    // nen co the slice bit binh thuong trong always_ff.
    // =========================================================================
    logic [7:0]  reg_idx;
    logic [15:0] rom_out;           // <-- wire trung gian, combinational
    assign rom_out = rom(reg_idx);  // <-- goi function o day, ngoai always_ff

    // =========================================================================
    // FSM states
    // =========================================================================
    typedef enum logic [2:0] {
        ST_INIT,
        ST_LOAD,
        ST_SEND,
        ST_WAIT_DONE,
        ST_DELAY,
        ST_DONE
    } state_t;

    state_t state;

    logic [25:0] dly_cnt;
    logic [25:0] dly_target;
    logic        sccb_start;
    logic        sccb_done;
    logic        sccb_busy;
    logic [15:0] cur_entry;
    logic [7:0]  r_reg_addr;
    logic [7:0]  r_reg_data;

    // =========================================================================
    // SCCB master
    // =========================================================================
    sccb_master #(
        .HALF_PERIOD (1250) // Giam toc do I2C de an toan khi dung day cam roi
    ) u_sccb (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (sccb_start),
        .reg_addr (r_reg_addr),
        .reg_data (r_reg_data),
        .busy     (sccb_busy),
        .done     (sccb_done),
        .sioc     (sioc),
        .siod_out (siod_out),
        .siod_oe  (siod_oe)
    );

    // =========================================================================
    // FSM
    // =========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= ST_INIT;
            pattern_latched <= 0;
            reg_idx    <= 8'd0;
            dly_cnt    <= 28'd0;
            dly_target <= INIT_DELAY[25:0];
            sccb_start <= 1'b0;
            r_reg_addr <= 8'd0;
            r_reg_data <= 8'd0;
            cur_entry  <= 18'd0;
            cfg_done   <= 1'b0;
            cam_rst_n  <= 1'b0;
            pwdn       <= 1'b0;
        end else begin
            sccb_start <= 1'b0;

            case (state)

                ST_INIT: begin
                    cam_rst_n <= 1'b0;
                    if (dly_cnt == dly_target) begin
                        cam_rst_n  <= 1'b1;
                        pattern_latched <= test_pattern;
                        dly_cnt    <= 28'd0;
                        reg_idx    <= 8'd0;
                        state      <= ST_LOAD;
                    end else begin
                        dly_cnt <= dly_cnt + 28'd1;
                    end
                end

                // FIX: dung rom_out thay vi rom(reg_idx)[x:y]
                ST_LOAD: begin
                    cur_entry  <= rom_out;
                    r_reg_addr <= rom_out[15:8];  // OK: slice wire, khong phai slice function call
                    r_reg_data <= rom_out[7:0];
                    state      <= ST_SEND;
                end

                ST_SEND: begin
                    if (cur_entry == 16'hFFFF) begin
                        cfg_done <= 1'b1;
                        state    <= ST_DONE;
                    end else begin
                        sccb_start <= 1'b1;
                        state      <= ST_WAIT_DONE;
                    end
                end

                ST_WAIT_DONE: begin
                    if (sccb_done) begin
                        dly_target <= (reg_idx == 8'd0) ? RESET_DELAY[25:0]
                                                        : INTER_DELAY[25:0];
                        dly_cnt    <= 28'd0;
                        reg_idx    <= reg_idx + 8'd1;
                        state      <= ST_DELAY;
                    end
                end

                ST_DELAY: begin
                    if (dly_cnt == dly_target) begin
                        dly_cnt <= 28'd0;
                        state   <= ST_LOAD;
                    end else begin
                        dly_cnt <= dly_cnt + 28'd1;
                    end
                end

                ST_DONE: begin
                    if (resend) begin
                        pattern_latched <= test_pattern;
                        cfg_done   <= 1'b0;
                        reg_idx    <= 8'd0;
                        dly_cnt    <= 28'd0;
                        dly_target <= INTER_DELAY[25:0];
                        state      <= ST_LOAD;
                    end
                end

                default: state <= ST_INIT;

            endcase
        end
    end

    assign xclk = clk;

endmodule
