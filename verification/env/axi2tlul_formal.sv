//------------------------------------------------------------------------------
// Formal wrapper of the AXI2TLUL bridge (verification code, not part of the design file set).
// Written from AXI2TLUL_Bridge_Design_Specification.md only. The properties read the ports of the bridge and the
// reference models below; no internal signal of the RTL is used. Plan: verification/docs/axi2tlul_formal_test_plan.md.
//   GROUP 1  tag format, unique tags, number of outstanding beats      (P-TAG, P-CNT)
//   GROUP 2  order per ID, data and response of R and B                (P-RORD, P-BORD)
//   GROUP 3  progress (no deadlock) with bounded stalls of the partners (P-RPRG, P-WPRG)
// One burst of each direction is tracked. The inputs i_fv_* are free, so the solver chooses the ID, the burst, the beat
// and the data bit; a proof for the chosen one is a proof for all.
//------------------------------------------------------------------------------
module axi2tlul_formal #(
  parameter int GROUP = 1, parameter int MAXLEN = 255, parameter int STALL = 2, parameter int LIMIT = 20,
  parameter int DW = 32, parameter int AW = 12, parameter int IDW = 1, parameter int SRCW = 2,
  parameter int NRD = 2, parameter int NWR = 2, parameter int NIDR = 1, parameter int NIDW = 1,
  localparam int SB = DW / 8, localparam int SZW = $clog2($clog2(SB) + 1),
  localparam int SLOTW = (NRD > NWR) ? $clog2(NRD) : $clog2(NWR), localparam int NT = 2 << SLOTW,
  localparam int CW = $clog2(MAXLEN + 1) + 6
) (
  input logic i_clk_main, input logic i_rst_n_main,
  input logic i_axi_awvalid, input logic [IDW-1:0] i_axi_awid, input logic [AW-1:0] i_axi_awaddr, input logic [7:0] i_axi_awlen,
  input logic [2:0] i_axi_awsize, input logic [1:0] i_axi_awburst, input logic i_axi_awlock, input logic [3:0] i_axi_awcache,
  input logic [2:0] i_axi_awprot, input logic [3:0] i_axi_awqos, input logic [3:0] i_axi_awregion,
  input logic i_axi_wvalid, input logic [DW-1:0] i_axi_wdata, input logic [SB-1:0] i_axi_wstrb, input logic i_axi_wlast,
  input logic i_axi_bready,
  input logic i_axi_arvalid, input logic [IDW-1:0] i_axi_arid, input logic [AW-1:0] i_axi_araddr, input logic [7:0] i_axi_arlen,
  input logic [2:0] i_axi_arsize, input logic [1:0] i_axi_arburst, input logic i_axi_arlock, input logic [3:0] i_axi_arcache,
  input logic [2:0] i_axi_arprot, input logic [3:0] i_axi_arqos, input logic [3:0] i_axi_arregion,
  input logic i_axi_rready,
  input logic i_tl_a_ready, input logic i_tl_d_valid, input logic [2:0] i_tl_d_opcode, input logic [2:0] i_tl_d_param,
  input logic [SZW-1:0] i_tl_d_size, input logic [SRCW-1:0] i_tl_d_src, input logic i_tl_d_sink, input logic [DW-1:0] i_tl_d_data,
  input logic [13:0] i_tl_d_user, input logic i_tl_d_err,
  input logic [IDW-1:0] i_fv_id, input logic [$clog2(DW)-1:0] i_fv_bit, input logic i_fv_mark_rd, input logic i_fv_mark_wr,
  input logic [7:0] i_fv_beat
);
  logic o_axi_awready, o_axi_wready, o_axi_bvalid, o_axi_arready, o_axi_rvalid, o_axi_rlast, o_tl_a_valid, o_tl_d_ready;
  logic [IDW-1:0] o_axi_bid, o_axi_rid;
  logic [1:0] o_axi_bresp, o_axi_rresp;
  logic [DW-1:0] o_axi_rdata, o_tl_a_data;
  logic [2:0] o_tl_a_opcode, o_tl_a_param;
  logic [SZW-1:0] o_tl_a_size;
  logic [SRCW-1:0] o_tl_a_src;
  logic [AW-1:0] o_tl_a_addr;
  logic [SB-1:0] o_tl_a_mask;
  logic [17:0] o_tl_a_user;
  logic o_evt_orphan_resp, o_evt_bad_resp, o_evt_axi_err_rd, o_evt_axi_err_wr;

  m_vlsit_axi2tlul_top #(.PARA_DATA_W(DW), .PARA_ADDR_W(AW), .PARA_AXI_ID_W(IDW), .PARA_TL_SRC_W(SRCW), .PARA_TL_AUSER_W(18),
    .PARA_TL_DUSER_W(14), .PARA_TL_SINK_W(1), .PARA_NUM_RD(NRD), .PARA_NUM_WR(NWR), .PARA_NUM_ID_RD(NIDR), .PARA_NUM_ID_WR(NIDW),
    .PARA_ARB_MODE(0), .PARA_ARB_LIMIT(0), .PARA_STORE_MACRO(0)) u_dut (.*);

  // ---------------- start state: reset in the first cycle, released afterwards
  logic f_run = 1'b0;
  always_ff @(posedge i_clk_main) f_run <= 1'b1;

  // ---------------- handshakes
  wire ar_f = i_axi_arvalid & o_axi_arready;
  wire aw_f = i_axi_awvalid & o_axi_awready;
  wire w_f  = i_axi_wvalid & o_axi_wready;
  wire r_f  = o_axi_rvalid & i_axi_rready;
  wire b_f  = o_axi_bvalid & i_axi_bready;
  wire a_f  = o_tl_a_valid & i_tl_a_ready;
  wire d_f  = i_tl_d_valid & o_tl_d_ready;
  wire a_get = (o_tl_a_opcode == 3'd4);
  wire get_f = a_f & a_get;
  wire put_f = a_f & ~a_get;
  wire d_wr  = i_tl_d_src[SLOTW];

  // ---------------- legality of a burst (section 6.3, REQ-ERR-003)
  function automatic logic f_illegal(input logic [AW-1:0] a, input logic [7:0] len, input logic [2:0] size, input logic [1:0] burst);
    logic [16:0] nb, al, total;
    logic wrap_len;
    nb = 17'd1 << size;
    al = {5'd0, a[11:0]} & ~(nb - 17'd1);
    total = (17'(len) + 17'd1) << size;
    wrap_len = (len == 8'd1) | (len == 8'd3) | (len == 8'd7) | (len == 8'd15);
    f_illegal = (nb > 17'(SB)) | (burst == 2'd3) | ((burst == 2'd0) & (len > 8'd15)) |
                ((burst == 2'd1) & ((al + total) > 17'd4096)) |
                ((burst == 2'd2) & (~wrap_len | (al != {5'd0, a[11:0]})));
  endfunction
  wire ar_ill = f_illegal(i_axi_araddr, i_axi_arlen, i_axi_arsize, i_axi_arburst);
  wire aw_ill = f_illegal(i_axi_awaddr, i_axi_awlen, i_axi_awsize, i_axi_awburst);
  wire [CW-1:0] ar_n = CW'(i_axi_arlen) + CW'(1);
  wire [CW-1:0] aw_n = CW'(i_axi_awlen) + CW'(1);

  // ---------------- model M-TAG: tags that wait for a response; M-CNT: beats that wait, counted without the tags
  logic [NT-1:0] m_out;
  logic [SLOTW+1:0] m_nrd, m_nwr;
  wire [NT-1:0] a_oh = a_f ? (NT'(1) << o_tl_a_src[SLOTW:0]) : '0;
  wire [NT-1:0] d_oh = d_f ? (NT'(1) << i_tl_d_src[SLOTW:0]) : '0;
  always_ff @(posedge i_clk_main)
    if (!i_rst_n_main) begin m_out <= '0; m_nrd <= '0; m_nwr <= '0; end
    else begin
      m_out <= (m_out | a_oh) & ~d_oh;
      m_nrd <= m_nrd + (SLOTW+2)'(get_f) - (SLOTW+2)'(d_f & ~d_wr);
      m_nwr <= m_nwr + (SLOTW+2)'(put_f) - (SLOTW+2)'(d_f & d_wr);
    end

  // ---------------- previous cycle, for the hold rules of the AXI manager
  logic p_ar, p_aw, p_w;
  logic [AW+IDW+23:0] p_arp, p_awp;
  logic [DW+SB:0] p_wp;
  wire [AW+IDW+23:0] arp = {i_axi_arid, i_axi_araddr, i_axi_arlen, i_axi_arsize, i_axi_arburst, i_axi_arlock, i_axi_arcache, i_axi_arprot, 3'd0};
  wire [AW+IDW+23:0] awp = {i_axi_awid, i_axi_awaddr, i_axi_awlen, i_axi_awsize, i_axi_awburst, i_axi_awlock, i_axi_awcache, i_axi_awprot, 3'd0};
  always_ff @(posedge i_clk_main) begin
    p_ar <= i_rst_n_main & i_axi_arvalid & ~o_axi_arready; p_arp <= arp;
    p_aw <= i_rst_n_main & i_axi_awvalid & ~o_axi_awready; p_awp <= awp;
    p_w  <= i_rst_n_main & i_axi_wvalid & ~o_axi_wready;   p_wp  <= {i_axi_wdata, i_axi_wstrb, i_axi_wlast};
  end

  // ---------------- assumptions on the inputs
  always @(posedge i_clk_main) begin
    am_reset:   assume (i_rst_n_main == f_run);
    am_quiet:   assume (i_rst_n_main | ~(i_axi_arvalid | i_axi_awvalid | i_axi_wvalid | i_tl_d_valid));
    am_ar_hold: assume (~(i_rst_n_main & p_ar) | (i_axi_arvalid & (arp == p_arp)));
    am_aw_hold: assume (~(i_rst_n_main & p_aw) | (i_axi_awvalid & (awp == p_awp)));
    am_w_hold:  assume (~(i_rst_n_main & p_w) | (i_axi_wvalid & ({i_axi_wdata, i_axi_wstrb, i_axi_wlast} == p_wp)));
    am_d_owed:  assume (~i_tl_d_valid | (((33'(i_tl_d_src) >> (SLOTW + 1)) == '0) & |((m_out | a_oh) & (NT'(1) << i_tl_d_src[SLOTW:0]))));
    am_len:     assume ((i_axi_arlen <= 8'(MAXLEN)) & (i_axi_awlen <= 8'(MAXLEN)));
  end

  generate if (GROUP == 1) begin : g1
    always @(posedge i_clk_main) if (i_rst_n_main) begin
      // P-TAG (REQ-FUNC-007): direction bit, slot index inside its table, 0 above, and not used by a waiting request
      as_tag: assert (~o_tl_a_valid | ((o_tl_a_src[SLOTW] == ~a_get) & ((33'(o_tl_a_src) >> (SLOTW + 1)) == '0) &
                      (32'(o_tl_a_src[SLOTW-1:0]) < (a_get ? NRD : NWR)) & ~|(m_out & (NT'(1) << o_tl_a_src[SLOTW:0]))));
      // P-CNT (REQ-PERF-004, REQ-PARAM-003): requests that wait for a response, the presented one included
      as_cnt: assert ((32'(m_nrd) + 32'(o_tl_a_valid & a_get) <= NRD) & (32'(m_nwr) + 32'(o_tl_a_valid & ~a_get) <= NWR));
      c_tag:  cover (o_tl_a_valid & a_get & (|m_out[NT/2-1:0]) & (|m_out[NT-1:NT/2]));
      c_cnt:  cover ((32'(m_nrd) == NRD) & (32'(m_nwr) == NWR));
    end
  end endgenerate

  // ---------------- models of the accepted work (group 2 and 3)
  logic [CW-1:0] m_get_q, m_put_q, m_rall_q, m_ball_q;   // legal beats without a request, R beats and B responses owed
  logic signed [CW:0] m_w_led;                            // W beats needed by the accepted AW bursts minus accepted W beats
  always_ff @(posedge i_clk_main)
    if (!i_rst_n_main) begin m_get_q <= '0; m_put_q <= '0; m_rall_q <= '0; m_ball_q <= '0; m_w_led <= '0; end
    else begin
      m_get_q  <= m_get_q + ((ar_f & ~ar_ill) ? ar_n : '0) - CW'(get_f);
      m_put_q  <= m_put_q + ((aw_f & ~aw_ill) ? aw_n : '0) - CW'(put_f);
      m_rall_q <= m_rall_q + (ar_f ? ar_n : '0) - CW'(r_f);
      m_ball_q <= m_ball_q + CW'(aw_f) - CW'(b_f);
      m_w_led  <= m_w_led + $signed({1'b0, aw_f ? aw_n : CW'(0)}) - $signed({{CW{1'b0}}, w_f});
    end

  generate if (GROUP == 2) begin : g2
    logic [IDW-1:0] f_id;
    logic [$clog2(DW)-1:0] f_bit;
    always_ff @(posedge i_clk_main) if (!f_run) begin f_id <= i_fv_id; f_bit <= i_fv_bit; end
    // model M-RORD: beat rt_k of the tracked read burst; requests and R beats of the same ID that come before it
    logic rt_on, rt_ill, rt_got, rt_rsp, rt_err, rt_dat, rt_done, rt_last, rt_alone;
    logic [CW-1:0] m_rid_q, rt_get, rt_beat, rt_k;
    logic [SLOTW:0] rt_tag;
    wire r_id  = r_f & (o_axi_rid == f_id);
    wire ar_id = ar_f & (i_axi_arid == f_id);
    wire rt_mark = ar_id & i_fv_mark_rd & ~rt_on & (i_fv_beat <= i_axi_arlen);
    wire rt_hit  = rt_on & ~rt_ill & ~rt_got & get_f & (rt_get == '0);
    wire rt_now  = rt_on & ~rt_done & o_axi_rvalid & (o_axi_rid == f_id) & (rt_beat == '0);
    always_ff @(posedge i_clk_main)
      if (!i_rst_n_main) begin
        m_rid_q <= '0; rt_on <= 0; rt_ill <= 0; rt_got <= 0; rt_rsp <= 0; rt_err <= 0; rt_dat <= 0; rt_done <= 0; rt_last <= 0;
        rt_alone <= 0; rt_get <= '0; rt_beat <= '0; rt_k <= '0; rt_tag <= '0;
      end else begin
        m_rid_q <= m_rid_q + (ar_id ? ar_n : '0) - CW'(r_id);
        if (rt_mark) begin
          rt_on <= 1; rt_ill <= ar_ill; rt_last <= (i_fv_beat == i_axi_arlen); rt_k <= CW'(i_fv_beat);
          rt_get  <= m_get_q - CW'(get_f) + CW'(i_fv_beat);
          rt_beat <= m_rid_q - CW'(r_id) + CW'(i_fv_beat);
          rt_alone <= (m_rall_q == '0);
        end else if (rt_on) begin
          if (get_f & ~rt_got & ~rt_ill & (rt_get != '0)) rt_get <= rt_get - CW'(1);
          if (r_id & ~rt_done) begin if (rt_beat != '0) rt_beat <= rt_beat - CW'(1); else rt_done <= 1; end
        end
        if (rt_hit) begin rt_got <= 1; rt_tag <= o_tl_a_src[SLOTW:0]; end
        if (d_f & ~rt_rsp & ((rt_got & (i_tl_d_src[SLOTW:0] == rt_tag)) | (rt_hit & (i_tl_d_src == o_tl_a_src)))) begin
          rt_rsp <= 1; rt_err <= i_tl_d_err | (i_tl_d_opcode != 3'd1); rt_dat <= i_tl_d_data[f_bit];
        end
      end
    // model M-BORD: the tracked write burst, its Put requests and their responses
    logic wt_on, wt_ill, wt_err, wt_done;
    logic [CW-1:0] m_bid_q, wt_put, wt_left, wt_b;
    logic signed [CW:0] wt_w;
    logic [NT/2-1:0] wt_tag;
    wire b_id  = b_f & (o_axi_bid == f_id);
    wire aw_id = aw_f & (i_axi_awid == f_id);
    wire wt_mark = aw_id & i_fv_mark_wr & ~wt_on;
    wire wt_hit  = wt_on & ~wt_ill & put_f & (wt_put == '0) & (wt_left != '0);
    wire [NT/2-1:0] wt_aoh = wt_hit ? ((NT/2)'(1) << o_tl_a_src[SLOTW-1:0]) : '0;
    wire [NT/2-1:0] wt_doh = (d_f & d_wr) ? ((NT/2)'(1) << i_tl_d_src[SLOTW-1:0]) : '0;
    wire wt_now  = wt_on & ~wt_done & o_axi_bvalid & (o_axi_bid == f_id) & (wt_b == '0);
    always_ff @(posedge i_clk_main)
      if (!i_rst_n_main) begin
        m_bid_q <= '0; wt_on <= 0; wt_ill <= 0; wt_err <= 0; wt_done <= 0; wt_put <= '0; wt_left <= '0; wt_b <= '0; wt_w <= '0; wt_tag <= '0;
      end else begin
        m_bid_q <= m_bid_q + CW'(aw_id) - CW'(b_id);
        if (wt_mark) begin
          wt_on <= 1; wt_ill <= aw_ill; wt_left <= aw_ill ? '0 : aw_n;
          wt_put <= m_put_q - CW'(put_f); wt_b <= m_bid_q - CW'(b_id);
          wt_w <= m_w_led + $signed({1'b0, aw_n}) - $signed({{CW{1'b0}}, w_f});
        end else if (wt_on) begin
          if (put_f & (wt_put != '0)) wt_put <= wt_put - CW'(1);
          if (wt_hit) wt_left <= wt_left - CW'(1);
          if (w_f & (wt_w > 0)) wt_w <= wt_w - 1;
          if (b_id & ~wt_done) begin if (wt_b != '0) wt_b <= wt_b - CW'(1); else wt_done <= 1; end
          wt_tag <= (wt_tag | wt_aoh) & ~wt_doh;
          if (|((wt_tag | wt_aoh) & wt_doh)) wt_err <= wt_err | i_tl_d_err | (i_tl_d_opcode != 3'd0);
        end
      end
    always @(posedge i_clk_main) if (i_rst_n_main) begin
      // P-RORD (REQ-FUNC-001, 009, REQ-ERR-001, 003, 004): the R beat at the position of the tracked beat carries its response
      as_r_order: assert (~rt_now | ((o_axi_rlast == rt_last) &
                          (rt_ill ? ((o_axi_rresp == 2'b10) & ~o_axi_rdata[f_bit])
                                  : (rt_rsp & (o_axi_rresp == {rt_err, 1'b0}) & (o_axi_rdata[f_bit] == (rt_dat & ~rt_err))))));
      as_r_owed:  assert (~(o_axi_rvalid & (o_axi_rid == f_id)) | (m_rid_q != '0));
      // P-BORD (REQ-FUNC-002, 009, 016, REQ-ERR-002, 003, 004): B after the last W beat and all responses of the burst
      as_b_order: assert (~wt_now | ((wt_w <= 0) & (wt_ill ? (o_axi_bresp == 2'b10)
                                  : ((wt_left == '0) & (wt_tag == '0) & (o_axi_bresp == {wt_err, 1'b0})))));
      as_b_owed:  assert (~(o_axi_bvalid & (o_axi_bid == f_id)) | (m_bid_q != '0));
      c_r_order:  cover (rt_now & rt_last & ~rt_ill & ~rt_err & rt_dat & (rt_k >= CW'(2)));
      c_r_err:    cover (rt_now & ~rt_ill & rt_err);
      c_r_ill:    cover (rt_now & rt_ill & rt_last & (rt_k != '0));
      c_b_order:  cover (wt_now & ~wt_ill & ~wt_err);
      c_b_err:    cover (wt_now & ~wt_ill & wt_err);
      c_b_ill:    cover (wt_now & wt_ill);
    end
    if (NIDR > 1) begin : g_ovt
      // a burst of another ID, accepted after the tracked one, returns first (REQ-FUNC-009, REQ-FUNC-018)
      always @(posedge i_clk_main) if (i_rst_n_main) c_r_overtake: cover (rt_on & rt_alone & ~rt_done & r_f & (o_axi_rid != f_id));
    end
  end endgenerate

  generate if (GROUP == 3) begin : g3
    // stalls of the partners are at most STALL cycles long
    logic [7:0] s_a, s_dr, s_dw, s_r, s_b, s_rd, s_wr;
    wire rd_pend = i_axi_arvalid | (m_rall_q != '0);
    wire wr_pend = i_axi_awvalid | (m_ball_q != '0);
    wire wr_wait = (m_w_led > 0) & ~i_axi_wvalid;           // the manager owes W data
    wire rd_evt  = ar_f | get_f | (d_f & ~d_wr) | r_f;
    wire wr_evt  = aw_f | w_f | put_f | (d_f & d_wr) | b_f;
    wire rd_due  = (|m_out[NT/2-1:0]) & (s_dr == 8'(STALL));
    wire wr_due  = (|m_out[NT-1:NT/2]) & (s_dw == 8'(STALL));
    always_ff @(posedge i_clk_main)
      if (!i_rst_n_main) begin s_a <= '0; s_dr <= '0; s_dw <= '0; s_r <= '0; s_b <= '0; s_rd <= '0; s_wr <= '0; end
      else begin
        s_a  <= (o_tl_a_valid & ~i_tl_a_ready) ? s_a + 8'd1 : '0;
        // cycles in which a direction waits for a response and gets none; the count stops at STALL
        s_dr <= ((|m_out[NT/2-1:0]) & ~(d_f & ~d_wr)) ? ((s_dr == 8'(STALL)) ? s_dr : s_dr + 8'd1) : '0;
        s_dw <= ((|m_out[NT-1:NT/2]) & ~(d_f & d_wr)) ? ((s_dw == 8'(STALL)) ? s_dw : s_dw + 8'd1) : '0;
        s_r  <= (o_axi_rvalid & ~i_axi_rready) ? s_r + 8'd1 : '0;
        s_b  <= (o_axi_bvalid & ~i_axi_bready) ? s_b + 8'd1 : '0;
        s_rd <= (rd_pend & ~rd_evt) ? ((s_rd == 8'(LIMIT)) ? s_rd : s_rd + 8'd1) : '0;
        s_wr <= (wr_pend & ~wr_evt & ~wr_wait) ? ((s_wr == 8'(LIMIT)) ? s_wr : s_wr + 8'd1) : '0;
      end
    always @(posedge i_clk_main) if (i_rst_n_main) begin
      am_a_fair: assume (~(o_tl_a_valid & (s_a == 8'(STALL))) | i_tl_a_ready);
      // a direction that has waited STALL cycles is answered now; when both have, one now and the other in the next cycle
      am_d_fair: assume ((~(rd_due | wr_due) | i_tl_d_valid) & (~(rd_due & ~wr_due) | ~d_wr) & (~(wr_due & ~rd_due) | d_wr));
      am_r_fair: assume (~(o_axi_rvalid & (s_r == 8'(STALL))) | i_axi_rready);
      am_b_fair: assume (~(o_axi_bvalid & (s_b == 8'(STALL))) | i_axi_bready);
      // P-RPRG, P-WPRG (REQ-FUNC-020, 015, 013): pending work never stands still for LIMIT cycles
      as_rd_prog: assert (s_rd < 8'(LIMIT));
      as_wr_prog: assert (s_wr < 8'(LIMIT));
      c_rd_prog:  cover (r_f & o_axi_rlast & (s_rd >= 8'd2) & (m_rall_q > CW'(NRD)));
      c_wr_prog:  cover (b_f & (s_wr >= 8'd2) & (m_ball_q > CW'(1)));
    end
  end endgenerate
endmodule
