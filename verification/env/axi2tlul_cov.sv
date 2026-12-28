`timescale 1ns/1ps
//------------------------------------------------------------------------------
// Functional coverage of the AXI2TLUL bridge (verification code, not part of the design file set).
// Cover points of the specification, section 15.3 (COV-001 to COV-013), sampled on the ports of the bridge only.
// COV-005, 007, 011 and 012 name no scenario to cover and have no point here. Bound to the top by the last line; used by
// verification/tests/vlsit_run_cov.py (Verilator, --coverage-user). It drives nothing and checks nothing.
//------------------------------------------------------------------------------
module axi2tlul_cov #(
  parameter int DW = 32, parameter int IDW = 4, parameter int SRCW = 8, parameter int NRD = 16, parameter int NWR = 16,
  parameter int NIDR = 4, parameter int NIDW = 4,
  localparam int BW = $clog2(DW / 8), localparam int SLOTW = (NRD > NWR) ? $clog2(NRD) : $clog2(NWR),
  localparam int NT = 2 << SLOTW, localparam int NID = 1 << IDW
) (
  input logic clk, input logic rst_n,
  input logic arvalid, input logic arready, input logic [IDW-1:0] arid, input logic [7:0] arlen, input logic [2:0] arsize,
  input logic [1:0] arburst, input logic [11:0] araddr,
  input logic awvalid, input logic awready, input logic [IDW-1:0] awid, input logic [7:0] awlen, input logic [2:0] awsize,
  input logic [1:0] awburst, input logic [11:0] awaddr,
  input logic wvalid, input logic wready,
  input logic rvalid, input logic rready, input logic rlast, input logic [IDW-1:0] rid,
  input logic bvalid, input logic bready, input logic [IDW-1:0] bid,
  input logic a_valid, input logic a_ready, input logic [2:0] a_opcode, input logic [SRCW-1:0] a_src,
  input logic d_valid, input logic d_ready, input logic [SRCW-1:0] d_src,
  input logic evt_orphan, input logic evt_bad, input logic evt_err_rd, input logic evt_err_wr
);
  wire ar_f = arvalid & arready;
  wire aw_f = awvalid & awready;
  wire r_f  = rvalid & rready;
  wire b_f  = bvalid & bready;
  wire a_f  = a_valid & a_ready;
  wire d_f  = d_valid & d_ready;

  // ---------------- COV-001, COV-002: length of a stall at the moment it ends
  wire [5:0] sv = {a_valid, bvalid, rvalid, wvalid, awvalid, arvalid};
  wire [5:0] sr = {a_ready, bready, rready, wready, awready, arready};
  for (genvar c = 0; c < 6; c++) begin : g_stall   // 0 AR, 1 AW, 2 W, 3 R, 4 B, 5 A
    logic [7:0] cnt;
    always_ff @(posedge clk)
      if (!rst_n) cnt <= '0;
      else if (sv[c] & ~sr[c]) cnt <= (cnt == 8'hFF) ? cnt : cnt + 8'd1;
      else cnt <= '0;
    always @(posedge clk) if (rst_n && sv[c] && sr[c]) begin
      COV_001_stall_1:    cover (cnt == 8'd1);
      COV_001_stall_2:    cover (cnt == 8'd2);
      COV_001_stall_gt8:  cover (cnt > 8'd8);
    end
  end

  // ---------------- COV-003, 009, 010
  always @(posedge clk) if (rst_n) begin
    COV_003_d_accepted_while_r_stalled: cover (d_f & rvalid & ~rready);
    COV_009_evt_orphan:  cover (evt_orphan);
    COV_009_evt_bad:     cover (evt_bad);
    COV_009_evt_err_rd:  cover (evt_err_rd);
    COV_009_evt_err_wr:  cover (evt_err_wr);
    COV_010_get:         cover (a_f & (a_opcode == 3'd4));
    COV_010_put_full:    cover (a_f & (a_opcode == 3'd0));
    COV_010_put_partial: cover (a_f & (a_opcode == 3'd1));
  end

  // ---------------- COV-004: full tables; COV-008: number of older requests of the direction that a response overtakes
  logic [NT-1:0] busy;
  logic [31:0]   seq_no;
  logic [31:0]   age [NT];
  wire [SLOTW:0] a_t = a_src[SLOTW:0];
  wire [SLOTW:0] d_t = d_src[SLOTW:0];
  int n_rd, n_wr, older;
  always_comb begin
    n_rd = 0; n_wr = 0; older = 0;
    for (int i = 0; i < NT; i++) if (busy[i]) begin
      if (i < NT / 2) n_rd++; else n_wr++;
      if (((i >= NT / 2) == d_t[SLOTW]) && (age[i] < age[d_t])) older++;
    end
  end
  always_ff @(posedge clk)
    if (!rst_n) begin busy <= '0; seq_no <= '0; end
    else begin
      if (d_f) busy[d_t] <= 1'b0;
      if (a_f) begin busy[a_t] <= 1'b1; age[a_t] <= seq_no; seq_no <= seq_no + 32'd1; end
    end
  always @(posedge clk) if (rst_n) begin
    COV_004_read_table_full:   cover (n_rd == NRD);
    COV_004_write_table_full:  cover (n_wr == NWR);
    COV_008_reorder_depth_1:   cover (d_f & busy[d_t] & (older == 1));
    COV_008_reorder_depth_2:   cover (d_f & busy[d_t] & (older == 2));
    COV_008_reorder_depth_gt2: cover (d_f & busy[d_t] & (older > 2));
  end

  // ---------------- COV-008 overtaking between IDs, COV-013 more IDs in flight than contexts
  logic [15:0] rq [NID];      // read bursts in flight per ID
  logic [15:0] wq [NID];
  logic [31:0] r_age [NID];   // acceptance time of the oldest burst is approximated by the last idle-to-busy change
  logic [31:0] w_age [NID];
  logic [31:0] now;
  int ids_r, ids_w;
  logic ovt_r, ovt_w;
  always_comb begin
    ids_r = 0; ids_w = 0; ovt_r = 1'b0; ovt_w = 1'b0;
    for (int i = 0; i < NID; i++) begin
      if (rq[i] != '0) begin ids_r++; if ((IDW'(i) != rid) && (r_age[i] < r_age[rid]) && (rq[rid] != '0)) ovt_r = 1'b1; end
      if (wq[i] != '0) begin ids_w++; if ((IDW'(i) != bid) && (w_age[i] < w_age[bid]) && (wq[bid] != '0)) ovt_w = 1'b1; end
    end
  end
  always_ff @(posedge clk)
    if (!rst_n) begin
      now <= '0;
      for (int i = 0; i < NID; i++) begin rq[i] <= '0; wq[i] <= '0; r_age[i] <= '0; w_age[i] <= '0; end
    end else begin
      now <= now + 32'd1;
      for (int i = 0; i < NID; i++) begin
        rq[i] <= rq[i] + 16'(ar_f && (arid == IDW'(i))) - 16'(r_f && rlast && (rid == IDW'(i)));
        wq[i] <= wq[i] + 16'(aw_f && (awid == IDW'(i))) - 16'(b_f && (bid == IDW'(i)));
        if (ar_f && (arid == IDW'(i)) && (rq[i] == '0)) r_age[i] <= now;
        if (aw_f && (awid == IDW'(i)) && (wq[i] == '0)) w_age[i] <= now;
      end
    end
  if ((NID > 1) && (NIDR > 1)) begin : g_ovr
    always @(posedge clk) if (rst_n) COV_008_read_id_overtakes: cover (r_f & rlast & ovt_r);
  end
  if ((NID > 1) && (NIDW > 1)) begin : g_ovw
    always @(posedge clk) if (rst_n) COV_008_write_id_overtakes: cover (b_f & ovt_w);
  end
  if (NID > NIDR) begin : g_ctr
    always @(posedge clk) if (rst_n) COV_013_read_burst_waits_for_context: cover (ids_r > NIDR);
  end
  if (NID > NIDW) begin : g_ctw
    always @(posedge clk) if (rst_n) COV_013_write_burst_waits_for_context: cover (ids_w > NIDW);
  end

  // ---------------- COV-006: burst type x size x length of the legal bursts, both directions
  function automatic logic f_4k(input logic [11:0] a, input logic [7:0] len, input logic [2:0] sz);
    logic [19:0] al;
    al = (20'(a) >> sz) << sz;
    return (al + ((20'(len) + 20'd1) << sz)) <= 20'd4096;
  endfunction
  for (genvar s = 0; s <= BW; s++) begin : g_size
    wire ar_s = ar_f & (arsize == 3'(s));
    wire aw_s = aw_f & (awsize == 3'(s));
    wire ar_i = ar_s & (arburst == 2'd1) & f_4k(araddr, arlen, arsize);
    wire aw_i = aw_s & (awburst == 2'd1) & f_4k(awaddr, awlen, awsize);
    wire ar_w = ar_s & (arburst == 2'd2) & (((32'(araddr) >> s) << s) == 32'(araddr));
    wire aw_w = aw_s & (awburst == 2'd2) & (((32'(awaddr) >> s) << s) == 32'(awaddr));
    always @(posedge clk) if (rst_n) begin
      COV_006_rd_fixed_1:      cover (ar_s & (arburst == 2'd0) & (arlen == 8'd0));
      COV_006_rd_fixed_2_16:   cover (ar_s & (arburst == 2'd0) & (arlen inside {[8'd1:8'd15]}));
      COV_006_rd_incr_1:       cover (ar_i & (arlen == 8'd0));
      COV_006_rd_incr_2_16:    cover (ar_i & (arlen inside {[8'd1:8'd15]}));
      COV_006_rd_incr_17_255:  cover (ar_i & (arlen inside {[8'd16:8'd254]}));
      COV_006_rd_wrap_2:       cover (ar_w & (arlen == 8'd1));
      COV_006_rd_wrap_4:       cover (ar_w & (arlen == 8'd3));
      COV_006_rd_wrap_8:       cover (ar_w & (arlen == 8'd7));
      COV_006_rd_wrap_16:      cover (ar_w & (arlen == 8'd15));
      COV_006_wr_fixed_1:      cover (aw_s & (awburst == 2'd0) & (awlen == 8'd0));
      COV_006_wr_fixed_2_16:   cover (aw_s & (awburst == 2'd0) & (awlen inside {[8'd1:8'd15]}));
      COV_006_wr_incr_1:       cover (aw_i & (awlen == 8'd0));
      COV_006_wr_incr_2_16:    cover (aw_i & (awlen inside {[8'd1:8'd15]}));
      COV_006_wr_incr_17_255:  cover (aw_i & (awlen inside {[8'd16:8'd254]}));
      COV_006_wr_wrap_2:       cover (aw_w & (awlen == 8'd1));
      COV_006_wr_wrap_4:       cover (aw_w & (awlen == 8'd3));
      COV_006_wr_wrap_8:       cover (aw_w & (awlen == 8'd7));
      COV_006_wr_wrap_16:      cover (aw_w & (awlen == 8'd15));
    end
    if (s <= 4) begin : g_256   // 256 beats fit in 4 KB only up to 16 bytes per beat
      always @(posedge clk) if (rst_n) begin
        COV_006_rd_incr_256:   cover (ar_i & (arlen == 8'd255));
        COV_006_wr_incr_256:   cover (aw_i & (awlen == 8'd255));
      end
    end
  end
endmodule

bind m_vlsit_axi2tlul_top axi2tlul_cov #(.DW(PARA_DATA_W), .IDW(PARA_AXI_ID_W), .SRCW(PARA_TL_SRC_W), .NRD(PARA_NUM_RD), .NWR(PARA_NUM_WR),
  .NIDR(PARA_NUM_ID_RD), .NIDW(PARA_NUM_ID_WR)) u_cov (
  .clk(i_clk_main), .rst_n(i_rst_n_main),
  .arvalid(i_axi_arvalid), .arready(o_axi_arready), .arid(i_axi_arid), .arlen(i_axi_arlen), .arsize(i_axi_arsize), .arburst(i_axi_arburst), .araddr(i_axi_araddr[11:0]),
  .awvalid(i_axi_awvalid), .awready(o_axi_awready), .awid(i_axi_awid), .awlen(i_axi_awlen), .awsize(i_axi_awsize), .awburst(i_axi_awburst), .awaddr(i_axi_awaddr[11:0]),
  .wvalid(i_axi_wvalid), .wready(o_axi_wready),
  .rvalid(o_axi_rvalid), .rready(i_axi_rready), .rlast(o_axi_rlast), .rid(o_axi_rid), .bvalid(o_axi_bvalid), .bready(i_axi_bready), .bid(o_axi_bid),
  .a_valid(o_tl_a_valid), .a_ready(i_tl_a_ready), .a_opcode(o_tl_a_opcode), .a_src(o_tl_a_src),
  .d_valid(i_tl_d_valid), .d_ready(o_tl_d_ready), .d_src(i_tl_d_src),
  .evt_orphan(o_evt_orphan_resp), .evt_bad(o_evt_bad_resp), .evt_err_rd(o_evt_axi_err_rd), .evt_err_wr(o_evt_axi_err_wr));
