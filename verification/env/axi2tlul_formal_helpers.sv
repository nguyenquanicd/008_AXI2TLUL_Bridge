//------------------------------------------------------------------------------
// Helper properties of the formal proofs of the AXI2TLUL bridge (verification code, not part of the design file set).
// They describe how the internal state of the RTL relates to the port models of axi2tlul_formal.sv, so that the solver
// does not have to discover it. Every helper is an assertion that is proven in the same run as the property it supports:
// a wrong helper fails the run, it cannot hide a bug. There is no assumption in this file and nothing drives the RTL.
// Plan: verification/docs/axi2tlul_formal_test_plan.md, amendments A-2 and A-3.
//   hc_*  shared: channel-A register, request slices            hr_*  read direction          hw_*  write direction
//------------------------------------------------------------------------------

// Slot table of one direction: flags, free count, age order of the slots (ghost), ID contexts and their linked lists.
module axi2tlul_hlp_table #(
  parameter int N = 2, parameter int NID = 1, parameter int IDW = 1,
  localparam int XW = $clog2(N)
) (
  input logic clk, input logic rst_n,
  input logic [N-1:0] busy, input logic [N-1:0] pend, input logic [N-1:0] done, input logic [XW:0] free_cnt,
  input logic [N-1:0][IDW-1:0] sid, input logic [N-1:0][XW-1:0] nxt,
  input logic [NID-1:0] cvalid, input logic [NID-1:0] cempty, input logic [NID-1:0][IDW-1:0] cid,
  input logic [NID-1:0][XW-1:0] chead, input logic [NID-1:0][XW-1:0] ctail,
  input logic alloc, input logic [XW-1:0] alloc_slot, input logic retire, input logic [XW-1:0] ret_slot,
  output logic [N-1:0][N-1:0] old                       // old[i][j]: busy slot i was allocated before busy slot j
);
  always_ff @(posedge clk)
    if (!rst_n) old <= '0;
    else
      for (int i = 0; i < N; i++)
        for (int j = 0; j < N; j++)
          if (alloc & (alloc_slot == XW'(j))) old[i][j] <= busy[i] & ~(retire & (ret_slot == XW'(i))) & (i != j);
          else if (alloc & (alloc_slot == XW'(i))) old[i][j] <= 1'b0;
          else if (retire & ((ret_slot == XW'(i)) | (ret_slot == XW'(j)))) old[i][j] <= 1'b0;

  logic ok_flags, ok_old, ok_id, ok_own, ok_head, ok_tail, ok_link;
  always_comb begin
    ok_flags = 1'b1; ok_old = 1'b1; ok_id = 1'b1; ok_own = 1'b1; ok_head = 1'b1; ok_tail = 1'b1; ok_link = 1'b1;
    for (int i = 0; i < N; i++) begin
      if (busy[i] ? (pend[i] == done[i]) : pend[i]) ok_flags = 1'b0;
      for (int j = 0; j < N; j++) begin
        if (old[i][j] & ~(busy[i] & busy[j])) ok_old = 1'b0;
        if (busy[i] & busy[j] & ((i == j) ? old[i][j] : (old[i][j] == old[j][i]))) ok_old = 1'b0;
        for (int k = 0; k < N; k++) if (old[i][j] & old[j][k] & ~old[i][k]) ok_old = 1'b0;
      end
      begin
        logic own;
        own = 1'b0;
        for (int c = 0; c < NID; c++) if (cvalid[c] & ~cempty[c] & (cid[c] == sid[i])) own = 1'b1;
        if (busy[i] & ~own) ok_own = 1'b0;
      end
    end
    for (int c = 0; c < NID; c++) begin
      for (int d = 0; d < NID; d++) if ((c != d) & cvalid[c] & cvalid[d] & (cid[c] == cid[d])) ok_id = 1'b0;
      if (cvalid[c] & ~cempty[c]) begin
        if (~busy[chead[c]] | (sid[chead[c]] != cid[c])) ok_head = 1'b0;
        if (~busy[ctail[c]] | (sid[ctail[c]] != cid[c])) ok_tail = 1'b0;
        for (int i = 0; i < N; i++) if (busy[i] & (sid[i] == cid[c])) begin
          if (old[i][chead[c]]) ok_head = 1'b0;
          if (old[ctail[c]][i]) ok_tail = 1'b0;
          if (XW'(i) != ctail[c]) begin
            if (~busy[nxt[i]] | (sid[nxt[i]] != cid[c]) | ~old[i][nxt[i]]) ok_link = 1'b0;
            for (int k = 0; k < N; k++) if ((sid[k] == cid[c]) & old[i][k] & old[k][nxt[i]]) ok_link = 1'b0;
          end
        end
      end
    end
  end
  always @(posedge clk) if (rst_n) begin
    h_flags: assert (ok_flags);                                        // a busy slot is either pending or done, a free one is not pending
    h_free:  assert (32'(free_cnt) + 32'($countones(busy)) == N);      // free counter = number of free slots
    h_old:   assert (ok_old);                                          // the age relation is a strict total order of the busy slots
    h_id:    assert (ok_id);                                           // two active contexts never hold the same ID
    h_own:   assert (ok_own);                                          // every busy slot belongs to an active context of its ID
    h_head:  assert (ok_head);                                         // the head is the oldest slot of its ID
    h_tail:  assert (ok_tail);                                         // the tail is the newest slot of its ID
    h_link:  assert (ok_link);                                         // the link of a slot is the next slot of the same ID
  end
endmodule

module axi2tlul_formal_hlp #(
  parameter int GROUP = 1, parameter int MAXLEN = 255, parameter int DW = 32, parameter int AW = 12, parameter int IDW = 1,
  parameter int SRCW = 2, parameter int NRD = 2, parameter int NWR = 2, parameter int NIDR = 1, parameter int NIDW = 1,
  parameter int STALL = 2,
  localparam int SLOTW = (NRD > NWR) ? $clog2(NRD) : $clog2(NWR), localparam int HT = 1 << SLOTW,
  localparam int RXW = $clog2(NRD), localparam int WXW = $clog2(NWR), localparam int SB = DW / 8
) (
  input logic clk, input logic rst_n
);
  typedef logic signed [15:0] num;

  // ---------------- state of the RTL, renamed
  wire [1:0] r_st = axi2tlul_formal.u_dut.u_rd_req.reg_fsm_rd_current_state;      // 0 idle, 1 burst, 2 error beats
  wire [1:0] w_st = axi2tlul_formal.u_dut.u_wr_req.reg_fsm_wr_current_state;      // 0 idle, 1 burst, 2 discard
  wire [7:0] r_left = axi2tlul_formal.u_dut.u_rd_req.reg_left;
  wire [7:0] w_left = axi2tlul_formal.u_dut.u_wr_req.reg_left;
  wire [IDW-1:0] r_eid = axi2tlul_formal.u_dut.u_rd_req.reg_id;
  wire [IDW-1:0] w_eid = axi2tlul_formal.u_dut.u_wr_req.reg_id;
  wire [1:0] ar_cnt = axi2tlul_formal.u_dut.u_ar_skid.reg_cnt;
  wire [1:0] aw_cnt = axi2tlul_formal.u_dut.u_aw_skid.reg_cnt;
  wire [1:0] wd_cnt = axi2tlul_formal.u_dut.u_w_skid.reg_cnt;
  wire [1:0][AW+IDW+12:0] ar_ent, aw_ent;                                         // {burst, size, len, addr, id}
  assign ar_ent[0] = axi2tlul_formal.u_dut.u_ar_skid.reg_data_0[AW+IDW+12:0];
  assign ar_ent[1] = axi2tlul_formal.u_dut.u_ar_skid.reg_data_1[AW+IDW+12:0];
  assign aw_ent[0] = axi2tlul_formal.u_dut.u_aw_skid.reg_data_0;
  assign aw_ent[1] = axi2tlul_formal.u_dut.u_aw_skid.reg_data_1;

  wire [NRD-1:0] r_busy = axi2tlul_formal.u_dut.u_rd_rob.reg_busy;
  wire [NRD-1:0] r_pend = axi2tlul_formal.u_dut.u_rd_rob.reg_pend;
  wire [NRD-1:0] r_done = axi2tlul_formal.u_dut.u_rd_rob.reg_done;
  wire [NWR-1:0] w_busy = axi2tlul_formal.u_dut.u_wr_rob.reg_busy;
  wire [NWR-1:0] w_pend = axi2tlul_formal.u_dut.u_wr_rob.reg_pend;
  wire [NWR-1:0] w_done = axi2tlul_formal.u_dut.u_wr_rob.reg_done;
  wire [NRD-1:0][IDW-1:0] r_sid;
  wire [NWR-1:0][IDW-1:0] w_sid;
  wire [NRD-1:0][RXW-1:0] r_nxt;
  wire [NWR-1:0][WXW-1:0] w_nxt;
  wire [NIDR-1:0][IDW-1:0] r_cid;
  wire [NIDW-1:0][IDW-1:0] w_cid;
  wire [NIDR-1:0][RXW-1:0] r_chead, r_ctail;
  wire [NIDW-1:0][WXW-1:0] w_chead, w_ctail;
  for (genvar i = 0; i < NRD; i++) begin : g_rs
    assign r_sid[i] = axi2tlul_formal.u_dut.u_rd_rob.reg_slot_id[i];
    assign r_nxt[i] = axi2tlul_formal.u_dut.u_rd_rob.reg_nxt_slot[i];
  end
  for (genvar i = 0; i < NWR; i++) begin : g_ws
    assign w_sid[i] = axi2tlul_formal.u_dut.u_wr_rob.reg_slot_id[i];
    assign w_nxt[i] = axi2tlul_formal.u_dut.u_wr_rob.reg_nxt_slot[i];
  end
  for (genvar c = 0; c < NIDR; c++) begin : g_rc
    assign r_cid[c]   = axi2tlul_formal.u_dut.u_rd_rob.reg_ctx_id[c];
    assign r_chead[c] = axi2tlul_formal.u_dut.u_rd_rob.reg_ctx_head[c];
    assign r_ctail[c] = axi2tlul_formal.u_dut.u_rd_rob.reg_ctx_tail[c];
  end
  for (genvar c = 0; c < NIDW; c++) begin : g_wc
    assign w_cid[c]   = axi2tlul_formal.u_dut.u_wr_rob.reg_ctx_id[c];
    assign w_chead[c] = axi2tlul_formal.u_dut.u_wr_rob.reg_ctx_head[c];
    assign w_ctail[c] = axi2tlul_formal.u_dut.u_wr_rob.reg_ctx_tail[c];
  end
  wire [NIDR-1:0] r_cv = axi2tlul_formal.u_dut.u_rd_rob.reg_ctx_valid;
  wire [NIDR-1:0] r_ce = axi2tlul_formal.u_dut.u_rd_rob.reg_ctx_empty;
  wire [NIDW-1:0] w_cv = axi2tlul_formal.u_dut.u_wr_rob.reg_ctx_valid;
  wire [NIDW-1:0] w_ce = axi2tlul_formal.u_dut.u_wr_rob.reg_ctx_empty;

  logic [NRD-1:0][NRD-1:0] r_old;
  logic [NWR-1:0][NWR-1:0] w_old;
  axi2tlul_hlp_table #(.N(NRD), .NID(NIDR), .IDW(IDW)) hr_table (.clk, .rst_n, .busy(r_busy), .pend(r_pend), .done(r_done),
    .free_cnt(axi2tlul_formal.u_dut.u_rd_rob.reg_free_cnt), .sid(r_sid), .nxt(r_nxt), .cvalid(r_cv), .cempty(r_ce), .cid(r_cid),
    .chead(r_chead), .ctail(r_ctail), .alloc(axi2tlul_formal.u_dut.u_rd_rob.w_do_alloc), .alloc_slot(axi2tlul_formal.u_dut.u_rd_rob.w_free_slot),
    .retire(axi2tlul_formal.u_dut.u_rd_rob.w_retire), .ret_slot(axi2tlul_formal.u_dut.u_rd_rob.w_ret_slot), .old(r_old));
  axi2tlul_hlp_table #(.N(NWR), .NID(NIDW), .IDW(IDW)) hw_table (.clk, .rst_n, .busy(w_busy), .pend(w_pend), .done(w_done),
    .free_cnt(axi2tlul_formal.u_dut.u_wr_rob.reg_free_cnt), .sid(w_sid), .nxt(w_nxt), .cvalid(w_cv), .cempty(w_ce), .cid(w_cid),
    .chead(w_chead), .ctail(w_ctail), .alloc(axi2tlul_formal.u_dut.u_wr_rob.w_do_alloc), .alloc_slot(axi2tlul_formal.u_dut.u_wr_rob.w_free_slot),
    .retire(axi2tlul_formal.u_dut.u_wr_rob.w_retire), .ret_slot(axi2tlul_formal.u_dut.u_wr_rob.w_ret_slot), .old(w_old));

  // ---------------- channel-A register and the requests that wait for a response
  wire a_v = axi2tlul_formal.u_dut.u_arb.reg_a_valid;
  wire [2:0] a_op = axi2tlul_formal.u_dut.u_arb.reg_a_opcode;
  wire [SRCW-1:0] a_src = axi2tlul_formal.u_dut.u_arb.reg_a_src;
  wire a_rd = a_v & (a_op == 3'd4);
  wire a_wr = a_v & (a_op != 3'd4);
  wire [HT-1:0] a_oh  = HT'(1) << a_src[SLOTW-1:0];
  wire [HT-1:0] a_roh = a_rd ? a_oh : '0;
  wire [HT-1:0] a_woh = a_wr ? a_oh : '0;
  // the request slices in front of the arbiter: a request in a slice owns its slot, the slot index is in the low bits
  wire [1:0] rq_cnt = axi2tlul_formal.u_dut.u_rd_rq_skid.reg_cnt;
  wire [1:0] wq_cnt = axi2tlul_formal.u_dut.u_wr_rq_skid.reg_cnt;
  localparam int WQW = 3 + AW + $clog2($clog2(SB) + 1) + SB + DW + WXW;       // opcode, address, size, mask, data, slot
  wire [WXW-1:0] wq_s0 = axi2tlul_formal.u_dut.u_wr_rq_skid.reg_data_0[WXW-1:0];
  wire [WXW-1:0] wq_s1 = axi2tlul_formal.u_dut.u_wr_rq_skid.reg_data_1[WXW-1:0];
  wire [2:0] wq_op0 = axi2tlul_formal.u_dut.u_wr_rq_skid.reg_data_0[WQW-1 -: 3];
  wire [2:0] wq_op1 = axi2tlul_formal.u_dut.u_wr_rq_skid.reg_data_1[WQW-1 -: 3];
  wire [HT-1:0] rq_0 = (rq_cnt != 2'd0) ? HT'(1) << axi2tlul_formal.u_dut.u_rd_rq_skid.reg_data_0[RXW-1:0] : '0;
  wire [HT-1:0] rq_1 = (rq_cnt == 2'd2) ? HT'(1) << axi2tlul_formal.u_dut.u_rd_rq_skid.reg_data_1[RXW-1:0] : '0;
  wire [HT-1:0] wq_0 = (wq_cnt != 2'd0) ? HT'(1) << wq_s0 : '0;
  wire [HT-1:0] wq_1 = (wq_cnt == 2'd2) ? HT'(1) << wq_s1 : '0;
  // slots whose request has not left the bridge, in the order A register, first entry, second entry; and their number
  wire [HT-1:0] r_wait = a_roh | rq_0 | rq_1;
  wire [HT-1:0] w_wait = a_woh | wq_0 | wq_1;
  wire [2:0] r_nw = 3'(a_rd) + 3'(rq_cnt);
  wire [2:0] w_nw = 3'(a_wr) + 3'(wq_cnt);
  wire [HT-1:0] o_rd = axi2tlul_formal.m_out[HT-1:0];
  wire [HT-1:0] o_wr = axi2tlul_formal.m_out[2*HT-1:HT];
  always @(posedge clk) if (rst_n) begin
    hc_areg:  assert (~a_v | (((a_op == 3'd4) | (a_op == 3'd0) | (a_op == 3'd1)) & (a_src[SLOTW] == (a_op != 3'd4)) &
                              ((33'(a_src) >> (SLOTW + 1)) == '0)));
    // write request slice: at most two entries, never ready when full, only write opcodes
    hc_wrq:   assert ((wq_cnt <= 2'd2) & (~axi2tlul_formal.u_dut.u_wr_rq_skid.reg_ready | (wq_cnt != 2'd2)) &
                      ((wq_cnt == 2'd0) | (wq_op0 <= 3'd1)) & ((wq_cnt != 2'd2) | (wq_op1 <= 3'd1)));
    // a slot is pending exactly while its request is in a request slice or the channel-A register, or waits for its response;
    // the equal counts say that it is in exactly one of these places
    hr_tag:   assert ((HT'(r_pend) == (o_rd | r_wait)) & (32'($countones(r_pend)) == 32'($countones(o_rd)) + 32'(r_nw)));
    hw_tag:   assert ((HT'(w_pend) == (o_wr | w_wait)) & (32'($countones(w_pend)) == 32'($countones(o_wr)) + 32'(w_nw)));
    hr_cnt:   assert (32'(axi2tlul_formal.m_nrd) == 32'($countones(o_rd)));
    hw_cnt:   assert (32'(axi2tlul_formal.m_nwr) == 32'($countones(o_wr)));
    hr_slice: assert ((ar_cnt <= 2'd2) & (~axi2tlul_formal.u_dut.u_ar_skid.reg_ready | (ar_cnt != 2'd2)) &
                      (rq_cnt <= 2'd2) & (~axi2tlul_formal.u_dut.u_rd_rq_skid.reg_ready | (rq_cnt != 2'd2)));
    hw_slice: assert ((aw_cnt <= 2'd2) & (~axi2tlul_formal.u_dut.u_aw_skid.reg_ready | (aw_cnt != 2'd2)) &
                      (wd_cnt <= 2'd2) & (~axi2tlul_formal.u_dut.u_w_skid.reg_ready | (wd_cnt != 2'd2)));
    hr_state: assert (r_st != 2'd3);
    hw_state: assert (w_st != 2'd3);
  end

  if (GROUP == 2) begin : h2
    wire [IDW-1:0] f = axi2tlul_formal.g2.f_id;
    wire [$clog2(DW)-1:0] fb = axi2tlul_formal.g2.f_bit;
    // fields and legality of the two entries of an address slice
    wire [1:0] ar_on = {ar_cnt == 2'd2, ar_cnt != 2'd0};
    wire [1:0] aw_on = {aw_cnt == 2'd2, aw_cnt != 2'd0};
    logic [1:0][IDW-1:0] ar_id, aw_id;
    logic [1:0][7:0] ar_len, aw_len;
    logic [1:0] ar_ill, aw_ill;
    for (genvar e = 0; e < 2; e++) begin : g_ent
      assign ar_id[e]  = ar_ent[e][IDW-1:0];
      assign aw_id[e]  = aw_ent[e][IDW-1:0];
      assign ar_len[e] = ar_ent[e][AW+IDW +: 8];
      assign aw_len[e] = aw_ent[e][AW+IDW +: 8];
      assign ar_ill[e] = f_bad(ar_ent[e][IDW +: AW], ar_len[e], ar_ent[e][AW+IDW+8 +: 3], ar_ent[e][AW+IDW+11 +: 2]);
      assign aw_ill[e] = f_bad(aw_ent[e][IDW +: AW], aw_len[e], aw_ent[e][AW+IDW+8 +: 3], aw_ent[e][AW+IDW+11 +: 2]);
    end
    // the legality rule of the wrapper (section 6.3), repeated for stored entries
    function automatic logic f_bad(input logic [AW-1:0] a, input logic [7:0] len, input logic [2:0] size, input logic [1:0] burst);
      logic [16:0] nb, al, total;
      nb = 17'd1 << size;
      al = {5'd0, a[11:0]} & ~(nb - 17'd1);
      total = (17'(len) + 17'd1) << size;
      f_bad = (nb > 17'(SB)) | (burst == 2'd3) | ((burst == 2'd0) & (len > 8'd15)) | ((burst == 2'd1) & ((al + total) > 17'd4096)) |
              ((burst == 2'd2) & (~((len == 8'd1) | (len == 8'd3) | (len == 8'd7) | (len == 8'd15)) | (al != {5'd0, a[11:0]})));
    endfunction

    // ================ read direction
    wire rv = axi2tlul_formal.u_dut.u_rd_rob.reg_rvalid;
    wire pv = axi2tlul_formal.u_dut.u_rd_rob.reg_pf_valid;
    wire pgen = axi2tlul_formal.u_dut.u_rd_rob.reg_pf_gen;
    wire perr = axi2tlul_formal.u_dut.u_rd_rob.reg_pf_err;
    wire [NRD-1:0] r_err  = axi2tlul_formal.u_dut.u_rd_rob.reg_err;
    wire [NRD-1:0] r_gen  = axi2tlul_formal.u_dut.u_rd_rob.reg_gen;
    wire [NRD-1:0] r_last = axi2tlul_formal.u_dut.u_rd_rob.reg_last;
    wire [DW-1:0] r_store = axi2tlul_formal.u_dut.u_rd_store.gen_array.u_store_array.reg_rd_data;
    wire [NRD-1:0][DW-1:0] r_mem;
    for (genvar i = 0; i < NRD; i++) begin : g_mem
      assign r_mem[i] = axi2tlul_formal.u_dut.u_rd_store.gen_array.u_store_array.reg_mem[i];
    end
    wire rt_on = axi2tlul_formal.g2.rt_on, rt_ill = axi2tlul_formal.g2.rt_ill, rt_got = axi2tlul_formal.g2.rt_got;
    wire rt_rsp = axi2tlul_formal.g2.rt_rsp, rt_err = axi2tlul_formal.g2.rt_err, rt_dat = axi2tlul_formal.g2.rt_dat;
    wire rt_done = axi2tlul_formal.g2.rt_done, rt_last = axi2tlul_formal.g2.rt_last;
    wire [SLOTW:0] rt_tag = axi2tlul_formal.g2.rt_tag;

    // beats of the tracked ID in the order in which they return: R register, prefetch stage, slots, engine, slice entries
    num q_r, q_p, q_s, q_e, q_0, q_1, e_leg, l_0, r_b, r_g, r_pos;
    logic [NRD-1:0] r_of;
    logic ok_rlen, ok_rgen, ok_rt;
    always_comb begin
      r_of = '0;
      for (int i = 0; i < NRD; i++) r_of[i] = r_busy[i] & (r_sid[i] == f);
      q_r = num'(rv & (axi2tlul_formal.u_dut.u_rd_rob.reg_rid == f));
      q_p = q_r + num'(pv & (axi2tlul_formal.u_dut.u_rd_rob.reg_pf_id == f));
      q_s = q_p + num'($countones(r_of));
      q_e = q_s + (((r_st != 2'd0) & (r_eid == f)) ? num'(r_left) + 16'sd1 : 16'sd0);
      q_0 = q_e + ((ar_on[0] & (ar_id[0] == f)) ? num'(ar_len[0]) + 16'sd1 : 16'sd0);
      q_1 = q_0 + ((ar_on[1] & (ar_id[1] == f)) ? num'(ar_len[1]) + 16'sd1 : 16'sd0);
      e_leg = num'(r_nw) + ((r_st == 2'd1) ? num'(r_left) + 16'sd1 : 16'sd0);                // requests before the slice
      l_0 = e_leg + ((ar_on[0] & ~ar_ill[0]) ? num'(ar_len[0]) + 16'sd1 : 16'sd0);
      r_b = num'(axi2tlul_formal.g2.rt_beat);
      r_g = num'(axi2tlul_formal.g2.rt_get);
      ok_rlen = ((r_st == 2'd0) | (32'(r_left) <= MAXLEN)) & (~ar_on[0] | (32'(ar_len[0]) <= MAXLEN)) & (~ar_on[1] | (32'(ar_len[1]) <= MAXLEN));
      ok_rgen = ~pv | ~pgen | perr;
      for (int i = 0; i < NRD; i++) if (r_busy[i] & r_gen[i] & ~(r_done[i] & r_err[i])) ok_rgen = 1'b0;
      // place of the tracked beat, and what must be true there
      ok_rt = (r_b < q_1);
      r_pos = '0;
      if (r_b < q_r)
        ok_rt = (axi2tlul_formal.u_dut.u_rd_rob.reg_rlast == rt_last) &
                (rt_ill ? ((axi2tlul_formal.u_dut.u_rd_rob.reg_rresp == 2'b10) & ~axi2tlul_formal.u_dut.u_rd_rob.reg_rdata[fb])
                        : (rt_rsp & (axi2tlul_formal.u_dut.u_rd_rob.reg_rresp == {rt_err, 1'b0}) &
                           (axi2tlul_formal.u_dut.u_rd_rob.reg_rdata[fb] == (rt_dat & ~rt_err))));
      else if (r_b < q_p)
        ok_rt = (axi2tlul_formal.u_dut.u_rd_rob.reg_pf_last == rt_last) & (pgen == rt_ill) &
                (rt_ill ? perr : (rt_rsp & (perr == rt_err) & (rt_err | (r_store[fb] == rt_dat))));
      else if (r_b < q_s) begin
        for (int i = 0; i < NRD; i++) if (r_of[i]) begin
          r_pos = q_p;
          for (int j = 0; j < NRD; j++) r_pos = r_pos + num'(r_of[j] & r_old[j][i]);
          if (r_pos == r_b) begin
            if ((r_last[i] != rt_last) | (r_gen[i] != rt_ill)) ok_rt = 1'b0;
            if (~rt_ill & r_pend[i] & (rt_rsp | (rt_got ? ((rt_tag != (SLOTW+1)'(i)) | r_wait[i])
                                                        : (~r_wait[i] | (r_g != (a_roh[i] ? 16'sd0 : num'(a_rd) + (rq_0[i] ? 16'sd0 : 16'sd1))))))) ok_rt = 1'b0;
            if (~rt_ill & ~r_pend[i] & ~(rt_got & rt_rsp & (r_err[i] == rt_err) & (rt_err | (r_mem[i][fb] == rt_dat)))) ok_rt = 1'b0;
          end
        end
      end else if (r_b < q_e)
        ok_rt = ((r_st == 2'd2) == rt_ill) & (rt_last == ((r_b - q_s) == num'(r_left))) & ~rt_got & ~rt_rsp &
                (rt_ill | (r_g == num'(r_nw) + r_b - q_s));
      else if (r_b < q_0)
        ok_rt = (ar_ill[0] == rt_ill) & (rt_last == ((r_b - q_e) == num'(ar_len[0]))) & ~rt_got & ~rt_rsp & (rt_ill | (r_g == e_leg + r_b - q_e));
      else if (r_b < q_1)
        ok_rt = (ar_ill[1] == rt_ill) & (rt_last == ((r_b - q_0) == num'(ar_len[1]))) & ~rt_got & ~rt_rsp & (rt_ill | (r_g == l_0 + r_b - q_0));
    end
    always @(posedge clk) if (rst_n) begin
      hr_len:  assert (ok_rlen);                                                      // stored burst lengths respect am_len
      hr_gen:  assert (ok_rgen);                                                      // error beats of illegal bursts are done with an error
      hr_owed: assert (num'(axi2tlul_formal.g2.m_rid_q) == q_1);                       // R beats owed = beats found inside the bridge
      hr_get:  assert (num'(axi2tlul_formal.m_get_q) == l_0 + ((ar_on[1] & ~ar_ill[1]) ? num'(ar_len[1]) + 16'sd1 : 16'sd0));
      hr_idle: assert (rt_on | ~(rt_got | rt_rsp | rt_done));
      hr_beat: assert (~rt_on | rt_done | ok_rt);                                     // the tracked beat is where its position says
    end

    // ================ write direction
    wire bv = axi2tlul_formal.u_dut.u_wr_rob.reg_bvalid;
    wire [NWR-1:0] w_err  = axi2tlul_formal.u_dut.u_wr_rob.reg_err;
    wire [NWR-1:0] w_last = axi2tlul_formal.u_dut.u_wr_rob.reg_last;
    wire [NIDW-1:0] w_cerr = axi2tlul_formal.u_dut.u_wr_rob.reg_ctx_err;
    wire wt_on = axi2tlul_formal.g2.wt_on, wt_ill = axi2tlul_formal.g2.wt_ill, wt_err = axi2tlul_formal.g2.wt_err;
    wire wt_done = axi2tlul_formal.g2.wt_done;
    wire [HT-1:0] wt_tag = axi2tlul_formal.g2.wt_tag;
    wire w_act = (w_st == 2'd1);

    // bursts of the tracked ID in the order of their responses: B register, slots with the last flag, engine, slice entries
    // slot x of a request that has not left: younger than all requests that left; with a request y directly before it, also
    // younger than y, and the next beat of the same burst when y is not the last one
    function automatic logic f_wx(input logic [WXW-1:0] x, input logic has_y, input logic [WXW-1:0] y);
      f_wx = ~(has_y & (~w_old[y][x] | (~w_last[y] & (w_sid[y] != w_sid[x]))));
      for (int i = 0; i < NWR; i++) if (o_wr[i] & ~w_old[i][x]) f_wx = 1'b0;
    endfunction
    // requests in front of the first one of slot set t
    function automatic num f_wp(input logic [HT-1:0] s);
      if (|(a_woh & s)) f_wp = 16'sd0;
      else if (|(wq_0 & s)) f_wp = num'(a_wr);
      else if (|(wq_1 & s)) f_wp = num'(a_wr) + 16'sd1;
      else f_wp = num'(w_nw);
    endfunction
    num b_r, b_s, b_e, b_0, b_1, w_b, w_l, w_p, w_w, w_rem, w_leg, v_0, w_need, w_pos;
    logic [NWR-1:0] w_of, w_ofl, w_t;
    logic [WXW-1:0] w_x, w_y;
    logic w_none, w_in, s_err, ok_wlen, ok_wctx, ok_wpin, ok_wa, ok_wt, ok_ww;
    always_comb begin
      w_of = '0;
      for (int i = 0; i < NWR; i++) w_of[i] = w_busy[i] & (w_sid[i] == f);
      w_ofl = w_of & w_last;
      b_r = num'(bv & (axi2tlul_formal.u_dut.u_wr_rob.reg_bid == f));
      b_s = b_r + num'($countones(w_ofl));
      b_e = b_s + num'((w_st != 2'd0) & (w_eid == f));
      b_0 = b_e + num'(aw_on[0] & (aw_id[0] == f));
      b_1 = b_0 + num'(aw_on[1] & (aw_id[1] == f));
      w_rem = (w_st != 2'd0) ? num'(w_left) + 16'sd1 : 16'sd0;                                // W beats that the engine still takes
      w_leg = num'(w_nw) + (w_act ? w_rem : 16'sd0);                                         // requests before the slice
      v_0 = w_leg + ((aw_on[0] & ~aw_ill[0]) ? num'(aw_len[0]) + 16'sd1 : 16'sd0);
      w_b = num'(axi2tlul_formal.g2.wt_b);
      w_l = num'(axi2tlul_formal.g2.wt_left);
      w_p = num'(axi2tlul_formal.g2.wt_put);
      w_w = num'(axi2tlul_formal.g2.wt_w);
      ok_wlen = ((w_st == 2'd0) | (32'(w_left) <= MAXLEN)) & (~aw_on[0] | (32'(aw_len[0]) <= MAXLEN)) & (~aw_on[1] | (32'(aw_len[1]) <= MAXLEN));
      // contexts: the newest slot of an ID has no last flag exactly while the engine still issues a burst of that ID;
      // the sticky error is clear when no burst is in progress; an issuing engine keeps its context
      ok_wctx = 1'b1;
      ok_wpin = ~w_act;
      s_err = 1'b0;
      for (int c = 0; c < NIDW; c++) if (w_cv[c]) begin
        if (w_cid[c] == w_eid) ok_wpin = 1'b1;
        if (w_cid[c] == f) s_err = s_err | w_cerr[c];
        if (w_ce[c] ? (w_cerr[c] & ~(w_act & (w_eid == w_cid[c]))) : (w_last[w_ctail[c]] == (w_act & (w_eid == w_cid[c])))) ok_wctx = 1'b0;
      end
      // write requests that have not left the bridge: same order as the ages of their slots, younger than every request that
      // left, a burst is not interleaved with another one, and while a burst is issued the last one is a beat of it;
      // otherwise the last one ends its burst
      ok_wa = 1'b1;
      w_x = '0; w_y = '0; w_none = 1'b1;
      if (a_wr)            begin w_x = a_src[WXW-1:0]; ok_wa = ok_wa & f_wx(w_x, 1'b0, w_y); w_y = w_x; w_none = 1'b0; end
      if (wq_cnt != 2'd0)  begin w_x = wq_s0; ok_wa = ok_wa & f_wx(w_x, ~w_none, w_y); w_y = w_x; w_none = 1'b0; end
      if (wq_cnt == 2'd2)  begin w_x = wq_s1; ok_wa = ok_wa & f_wx(w_x, 1'b1, w_y); w_y = w_x; w_none = 1'b0; end
      if (~w_none & ((w_last[w_y] == w_act) | (w_act & (w_sid[w_y] != w_eid)))) ok_wa = 1'b0;
      // place of the tracked burst, and what must be true there
      ok_wt = (w_b < b_1);
      w_need = '0;                                                                           // W beats up to its end that are not accepted
      w_t = '0;                                                                              // its slots
      w_in = 1'b0;
      w_pos = '0;
      if (w_b < b_r)
        ok_wt = wt_ill ? (axi2tlul_formal.u_dut.u_wr_rob.reg_bresp == 2'b10)
                       : ((w_l == 0) & (wt_tag == '0) & (axi2tlul_formal.u_dut.u_wr_rob.reg_bresp == {wt_err, 1'b0}));
      else if (w_b < b_s) begin
        for (int s = 0; s < NWR; s++) if (w_ofl[s]) begin
          w_pos = b_r;
          for (int j = 0; j < NWR; j++) w_pos = w_pos + num'(w_ofl[j] & w_old[j][s]);
          if (w_pos == w_b) begin
            for (int i = 0; i < NWR; i++) begin
              w_in = (i == s) | (w_of[i] & ~w_last[i] & w_old[i][s]);
              for (int j = 0; j < NWR; j++) if (w_ofl[j] & w_old[i][j] & w_old[j][s]) w_in = 1'b0;
              w_t[i] = w_in;
            end
            if (wt_ill ? ~(w_done[s] & ~w_pend[s] & w_err[s] & (wt_tag == '0))
                       : ((w_p != ((w_l == 0) ? 16'sd0 : f_wp(HT'(w_t)))) | (w_l != num'($countones(HT'(w_t) & w_wait))) |
                          (wt_tag != (HT'(w_t & w_pend) & ~w_wait)) |
                          (wt_err != ((|(w_t & ~w_pend & w_err)) | ((w_pos == b_r) & s_err))))) ok_wt = 1'b0;
          end
        end
      end else if (w_b < b_e) begin
        for (int i = 0; i < NWR; i++) begin
          w_in = w_of[i] & ~w_last[i];
          for (int j = 0; j < NWR; j++) if (w_ofl[j] & w_old[i][j]) w_in = 1'b0;
          w_t[i] = w_in;
        end
        w_need = w_rem - num'(wd_cnt);
        ok_wt = (w_act == ~wt_ill) &
                (wt_ill ? (wt_tag == '0)
                        : ((w_p == f_wp(HT'(w_t))) & (w_l == w_rem + num'($countones(HT'(w_t) & w_wait))) & (wt_tag == (HT'(w_t & w_pend) & ~w_wait)) &
                           (wt_err == ((|(w_t & ~w_pend & w_err)) | ((b_s == b_r) & s_err)))));
      end else if (w_b < b_0) begin
        w_need = w_rem + num'(aw_len[0]) + 16'sd1 - num'(wd_cnt);
        ok_wt = (aw_ill[0] == wt_ill) & (wt_tag == '0) & ~wt_err & (wt_ill | ((w_l == num'(aw_len[0]) + 16'sd1) & (w_p == w_leg)));
      end else if (w_b < b_1) begin
        w_need = w_rem + num'(aw_len[0]) + num'(aw_len[1]) + 16'sd2 - num'(wd_cnt);
        ok_wt = (aw_ill[1] == wt_ill) & (wt_tag == '0) & ~wt_err & (wt_ill | ((w_l == num'(aw_len[1]) + 16'sd1) & (w_p == v_0)));
      end
      ok_ww = (w_w > 0) ? (w_w == w_need) : (w_need <= 0);
    end
    always @(posedge clk) if (rst_n) begin
      hw_len:   assert (ok_wlen);
      hw_ctx:   assert (ok_wctx);
      hw_pin:   assert (ok_wpin);
      hw_anew:  assert (ok_wa);
      hw_owed:  assert (num'(axi2tlul_formal.g2.m_bid_q) == b_1);                     // B responses owed = bursts found inside the bridge
      hw_put:   assert (num'(axi2tlul_formal.m_put_q) == v_0 + ((aw_on[1] & ~aw_ill[1]) ? num'(aw_len[1]) + 16'sd1 : 16'sd0));
      hw_led:   assert (num'(axi2tlul_formal.m_w_led) == w_rem + (aw_on[0] ? num'(aw_len[0]) + 16'sd1 : 16'sd0) +
                        (aw_on[1] ? num'(aw_len[1]) + 16'sd1 : 16'sd0) - num'(wd_cnt));  // W beats still to come
      hw_idle:  assert (wt_on | ((wt_tag == '0) & ~wt_err & ~wt_done));
      hw_wbeat: assert (~wt_on | wt_done | ok_ww);
      hw_burst: assert (~wt_on | wt_done | ok_wt);                                    // the tracked burst is where its position says
    end
  end

  // progress (group 3): the work that the port models owe is inside the bridge, the R path is locked only on a burst that
  // can go on, and the stall counters of the partners stay in their range
  if (GROUP == 3) begin : h3
    localparam int LL = AW + IDW;                                                            // position of the length field
    num p_r, p_w, p_l;
    // the read engine has already placed a beat of its burst: burst state, or error state after the first error beat
    wire r_eng = (r_st == 2'd1) | ((r_st == 2'd2) & ~axi2tlul_formal.u_dut.u_rd_req.reg_first_err);
    logic ok_stall, ok_rl, ok_rlock, ok_rtail, ok_rpin, ok_rres, ok_rown, ok_wl, ok_wtail, ok_wpin3;
    always_comb begin
      ok_stall = (axi2tlul_formal.g3.s_a <= 8'(STALL)) & (axi2tlul_formal.g3.s_r <= 8'(STALL)) & (axi2tlul_formal.g3.s_b <= 8'(STALL)) &
                 (axi2tlul_formal.g3.s_dr <= 8'(STALL)) & (axi2tlul_formal.g3.s_dw <= 8'(STALL));
      // read direction
      p_r = num'(axi2tlul_formal.u_dut.u_rd_rob.reg_rvalid) + num'(axi2tlul_formal.u_dut.u_rd_rob.reg_pf_valid) + num'($countones(r_busy)) +
            ((r_st != 2'd0) ? num'(r_left) + 16'sd1 : 16'sd0) + ((ar_cnt != 2'd0) ? num'(ar_ent[0][LL +: 8]) + 16'sd1 : 16'sd0) +
            ((ar_cnt == 2'd2) ? num'(ar_ent[1][LL +: 8]) + 16'sd1 : 16'sd0);
      ok_rl = ((r_st == 2'd0) | (32'(r_left) <= MAXLEN)) & ((ar_cnt == 2'd0) | (32'(ar_ent[0][LL +: 8]) <= MAXLEN)) &
              ((ar_cnt != 2'd2) | (32'(ar_ent[1][LL +: 8]) <= MAXLEN));
      ok_rlock = ~axi2tlul_formal.u_dut.u_rd_rob.reg_r_active | (r_eng & (r_eid == axi2tlul_formal.u_dut.u_rd_rob.reg_r_id));
      ok_rown = 1'b1;
      for (int i = 0; i < NRD; i++) begin
        if (r_busy[i] & (r_sid[i] == axi2tlul_formal.u_dut.u_rd_rob.reg_r_id)) ok_rlock = 1'b1;
        if (r_busy[i] & (r_sid[i] != r_eid)) ok_rown = 1'b0;
      end
      ok_rtail = 1'b1;
      ok_rpin = ~r_eng;
      for (int c = 0; c < NIDR; c++) if (r_cv[c]) begin
        if (r_cid[c] == r_eid) ok_rpin = 1'b1;
        if (~r_ce[c] & ~axi2tlul_formal.u_dut.u_rd_rob.reg_last[r_ctail[c]] & ~(r_eng & (r_eid == r_cid[c]))) ok_rtail = 1'b0;
        if (~r_ce[c] & axi2tlul_formal.u_dut.u_rd_rob.reg_last[r_ctail[c]] & r_eng & (r_eid == r_cid[c])) ok_rtail = 1'b0;
      end
      // the slots of the rest of a burst are reserved, or the burst has the whole table for itself
      ok_rres = ~r_eng | ok_rown | (32'(axi2tlul_formal.u_dut.u_rd_rob.reg_free_cnt) >= 32'(r_left) + 32'd1);
      // write direction
      p_w = num'(axi2tlul_formal.u_dut.u_wr_rob.reg_bvalid) + num'($countones(w_busy & axi2tlul_formal.u_dut.u_wr_rob.reg_last)) +
            num'(w_st != 2'd0) + num'(aw_cnt);
      p_l = ((w_st != 2'd0) ? num'(w_left) + 16'sd1 : 16'sd0) + ((aw_cnt != 2'd0) ? num'(aw_ent[0][LL +: 8]) + 16'sd1 : 16'sd0) +
            ((aw_cnt == 2'd2) ? num'(aw_ent[1][LL +: 8]) + 16'sd1 : 16'sd0) - num'(wd_cnt);
      ok_wl = ((w_st == 2'd0) | (32'(w_left) <= MAXLEN)) & ((aw_cnt == 2'd0) | (32'(aw_ent[0][LL +: 8]) <= MAXLEN)) &
              ((aw_cnt != 2'd2) | (32'(aw_ent[1][LL +: 8]) <= MAXLEN));
      ok_wtail = 1'b1;
      ok_wpin3 = (w_st != 2'd1);
      for (int c = 0; c < NIDW; c++) if (w_cv[c]) begin
        if (w_cid[c] == w_eid) ok_wpin3 = 1'b1;
        if (~w_ce[c] & (axi2tlul_formal.u_dut.u_wr_rob.reg_last[w_ctail[c]] == ((w_st == 2'd1) & (w_eid == w_cid[c])))) ok_wtail = 1'b0;
      end
    end
    always @(posedge clk) if (rst_n) begin
      hc_stall: assert (ok_stall);                                     // the partners respect their stall limits
      hr_plen:  assert (ok_rl);                                        // stored burst lengths respect am_len
      hr_pall:  assert (num'(axi2tlul_formal.m_rall_q) == p_r);        // R beats owed = beats found inside the bridge
      hr_lock:  assert (ok_rlock);                                     // a locked R path has a next beat of its burst
      hr_ptail: assert (ok_rtail);                                     // an ID whose newest slot is not last still has a burst in the engine
      hr_ppin:  assert (ok_rpin);                                      // an issuing engine keeps its context
      hr_resv:  assert (ok_rres);                                      // the slots of the burst in the engine are reserved
      hw_plen:  assert (ok_wl);
      hw_pall:  assert (num'(axi2tlul_formal.m_ball_q) == p_w);        // B responses owed = bursts found inside the bridge
      hw_pled:  assert (num'(axi2tlul_formal.m_w_led) == p_l);         // W beats still to come
      hw_ptail: assert (ok_wtail);
      hw_ppin:  assert (ok_wpin3);
    end
  end
endmodule

bind axi2tlul_formal axi2tlul_formal_hlp #(.GROUP(GROUP), .MAXLEN(MAXLEN), .DW(DW), .AW(AW), .IDW(IDW), .SRCW(SRCW), .NRD(NRD), .NWR(NWR),
  .NIDR(NIDR), .NIDW(NIDW), .STALL(STALL)) u_hlp (.clk(i_clk_main), .rst_n(i_rst_n_main));
