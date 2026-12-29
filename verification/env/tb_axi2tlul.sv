`timescale 1ns/1ps
//------------------------------------------------------------------------------
// Testbench of the AXI2TLUL bridge (verification code, not part of the design file set).
// Derived from the specification AXI2TLUL_Bridge_Design_Specification.md (requirements, cycle tables, test plan
// 15.2) and the standards REF-001 (AXI4) and REF-002/REF-006 (TL-UL); the RTL is read only for port names, widths
// and parameters.
//   +TEST=regress  (default) directed phases and constrained-random batches with scoreboard and assertions
//   +TEST=scenario +STIM=<file> +VCD=<file>  one waveform scenario of the plan of section 10.3: the inputs of the
//                  bridge are driven cycle by cycle from the file (made from the specification figure), the
//                  outputs are dumped. Cycle 0 is the first cycle after the release of the reset.
//   +SEED=<n>      random seed (default 1)
// Result: a table of the assertions, the line "assertion failures: F, assertions never exercised: N", a PASS or
// FAIL line, and a non-zero exit status ($fatal) on failure.
//------------------------------------------------------------------------------
module tb_axi2tlul;
  parameter DW = 32, AW = 32, IDW = 4, NRD = 16, NWR = 16, NIDR = 4, NIDW = 4, SRCW = 8, ARB = 0, ARBLIM = 0, MACRO = 0;
  parameter NTX = 120;
  localparam SB = DW / 8;
  localparam SLOT_IW = (NRD > NWR) ? $clog2(NRD) : $clog2(NWR);   // slot index bits of the tag, the direction bit is above
  localparam BW = $clog2(SB);
  localparam SZW = $clog2(BW + 1);
  localparam MEMSZ = 1 << 20;
  localparam MAXB = 256;
  localparam MAXTX = 256;

  reg clk = 0, rst_n = 1'b1;
  always #5 clk = ~clk;

  integer seed = 1;
  reg [8*64-1:0] test_name = "regress";
  reg [8*256-1:0] stim_name = "";
  reg [8*256-1:0] vcd_name = "";
  reg scen = 0;

  // ---------------- DUT signals
  reg awvalid = 0, wvalid = 0, bready = 1, arvalid = 0, rready = 1;
  wire awready, wready, bvalid, arready, rvalid, rlast;
  reg [IDW-1:0] awid = 0, arid = 0;
  reg [AW-1:0] awaddr = 0, araddr = 0;
  reg [7:0] awlen = 0, arlen = 0;
  reg [2:0] awsize = 0, arsize = 0, awprot = 0, arprot = 0;
  reg [1:0] awburst = 0, arburst = 0;
  reg [DW-1:0] wdata = 0;
  reg [SB-1:0] wstrb = 0;
  reg wlast = 0;
  wire [IDW-1:0] bid, rid;
  wire [1:0] bresp, rresp;
  wire [DW-1:0] rdata;
  wire a_valid, d_ready;
  reg a_ready = 1;
  wire [2:0] a_opcode, a_param;
  wire [SZW-1:0] a_size;
  wire [SRCW-1:0] a_src;
  wire [AW-1:0] a_addr;
  wire [SB-1:0] a_mask;
  wire [DW-1:0] a_data;
  wire [17:0] a_user;
  reg d_valid = 0;
  reg [2:0] d_opcode = 0;
  reg [SRCW-1:0] d_src = 0;
  reg [DW-1:0] d_data = 0;
  reg d_err = 0;
  wire evt_orphan, evt_bad, evt_axi_err_rd, evt_axi_err_wr;
  reg mask_axi_illegal = 0, mask_wlast = 0, mask_tl_resp = 0;

  // ---------------- inputs that the bridge has to ignore (REQ-FUNC-011, REQ-FUNC-012, REQ-IF-007): random in every
  // transfer, stable while the transfer is stalled; 0 in the scenario mode. They use their own random sequence.
  integer side_seed = 1;
  reg [12:0] aw_side = 0, ar_side = 0;            // {lock, cache, qos, region}
  reg [2:0] d_param = 0;
  reg [SZW-1:0] d_size = 0;
  reg d_sink = 0;
  reg [13:0] d_user = 0;
  always @(posedge clk) if (!scen) begin
    if (!(awvalid === 1'b1 && awready !== 1'b1)) aw_side <= $unsigned($random(side_seed));
    if (!(arvalid === 1'b1 && arready !== 1'b1)) ar_side <= $unsigned($random(side_seed));
    if (!(d_valid === 1'b1 && d_ready !== 1'b1)) {d_param, d_size, d_sink, d_user} <= $unsigned($random(side_seed));
  end

  m_vlsit_axi2tlul_top #(.PARA_DATA_W(DW), .PARA_ADDR_W(AW), .PARA_AXI_ID_W(IDW), .PARA_TL_SRC_W(SRCW),
    .PARA_TL_AUSER_W(18), .PARA_TL_DUSER_W(14), .PARA_TL_SINK_W(1), .PARA_NUM_RD(NRD), .PARA_NUM_WR(NWR),
    .PARA_NUM_ID_RD(NIDR), .PARA_NUM_ID_WR(NIDW), .PARA_ARB_MODE(ARB), .PARA_ARB_LIMIT(ARBLIM), .PARA_STORE_MACRO(MACRO)) dut (
    .i_clk_main(clk), .i_rst_n_main(rst_n),
    .i_axi_awvalid(awvalid), .o_axi_awready(awready), .i_axi_awid(awid), .i_axi_awaddr(awaddr), .i_axi_awlen(awlen),
    .i_axi_awsize(awsize), .i_axi_awburst(awburst), .i_axi_awlock(aw_side[12]), .i_axi_awcache(aw_side[11:8]), .i_axi_awprot(awprot),
    .i_axi_awqos(aw_side[7:4]), .i_axi_awregion(aw_side[3:0]),
    .i_axi_wvalid(wvalid), .o_axi_wready(wready), .i_axi_wdata(wdata), .i_axi_wstrb(wstrb), .i_axi_wlast(wlast),
    .o_axi_bvalid(bvalid), .i_axi_bready(bready), .o_axi_bid(bid), .o_axi_bresp(bresp),
    .i_axi_arvalid(arvalid), .o_axi_arready(arready), .i_axi_arid(arid), .i_axi_araddr(araddr), .i_axi_arlen(arlen),
    .i_axi_arsize(arsize), .i_axi_arburst(arburst), .i_axi_arlock(ar_side[12]), .i_axi_arcache(ar_side[11:8]), .i_axi_arprot(arprot),
    .i_axi_arqos(ar_side[7:4]), .i_axi_arregion(ar_side[3:0]),
    .o_axi_rvalid(rvalid), .i_axi_rready(rready), .o_axi_rid(rid), .o_axi_rdata(rdata), .o_axi_rresp(rresp), .o_axi_rlast(rlast),
    .o_tl_a_valid(a_valid), .i_tl_a_ready(a_ready), .o_tl_a_opcode(a_opcode), .o_tl_a_param(a_param), .o_tl_a_size(a_size),
    .o_tl_a_src(a_src), .o_tl_a_addr(a_addr), .o_tl_a_mask(a_mask), .o_tl_a_data(a_data), .o_tl_a_user(a_user),
    .i_tl_d_valid(d_valid), .o_tl_d_ready(d_ready), .i_tl_d_opcode(d_opcode), .i_tl_d_param(d_param), .i_tl_d_size(d_size),
    .i_tl_d_src(d_src), .i_tl_d_sink(d_sink), .i_tl_d_data(d_data), .i_tl_d_user(d_user), .i_tl_d_err(d_err),
    .o_evt_orphan_resp(evt_orphan), .o_evt_bad_resp(evt_bad), .o_evt_axi_err_rd(evt_axi_err_rd), .o_evt_axi_err_wr(evt_axi_err_wr));

  axi2tlul_checks #(.DW(DW), .AW(AW), .IDW(IDW), .SRCW(SRCW), .NRD(NRD), .NWR(NWR), .NIDR(NIDR), .NIDW(NIDW)) chk_i (
    .clk(clk), .rst_n(rst_n),
    .arvalid(arvalid), .arready(arready), .arid(arid), .araddr(araddr), .arlen(arlen), .arsize(arsize), .arburst(arburst), .arprot(arprot),
    .awvalid(awvalid), .awready(awready), .awid(awid), .awaddr(awaddr), .awlen(awlen), .awsize(awsize), .awburst(awburst), .awprot(awprot),
    .wvalid(wvalid), .wready(wready), .wdata(wdata), .wstrb(wstrb), .wlast(wlast),
    .bvalid(bvalid), .bready(bready), .bid(bid), .bresp(bresp),
    .rvalid(rvalid), .rready(rready), .rid(rid), .rdata(rdata), .rresp(rresp), .rlast(rlast),
    .a_valid(a_valid), .a_ready(a_ready), .a_opcode(a_opcode), .a_param(a_param), .a_size(a_size), .a_src(a_src),
    .a_addr(a_addr), .a_mask(a_mask), .a_data(a_data), .a_user(a_user),
    .d_valid(d_valid), .d_ready(d_ready), .d_opcode(d_opcode), .d_src(d_src),
    .evt_orphan(evt_orphan), .evt_bad(evt_bad), .evt_axi_err_rd(evt_axi_err_rd), .evt_axi_err_wr(evt_axi_err_wr),
    .mask_axi_illegal(mask_axi_illegal), .mask_wlast(mask_wlast), .mask_tl_resp(mask_tl_resp));

  integer errors = 0;
  integer cycle = 0;
  always @(posedge clk) cycle <= cycle + 1;
  task fail(input [8*80-1:0] msg);
    begin
      errors = errors + 1;
      if (errors < 40) $display("FAIL @%0d: %0s", cycle, msg);
    end
  endtask

  // ---------------- memories (device) and shadow (AXI view of the written region)
  reg [7:0] mem [0:MEMSZ-1];
  reg [7:0] shadow [0:MEMSZ-1];
  function [7:0] pat(input [31:0] a);
    pat = ((a * 32'd2654435761) >> 11) & 8'hFF;
  endfunction

  // ---------------- knobs of the current batch
  reg kn_illegal = 0, kn_err = 0, kn_wlast = 0, kn_reorder = 1, kn_ideal = 0, kn_long = 0;
  integer kn_dmx = 4, kn_bpr = 3, kn_ids = 6, kn_dly = 0;

  // ---------------- transaction tables of the current batch
  reg [IDW-1:0] r_id [0:MAXTX-1];
  reg [AW-1:0] r_addr [0:MAXTX-1];
  reg [7:0] r_len [0:MAXTX-1];
  reg [2:0] r_size [0:MAXTX-1];
  reg [1:0] r_burst [0:MAXTX-1];
  reg r_prot [0:MAXTX-1];
  reg r_ill [0:MAXTX-1];
  reg [IDW-1:0] w_id [0:MAXTX-1];
  reg [AW-1:0] w_addr [0:MAXTX-1];
  reg [7:0] w_len [0:MAXTX-1];
  reg [2:0] w_size [0:MAXTX-1];
  reg [1:0] w_burst [0:MAXTX-1];
  reg w_prot [0:MAXTX-1];
  reg w_ill [0:MAXTX-1];
  reg w_err [0:MAXTX-1];
  reg w_wlbad [0:MAXTX-1];
  reg [DW-1:0] wd [0:MAXTX*MAXB-1];
  reg [SB-1:0] ws [0:MAXTX*MAXB-1];
  integer r_issued = 0, w_issued = 0, nbat = 0;

  // beat address, lanes and legality (independent of the RTL)
  function [AW-1:0] beat_addr(input [AW-1:0] a, input integer len, input [2:0] size, input [1:0] burst, input integer k);
    integer nb, wrapsz;
    reg [AW-1:0] al, base;
    begin
      nb = 1 << size; al = (a / nb) * nb; wrapsz = nb * (len + 1); base = (a / wrapsz) * wrapsz;
      if (k == 0) beat_addr = a;
      else if (burst == 2'd1) beat_addr = al + k * nb;
      else if (burst == 2'd2) beat_addr = base + ((al - base + k * nb) % wrapsz);
      else beat_addr = a;
    end
  endfunction
  // index of byte lane i of the bus word of an address in the 1 MB memory (the address bits above 19 are checked on
  // the request itself, REL-01 and REL-02)
  function [19:0] mi(input [AW-1:0] a, input integer i);
    mi = (a / SB) * SB + i;
  endfunction
  function integer lane_lo(input [AW-1:0] ba, input [2:0] size, input [1:0] burst, input integer k);
    integer nb, off;
    begin
      nb = 1 << size; off = ba % SB;
      lane_lo = (k == 0 || burst == 2'd0) ? off : (off / nb) * nb;
    end
  endfunction
  function integer lane_hi(input [AW-1:0] ba, input [2:0] size);
    integer nb, off;
    begin nb = 1 << size; off = ba % SB; lane_hi = ((off / nb) * nb) + nb - 1; end
  endfunction
  function [SB-1:0] lanes(input [AW-1:0] ba, input [2:0] size, input [1:0] burst, input integer k);
    integer i;
    begin
      lanes = '0;
      for (i = 0; i < SB; i = i + 1) if (i >= lane_lo(ba, size, burst, k) && i <= lane_hi(ba, size)) lanes[i] = 1'b1;
    end
  endfunction
  function [SB-1:0] region(input [AW-1:0] ba, input [2:0] size);
    integer i;
    begin
      region = '0;
      for (i = 0; i < SB; i = i + 1) if (i >= ((ba % SB) / (1 << size)) * (1 << size) && i <= lane_hi(ba, size)) region[i] = 1'b1;
    end
  endfunction
  function is_illegal(input [AW-1:0] a, input [7:0] len, input [2:0] size, input [1:0] burst);
    integer nb;
    reg [AW-1:0] al;
    begin
      nb = 1 << size; al = (a / nb) * nb; is_illegal = 0;
      if (burst == 2'd3) is_illegal = 1;
      if (nb > SB) is_illegal = 1;
      if (burst == 2'd0 && len > 15) is_illegal = 1;
      if (burst == 2'd2 && !(len == 1 || len == 3 || len == 7 || len == 15)) is_illegal = 1;
      if (burst == 2'd2 && (a % nb) != 0) is_illegal = 1;
      if (burst == 2'd1 && (((al % 4096) + (len + 1) * nb) > 4096)) is_illegal = 1;
    end
  endfunction
  // the device reports an error on about one request in sixteen when the knob is set
  function beat_err(input [AW-1:0] a);
    beat_err = kn_err && ((pat(((a / SB) ^ 32'h5A5A5) & 32'hFFFFF) & 8'h0F) == 8'h00);
  endfunction

  // ---------------- random transaction generation
  task gen_tx(input is_wr, input integer n);
    integer sz, ln, bt, sel, k, i, lo, hi;
    reg [AW-1:0] a, ba, hia;
    reg [IDW-1:0] id;
    reg illg, pr;
    reg [DW-1:0] dat;
    reg [SB-1:0] st;
    begin
      sz = $unsigned($random(seed)) % (BW + 1);
      bt = $unsigned($random(seed)) % 3;
      id = $unsigned($random(seed)) % kn_ids;
      a = $unsigned($random(seed)); a = a & 20'h7FFFF;
      if (is_wr) a = a | 20'h80000;
      pr = $unsigned($random(seed));
      case (bt)
        0: ln = $unsigned($random(seed)) % 16;
        2: begin sel = $unsigned($random(seed)) % 4; ln = (sel == 0) ? 1 : (sel == 1) ? 3 : (sel == 2) ? 7 : 15; a = (a >> sz) << sz; end
        default: ln = ($unsigned($random(seed)) % 16 == 0) ? 255 : ($unsigned($random(seed)) % 40);
      endcase
      if (bt == 1)
        while ((((a / (1 << sz)) * (1 << sz)) % 4096) + (ln + 1) * (1 << sz) > 4096) ln = ln / 2;
      if (kn_illegal && ($unsigned($random(seed)) % 8) == 0) begin
        case ($unsigned($random(seed)) % 5)
          0: bt = 3;
          1: begin bt = 2; ln = 2; a = (a >> sz) << sz; end
          2: begin bt = 0; ln = 20; end
          3: begin bt = 1; a = (a & 20'hFF000) | 20'hFFC; ln = 7; sz = (BW < 2) ? BW : 2; end
          default: begin bt = 2; a = a | 1; sz = (BW > 0) ? 1 : 0; ln = 3; end
        endcase
      end
      // long batch: INCR bursts of 256 beats that end exactly at a 4 KB boundary
      if (kn_long) begin
        bt = 1; sz = sz % 3; ln = 255;
        if (n == 0) a = a | 20'h7F000;
        a = (a & 20'hFF000) | (4096 - (256 << sz));
      end
      // address bits above 19: random, or all ones (the first write of a long batch ends at the top of the address space)
      hia = {$unsigned($random(side_seed)), $unsigned($random(side_seed))};
      if (($unsigned($random(side_seed)) % 8 == 0) || (kn_long && n == 0)) hia = '1;
      a = {hia[AW-1:20], a[19:0]};
      illg = is_illegal(a, ln, sz, bt);
      if (is_wr) begin
        w_id[n] = id; w_addr[n] = a; w_len[n] = ln; w_size[n] = sz; w_burst[n] = bt; w_prot[n] = pr; w_ill[n] = illg;
        w_wlbad[n] = kn_wlast && ($unsigned($random(seed)) % 4 == 0) && (ln >= 1);
        w_err[n] = 0;
        for (k = 0; k <= ln; k = k + 1) begin
          ba = beat_addr(a, ln, sz, bt, k);
          lo = lane_lo(ba, sz, bt, k); hi = lane_hi(ba, sz);
          for (i = 0; i < DW/32; i = i + 1) dat[i*32 +: 32] = $unsigned($random(seed));
          st = '0;
          for (i = 0; i < SB; i = i + 1) if (i >= lo && i <= hi) st[i] = ($unsigned($random(seed)) % 4 != 0);
          if (illg) st = $unsigned($random(seed));
          wd[n*MAXB + k] = dat; ws[n*MAXB + k] = st;
          if (!illg && beat_err(ba)) w_err[n] = 1;
        end
      end else begin
        r_id[n] = id; r_addr[n] = a; r_len[n] = ln; r_size[n] = sz; r_burst[n] = bt; r_prot[n] = pr; r_ill[n] = illg;
      end
    end
  endtask

  // ---------------- AXI master drivers
  task ar_send(input integer n);
    begin
      arvalid <= 1; arid <= r_id[n]; araddr <= r_addr[n]; arlen <= r_len[n]; arsize <= r_size[n]; arburst <= r_burst[n];
      arprot <= {r_prot[n], 2'b00} | ($unsigned($random(side_seed)) & 3);
      @(posedge clk);
      while (!arready) @(posedge clk);
      r_issued = n + 1;
      arvalid <= 0; arid <= 'x; araddr <= 'x; arlen <= 'x; arsize <= 'x; arburst <= 'x; arprot <= 'x;
    end
  endtask
  task aw_send(input integer n);
    begin
      awvalid <= 1; awid <= w_id[n]; awaddr <= w_addr[n]; awlen <= w_len[n]; awsize <= w_size[n]; awburst <= w_burst[n];
      awprot <= {w_prot[n], 2'b00} | ($unsigned($random(side_seed)) & 3);
      @(posedge clk);
      while (!awready) @(posedge clk);
      w_issued = n + 1;
      awvalid <= 0; awid <= 'x; awaddr <= 'x; awlen <= 'x; awsize <= 'x; awburst <= 'x; awprot <= 'x;
    end
  endtask
  task w_beat(input integer n, input integer k, input gap_ok);
    integer gap, i;
    reg [AW-1:0] ba;
    reg lastv;
    begin
      gap = (gap_ok && !kn_ideal && ($unsigned($random(seed)) % 3 == 0)) ? ($unsigned($random(seed)) % 3) : 0;
      repeat (gap) @(posedge clk);
      lastv = (k == w_len[n]);
      // wrong WLAST: early and on the last beat, missing, or early only (two wrong beats)
      if (w_wlbad[n]) lastv = (n % 3 == 0) ? (k >= w_len[n] - 1) : (n % 3 == 1) ? 1'b0 : (k == w_len[n] - 1);
      wvalid <= 1; wdata <= wd[n*MAXB + k]; wstrb <= ws[n*MAXB + k]; wlast <= lastv;
      @(posedge clk);
      while (!wready) @(posedge clk);
      wvalid <= 0; wlast <= 0; wdata <= 'x; wstrb <= 'x;
      if (!w_ill[n]) begin
        ba = beat_addr(w_addr[n], w_len[n], w_size[n], w_burst[n], k);
        if (!beat_err(ba))
          for (i = 0; i < SB; i = i + 1)
            if (ws[n*MAXB + k][i]) shadow[mi(ba, i)] = wd[n*MAXB + k][i*8 +: 8];
      end
    end
  endtask

  integer evt_cnt = 0, ill_cnt = 0, wl_cnt_exp = 0;
  always @(posedge clk) evt_cnt = evt_cnt + (evt_axi_err_rd === 1'b1) + (evt_axi_err_wr === 1'b1);

  // ---------------- R monitor and scoreboard
  integer rd_ptr [0:15];
  reg rd_seen [0:MAXTX-1];
  integer rd_cur_tx, rd_cur_beat, rd_done, rd_beats, ovt_cnt, wb_done, wb_ptr [0:15];
  integer rfind, bfind;
  integer rq_tx = 0, rq_beat = 0, wq_tx = 0, wq_beat = 0, acc_get = 0, acc_put = 0;
  reg mon_en = 0;
  task sb_init(input integer n);
    integer i;
    begin
      for (i = 0; i < 16; i = i + 1) begin rd_ptr[i] = 0; wb_ptr[i] = 0; end
      for (i = 0; i < MAXTX; i = i + 1) rd_seen[i] = 0;
      rd_cur_tx = -1; rd_cur_beat = 0; rd_done = 0; rd_beats = 0; ovt_cnt = 0; wb_done = 0;
      r_issued = 0; w_issued = 0; nbat = n; evt_cnt = 0;
      rq_tx = 0; rq_beat = 0; wq_tx = 0; wq_beat = 0; acc_get = 0; acc_put = 0;
    end
  endtask
  always @(posedge clk) if (mon_en && rst_n && rvalid && rready) begin : rmon
    integer n, lo, hi, i;
    reg [AW-1:0] ba;
    reg beat_e;
    rd_beats = rd_beats + 1;
    if (rd_cur_tx < 0) begin
      rfind = -1;
      for (n = rd_ptr[rid]; n < r_issued && rfind < 0; n = n + 1) if (r_id[n] == rid) rfind = n;
      chk_i.chk(65, 1'b1, rfind >= 0);
      if (rfind >= 0) begin
        rd_cur_tx = rfind; rd_cur_beat = 0; rd_ptr[rid] = rfind + 1;
        for (n = 0; n < rfind; n = n + 1) if (r_id[n] != rid && !rd_seen[n]) ovt_cnt = ovt_cnt + 1;
        rd_seen[rfind] = 1;
      end
    end
    if (rd_cur_tx >= 0) begin
      chk_i.chk(65, 1'b1, rid == r_id[rd_cur_tx]);
      ba = beat_addr(r_addr[rd_cur_tx], r_len[rd_cur_tx], r_size[rd_cur_tx], r_burst[rd_cur_tx], rd_cur_beat);
      lo = lane_lo(ba, r_size[rd_cur_tx], r_burst[rd_cur_tx], rd_cur_beat); hi = lane_hi(ba, r_size[rd_cur_tx]);
      beat_e = !r_ill[rd_cur_tx] && beat_err(ba);
      chk_i.chk(64, beat_e | r_ill[rd_cur_tx], rresp === 2'b10);
      chk_i.chk(79, beat_e | r_ill[rd_cur_tx], rdata === {DW{1'b0}});
      if (!beat_e && !r_ill[rd_cur_tx]) begin
        if (rresp !== 2'b00) fail("RRESP not OKAY");
        for (i = lo; i <= hi; i = i + 1)
          if (rdata[i*8 +: 8] !== pat(mi(ba, i))) fail("RDATA mismatch");
      end
      if (rd_cur_beat == r_len[rd_cur_tx]) begin rd_cur_tx = -1; rd_done = rd_done + 1; end
      else rd_cur_beat = rd_cur_beat + 1;
    end
  end
  always @(posedge clk) if (mon_en && rst_n && bvalid && bready) begin : bmon
    integer n;
    bfind = -1;
    for (n = wb_ptr[bid]; n < w_issued && bfind < 0; n = n + 1) if (w_id[n] == bid) bfind = n;
    chk_i.chk(65, 1'b1, bfind >= 0);
    if (bfind >= 0) begin
      wb_ptr[bid] = bfind + 1; wb_done = wb_done + 1;
      chk_i.chk(64, w_ill[bfind] | w_err[bfind], bresp === 2'b10);
      if (!(w_ill[bfind] | w_err[bfind]) && bresp !== 2'b00) fail("BRESP not OKAY");
    end
  end

  // ---------------- expected TL-UL requests (order per direction)
  always @(posedge clk) if (mon_en && rst_n && a_valid && a_ready) begin : reqmon
    integer nb, i;
    reg [AW-1:0] ba;
    reg [SB-1:0] ex_mask, rg;
    reg ok;
    if (a_opcode == 3'd4) begin
      while (rq_tx < nbat && r_ill[rq_tx]) begin rq_tx = rq_tx + 1; rq_beat = 0; end
      ok = (rq_tx < r_issued);
      if (ok) begin
        ba = beat_addr(r_addr[rq_tx], r_len[rq_tx], r_size[rq_tx], r_burst[rq_tx], rq_beat);
        ex_mask = lanes(ba, r_size[rq_tx], r_burst[rq_tx], rq_beat);
        chk_i.chk(60, 1'b1, (a_addr === ((ba / (1 << r_size[rq_tx])) * (1 << r_size[rq_tx]))) && (a_size === r_size[rq_tx][SZW-1:0]) &&
                            (a_mask === ex_mask) && (a_user[17:14] === (r_prot[rq_tx] ? 4'h6 : 4'h9)));
        if (rq_beat == r_len[rq_tx]) begin rq_tx = rq_tx + 1; rq_beat = 0; end else rq_beat = rq_beat + 1;
      end else chk_i.chk(60, 1'b1, 1'b0);
      acc_get = acc_get + 1;
    end else begin
      while (wq_tx < nbat && w_ill[wq_tx]) begin wq_tx = wq_tx + 1; wq_beat = 0; end
      ok = (wq_tx < w_issued);
      if (ok) begin
        ba = beat_addr(w_addr[wq_tx], w_len[wq_tx], w_size[wq_tx], w_burst[wq_tx], wq_beat);
        ex_mask = ws[wq_tx*MAXB + wq_beat] & lanes(ba, w_size[wq_tx], w_burst[wq_tx], wq_beat);
        rg = region(ba, w_size[wq_tx]);
        chk_i.chk(61, 1'b1, (a_addr === ((ba / (1 << w_size[wq_tx])) * (1 << w_size[wq_tx]))) && (a_size === w_size[wq_tx][SZW-1:0]) &&
                            (a_mask === ex_mask) && (a_opcode === ((ex_mask == rg) ? 3'd0 : 3'd1)) &&
                            (a_data === wd[wq_tx*MAXB + wq_beat]) && (a_user[17:14] === 4'h9));
        if (wq_beat == w_len[wq_tx]) begin wq_tx = wq_tx + 1; wq_beat = 0; end else wq_beat = wq_beat + 1;
      end else chk_i.chk(61, 1'b1, 1'b0);
      acc_put = acc_put + 1;
    end
  end

  // ---------------- TL-UL device model (hold of d_valid until d_ready, reorder, delay, error window)
  reg [SRCW-1:0] q_src [0:63];
  reg [2:0] q_op [0:63];
  reg [DW-1:0] q_data [0:63];
  reg q_err [0:63];
  integer q_time [0:63];
  reg q_used [0:63];
  integer q_i;
  reg dev_flip_op = 0, dev_flip_err = 0;   // next request: wrong response opcode; with it also d_error
  // directed-test knobs of the device: pause stops all responses, rev answers the newest request first
  reg dev_pause = 0, dev_rev = 0;
  integer q_seq [0:63];
  integer seq_ctr = 0;
  reg inj_v = 0;
  reg [2:0] inj_op = 0;
  reg [SRCW-1:0] inj_src = 0;
  initial for (q_i = 0; q_i < 64; q_i = q_i + 1) q_used[q_i] = 0;
  integer dev_hold_ready = 0;
  reg dev_hold = 0;
  always @(posedge clk) if (!scen) begin
    if (dev_hold) a_ready <= 1'b0;
    else a_ready <= kn_ideal ? 1'b1 : (($unsigned($random(seed)) % 4) != 0);
  end
  always @(posedge clk) if (!scen && rst_n === 1'b1 && a_valid && a_ready) begin : devacc
    integer slot, i, base;
    reg [DW-1:0] rd;
    reg e;
    slot = -1;
    for (i = 0; i < 64 && slot < 0; i = i + 1) if (!q_used[i]) slot = i;
    if (slot < 0) fail("device queue overflow");
    else begin
      // a Put with instr_type True is an error in every OpenTitan device (tlul_err, instr_wr_err)
      e = beat_err(a_addr) | ((a_opcode != 3'd4) && (a_user[17:14] === 4'h6)) | (dev_flip_op && dev_flip_err);
      base = mi(a_addr, 0);
      rd = '0;
      for (i = 0; i < SB; i = i + 1) rd[i*8 +: 8] = mem[base + i];
      if (a_opcode == 3'd4) begin q_op[slot] = 3'd1; q_data[slot] = rd; end
      else begin
        q_op[slot] = 3'd0; q_data[slot] = '0;
        if (!e) for (i = 0; i < SB; i = i + 1) if (a_mask[i]) mem[base + i] = a_data[i*8 +: 8];
      end
      if (dev_flip_op) begin q_op[slot] = (a_opcode == 3'd4) ? 3'd0 : 3'd1; dev_flip_op = 0; end
      if (e && a_opcode == 3'd4) q_data[slot] = {DW{1'b1}};
      q_err[slot] = e; q_src[slot] = a_src;
      q_time[slot] = cycle + 1 + kn_dly + (kn_ideal ? 0 : ($unsigned($random(seed)) % (kn_dmx + 1)));
      q_used[slot] = 1;
      q_seq[slot] = seq_ctr; seq_ctr = seq_ctr + 1;
    end
  end
  integer d_taken = 0;
  always @(posedge clk) if (!scen) begin : devresp
    integer i, pick, cnt;
    if (d_valid && !d_ready) begin
      // hold the response until the bridge takes it
    end else begin
      if (d_valid && d_ready) d_taken = d_taken + 1;
      pick = -1; cnt = 0;
      for (i = 0; i < 64; i = i + 1)
        if (q_used[i] && q_time[i] <= cycle) begin
          if (dev_rev) begin if (pick < 0 || q_seq[i] > q_seq[pick]) pick = i; end
          else if (kn_reorder && ($unsigned($random(seed)) % (cnt + 1) == 0)) pick = i;
          else if (!kn_reorder && pick < 0) pick = i;
          cnt = cnt + 1;
        end
      if (dev_pause) pick = -1;
      d_valid <= 0; d_err <= 0; d_opcode <= 'x; d_src <= 'x; d_data <= 'x;
      if (inj_v) begin
        d_valid <= 1; d_opcode <= inj_op; d_src <= inj_src; d_data <= {DW{1'b1}}; inj_v = 0;
      end else if (pick >= 0 && rst_n === 1'b1) begin
        d_valid <= 1; d_opcode <= q_op[pick]; d_src <= q_src[pick]; d_data <= q_data[pick]; d_err <= q_err[pick];
        q_used[pick] = 0;
      end
    end
  end

  // ---------------- R and B readiness
  reg rb_free = 0;
  always @(posedge clk) if (!scen) begin
    rready <= (kn_ideal || rb_free) ? 1'b1 : (($unsigned($random(seed)) % kn_bpr) != 0);
    bready <= (kn_ideal || rb_free) ? 1'b1 : (($unsigned($random(seed)) % kn_bpr) != 0);
  end

  // ---------------- one batch of transactions
  integer to_cnt;
  task run_batch(input integer n);
    integer i;
    begin
      sb_init(n);
      chk_i.clear_trackers;
      ill_cnt = 0; wl_cnt_exp = 0;
      for (i = 0; i < n; i = i + 1) begin
        gen_tx(0, i); gen_tx(1, i);
        if (r_ill[i]) ill_cnt = ill_cnt + 1;
        if (w_ill[i]) ill_cnt = ill_cnt + 1;
        if (w_wlbad[i] && !w_ill[i]) wl_cnt_exp = wl_cnt_exp + 1;
      end
      mask_axi_illegal = kn_illegal; mask_wlast = kn_wlast;
      mon_en = 1;
      fork
        begin : arl
          integer k, gap;
          for (k = 0; k < n; k = k + 1) begin
            gap = kn_ideal ? 0 : ($unsigned($random(seed)) % 4);
            repeat (gap) @(posedge clk);
            ar_send(k);
          end
        end
        begin : awl
          integer k, gap;
          for (k = 0; k < n; k = k + 1) begin
            gap = kn_ideal ? 0 : ($unsigned($random(seed)) % 5);
            repeat (gap) @(posedge clk);
            aw_send(k);
          end
        end
        begin : wl
          integer k, j;
          for (k = 0; k < n; k = k + 1) for (j = 0; j <= w_len[k]; j = j + 1) w_beat(k, j, 1'b1);
        end
      join
      to_cnt = 0;
      while ((rd_done < n || wb_done < n) && to_cnt < 200000) begin @(posedge clk); to_cnt = to_cnt + 1; end
      if (to_cnt >= 200000) fail("batch timeout, a transaction did not complete");
      repeat (40) @(posedge clk);
      mon_en = 0;
      mask_axi_illegal = 0; mask_wlast = 0;
      chk_i.chk(63, 1'b1, rd_done == n && wb_done == n);
      chk_i.chk(62, 1'b1, (acc_get == sum_get(n)) && (acc_put == sum_put(n)));
      chk_i.chk(66, 1'b1, evt_cnt == ill_cnt + wl_cnt_exp);
      if (acc_get != sum_get(n) || acc_put != sum_put(n)) $display("  requests: get %0d expected %0d, put %0d expected %0d", acc_get, sum_get(n), acc_put, sum_put(n));
      if (evt_cnt != ill_cnt + wl_cnt_exp) $display("  events: %0d expected %0d", evt_cnt, ill_cnt + wl_cnt_exp);
    end
  endtask
  function integer sum_get(input integer n);
    integer i;
    begin sum_get = 0; for (i = 0; i < n; i = i + 1) if (!r_ill[i]) sum_get = sum_get + r_len[i] + 1; end
  endfunction
  function integer sum_put(input integer n);
    integer i;
    begin sum_put = 0; for (i = 0; i < n; i = i + 1) if (!w_ill[i]) sum_put = sum_put + w_len[i] + 1; end
  endfunction

  task idle_wait(input integer n);
    begin repeat (n) @(posedge clk); end
  endtask

  // ---------------- reset helper
  // The reset is asserted at a falling edge of the clock (away from the sampling edge) and released at a
  // rising edge, as the specification requires (asynchronous assertion, synchronous release).
  task do_reset(input integer n);
    begin
      @(negedge clk);
      rst_n = 0;
      arvalid <= 0; awvalid <= 0; wvalid <= 0; wlast <= 0;
      repeat (n) @(posedge clk);
      rst_n <= 1;
    end
  endtask

  // ---------------- directed phases
  integer t0, t1, t2, seq_i;
  reg [255:0] seq_str;
  integer pulse_cnt;

  localparam integer REQ_LAT = 3;   // request latency in cycles (REQ-PERF-001)
  // single AXI read in an idle bridge with ideal handshakes: request latency and response latency
  task single_read(input [IDW-1:0] id, input [AW-1:0] a, input [7:0] ln);
    integer c_ar, c_a, c_d, c_r;
    begin
      c_ar = -1; c_a = -1; c_d = -1; c_r = -1;
      fork
        begin
          @(posedge clk); arvalid <= 1; arid <= id; araddr <= a; arlen <= ln; arsize <= 2; arburst <= 1; arprot <= 0;
          @(posedge clk); while (!arready) @(posedge clk);
          c_ar = cycle; arvalid <= 0;
        end
        begin : watch
          integer k;
          for (k = 0; k < 60; k = k + 1) begin
            @(posedge clk);
            if (c_a < 0 && a_valid && a_ready) c_a = cycle;
            if (c_d < 0 && d_valid && d_ready) c_d = cycle;
            if (c_r < 0 && rvalid && rready) c_r = cycle;
          end
        end
      join
      chk_i.chk(69, 1'b1, (c_a == c_ar + REQ_LAT) && (c_r == c_d + 1));
      if (!((c_a == c_ar + REQ_LAT) && (c_r == c_d + 1))) $display("  latency: AR %0d A %0d D %0d R %0d", c_ar, c_a, c_d, c_r);
    end
  endtask
  task single_write(input [IDW-1:0] id, input [AW-1:0] a);
    integer c_aw, c_a, c_d, c_b;
    begin
      c_aw = -1; c_a = -1; c_d = -1; c_b = -1;
      fork
        begin
          @(posedge clk); awvalid <= 1; awid <= id; awaddr <= a; awlen <= 0; awsize <= 2; awburst <= 1; awprot <= 0;
          wvalid <= 1; wdata <= 32'h12345678; wstrb <= {SB{1'b1}}; wlast <= 1;
          @(posedge clk); while (!awready) @(posedge clk);
          c_aw = cycle; awvalid <= 0;
          while (!wready) @(posedge clk);
          wvalid <= 0; wlast <= 0;
        end
        begin : watch
          integer k;
          for (k = 0; k < 60; k = k + 1) begin
            @(posedge clk);
            if (c_a < 0 && a_valid && a_ready) c_a = cycle;
            if (c_d < 0 && d_valid && d_ready) c_d = cycle;
            if (c_b < 0 && bvalid && bready) c_b = cycle;
          end
        end
      join
      chk_i.chk(69, 1'b1, (c_a == c_aw + REQ_LAT) && (c_b == c_d + 1));
      if (!((c_a == c_aw + REQ_LAT) && (c_b == c_d + 1))) $display("  latency: AW %0d A %0d D %0d B %0d", c_aw, c_a, c_d, c_b);
    end
  endtask

  // write with AWPROT[2] = 1 to a device with the OpenTitan rule for Put (tlul_err, instr_wr_err): one full and one
  // partial write get OKAY and change the memory; a read with ARPROT[2] = 1 still carries instr_type True (REQ-FUNC-008)
  task instr_access;
    integer k, i, c, b_ok, b_n, g_ok;
    reg [AW-1:0] a;
    reg [31:0] dat;
    reg [3:0] st;
    reg [7:0] old [0:3];
    reg ok;
    begin
      for (k = 0; k < 2; k = k + 1) begin
        a = 20'h80400 + k * SB; dat = 32'hA5C30F1E + k; st = (k == 0) ? 4'b1111 : 4'b0101;
        for (i = 0; i < 4; i = i + 1) old[i] = mem[a + i];
        b_ok = 0; b_n = 0;
        fork
          begin
            @(posedge clk); awvalid <= 1; awid <= 1; awaddr <= a; awlen <= 0; awsize <= 2; awburst <= 1; awprot <= 3'b100;
            wvalid <= 1; wdata <= dat; wstrb <= st; wlast <= 1;
            @(posedge clk); while (!awready) @(posedge clk);
            awvalid <= 0;
            while (!wready) @(posedge clk);
            wvalid <= 0; wlast <= 0;
          end
          for (c = 0; c < 40; c = c + 1) begin
            @(posedge clk);
            if (bvalid && bready) begin b_n = b_n + 1; if (bresp === 2'b00) b_ok = b_ok + 1; end
          end
        join
        ok = (b_n == 1) && (b_ok == 1);
        for (i = 0; i < 4; i = i + 1) if (mem[a + i] !== (st[i] ? dat[i*8 +: 8] : old[i])) ok = 0;
        chk_i.chk(72, 1'b1, ok);
        if (!ok) $display("  write with AWPROT[2] = 1, strobe %b: B responses %0d, OKAY %0d, memory %h %h %h %h", st, b_n, b_ok, mem[a+3], mem[a+2], mem[a+1], mem[a]);
      end
      g_ok = 0;
      fork
        begin
          @(posedge clk); arvalid <= 1; arid <= 1; araddr <= 20'h200; arlen <= 0; arsize <= 2; arburst <= 1; arprot <= 3'b100;
          @(posedge clk); while (!arready) @(posedge clk);
          arvalid <= 0; arprot <= 0;
        end
        for (c = 0; c < 40; c = c + 1) begin
          @(posedge clk);
          if (a_valid && a_ready && a_opcode == 3'd4 && a_user[17:14] === 4'h6) g_ok = g_ok + 1;
        end
      join
      chk_i.chk(72, 1'b1, g_ok == 1);
      if (g_ok != 1) $display("  read with ARPROT[2] = 1: %0d Get requests with instr_type True (expected 1)", g_ok);
      awprot <= 0;
    end
  endtask

  // continuity of a burst and of two bursts back to back (REQ-PERF-003, PERF-005); a burst needs one free read slot
  // per beat, so the burst length and the burst count follow NRD (a single slot cannot hold a burst)
  task burst_continuity;
    localparam integer BLEN = (NRD >= 8) ? 7 : (NRD >= 4) ? 3 : 1;
    localparam integer NB = (NRD >= 16) ? 2 : 1;
    integer first_a, last_a, na, k, nr, first_r, last_r, exp_n;
    reg ok;
    begin
      if (NRD >= 2) begin
        na = 0; nr = 0; first_a = -1; last_a = -1; first_r = -1; last_r = -1;
        exp_n = NB * (BLEN + 1);
        fork
          begin
            @(posedge clk); arvalid <= 1; arid <= 3; araddr <= 20'h1000; arlen <= BLEN; arsize <= 2; arburst <= 1; arprot <= 0;
            @(posedge clk); while (!arready) @(posedge clk);
            arvalid <= 0;
            if (NB == 2) begin
              @(posedge clk); arvalid <= 1; arid <= 4; araddr <= 20'h2000; arlen <= BLEN; arsize <= 2; arburst <= 1;
              @(posedge clk); while (!arready) @(posedge clk);
              arvalid <= 0;
            end
          end
          begin
            for (k = 0; k < 60; k = k + 1) begin
              @(posedge clk);
              if (a_valid && a_ready) begin if (first_a < 0) first_a = cycle; last_a = cycle; na = na + 1; end
              if (rvalid && rready) begin if (first_r < 0) first_r = cycle; last_r = cycle; nr = nr + 1; end
            end
          end
        join
        ok = (na == exp_n) && (last_a - first_a == exp_n - 1) && (nr == exp_n) && (last_r - first_r == exp_n - 1);
        chk_i.chk(71, 1'b1, ok);
        if (!ok) $display("  continuity: requests %0d span %0d, R beats %0d span %0d (expected %0d)", na, last_a - first_a, nr, last_r - first_r, exp_n);
      end
    end
  endtask

  // rate of one long burst against the slot formula (REQ-PERF-003, REQ-PERF-004): a slot comes back after 4 + k cycles,
  // k = extra cycles of the device. This device model answers one cycle later than the ideal device of the specification,
  // so k = k_dly + 1. N slots carry N requests per 4 + k cycles, at most one request per cycle.
  task slot_rate(input is_wr, input integer k_dly);
    localparam integer NB = 32;
    integer n, trip, exp_span, na, first_a, last_a, c, k;
    begin
      n = is_wr ? NWR : NRD; trip = 4 + (k_dly + 1);
      exp_span = (n >= trip) ? NB - 1 : ((NB - 1) / n) * trip + (NB - 1) % n;
      na = 0; first_a = 0; last_a = 0; kn_dly = k_dly;
      fork
        begin
          @(posedge clk);
          if (is_wr) begin
            awvalid <= 1; awid <= 1; awaddr <= 20'h84000; awlen <= NB - 1; awsize <= 2; awburst <= 1; awprot <= 0;
            @(posedge clk); while (!awready) @(posedge clk);
            awvalid <= 0;
          end else begin
            arvalid <= 1; arid <= 1; araddr <= 20'h4000; arlen <= NB - 1; arsize <= 2; arburst <= 1; arprot <= 0;
            @(posedge clk); while (!arready) @(posedge clk);
            arvalid <= 0;
          end
        end
        if (is_wr) begin
          @(posedge clk);
          for (k = 0; k < NB; k = k + 1) begin
            wvalid <= 1; wdata <= k; wstrb <= '0; wlast <= (k == NB - 1);
            @(posedge clk); while (!wready) @(posedge clk);
          end
          wvalid <= 0; wlast <= 0;
        end
        for (c = 0; c < 40 + NB * trip; c = c + 1) begin
          @(posedge clk);
          if (a_valid && a_ready) begin if (na == 0) first_a = cycle; last_a = cycle; na = na + 1; end
        end
      join
      kn_dly = 0;
      chk_i.chk(86, 1'b1, (na == NB) && (last_a - first_a == exp_span));
      if (!((na == NB) && (last_a - first_a == exp_span)))
        $display("  slot rate: %0s, %0d slots, k = %0d: %0d requests, span %0d (expected %0d)", is_wr ? "write" : "read", n, k_dly + 1, na, last_a - first_a, exp_span);
    end
  endtask

  // consecutive read bursts of nb beats (BUG-012). The expected request times come from the specification: one request per
  // cycle, a slot is free again 4 + k cycles after its request, and the first beat of a burst needs min(nb, slots) free slots
  task burst_rate(input integer nb, input integer k_dly);
    localparam integer NBST = 4;
    integer trip, need, na, c, b, i, j, bad, period, t_exp [0:NBST*16-1], t_got [0:NBST*16-1];
    begin
      trip = 4 + (k_dly + 1); need = (nb < NRD) ? nb : NRD; na = 0; bad = 0; kn_dly = k_dly;
      t_exp[0] = 0;
      for (i = 1; i < NBST * nb; i = i + 1) begin
        t_exp[i] = t_exp[i-1] + 1;
        j = (i % nb == 0) ? i - (NRD - need) - 1 : i - NRD;
        if (j >= 0 && t_exp[j] + trip > t_exp[i]) t_exp[i] = t_exp[j] + trip;
      end
      fork
        begin
          @(posedge clk);
          for (b = 0; b < NBST; b = b + 1) begin
            arvalid <= 1; arid <= 1; araddr <= 20'h4000 + b * nb * 4; arlen <= nb - 1; arsize <= 2; arburst <= 1; arprot <= 0;
            @(posedge clk); while (!arready) @(posedge clk);
          end
          arvalid <= 0;
        end
        for (c = 0; c < 60 + NBST * nb * trip; c = c + 1) begin
          @(posedge clk);
          if (a_valid && a_ready) begin if (na < NBST * nb) t_got[na] = cycle; na = na + 1; end
        end
      join
      kn_dly = 0;
      for (i = 0; i < NBST * nb; i = i + 1) if (t_got[i] - t_got[0] != t_exp[i]) bad = bad + 1;
      chk_i.chk(87, 1'b1, (na == NBST * nb) && (bad == 0));
      period = t_got[(NBST-1)*nb] - t_got[(NBST-2)*nb];
      $display("  burst rate: %0d-beat reads, %0d slots, k = %0d: one burst per %0d cycles (expected %0d), %0d request times differ",
               nb, NRD, k_dly + 1, period, t_exp[(NBST-1)*nb] - t_exp[(NBST-2)*nb], bad);
    end
  endtask

  // response with a wrong opcode: SLVERR and one bad pulse, nothing else
  task wrong_opcode(input is_wr);
    integer bad_before, bd;
    begin
      bad_before = 0; bd = 0;
      mask_tl_resp = 1; dev_flip_op = 1;
      pulse_cnt = 0;
      fork
        begin
          @(posedge clk);
          if (is_wr) begin
            awvalid <= 1; awid <= 5; awaddr <= 20'h80100; awlen <= 0; awsize <= 2; awburst <= 1; awprot <= 0;
            wvalid <= 1; wdata <= 32'hCAFEF00D; wstrb <= {SB{1'b1}}; wlast <= 1;
            @(posedge clk); while (!awready) @(posedge clk);
            awvalid <= 0; while (!wready) @(posedge clk); wvalid <= 0; wlast <= 0;
          end else begin
            arvalid <= 1; arid <= 5; araddr <= 20'h100; arlen <= 0; arsize <= 2; arburst <= 1; arprot <= 0;
            @(posedge clk); while (!arready) @(posedge clk);
            arvalid <= 0;
          end
        end
        begin : watch
          integer k;
          for (k = 0; k < 60; k = k + 1) begin
            @(posedge clk);
            if (evt_bad) pulse_cnt = pulse_cnt + 1;
            if (is_wr && bvalid && bready) chk_i.chk(67, 1'b1, bresp === 2'b10);
            if (!is_wr && rvalid && rready) chk_i.chk(67, 1'b1, rresp === 2'b10);
          end
        end
      join
      chk_i.chk(67, 1'b1, pulse_cnt == 1);
      mask_tl_resp = 0;
      idle_wait(4);
    end
  endtask

  // d_error and a wrong opcode in one channel-D beat (COL-011, REQ-ERR-004): the first beat of a two-beat burst gets
  // both. One bad-response pulse in the cycle after the beat, no orphan pulse. Read: SLVERR and RDATA 0 on this beat
  // only, the second beat is OKAY with its data. Write: one B response with SLVERR.
  task err_and_opcode(input is_wr);
    integer k, c, c_both, c_bad, n_bad, n_orph, n_rsp, n_b;
    reg ok;
    begin
      c_both = -1; c_bad = -1; n_bad = 0; n_orph = 0; n_rsp = 0; n_b = 0; ok = 1;
      mask_tl_resp = 1; dev_flip_err = 1; dev_flip_op = 1;
      fork
        begin
          @(posedge clk);
          if (is_wr) begin
            awvalid <= 1; awid <= 1; awaddr <= 20'h80140; awlen <= 1; awsize <= 2; awburst <= 1; awprot <= 0;
            @(posedge clk); while (!awready) @(posedge clk);
            awvalid <= 0;
            for (k = 0; k < 2; k = k + 1) begin
              wvalid <= 1; wdata <= {(DW/32){32'h0BAD0000 + k}}; wstrb <= {SB{1'b1}}; wlast <= (k == 1);
              @(posedge clk); while (!wready) @(posedge clk);
            end
            wvalid <= 0; wlast <= 0;
          end else begin
            arvalid <= 1; arid <= 1; araddr <= 20'h140; arlen <= 1; arsize <= 2; arburst <= 1; arprot <= 0;
            @(posedge clk); while (!arready) @(posedge clk);
            arvalid <= 0;
          end
        end
        for (c = 0; c < 60; c = c + 1) begin : watch
          integer i, lo;
          @(posedge clk);
          if (d_valid && d_ready && d_err && (d_opcode == (is_wr ? 3'd1 : 3'd0))) c_both = cycle;
          if (evt_bad) begin n_bad = n_bad + 1; c_bad = cycle; end
          if (evt_orphan) n_orph = n_orph + 1;
          if (rvalid && rready) begin
            if (n_rsp == 0) begin if (rresp !== 2'b10 || rdata !== {DW{1'b0}} || rlast !== 1'b0) ok = 0; end
            else begin
              if (rresp !== 2'b00 || rlast !== 1'b1) ok = 0;
              lo = 20'h144 % SB;
              for (i = lo; i < lo + 4; i = i + 1) if (rdata[i*8 +: 8] !== pat(mi(20'h144, i))) ok = 0;
            end
            n_rsp = n_rsp + 1;
          end
          if (bvalid && bready) begin n_b = n_b + 1; if (bresp !== 2'b10) ok = 0; end
        end
      join
      ok = ok && (c_both >= 0) && (n_bad == 1) && (c_bad == c_both + 1) && (n_orph == 0) && (n_rsp == (is_wr ? 0 : 2)) && (n_b == (is_wr ? 1 : 0));
      chk_i.chk(88, 1'b1, ok);
      if (!ok) $display("  error and opcode, write %0d: beat at %0d, bad pulses %0d (last at %0d), orphan pulses %0d, R beats %0d, B %0d",
                        is_wr, c_both, n_bad, c_bad, n_orph, n_rsp, n_b);
      mask_tl_resp = 0; dev_flip_err = 0;
      idle_wait(4);
    end
  endtask

  // stray response for a slot that is allocated at the same edge (COL-014, REQ-ERR-005). In an idle bridge the slot
  // with index 0 is allocated at the end of the cycle after the AR (AW) handshake; a beat with this tag and the right
  // opcode is presented in exactly this cycle. It is orphaned, and the slot still waits for its own response.
  task stray_at_alloc(input is_wr);
    integer c, c_ax, c_stray, c_orph, c_own, c_rsp, n_orph, n_bad, n_rsp;
    reg ok;
    begin
      c_ax = -1; c_stray = -1; c_orph = -1; c_own = -1; c_rsp = -1; n_orph = 0; n_bad = 0; n_rsp = 0; ok = 1;
      mask_tl_resp = 1;
      fork
        begin
          @(posedge clk);
          if (is_wr) begin
            awvalid <= 1; awid <= 1; awaddr <= 20'h80180; awlen <= 0; awsize <= 2; awburst <= 1; awprot <= 0;
            wvalid <= 1; wdata <= {(DW/32){32'h5712A9E1}}; wstrb <= {SB{1'b1}}; wlast <= 1;
          end else begin
            arvalid <= 1; arid <= 1; araddr <= 20'h180; arlen <= 0; arsize <= 2; arburst <= 1; arprot <= 0;
          end
          // the injected beat is driven at the edge of the handshake and taken at the next one
          @(negedge clk); inj_op = is_wr ? 3'd0 : 3'd1; inj_src = is_wr ? (1 << SLOT_IW) : 0; inj_v = 1;
          @(posedge clk);
          if (is_wr ? !(awready && wready) : !arready) ok = 0;
          c_ax = cycle;
          arvalid <= 0; awvalid <= 0; wvalid <= 0; wlast <= 0;
        end
        for (c = 0; c < 40; c = c + 1) begin : watch
          integer i, lo;
          @(posedge clk);
          if (d_valid && d_ready) begin if (c_stray < 0) c_stray = cycle; else c_own = cycle; end
          if (evt_orphan) begin n_orph = n_orph + 1; c_orph = cycle; end
          if (evt_bad) n_bad = n_bad + 1;
          if (rvalid && rready) begin
            n_rsp = n_rsp + 1; c_rsp = cycle;
            if (is_wr || rresp !== 2'b00 || rlast !== 1'b1) ok = 0;
            lo = 20'h180 % SB;
            for (i = lo; i < lo + 4; i = i + 1) if (rdata[i*8 +: 8] !== pat(mi(20'h180, i))) ok = 0;
          end
          if (bvalid && bready) begin
            n_rsp = n_rsp + 1; c_rsp = cycle;
            if (!is_wr || bresp !== 2'b00) ok = 0;
          end
        end
      join
      ok = ok && (c_stray == c_ax + 1) && (n_orph == 1) && (c_orph == c_stray + 1) && (n_bad == 0) && (n_rsp == 1) && (c_own > c_stray) && (c_rsp == c_own + 1);
      chk_i.chk(89, 1'b1, ok);
      if (!ok) $display("  stray response at the allocation, write %0d: request %0d, stray %0d, orphan pulses %0d (last at %0d), bad %0d, own response %0d, responses %0d (last at %0d)",
                        is_wr, c_ax, c_stray, n_orph, c_orph, n_bad, c_own, n_rsp, c_rsp);
      mask_tl_resp = 0;
      idle_wait(4);
    end
  endtask

  // orphaned responses: tag of a free slot, tag with a bit above the slot field (REQ-ERR-005)
  task orphan_resp;
    integer c_before, k;
    begin
      mask_tl_resp = 1; pulse_cnt = 0;
      fork
        begin
          @(posedge clk); inj_v = 1; inj_op = 3'd1; inj_src = 5;
          repeat (4) @(posedge clk);
          inj_v = 1; inj_op = 3'd0; inj_src = (1 << (SRCW - 1)) | 3;
          repeat (4) @(posedge clk);
          inj_v = 1; inj_op = 3'd0; inj_src = 20;
          repeat (4) @(posedge clk);
        end
        begin
          for (k = 0; k < 30; k = k + 1) begin
            @(posedge clk);
            if (evt_orphan) pulse_cnt = pulse_cnt + 1;
            chk_i.chk(68, 1'b1, ~(rvalid | bvalid));
          end
        end
      join
      chk_i.chk(68, 1'b1, pulse_cnt == 3);
      mask_tl_resp = 0;
    end
  endtask


  // one single-beat read of the directed tests (AXI4 read, 4 bytes, INCR); the handshake ends the task
  task rd1(input [IDW-1:0] id, input [AW-1:0] a);
    begin
      arvalid <= 1; arid <= id; araddr <= a; arlen <= 0; arsize <= 2; arburst <= 1; arprot <= 0;
      @(posedge clk); while (!arready) @(posedge clk);
      arvalid <= 0;
    end
  endtask

  // R beat monitor of the directed tests: order of the RIDs and the data of every beat
  integer dm_n = 0, dm_mask = 0, dm_first = -1, dm_bad = 0, dm_req = 0;
  reg [AW-1:0] dm_addr [0:15];
  reg dm_on = 0;
  always @(posedge clk) if (dm_on && rst_n && rvalid && rready) begin : dmon
    integer i, lo, hi;
    if (dm_n == 0) dm_first = rid;
    if (dm_mask & (1 << rid)) dm_bad = dm_bad + 1;
    dm_mask = dm_mask | (1 << rid);
    lo = lane_lo(dm_addr[rid], 2, 1, 0); hi = lane_hi(dm_addr[rid], 2);
    for (i = lo; i <= hi; i = i + 1)
      if (rdata[i*8 +: 8] !== pat(mi(dm_addr[rid], i))) dm_bad = dm_bad + 1;
    if (rresp !== 2'b00 || rlast !== 1'b1) dm_bad = dm_bad + 1;
    dm_n = dm_n + 1;
  end
  always @(posedge clk) if (dm_on && rst_n && a_valid && a_ready) dm_req = dm_req + 1;

  // two reads of different IDs, the device answers the newest request first (REQ-FUNC-009, 010, 018, 019): with two
  // ID contexts the second ID overtakes, with one context the IDs are serialized and the order is kept
  task id_overtake;
    reg ok_data, ok_order;
    begin
      dm_n = 0; dm_mask = 0; dm_first = -1; dm_bad = 0; dm_req = 0;
      dm_addr[0] = 20'h400; dm_addr[1] = 20'h500;
      dev_pause = 1; dev_rev = 1; dm_on = 1;
      @(posedge clk); rd1(0, dm_addr[0]); rd1(1, dm_addr[1]);
      idle_wait(12);
      dev_pause = 0;
      idle_wait(40);
      ok_data = (dm_n == 2) && (dm_mask == 3) && (dm_bad == 0);
      ok_order = (NIDR >= 2) ? (dm_first == 1) : (dm_first == 0);
      chk_i.chk(76, 1'b1, ok_data);
      chk_i.chk(77, 1'b1, ok_order);
      if (!(ok_data && ok_order)) $display("  id overtake: beats %0d mask %0d first %0d bad %0d requests %0d", dm_n, dm_mask, dm_first, dm_bad, dm_req);
      dm_on = 0; dev_rev = 0; idle_wait(6);
    end
  endtask

  // NIDR + 1 reads of different IDs while the device is paused: only NIDR requests reach the device, the last burst
  // waits at the request engine (REQ-FUNC-018); after the release every burst completes
  task ctx_exhaust;
    integer k, req_paused;
    reg ok;
    begin
      dm_n = 0; dm_mask = 0; dm_first = -1; dm_bad = 0; dm_req = 0;
      for (k = 0; k <= NIDR; k = k + 1) dm_addr[k] = 20'h800 + 20'h40 * k;
      dev_pause = 1; dev_rev = 0; dm_on = 1;
      @(posedge clk);
      for (k = 0; k <= NIDR; k = k + 1) rd1(k, dm_addr[k]);
      idle_wait(20);
      req_paused = dm_req;
      dev_pause = 0;
      idle_wait(60 + 4 * NIDR);
      ok = (req_paused == NIDR) && (dm_n == NIDR + 1) && (dm_mask == ((1 << (NIDR + 1)) - 1)) && (dm_bad == 0);
      chk_i.chk(78, 1'b1, ok);
      if (!ok) $display("  context exhaustion: requests while paused %0d (expected %0d), beats %0d, mask %0h, bad %0d", req_paused, NIDR, dm_n, dm_mask, dm_bad);
      dm_on = 0; idle_wait(6);
    end
  endtask

  // a channel-D beat presented in the first cycle after the release of the reset (d_ready is still 0) is accepted one
  // cycle later and gives one orphan pulse, not two (REQ-RESET-003)
  task cycle1_beat;
    integer k;
    begin
      mask_tl_resp = 1; pulse_cnt = 0;
      @(negedge clk); rst_n = 0; arvalid <= 0; awvalid <= 0; wvalid <= 0; wlast <= 0;
      repeat (3) @(posedge clk);
      @(negedge clk); inj_v = 1; inj_op = 3'd1; inj_src = 1;
      @(posedge clk); rst_n <= 1;
      for (k = 0; k < 20; k = k + 1) begin
        @(posedge clk);
        if (evt_orphan) pulse_cnt = pulse_cnt + 1;
      end
      chk_i.chk(75, 1'b1, (pulse_cnt == 1) && (rvalid === 1'b0) && (bvalid === 1'b0));
      if (pulse_cnt != 1) $display("  cycle-1 beat: %0d orphan pulses (expected 1)", pulse_cnt);
      mask_tl_resp = 0;
      idle_wait(6);
    end
  endtask

  // reset of the bridge alone while the device still owes two read responses (REQ-RESET-003, DEC-026). drain = 1: no
  // new request until both old responses came back: each one is an orphan, and the next read gets its own data.
  // drain = 0 (only with +TEST=stale_alias): a new read is sent first and takes tag 0 again, so the old response
  // answers it. This is the documented limit that makes the common reset or the drain necessary.
  task bridge_only_reset(input drain);
    integer k, orph, r_early;
    begin
      dm_n = 0; dm_mask = 0; dm_first = -1; dm_bad = 0; dm_req = 0;
      dev_pause = 1; dev_rev = 0; mask_tl_resp = 1;
      @(posedge clk); rd1(0, 20'h600); rd1(0, 20'h640);
      idle_wait(12);
      do_reset(3); idle_wait(4);
      dm_addr[0] = 20'h700; dm_on = 1;
      if (!drain) begin rd1(0, dm_addr[0]); idle_wait(8); end
      orph = 0; r_early = 0;
      dev_pause = 0;
      for (k = 0; k < 40; k = k + 1) begin
        @(posedge clk);
        if (evt_orphan) orph = orph + 1;
        if (rvalid) r_early = r_early + 1;
      end
      if (drain) begin
        rd1(0, dm_addr[0]); idle_wait(20);
        chk_i.chk(81, 1'b1, (orph == 2) && (r_early == 0) && (dm_n == 1) && (dm_bad == 0));
        if (!((orph == 2) && (r_early == 0) && (dm_n == 1) && (dm_bad == 0)))
          $display("  bridge-only reset: orphans %0d (expected 2), early R beats %0d, R beats %0d, bad %0d", orph, r_early, dm_n, dm_bad);
      end else
        $display("STALE-ALIAS: R beats %0d, wrong bytes %0d, orphan pulses %0d (new read answered by the old response: %0s)",
                 dm_n, dm_bad, orph, (dm_n == 1 && dm_bad > 0) ? "yes" : "no");
      dm_on = 0; mask_tl_resp = 0; idle_wait(6);
    end
  endtask

  // arbitration order of simultaneous read and write requests (REQ-FUNC-013, REQ-FUNC-014)
  task arb_order;
    integer k, n, ok;
    reg [63:0] ops;
    begin
      n = 0; ops = 0;
      fork
        begin
          @(posedge clk);
          arvalid <= 1; arid <= 2; araddr <= 20'h3000; arlen <= 7; arsize <= 2; arburst <= 1; arprot <= 0;
          @(posedge clk); while (!arready) @(posedge clk);
          arvalid <= 0;
        end
        begin
          @(posedge clk);
          awvalid <= 1; awid <= 2; awaddr <= 20'h83000; awlen <= 7; awsize <= 2; awburst <= 1; awprot <= 0;
          @(posedge clk); while (!awready) @(posedge clk);
          awvalid <= 0;
        end
        begin : wdrv
          integer kk;
          @(posedge clk);
          for (kk = 0; kk < 8; kk = kk + 1) begin
            wvalid <= 1; wdata <= 32'h11111111 + kk; wstrb <= {SB{1'b1}}; wlast <= (kk == 7);
            @(posedge clk); while (!wready) @(posedge clk);
          end
          wvalid <= 0; wlast <= 0;
        end
        begin
          for (k = 0; k < 50; k = k + 1) begin
            @(posedge clk);
            if (a_valid && a_ready && n < 16) begin ops[n] = (a_opcode == 3'd4); n = n + 1; end
          end
        end
      join
      // ops[i] = 1 for a Get request: expected order of the 16 requests per mode
      // expected order from the specification: mode 0 alternates, starting with the read request; mode 1 (2) grants the
      // read (write) request in every tie, except that with ARBLIM = N > 0 every (N+1)th tie goes to the other direction
      ok = 1;
      begin : arb_model
        integer nr, nw, lose;
        reg exp_rd, pref_rd;
        nr = 8; nw = 8; lose = 0;
        for (k = 0; k < 16; k = k + 1) begin
          if (nr > 0 && nw > 0) begin
            pref_rd = (ARB == 1);
            if (ARB == 0) exp_rd = ((k % 2) == 0);
            else if (ARBLIM != 0 && lose >= ARBLIM) exp_rd = !pref_rd;
            else exp_rd = pref_rd;
            if (ARB != 0 && ARBLIM != 0) lose = (exp_rd == pref_rd) ? lose + 1 : 0;
          end else exp_rd = (nr > 0);
          if (exp_rd) nr = nr - 1; else nw = nw - 1;
          if (ops[k] !== exp_rd) ok = 0;
        end
      end
      chk_i.chk(74, 1'b1, ok == 1 && n == 16);
      if (!(ok == 1 && n == 16)) $display("  arbitration order: %b (n=%0d)", ops[15:0], n);
    end
  endtask

  // one write burst of four beats with the given WLAST pattern (bit k = WLAST of beat k): cycles of o_evt_axi_err_wr
  // and the B response are compared with the expected values (REQ-ERR-003, REQ-ERR-006, DEC-027)
  task wlast_burst(input [1:0] burst, input [3:0] lasts, input integer exp_evt, input [1:0] exp_resp);
    integer k, c, ev, nb;
    reg resp_ok;
    begin
      ev = 0; nb = 0; resp_ok = 1;
      fork
        begin
          @(posedge clk); awvalid <= 1; awid <= 1; awaddr <= 20'h80500; awlen <= 3; awsize <= 2; awburst <= burst; awprot <= 0;
          @(posedge clk); while (!awready) @(posedge clk);
          awvalid <= 0;
          for (k = 0; k < 4; k = k + 1) begin
            wvalid <= 1; wdata <= k; wstrb <= '0; wlast <= lasts[k];
            @(posedge clk); while (!wready) @(posedge clk);
          end
          wvalid <= 0; wlast <= 0;
        end
        for (c = 0; c < 50; c = c + 1) begin
          @(posedge clk);
          if (evt_axi_err_wr) ev = ev + 1;
          if (bvalid && bready) begin nb = nb + 1; if (bresp !== exp_resp) resp_ok = 0; end
        end
      join
      chk_i.chk(82, 1'b1, (ev == exp_evt) && (nb == 1) && resp_ok);
      if (!((ev == exp_evt) && (nb == 1) && resp_ok))
        $display("  WLAST pattern %b, burst type %0d: %0d event cycles (expected %0d), %0d B responses", lasts, burst, ev, exp_evt, nb);
    end
  endtask
  task wlast_events;
    begin
      mask_wlast = 1; mask_axi_illegal = 1;
      wlast_burst(2'd1, 4'b0010, 1, 2'b00);   // early WLAST, none on the last beat
      wlast_burst(2'd1, 4'b1000, 0, 2'b00);   // correct burst after a faulty one
      wlast_burst(2'd1, 4'b1111, 1, 2'b00);   // three wrong beats in a row
      wlast_burst(2'd1, 4'b0000, 1, 2'b00);   // WLAST missing
      wlast_burst(2'd3, 4'b0000, 1, 2'b10);   // illegal burst with WLAST missing
      wlast_burst(2'd3, 4'b0111, 1, 2'b10);   // illegal burst with four wrong beats
      wlast_burst(2'd1, 4'b1000, 0, 2'b00);
      chk_i.clear_trackers;
      mask_wlast = 0; mask_axi_illegal = 0;
    end
  endtask

  // reset in the middle of traffic (REQ-RESET-001..003). paused = 1: the device stops its responses before the reset,
  // so it owes responses for sure. After the release the ready outputs are 0 in cycle 1 and 1 from cycle 2, each
  // response that the device still owes gives exactly one orphan pulse, and nothing reaches the AXI side.
  task reset_in_traffic(input paused);
    integer k, exp_orph, early, left;
    reg ok;
    begin
      kn_dmx = 20; kn_ideal = 0; kn_illegal = 0; kn_wlast = 0; kn_err = 0; kn_long = 0;
      sb_init(8);
      chk_i.clear_trackers;
      for (k = 0; k < 8; k = k + 1) begin gen_tx(0, k); gen_tx(1, k); end
      mask_axi_illegal = 0; mon_en = 0;
      fork : drv
        begin : ard
          integer ka;
          for (ka = 0; ka < 8; ka = ka + 1) ar_send(ka);
          forever @(posedge clk);
        end
        begin : awd
          integer kw;
          for (kw = 0; kw < 8; kw = kw + 1) aw_send(kw);
          forever @(posedge clk);
        end
        begin : wl
          integer kk, j;
          for (kk = 0; kk < 8; kk = kk + 1) for (j = 0; j <= w_len[kk]; j = j + 1) w_beat(kk, j, 1'b0);
          forever @(posedge clk);
        end
        begin
          repeat (30) @(posedge clk);
          dev_pause = paused;
          repeat (15) @(posedge clk);
        end
      join_any
      disable drv;
      // the tasks called by the driver threads are separate scopes: stop them too, or they keep driving the next batch
      disable ar_send; disable aw_send; disable w_beat;
      // abort the masters and assert the reset
      @(negedge clk);
      rst_n = 0; arvalid <= 0; awvalid <= 0; wvalid <= 0; wlast <= 0;
      mask_tl_resp = 1; pulse_cnt = 0; early = 0;
      // responses that the device still owes: queued ones and one that waits on channel D
      exp_orph = (d_valid === 1'b1) ? 1 : 0;
      for (k = 0; k < 64; k = k + 1) if (q_used[k]) exp_orph = exp_orph + 1;
      repeat (3) @(posedge clk);
      rst_n <= 1; dev_pause = 0;
      for (k = 0; k < 120; k = k + 1) begin
        @(posedge clk);
        if (k == 0) chk_i.chk(73, 1'b1, {awready, wready, arready, d_ready} === 4'b0000);
        if (k == 1) chk_i.chk(73, 1'b1, {awready, wready, arready, d_ready} === 4'b1111);
        if (evt_orphan) pulse_cnt = pulse_cnt + 1;
        if (rvalid !== 1'b0 || bvalid !== 1'b0 || a_valid !== 1'b0) early = early + 1;
      end
      left = 0;
      for (k = 0; k < 64; k = k + 1) if (q_used[k]) left = left + 1;
      ok = (pulse_cnt == exp_orph) && (early == 0) && (left == 0) && (!paused || exp_orph > 0);
      chk_i.chk(84, 1'b1, ok);
      if (!ok) $display("  reset in traffic: orphan pulses %0d (expected %0d), cycles with an output valid %0d, responses left %0d", pulse_cnt, exp_orph, early, left);
      mask_tl_resp = 0;
      // clear the device state and show that the bridge works after the reset
      for (k = 0; k < 64; k = k + 1) q_used[k] = 0;
      d_valid <= 0;
      for (k = 'h80000; k < MEMSZ; k = k + 1) shadow[k] = mem[k];
    end
  endtask

  // ---------------- stimulus coverage: both values of every bit of the ignored inputs and of the address bits above
  // 19, all PROT values and legal bursts of 256 beats were accepted in both directions (REL-26)
  reg [12:0] cv_aws1 = 0, cv_aws0 = 0, cv_ars1 = 0, cv_ars0 = 0;
  reg [17+SZW:0] cv_d1 = 0, cv_d0 = 0;
  reg [AW-1:20] cv_awa1 = 0, cv_awa0 = 0, cv_ara1 = 0, cv_ara0 = 0;
  reg [7:0] cv_awp = 0, cv_arp = 0;
  reg cv_awl = 0, cv_arl = 0;
  always @(posedge clk) if (!scen && rst_n === 1'b1) begin
    if (awvalid && awready) begin
      cv_aws1 = cv_aws1 | aw_side; cv_aws0 = cv_aws0 | ~aw_side; cv_awp[awprot] = 1'b1;
      cv_awa1 = cv_awa1 | awaddr[AW-1:20]; cv_awa0 = cv_awa0 | ~awaddr[AW-1:20];
      if (awlen == 8'd255 && !is_illegal(awaddr, awlen, awsize, awburst)) cv_awl = 1'b1;
    end
    if (arvalid && arready) begin
      cv_ars1 = cv_ars1 | ar_side; cv_ars0 = cv_ars0 | ~ar_side; cv_arp[arprot] = 1'b1;
      cv_ara1 = cv_ara1 | araddr[AW-1:20]; cv_ara0 = cv_ara0 | ~araddr[AW-1:20];
      if (arlen == 8'd255 && !is_illegal(araddr, arlen, arsize, arburst)) cv_arl = 1'b1;
    end
    if (d_valid && d_ready) begin
      cv_d1 = cv_d1 | {d_param, d_size, d_sink, d_user}; cv_d0 = cv_d0 | ~{d_param, d_size, d_sink, d_user};
    end
  end
  task check_stimulus;
    reg ok;
    begin
      ok = (&cv_aws1) & (&cv_aws0) & (&cv_ars1) & (&cv_ars0) & (&cv_d1) & (&cv_d0) & (&cv_awa1) & (&cv_awa0) &
           (&cv_ara1) & (&cv_ara0) & (&cv_awp) & (&cv_arp) & cv_awl & cv_arl;
      chk_i.chk(85, 1'b1, ok);
      if (!ok) $display("  stimulus: aw side %b %b, ar side %b %b, d %b %b, aw addr %b %b, ar addr %b %b, prot %b %b, 256 beats %b %b",
                        cv_aws1, cv_aws0, cv_ars1, cv_ars0, cv_d1, cv_d0, cv_awa1, cv_awa0, cv_ara1, cv_ara0, cv_awp, cv_arp, cv_awl, cv_arl);
    end
  endtask

  // ---------------- every output is 0 at every clock edge in reset (REQ-RESET-001)
  always @(posedge clk) if (!scen && rst_n === 1'b0)
    chk_i.chk(83, 1'b1, ({awready, wready, arready, d_ready, bvalid, bid, bresp, rvalid, rid, rdata, rresp, rlast} === '0) &&
                        ({a_valid, a_opcode, a_param, a_size, a_src, a_addr, a_mask, a_data, a_user} === '0) &&
                        ({evt_orphan, evt_bad, evt_axi_err_rd, evt_axi_err_wr} === '0));

  // ---------------- scenario mode: inputs from the specification figure
  integer fd, rcode;
  reg f_rst, f_awvalid, f_wvalid, f_bready, f_arvalid, f_rready, f_aready, f_dvalid, f_derr, f_wlast;
  reg [IDW-1:0] f_awid, f_arid;
  reg [AW-1:0] f_awaddr, f_araddr;
  reg [7:0] f_awlen, f_arlen;
  reg [2:0] f_awsize, f_arsize, f_awprot, f_arprot, f_dop;
  reg [1:0] f_awburst, f_arburst;
  reg [DW-1:0] f_wdata, f_ddata;
  reg [SB-1:0] f_wstrb;
  reg [SRCW-1:0] f_dsrc;
  initial begin : scenario
    #1;
    if (scen) begin
      fd = $fopen(stim_name, "r");
      if (fd == 0) begin $display("cannot open the stimulus file"); $finish; end
      rst_n = 0;
      repeat (4) @(posedge clk);
      while (!$feof(fd)) begin
        rcode = $fscanf(fd, "%h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h %h\n",
          f_rst, f_awvalid, f_awid, f_awaddr, f_awlen, f_awsize, f_awburst, f_awprot,
          f_wvalid, f_wdata, f_wstrb, f_wlast, f_bready,
          f_arvalid, f_arid, f_araddr, f_arlen, f_arsize, f_arburst, f_arprot, f_rready,
          f_aready, f_dvalid, f_dop, f_dsrc, f_ddata, f_derr);
        if (rcode == 27) begin
          rst_n <= f_rst; awvalid <= f_awvalid; awid <= f_awid; awaddr <= f_awaddr; awlen <= f_awlen; awsize <= f_awsize;
          awburst <= f_awburst; awprot <= f_awprot; wvalid <= f_wvalid; wdata <= f_wdata; wstrb <= f_wstrb; wlast <= f_wlast;
          bready <= f_bready; arvalid <= f_arvalid; arid <= f_arid; araddr <= f_araddr; arlen <= f_arlen; arsize <= f_arsize;
          arburst <= f_arburst; arprot <= f_arprot; rready <= f_rready; a_ready <= f_aready; d_valid <= f_dvalid;
          d_opcode <= f_dop; d_src <= f_dsrc; d_data <= f_ddata; d_err <= f_derr;
          @(posedge clk);
        end
      end
      awvalid <= 0; wvalid <= 0; arvalid <= 0; d_valid <= 0; a_ready <= 1; bready <= 1; rready <= 1; wlast <= 0;
      repeat (8) @(posedge clk);
      $display("SCENARIO done: %0s", stim_name);
      $finish;
    end
  end
  // the scenario sets the masks of the stimulus rules that a figure breaks on purpose (illegal burst, injected response)
  initial begin
    #1;
    if (scen) begin mask_axi_illegal = 1; mask_wlast = 1; mask_tl_resp = 1; end
  end

  // ---------------- main (regression mode)
  integer n_i, nf, nn;
  initial begin : main
    if (!$value$plusargs("SEED=%d", seed)) seed = 1;
    side_seed = seed + 32'h5EED0000;
    if ($value$plusargs("TEST=%s", test_name)) begin end
    if ($value$plusargs("STIM=%s", stim_name)) scen = 1;
    if ($value$plusargs("VCD=%s", vcd_name)) begin
      $dumpfile(vcd_name);
      $dumpvars(0, tb_axi2tlul);
    end
    $display("SIM-BRANCH: synthesis (single clock, no crossing)");
    $display("TEST %0s seed=%0d", scen ? "scenario" : "regress", seed);
    for (n_i = 0; n_i < MEMSZ; n_i = n_i + 1) begin mem[n_i] = pat(n_i); shadow[n_i] = pat(n_i); end
    if (!scen) begin
      #1 rst_n = 0;
      repeat (4) @(posedge clk);
      rst_n <= 1;
      repeat (6) @(posedge clk);
      // reset values and the first cycles after the release are checked by the assertions
      if (test_name == "stale_alias") begin
        kn_ideal = 1; kn_dmx = 0; kn_reorder = 0; rb_free = 1;
        bridge_only_reset(1'b0);
        $finish;
      end
      // phase 1: latency and continuity with ideal handshakes (REQ-PERF-001..003, 005)
      kn_ideal = 1; kn_dmx = 0; kn_reorder = 0; rb_free = 1;
      single_read(1, 20'h100, 0); idle_wait(6);
      single_read(2, 20'h104, 3); idle_wait(10);
      single_write(3, 20'h80200); idle_wait(8);
      burst_continuity; idle_wait(10);
      slot_rate(1'b0, 0); idle_wait(6); slot_rate(1'b1, 0); idle_wait(6);
      slot_rate(1'b0, 3); idle_wait(6); slot_rate(1'b1, 3); idle_wait(6);
      burst_rate(16, 0); idle_wait(6); burst_rate(16, 3); idle_wait(6); burst_rate(16, 7); idle_wait(6);
      burst_rate(12, 0); idle_wait(6); burst_rate(12, 3); idle_wait(6); burst_rate(12, 7); idle_wait(6);
      burst_rate(13, 0); idle_wait(6);
      burst_rate(8, 0); idle_wait(6); burst_rate(8, 3); idle_wait(6); burst_rate(8, 7); idle_wait(6);
      instr_access; idle_wait(6);
      // phase 2: arbitration order of simultaneous requests, after a reset: the first tie goes to the read request
      do_reset(3); idle_wait(5);
      arb_order; idle_wait(40);
      // phase 3: injected faults of the TL-UL device (REQ-ERR-004, 005)
      wrong_opcode(0); wrong_opcode(1);
      orphan_resp; idle_wait(10);
      err_and_opcode(0); err_and_opcode(1);
      stray_at_alloc(0); stray_at_alloc(1); idle_wait(6);
      // phase 3b: ID contexts and the first cycle after reset (REQ-FUNC-009, 018, 019, REQ-RESET-003)
      id_overtake; idle_wait(6);
      ctx_exhaust; idle_wait(6);
      cycle1_beat; idle_wait(6);
      bridge_only_reset(1'b1); idle_wait(6);
      wlast_events; idle_wait(6);
      kn_ideal = 0; rb_free = 0;
      // phase 4: random batches
      kn_reorder = 1; kn_dmx = 4; kn_bpr = 3; kn_illegal = 0; kn_err = 0; kn_wlast = 0; kn_ids = 6;
      run_batch(NTX);
      kn_illegal = 1; kn_err = 1; kn_wlast = 1; kn_dmx = 8; kn_bpr = 2;
      run_batch(NTX);
      kn_illegal = 0; kn_err = 0; kn_wlast = 0; kn_dmx = 14; kn_bpr = 2; kn_ids = 8;
      run_batch(NTX);
      kn_illegal = 1; kn_err = 1; kn_wlast = 0; kn_dmx = 0; kn_reorder = 0; kn_bpr = 4; kn_ids = 3;
      run_batch(NTX);
      // phase 4b: 256-beat bursts up to a 4 KB boundary, device errors included (REQ-FUNC-001, 002, TEST-002, TEST-004)
      kn_long = 1; kn_illegal = 0; kn_err = 1; kn_wlast = 0; kn_dmx = 3; kn_reorder = 1; kn_bpr = 4; kn_ids = 4;
      run_batch(5);
      kn_long = 0;
      // phase 5: reset in the middle of traffic, with and without a paused device
      reset_in_traffic(1'b1); idle_wait(8);
      reset_in_traffic(1'b0);
      kn_illegal = 0; kn_err = 0; kn_wlast = 0; kn_dmx = 3; kn_reorder = 1; kn_bpr = 3; kn_ids = 4;
      idle_wait(8);
      run_batch(30);
      // memory of the write region against the AXI view
      for (n_i = 'h80000; n_i < MEMSZ; n_i = n_i + 1)
        if (mem[n_i] !== shadow[n_i]) begin
          fail("memory of the write region differs from the AXI view");
          n_i = MEMSZ;
        end
      if (a_valid) fail("a_valid after the end of the test");
      check_stimulus;
      chk_i.report(1'b1, nf, nn);
      $display("assertion failures: %0d, assertions never exercised: %0d", nf, nn);
      if (errors == 0 && nf == 0 && nn == 0) $display("PASS tb_axi2tlul");
      else begin
        $display("FAIL tb_axi2tlul: %0d check errors", errors);
        $fatal(1, "simulation failed");
      end
      $finish;
    end
  end
  initial begin
    #500000000;
    $display("TIMEOUT");
    $fatal(1, "timeout");
  end
endmodule
