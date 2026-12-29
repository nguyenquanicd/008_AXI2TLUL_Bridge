# axi2tlul_bridge - Bug Report - impl_review

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_axi2tlul_bridge_impl_review.md` |
| IP | AXI2TLUL_Bridge |
| Top module and RTL baseline | `m_vlsit_axi2tlul_top`, commit `592af61` |
| Version | draft specification of commit `592af61` |
| Date | 2026-12-26 |
| Author | Claude Opus 5.6 (AI) |
| Evidence documents | `review/vlsit_impl_2026-12-26.md`, `review/vlsit_spec_2026-12-26.md` |

**How to read this report.** It holds the bugs found by the step `impl_review`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-001 | A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices | High | Specification defect | Fix RTL | Fix RTL | Closed |
| BUG-002 | After a reset of the bridge alone, an old response can be returned as the data of a new read | Medium | Specification defect | Update document | Update document | Closed |
| BUG-003 | One write burst can raise the AXI error pulse several times, and adjacent events merge | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-004 | The deepest path has 84 logic levels and links the read input to the write engine | Medium | Specification ambiguity | Need more info | Fix RTL | Closed |
| BUG-005 | The current rule check reports two COM-13 errors and one R-100 warning | Low | RTL defect | Fix RTL | Fix RTL | Fixed - awaiting regression |
| BUG-006 | The delivered lint file list does not elaborate | Medium | Tool or flow issue | Fix setup | Fix setup | Closed |
| BUG-007 | Illegal parameter values are not rejected | Low | RTL defect | Fix RTL | Fix RTL | Fixed - awaiting regression |
| BUG-008 | Some planned stimulus is constant and two reset checks cannot fail | Medium | Testbench defect | Fix setup | Fix setup | Closed |
| BUG-009 | No formal, coverage, synthesis or timing result exists | Medium | Tool or flow issue | Fix setup | Fix setup | Fixed - awaiting regression |
| BUG-010 | The guide and the Makefile are out of date | Low | Tool or flow issue | Update document | Update document | Closed |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 10 |
| Critical | 0 |
| High | 1 |
| Medium | 5 |
| Low | 4 |
| Pending confirmation | 0 |
| Engineer confirmed | 10 |
| Closed | 7 |

## 3. Bugs

### BUG-001 A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices

| Field | Value |
|---|---|
| ID | BUG-001 |
| Title | A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices |
| Source ID | vlsit_impl_2026-12-26.md#PB-01, vlsit_spec_2026-12-26.md#PB-01 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | TEST-012 (task `instr_access` of `verification/env/tb_axi2tlul.sv`, assertions TL-28 and REL-13) |
| Seed | 1 |
| Log | `bug_fix/BUG-001/before_base_seed1.txt:3` (first failure); run IDs in `bug_fix/BUG-001/runs.json` |
| Reproduction | `python verification/tests/vlsit_run_sim.py regress --seeds 1` with the new testbench on the RTL of commit `592af61`: an AXI write with AWPROT[2] = 1 goes to a device model with the OpenTitan tlul_err rule. |
| Symptom | The write engine passes AWPROT[2] to the arbiter, which sets instr_type to mubi4 True (4'h6) on PutFullData or PutPartialData. The OpenTitan tlul_err module treats a Put with instr_type True as an error, so the device answers d_error = 1 and does not write. The bridge then returns BRESP = SLVERR for a legal write. |
| Expected | A Put carries instr_type False (4'h9). Source: OpenTitan `hw/ip/tlul/rtl/tlul_err.sv`, signal instr_wr_err (lowRISC master, read on 2026-12-26). |
| Root-cause analysis | AWPROT[2] is extracted at `rtl/m_vlsit_axi2tlul_wr_req.sv:223`, output at `rtl/m_vlsit_axi2tlul_wr_req.sv:324` and mapped to True at `rtl/m_vlsit_axi2tlul_arb.sv:160`, as REQ-FUNC-008 asks at `spec/AXI2TLUL_Bridge_Design_Specification.md:138` |
| Evidence | `rtl/m_vlsit_axi2tlul_arb.sv:160`, `rtl/m_vlsit_axi2tlul_wr_req.sv:223`, `rtl/m_vlsit_axi2tlul_wr_req.sv:324` (lines of commit `592af61`). TEST-012, seed 1, in `bug_fix/BUG-001/runs.json`: FAIL on the old RTL (B1-base, B1-wide, B1-macro, B1-min: BRESP SLVERR and memory unchanged), PASS on the fixed RTL (A1-base, A1-wide, A1-macro, A1-min). 19 of 19 waveform scenarios match (A2-scen); the injected bug `put_instr_true` is caught (A3-mut); Verilator lint has no warning in the four configurations. Full regression on commit `4b14ca5`, 2026-12-26: 11 configurations with seeds 1, 2, 3, 33 of 33 runs PASS with no assertion failure and no unexercised assertion; 21 of 21 injected bugs caught. |
| Classification | Specification defect |
| Confidence | FACT: reproduced in simulation with a device model that has the tlul_err rule; not simulated with the original OpenTitan module |
| Severity | High. Legal writes are lost with SLVERR on every OpenTitan-style peripheral. Only masters that set AWPROT[2] on writes are affected. |
| Proposed action | Fix RTL: Drive mubi4 False for every Put in the arbiter, remove the unused i_wr_instr path, and change REQ-FUNC-008 and the check at `verification/env/tb_axi2tlul.sv:383` in the same step. Confirm with: Directed test: write with AWPROT[2] = 1 to a model that contains the tlul_err rule; expect OKAY and changed memory. |
| Conclusion | A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices. Proposed: Fix RTL. VI: Lệnh ghi có AWPROT[2] = 1 được gửi với instr_type True. Thiết bị OpenTitan coi đó là lỗi nên trả d_error, lệnh ghi hợp lệ bị mất và AXI nhận SLVERR. Đề xuất: lệnh Put luôn mang instr_type False, sửa cả spec, RTL và check trong testbench. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-26 |
| Resolution | Fixed by commit `4b14ca5` on branch `fix/bug-001`: `instr_type` of a Put is always False in the RTL (arbiter, write engine, top), the specification (REQ-FUNC-008, DEC-025) and the testbench (task `instr_access`, TL-28, REL-13). RTL baseline `592af61`. Run IDs: B1-base to B1-min fail before, A1-base to A1-min pass after. Full regression on commit 4b14ca5: 33 of 33 runs PASS. |
| Status | Closed |

### BUG-002 After a reset of the bridge alone, an old response can be returned as the data of a new read

| Field | Value |
|---|---|
| ID | BUG-002 |
| Title | After a reset of the bridge alone, an old response can be returned as the data of a new read |
| Source ID | vlsit_impl_2026-12-26.md#PB-02, vlsit_spec_2026-12-26.md#PB-02 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | TEST-013 (task `bridge_only_reset` of `verification/env/tb_axi2tlul.sv`, assertion REL-22; `+TEST=stale_alias` for the reported case) |
| Seed | 1 |
| Log | `bug_fix/BUG-002/stale_alias.txt:3` |
| Reproduction | Run the compiled testbench with `+SEED=1 +TEST=stale_alias`: two reads are outstanding at the device, only the bridge is reset, a new read is sent, then the device answers the old reads. |
| Symptom | After reset all slots are free and the lowest one is taken first, so the first new read uses tag 0 again. The late response of the old read with tag 0 finds a pending slot, is accepted as the answer, and its data goes to R with OKAY. The true response arrives later and is an orphan, or matches a third request. A write can get its B response too early in the same way. |
| Expected | Section 7.3 item 4 and REQ-RESET-003 say that such a response is handled as an orphan. |
| Root-cause analysis | The lowest free slot is allocated at `rtl/m_vlsit_axi2tlul_rd_rob.sv:178` and the decoder checks only the pending flag at `rtl/m_vlsit_axi2tlul_rd_rob.sv:199`; the wrong claim is at `spec/AXI2TLUL_Bridge_Design_Specification.md:399` |
| Evidence | `rtl/m_vlsit_axi2tlul_rd_rob.sv:178-183`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:139-144`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:95-103`. Simulated on 2026-12-26: the new read gets the data of the old read with all 4 bytes wrong (`bug_fix/BUG-002/stale_alias.txt`). With the drain of DEC-026 the old responses are orphans and the new read is right: REL-22 passes in 11 of 11 configurations, seed 1. |
| Classification | Specification defect |
| Confidence | FACT: simulated for a read; the early write response follows from the same code and was not simulated |
| Severity | Medium. Silent wrong read data or an early write response. It cannot happen if the device is reset with the bridge, as section 7.3 item 3 and DEP-006 require. |
| Proposed action | Update document: State in REQ-RESET-003 and section 7.3 that the orphan rule holds only until the tag is reused and that a common reset is mandatory. If a bridge-only reset is needed, add a drain condition outside the IP before new traffic. Confirm with: Directed test: reset only the bridge with one read outstanding, issue a new read, then deliver the old response. |
| Conclusion | After a reset of the bridge alone, an old response can be returned as the data of a new read. Proposed: Update document. VI: Nếu chỉ reset bridge mà không reset thiết bị, tag 0 được dùng lại ngay. Response cũ mang tag 0 sẽ được trả cho lệnh đọc mới với OKAY và dữ liệu sai. An toàn khi reset chung như §7.3(3) và DEP-006 yêu cầu. Đề xuất: sửa câu chữ spec thành điều kiện bắt buộc và thêm test. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-26 |
| Resolution | The specification (REQ-RESET-003, section 7.3, DEP-006, ASM-004, TEST-013, new DEC-026), the README and the verification guide now state the limit: the common reset is mandatory, and a reset of the bridge alone needs a drain of the old responses before new traffic. The RTL is not changed. New revision: `spec/AXI2TLUL_Bridge_Design_Specification.md` with DEC-026 of 2026-12-26, on branch `fix/bug-001`. |
| Status | Closed |

### BUG-003 One write burst can raise the AXI error pulse several times, and adjacent events merge

| Field | Value |
|---|---|
| ID | BUG-003 |
| Title | One write burst can raise the AXI error pulse several times, and adjacent events merge |
| Source ID | vlsit_impl_2026-12-26.md#PB-03, vlsit_spec_2026-12-26.md#PB-04 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | TEST-017 (task `wlast_events` of `verification/env/tb_axi2tlul.sv`, assertions REL-23 and REL-07) |
| Seed | 1 |
| Log | `bug_fix/BUG-003/before_base_seed1.txt:3` (first failure); run IDs in `bug_fix/BUG-003/runs.json` |
| Reproduction | `python verification/tests/vlsit_run_sim.py regress --seeds 1` with the new testbench on the RTL of commit `50c0f53`: four-beat write bursts with a wrong WLAST on one or more beats, legal and illegal. |
| Symptom | The event is set on every popped W beat whose WLAST differs from the expected value. An early WLAST gives one event at that beat and one at the real last beat where WLAST is then 0. An illegal burst adds one at the AW beat. Events in consecutive cycles give one output level that lasts several cycles, so a counter sees one or many events depending on how it samples. |
| Expected | Section 5.3 and REQ-ERR-003: one pulse per illegal burst. REQ-ERR-006 does not state a number. |
| Root-cause analysis | The compare at `rtl/m_vlsit_axi2tlul_wr_req.sv:311` runs in every state and has no memory of an earlier mismatch |
| Evidence | `rtl/m_vlsit_axi2tlul_wr_req.sv:302` and `rtl/m_vlsit_axi2tlul_wr_req.sv:279` (lines of commit `50c0f53`). TEST-017, seed 1, in `bug_fix/BUG-003/runs.json`: FAIL on the old RTL with 2, 3 and 5 event cycles for one burst (B1-base, B1-min, B1-wide), PASS on the fixed RTL (A1-base, A1-min, A1-wide). 19 of 19 waveform scenarios match (A2-scen); the injected bugs `wlast_event_repeated` and `illegal_event_lost` are caught (A3-mut, A4-mut); Verilator lint has no warning in four configurations. |
| Classification | RTL defect |
| Confidence | FACT: reproduced in simulation |
| Severity | Low. Error counters are wrong for a faulty master. Data and responses are not affected. |
| Proposed action | Fix RTL: Report the first WLAST mismatch of a burst only, and none in state DISC because the illegal AW was already reported. State the number in REQ-ERR-006. Confirm with: Directed test: 4-beat write with WLAST on beat 2, and an illegal 4-beat write without WLAST; count events and cycles. |
| Conclusion | One write burst can raise the AXI error pulse several times, and adjacent events merge. Proposed: Fix RTL. VI: WLAST sai có thể tạo 2 xung cho một burst, burst không hợp lệ kèm WLAST sai tạo thêm xung, và các sự kiện liền nhau dính lại. Chỉ ảnh hưởng bộ đếm lỗi, không ảnh hưởng dữ liệu. Đề xuất: mỗi burst chỉ báo một lần và ghi rõ trong REQ-ERR-006. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-26 |
| Resolution | The write engine reports a faulty burst once: at the illegal AW beat, or at the first wrong WLAST of a legal burst. New flop `reg_wlast_err` in `rtl/m_vlsit_axi2tlul_wr_req.sv`. Specification: REQ-ERR-006, sections 5.3, 6.3, 6.4, ERR-006, TEST-017, new DEC-027. Events of two different bursts can still be in consecutive cycles; DEC-027 tells the integrator to count cycles. The same change removes one of the two COM-13 findings of BUG-005. Run IDs: B1-base to B1-wide fail before, A1-base to A1-wide pass after. Commit `7e2786a`. Full regression on this RTL with the testbench of BUG-008: 33/33 regression runs PASS (11 configurations, seeds 1 to 3); 19/19 waveform scenarios MATCH; 29/29 injected bugs caught. |
| Status | Closed |

### BUG-004 The deepest path has 84 logic levels and links the read input to the write engine

| Field | Value |
|---|---|
| ID | BUG-004 |
| Title | The deepest path has 84 logic levels and links the read input to the write engine |
| Source ID | vlsit_impl_2026-12-26.md#F-01 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | tb_axi2tlul, latency check (REQ-PERF-001, 002) and `slot_rate` |
| Seed | 1 |
| Log | not run |
| Reproduction | Inspect `rtl/m_vlsit_axi2tlul_skid.sv:57`, `rtl/m_vlsit_axi2tlul_rd_req.sv:219-228`, `rtl/m_vlsit_axi2tlul_arb.sv:182-183`, `rtl/m_vlsit_axi2tlul_wr_req.sv:290-293` |
| Symptom | FACT: Yosys measures 84 generic gate levels for the default configuration (generic gates, no library, so no frequency follows from it). INFERENCE: section 1.4 names a 500 MHz fabric; a path of this depth is unlikely to fit 45 % of a 2 ns period, and it starts at an input port when the slice is empty. Larger slot tables make it longer. |
| Expected | After the change: The read legality result then no longer passes through the arbiter into the write allocation in the same cycle. |
| Root-cause analysis | The slice is cut-through at `rtl/m_vlsit_axi2tlul_skid.sv:57` and the write grant depends on the read request at `rtl/m_vlsit_axi2tlul_arb.sv:183` |
| Evidence | `rtl/m_vlsit_axi2tlul_skid.sv:57`, `rtl/m_vlsit_axi2tlul_rd_req.sv:219-228`, `rtl/m_vlsit_axi2tlul_arb.sv:182-183`, `rtl/m_vlsit_axi2tlul_wr_req.sv:290-293`; timing estimate at 800 MHz, 2026-12-28: `synth/timing_report.md`; draft plan: `bug_fix/BUG-004/fix_plan.md`; after the change, 2026-12-29: `synth/timing_report.md`, `bug_fix/BUG-004/runs.json` |
| Classification | Specification ambiguity |
| Confidence | FACT (see the assessment) |
| Severity | Medium. The deepest path has 84 logic levels and links the read input to the write engine. |
| Proposed action | Need more info: First set the clock target (TBD-001). Then precompute the legality and the slot need in a registered stage after the slice, or let the arbiter use a registered read request. Either change adds one cycle of request latency, so REQ-PERF-001 must change with it. |
| Conclusion | The deepest path has 84 logic levels and links the read input to the write engine. Proposed: Need more info. VI: Đường sâu nhất dài 84 mức cổng, đi từ AR qua kiểm tra burst đọc, arbiter rồi sang engine ghi. Chưa có mục tiêu tần số nên chưa kết luận được đạt hay không, nhưng khó đạt mức 500 MHz nêu ở §1.4. Sửa sẽ tốn thêm 1 chu kỳ trễ nên cần quyết định ở spec. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | Option C of `bug_fix/BUG-004/fix_plan.md`, chosen in chat on 2026-12-29. The input slices have no cut-through, and one request slice per direction (`u_rd_rq_skid`, `u_wr_rq_skid`) lies between the request engine and the arbiter; its entries already own a slot. Specification: DEC-028, REQ-PERF-001 (3 cycles instead of 1), PERF-004 (4 slots instead of 3), sections 5, 10, 13 and 17, block diagram and 19 waveforms. Run IDs: bug004_before_base_s1 fails before; bug004_after_base_s1, _min_s1, _id2_s1 and _rdlim_s1 pass after. Full regression on the working tree: 33/33 PASS; 19/19 waveforms MATCH; 33/33 injected bugs caught; lint without new warnings. Timing estimate with the generated library: 800 MHz met for `min`, `base` and `wide`, not met for `slots128`, which the engineer left out of the target. Formal rerun on this RTL: no property failed; order per ID is only bounded now, see `verification/docs/axi2tlul_formal_report.md`. Commit e54a258 on branch `fix/bug-001`, 2026-12-29. |
| Status | Closed |

### BUG-005 The current rule check reports two COM-13 errors and one R-100 warning

| Field | Value |
|---|---|
| ID | BUG-005 |
| Title | The current rule check reports two COM-13 errors and one R-100 warning |
| Source ID | vlsit_impl_2026-12-26.md#F-02 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `rtl/m_vlsit_axi2tlul_wr_req.sv:311`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:179`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:112` |
| Symptom | FACT: `vlsit_rtl_check.py check rtl` fails. w_evt and w_pick_src are assigned from a second top-level statement in the same process. The function is correct. reg_ready is only ever set, which REQ-IF-006 requires, so the warning is expected. REQ-RTL-003 and the README claim a clean check; the rule is newer than that run. |
| Expected | After the change: Each signal then has one selection statement, which is what the rule asks, with the same logic. |
| Root-cause analysis | Second selection statements at `rtl/m_vlsit_axi2tlul_wr_req.sv:311` and `rtl/m_vlsit_axi2tlul_wr_rob.sv:179` |
| Evidence | `rtl/m_vlsit_axi2tlul_wr_req.sv:311`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:179`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:112`; fix record `bug_fix/BUG-005` |
| Classification | RTL defect |
| Confidence | FACT (see the assessment) |
| Severity | Low. The current rule check reports two COM-13 errors and one R-100 warning. |
| Proposed action | Fix RTL: Compute the WLAST mismatch in its own net and OR it at the output; give the round-robin mask its own net and select with one expression. Record the reason for the R-100 warning. |
| Conclusion | The current rule check reports two COM-13 errors and one R-100 warning. Proposed: Fix RTL. VI: Bộ kiểm luật hiện tại báo 2 lỗi COM-13 và 1 cảnh báo R-100. Chức năng không sai; cần tách tín hiệu để qua luật. Cảnh báo reg_ready là đúng theo REQ-IF-006, chỉ cần ghi lý do. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | The context choice in `rtl/m_vlsit_axi2tlul_wr_rob.sv` is one expression with its own net `w_cand_hi`. The same finding in `wr_req.sv` had gone with BUG-003. Rule check: 1 error before (`bug005_before_rule_check`), 0 errors after (`bug005_after_rule_check`). Yosys proved the old and the new module equivalent in four sizes. The R-100 warning stays, with its reason in `lint/rtl_rule_check_report.md`: REQ-IF-006 asks for a ready output that is never cleared. Not committed yet (branch `fix/open-bugs`). |
| Status | Fixed - awaiting regression |

### BUG-006 The delivered lint file list does not elaborate

| Field | Value |
|---|---|
| ID | BUG-006 |
| Title | The delivered lint file list does not elaborate |
| Source ID | vlsit_impl_2026-12-26.md#F-03 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | Verilator lint with the delivered list |
| Seed | not applicable |
| Log | `bug_fix/BUG-006/lint_before.txt:1` |
| Reproduction | In `lint/`: `verilator --lint-only -Wall --top-module m_vlsit_axi2tlul_top -f filelist_lint.f` stops with MODMISSING. |
| Symptom | FACT: Verilator stops with MODMISSING for m_vlsit_axi2tlul_store_array, which `rtl/m_vlsit_axi2tlul_store.sv:47` instantiates. The lint result that the documents claim cannot be repeated with this list. With the module added, seven configurations have 0 warnings. |
| Expected | After the change: The list then holds every module of the hierarchy, and a single source list cannot drift again. |
| Root-cause analysis | The storage was split into two modules and `lint/filelist_lint.f:10` lists only the outer one |
| Evidence | `lint/filelist_lint.f:4-13`; before: `bug_fix/BUG-006/lint_before.txt` (exit 1); after: `bug_fix/BUG-006/lint_after.txt` (exit 0, no warning, default configuration) |
| Classification | Tool or flow issue |
| Confidence | FACT (see the assessment) |
| Severity | Medium. The delivered lint file list does not elaborate. |
| Proposed action | Fix setup: Add ../rtl/m_vlsit_axi2tlul_store_array.sv to the list, or include rtl/filelist.f from it. |
| Conclusion | The delivered lint file list does not elaborate. Proposed: Fix setup. VI: Filelist lint đi kèm thiếu m_vlsit_axi2tlul_store_array.sv nên lint dừng ngay. Thêm file này thì 7 cấu hình đều sạch. |
| Engineer Confirmation | Fix setup |
| Engineer | Nguyen Quan |
| Date | 2026-12-26 |
| Resolution | `rtl/m_vlsit_axi2tlul_store_array.sv` added to `lint/filelist_lint.f`. `vlsit_run_sim.py regress` now compares the list with `rtl/filelist.f` first and fails when a module is missing, so the two lists cannot drift apart unnoticed. The RTL is not changed. Committed on branch `fix/bug-001` on 2026-12-26. |
| Status | Closed |

### BUG-007 Illegal parameter values are not rejected

| Field | Value |
|---|---|
| ID | BUG-007 |
| Title | Illegal parameter values are not rejected |
| Source ID | vlsit_impl_2026-12-26.md#F-04 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `rtl/m_vlsit_axi2tlul_top.sv:54-80`, `spec/AXI2TLUL_Bridge_Design_Specification.md` section 8 |
| Symptom | FACT: PARA_NUM_RD = 12 elaborates and lints with no message although the table must be a power of two. A source ID that is too narrow gives width warnings only, and the tag would lose its direction bit. The specification admits that there is no check. |
| Expected | After the change: A wrong setting then stops the build instead of producing a bridge that fails in use. |
| Root-cause analysis | No generate check follows the parameter list at `rtl/m_vlsit_axi2tlul_top.sv:54` |
| Evidence | `rtl/m_vlsit_axi2tlul_top.sv:54-80`, `spec/AXI2TLUL_Bridge_Design_Specification.md` section 8; fix record `bug_fix/BUG-007` |
| Classification | RTL defect |
| Confidence | FACT (see the assessment) |
| Severity | Low. Illegal parameter values are not rejected. |
| Proposed action | Fix RTL: Add elaboration checks ($error in a generate if) for the slot counts, the source ID width, the user width and the data width, in a form the house rules allow. |
| Conclusion | Illegal parameter values are not rejected. Proposed: Fix RTL. VI: Tham số sai (ví dụ 12 slot) không bị báo. Đề xuất thêm kiểm tra khi elaborate. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | New module `rtl/m_vlsit_axi2tlul_param_chk.sv` with 14 checks. An illegal value stops the build and the message names the parameter. `$error` was proposed, but rule P14 forbids it, so the check uses an undefined module. `vlsit_run_sim.py params`: before the fix 24 of 29 illegal sets built silently (`bug007_before_params`), after it 29 of 29 stop and 3 of 3 legal edge sets build (`bug007_after_params`). Not committed yet (branch `fix/open-bugs`). |
| Status | Fixed - awaiting regression |

### BUG-008 Some planned stimulus is constant and two reset checks cannot fail

| Field | Value |
|---|---|
| ID | BUG-008 |
| Title | Some planned stimulus is constant and two reset checks cannot fail |
| Source ID | vlsit_impl_2026-12-26.md#F-05 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | `tb_axi2tlul`, assertions REL-14 and REL-24 to REL-26 |
| Seed | 1, 2, 3 |
| Log | `bug_fix/BUG-008/mutants_old_testbench.txt:2` (first injected bug that the old testbench missed) |
| Reproduction | Run the injected bugs `arlock_decoded`, `awcache_decoded`, `d_param_decoded`, `read_addr_high_lost`, `write_len_bit7_lost` and `ready_high_in_reset` with the testbench of commit `7e2786a`: none is caught. |
| Symptom | FACT: AxLOCK, AxCACHE, d_param, d_size, d_sink and d_user are tied to 0, so TEST-012 and part of TEST-016 are not performed. The longest burst is 40 beats, not 256. Addresses have 20 active bits. The check at line 893 accepts arready 0 or 1 and the one at line 902 accepts any pulse count. PB-01 to PB-03 pass the regression because no test looks for them. |
| Expected | After the change: Each requirement then has a stimulus that can fail, which is the purpose of the plan. |
| Root-cause analysis | Constants at `verification/env/tb_axi2tlul.sv:70` and conditions that are always true at `verification/env/tb_axi2tlul.sv:902` |
| Evidence | `verification/env/tb_axi2tlul.sv:70-81`, `verification/env/tb_axi2tlul.sv:1022`, `verification/env/tb_axi2tlul.sv:1031` (lines of commit `7e2786a`). Old testbench: 6 of 7 new injected bugs not caught (`bug_fix/BUG-008/mutants_old_testbench.txt`). New testbench: 33/33 regression runs PASS (11 configurations, seeds 1 to 3); 19/19 waveform scenarios MATCH; 29/29 injected bugs caught (`bug_fix/BUG-008/result.txt`). |
| Classification | Testbench defect |
| Confidence | FACT (see the assessment) |
| Severity | Medium. Some planned stimulus is constant and two reset checks cannot fail. |
| Proposed action | Fix setup: Randomise the tied fields, run 256-beat bursts and full-width addresses, correct the two checks, and add the directed tests of PB-01 to PB-03. |
| Conclusion | Some planned stimulus is constant and two reset checks cannot fail. Proposed: Fix setup. VI: AxLOCK, AxCACHE và các trường D bị nối 0; burst dài nhất 40 beat; địa chỉ chỉ 20 bit; hai check reset luôn đúng. Vì vậy một số test trong kế hoạch chưa thực sự chạy. |
| Engineer Confirmation | Fix setup |
| Engineer | Nguyen Quan |
| Date | 2026-12-26 |
| Resolution | Testbench: random AxLOCK, AxCACHE, AxQOS, AxREGION, all AxPROT values, d_param, d_size, d_sink and d_user; random address bits above 19; legal bursts of 256 beats that end at a 4 KB boundary, one of them at the top of the address space. The two reset checks now require ready outputs 0 in cycle 1 and 1 from cycle 2, and exactly one orphan pulse per response that the device still owes. New: every output is 0 in reset (REL-24) and a check that the planned stimulus was reached (REL-26). Seven injected bugs added. The directed tests of PB-01 to PB-03 came with BUG-001 to BUG-003. The RTL is not changed and no new RTL bug was found. Committed on branch `fix/bug-001` on 2026-12-26. |
| Status | Closed |

### BUG-009 No formal, coverage, synthesis or timing result exists

| Field | Value |
|---|---|
| ID | BUG-009 |
| Title | No formal, coverage, synthesis or timing result exists |
| Source ID | vlsit_impl_2026-12-26.md#F-06 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `spec/AXI2TLUL_Bridge_Design_Specification.md:137`, `spec/AXI2TLUL_Bridge_Design_Specification.md:147`, repository file list |
| Symptom | FACT: the specification requires formal proof for REQ-FUNC-007, 016, 018, 020 and REQ-PERF-004, and none is in the repository. There is no coverage report, no mapped netlist and no timing report. This review measured only generic logic depth. |
| Expected | After the change: Order and deadlock properties depend on interleavings that random simulation covers only in part. |
| Root-cause analysis | The planned methods were not run |
| Evidence | `spec/AXI2TLUL_Bridge_Design_Specification.md:137`, `spec/AXI2TLUL_Bridge_Design_Specification.md:147`, repository file list; formal part, 2026-12-28: `verification/docs/axi2tlul_formal_report.md`, `verification/docs/axi2tlul_formal_results.csv`, `coverage/coverage_report.md`; coverage, synthesis and timing, 2026-12-28: `coverage/coverage_report.md`, `synth/timing_report.md` |
| Classification | Tool or flow issue |
| Confidence | FACT (see the assessment) |
| Severity | Medium. No formal, coverage, synthesis or timing result exists. |
| Proposed action | Fix setup: Prove tag uniqueness, order per ID, slot count and absence of deadlock on the smallest configuration; collect code and functional coverage; run synthesis and timing when the target is known. |
| Conclusion | No formal, coverage, synthesis or timing result exists. Proposed: Fix setup. VI: Spec yêu cầu formal cho 5 yêu cầu nhưng chưa chạy; cũng chưa có coverage, tổng hợp theo thư viện hay STA. Update 2026-12-28: the formal part was run on two small configurations and no property failed. Tag uniqueness, slot count and order per ID (bursts of 1 to 4 beats) are proven. Absence of deadlock is only bounded: 40 cycles on CFG-MIN; 35 cycles on CFG-ID2, which is the required depth. Coverage of 33 passing runs: line 96.6 %, branch 96.0 %, expression 92.2 %, state machines 100 %, functional 40 of 40 points in at least one configuration; toggle in `slots128` only 61.4 %. Synthesis and timing were estimated with a generated library at 800 MHz: not met, see BUG-004. Still missing: a run with the real cell library (BUG-013). VI: Phần formal đã chạy, không có property nào sai. Đã chứng minh tag duy nhất, số slot và thứ tự theo ID (burst 1 đến 4 beat). Không deadlock mới chỉ kiểm tra trong số chu kỳ giới hạn. Đã đo coverage và ước lượng timing bằng thư viện tự tạo: chưa đạt 800 MHz (xem BUG-004). Còn thiếu lần chạy với thư viện cell thật. Update 2026-12-29: the engineer accepted Yosys with the generated library as timing evidence, so no run with another library is needed. The formal proofs were made on the RTL before BUG-004 and do not carry over; on the new RTL no property failed; unique tags and slot count are proven on CFG-MIN, order per ID (12 to 18 cycles) and absence of deadlock (34 to 38 cycles) are only bounded. VI: Kỹ sư chấp nhận Yosys với thư viện tự tạo làm bằng chứng timing, không cần chạy thư viện khác. Các chứng minh formal thuộc RTL trước BUG-004 nên không còn áp dụng; trạng thái trên RTL mới nằm trong báo cáo formal. |
| Engineer Confirmation | Fix setup |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | All eight formal properties are proven for all time on the current RTL, on CFG-MIN and CFG-ID2: unique tags, slot count, order per ID and absence of deadlock (`verification/docs/axi2tlul_formal_report.md`, section 1). Limits: two small configurations, bursts of 1 to 4 beats for order and deadlock, partner stalls of at most 2 cycles. The helper properties are version 2 (amendment A-3). Coverage is measured (`coverage/coverage_report.md`). Synthesis and timing are estimated with the generated library, which the engineer accepted as sufficient (`synth/timing_report.md`). Not committed yet (branch `fix/open-bugs`). |
| Status | Fixed - awaiting regression |

### BUG-010 The guide and the Makefile are out of date

| Field | Value |
|---|---|
| ID | BUG-010 |
| Title | The guide and the Makefile are out of date |
| Source ID | vlsit_impl_2026-12-26.md#F-07 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | RTL review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `Makefile:3-4`, `Makefile:32`, `verification/docs/verification_guide.md:13` |
| Symptom | FACT: the runner has 11 configurations but the text says 8. The Makefile defaults point to a folder of another user, so make fails without overrides. The guide cites a log folder that is not in the repository. |
| Expected | After the change: A new user can then repeat the runs from the documents. |
| Root-cause analysis | Fixed paths at `Makefile:3` and an old count at `Makefile:32` |
| Evidence | `Makefile:3-4`, `Makefile:32`, `verification/docs/verification_guide.md:13` |
| Classification | Tool or flow issue |
| Confidence | FACT (see the assessment) |
| Severity | Low. The guide and the Makefile are out of date. |
| Proposed action | Update document: Correct the numbers, take python and the skill path from the environment, and state that logs are not stored. |
| Conclusion | The guide and the Makefile are out of date. Proposed: Update document. VI: Hướng dẫn ghi 8 cấu hình trong khi thực tế là 11; Makefile trỏ tới thư mục của người dùng khác; thư mục log được dẫn không có trong repo. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `Makefile` and `verification/docs/verification_guide.md`, text of 2026-12-29: 11 configurations; python and the skill path come from variables with portable defaults; targets `params`, `scenarios` and `mutants`; the guide says that log folders are not stored. Checked with `make help` and `make -n`; the real targets were run through the runner, not through `make`. |
| Status | Closed |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.
