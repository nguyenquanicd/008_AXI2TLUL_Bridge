# Implementation review of AXI2TLUL_Bridge - 2026-12-26

## 1. Summary

| Item | Value |
|---|---|
| Design | `m_vlsit_axi2tlul_top`, repository commit `592af61` |
| Specification | `spec/AXI2TLUL_Bridge_Design_Specification.md` |
| Reviewer | Claude Opus 5.6 (AI) |
| Date | 2026-12-26 |
| Verdict | Conditional, 3.27 of 5 |
| Review items | 14 |
| Items with issues | 8 |
| Potential bugs | 3 |
| Findings | 7 |
| Critical | 0 |
| High | 0 |
| Medium | 4 |
| Low | 3 |
| Waivable | 0 |
| Fixable | 7 |
| Engineer confirmed | 5 |
| Pending confirmation | 5 |

The severity rows count the findings `F-NN` only; each potential bug has its own severity in section 3.

**EN.** The RTL follows the specification in nearly all points. No ordering, handshake, address or deadlock defect was found by reading, and all repeated tests pass. The verdict is **Conditional** (score 3.27 of 5). The most important defect comes from the specification: a write with AWPROT[2] = 1 is rejected by OpenTitan devices (PB-01). The rest is mainly timing depth without a target, a lint list that does not run, and missing evidence.

**VI.** RTL làm đúng đặc tả ở hầu hết các điểm. Đọc mã không thấy lỗi về thứ tự, handshake, địa chỉ hay deadlock, và mọi test chạy lại đều pass. Kết luận: **Conditional** (điểm 3.27/5). Lỗi quan trọng nhất xuất phát từ đặc tả: lệnh ghi có AWPROT[2] = 1 bị thiết bị OpenTitan từ chối (PB-01). Phần còn lại chủ yếu là đường logic sâu mà chưa có mục tiêu tần số, filelist lint không chạy được và thiếu bằng chứng.

### Scorecard

| Area | Weight | Score | Reason |
|---|---:|---:|---|
| application_fit | 1 | 4 | Serves the stated use; locks are not supported |
| features | 1 | 4 | All features present |
| functions | 1.5 | 4 | 33 regression runs pass; PB-01 and PB-03 remain |
| interfaces | 1.5 | 3 | 65 of 65 ports match; Put with instr_type True is rejected by OpenTitan devices |
| clock_reset_cdc | 1.5 | 4 | One clock and one reset; common reset with the device is mandatory |
| parameters | 1 | 3 | All defaults match; illegal values are not rejected |
| data_representation | 0.5 | 5 | Address, lanes and tags match the equations |
| asic_feasibility | 1.5 | 3 | No latch; 84 generic logic levels |
| sdc_timing | 1.5 | 2 | SDC exists without a period; no timing run |
| area_power | 1 | 2 | Only a structural proxy: 1889 flip-flops |
| performance | 1.5 | 3 | One beat per cycle shown for 8-beat bursts; long reads lose cycles |
| software_ease | 1 | 4 | No register and no driver |
| dft | 1 | 4 | Every flip-flop is scan accessible; no scan run |
| security_ras | 1 | 3 | Failed data is masked; no timeout and no integrity check |
| verification_quality | 1.5 | 3 | 20 of 20 faults found; stimulus gaps, no formal, no coverage |
| documentation | 0.5 | 3 | Good comments; lint list and guide are out of date |
| integration_effort | 1 | 3 | Simple ports; reset and integrity duties are on the SoC |
| market_position | 1 | 3 | Functional comparison only, from public open sources |

### Consistency matrix

**EN.** 53 requirements: 45 match, 3 mismatch, 5 not verified. The same rows are in [matrix.csv](matrix.csv).

**VI.** 53 yêu cầu: 45 khớp, 3 lệch, 5 chưa được kiểm chứng.

| Requirement | Module | RTL location | Test or property | Status | Comment |
|---|---|---|---|---|---|
| REQ-FUNC-001 | m_vlsit_axi2tlul_rd_req;m_vlsit_axi2tlul_rd_rob | rtl/m_vlsit_axi2tlul_rd_req.sv:254-288;rtl/m_vlsit_axi2tlul_rd_rob.sv:265-296 | TEST-001;TEST-019 | match | longest burst run is 40 beats (F-05) |
| REQ-FUNC-002 | m_vlsit_axi2tlul_wr_req;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_wr_req.sv:276-313;rtl/m_vlsit_axi2tlul_wr_rob.sv:215-224 | TEST-004;TEST-019 | match | longest burst run is 40 beats (F-05) |
| REQ-FUNC-003 | m_vlsit_axi2tlul_rd_req;m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_rd_req.sv:151-170;rtl/m_vlsit_axi2tlul_wr_req.sv:157-176 | TEST-002;TEST-003 | match |  |
| REQ-FUNC-004 | m_vlsit_axi2tlul_rd_req;m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_rd_req.sv:293-295;rtl/m_vlsit_axi2tlul_wr_req.sv:320-322 | TEST-001;TEST-003 | match |  |
| REQ-FUNC-005 | m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_wr_req.sv:269-270;rtl/m_vlsit_axi2tlul_wr_req.sv:319 | TEST-006 | match |  |
| REQ-FUNC-006 | m_vlsit_axi2tlul_arb;m_vlsit_axi2tlul_rd_rob | rtl/m_vlsit_axi2tlul_arb.sv:137;rtl/m_vlsit_axi2tlul_arb.sv:219;rtl/m_vlsit_axi2tlul_rd_rob.sv:279 | TEST-001;TEST-004 | match |  |
| REQ-FUNC-007 | m_vlsit_axi2tlul_arb;m_vlsit_axi2tlul_rsp_dec | rtl/m_vlsit_axi2tlul_arb.sv:150-151;rtl/m_vlsit_axi2tlul_rsp_dec.sv:83-88 | TEST-008;TEST-014 | match | formal proof not run (F-06) |
| REQ-FUNC-008 | m_vlsit_axi2tlul_arb | rtl/m_vlsit_axi2tlul_arb.sv:155-162 | TEST-012 | match | the requirement itself is unsafe for Put (PB-01) |
| REQ-FUNC-009 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:348-395;rtl/m_vlsit_axi2tlul_wr_rob.sv:261-312 | TEST-008;TEST-019 | match |  |
| REQ-FUNC-010 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_store | rtl/m_vlsit_axi2tlul_rd_rob.sv:331-337;rtl/m_vlsit_axi2tlul_rd_rob.sv:401-405 | TEST-008;TEST-018 | match |  |
| REQ-FUNC-011 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:280;rtl/m_vlsit_axi2tlul_wr_rob.sv:222 | none (AxLOCK tied to 0) | not verified | correct by reading; F-05 |
| REQ-FUNC-012 | m_vlsit_axi2tlul_top | rtl/m_vlsit_axi2tlul_top.sv:247-289 | none (inputs tied to 0) | not verified | correct by reading; F-05 |
| REQ-FUNC-013 | m_vlsit_axi2tlul_arb | rtl/m_vlsit_axi2tlul_arb.sv:171-184;rtl/m_vlsit_axi2tlul_arb.sv:256-257 | TEST-011 | match |  |
| REQ-FUNC-014 | m_vlsit_axi2tlul_arb | rtl/m_vlsit_axi2tlul_arb.sv:176-181 | TEST-011 | match |  |
| REQ-FUNC-021 | m_vlsit_axi2tlul_arb | rtl/m_vlsit_axi2tlul_arb.sv:174;rtl/m_vlsit_axi2tlul_arb.sv:190-198 | TEST-011 | match |  |
| REQ-FUNC-015 | m_vlsit_axi2tlul_skid;m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_skid.sv:54-58;rtl/m_vlsit_axi2tlul_wr_req.sv:290-293 | TEST-005 | match |  |
| REQ-FUNC-016 | m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_wr_rob.sv:165-168;rtl/m_vlsit_axi2tlul_wr_rob.sv:200 | TEST-004;TEST-008 | mismatch | RTL orders per ID, text orders all IDs; the text is wrong (spec review PB-03); formal not run (F-06) |
| REQ-FUNC-017 | m_vlsit_axi2tlul_rsp_dec;m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rsp_dec.sv:78;rtl/m_vlsit_axi2tlul_rd_rob.sv:245-251 | TEST-007 | match |  |
| REQ-FUNC-018 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:184-192;rtl/m_vlsit_axi2tlul_wr_rob.sv:145-153 | TEST-022 | match | formal proof not run (F-06) |
| REQ-FUNC-019 | m_vlsit_axi2tlul_rd_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:214-237;rtl/m_vlsit_axi2tlul_rd_rob.sv:300-310 | TEST-022 | match |  |
| REQ-FUNC-020 | m_vlsit_axi2tlul_rd_req;m_vlsit_axi2tlul_rd_rob | rtl/m_vlsit_axi2tlul_rd_req.sv:195-201;rtl/m_vlsit_axi2tlul_rd_rob.sv:191 | TEST-022 | match | formal proof not run (F-06) |
| REQ-IF-001 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:266;rtl/m_vlsit_axi2tlul_wr_rob.sv:216 | TEST-007 | match |  |
| REQ-IF-002 | m_vlsit_axi2tlul_top | rtl/m_vlsit_axi2tlul_skid.sv:54;rtl/m_vlsit_axi2tlul_arb.sv:135-143;rtl/m_vlsit_axi2tlul_rd_rob.sv:406-410;rtl/m_vlsit_axi2tlul_wr_rob.sv:318-320 | TEST-020;reading | match |  |
| REQ-IF-003 | m_vlsit_axi2tlul_skid | rtl/m_vlsit_axi2tlul_skid.sv:54-106 | TEST-015 | match |  |
| REQ-IF-004 | m_vlsit_axi2tlul_arb | rtl/m_vlsit_axi2tlul_arb.sv:203-231 | TEST-007 | match |  |
| REQ-IF-005 | m_vlsit_axi2tlul_arb;m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_arb.sv:172;rtl/m_vlsit_axi2tlul_rd_rob.sv:245;rtl/m_vlsit_axi2tlul_wr_rob.sv:162 | TEST-015 | match |  |
| REQ-IF-006 | m_vlsit_axi2tlul_rsp_dec | rtl/m_vlsit_axi2tlul_rsp_dec.sv:112-117 | TEST-013 | match |  |
| REQ-IF-007 | m_vlsit_axi2tlul_rsp_dec | rtl/m_vlsit_axi2tlul_rsp_dec.sv:83-103 | none (fields tied to 0) | not verified | correct by reading; F-05 |
| REQ-IF-008 | m_vlsit_axi2tlul_skid | rtl/m_vlsit_axi2tlul_skid.sv:54 | TEST-005 | match |  |
| REQ-RESET-001 | m_vlsit_axi2tlul_top | rtl/m_vlsit_axi2tlul_arb.sv:235-245;rtl/m_vlsit_axi2tlul_rd_rob.sv:414-436;rtl/m_vlsit_axi2tlul_wr_rob.sv:324-337 | TEST-013 | not verified | correct by reading; ready and payload values are not checked (F-05) |
| REQ-RESET-002 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:414-436;rtl/m_vlsit_axi2tlul_wr_rob.sv:324-337 | TEST-013 | match |  |
| REQ-RESET-003 | m_vlsit_axi2tlul_rsp_dec | rtl/m_vlsit_axi2tlul_rsp_dec.sv:107-108 | TEST-013;TEST-016 | match | does not hold once the tag is reused (PB-02) |
| REQ-PARAM-001 | m_vlsit_axi2tlul_top | rtl/m_vlsit_axi2tlul_top.sv:26-90 | TEST-014 | not verified | 11 of the legal combinations run; corners and illegal values open (F-04, F-05) |
| REQ-PARAM-002 | m_vlsit_axi2tlul_arb;m_vlsit_axi2tlul_rsp_dec | rtl/m_vlsit_axi2tlul_arb.sv:150-151;rtl/m_vlsit_axi2tlul_rsp_dec.sv:85 | TEST-014 | match | illegal width is not rejected (F-04) |
| REQ-PARAM-003 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:191;rtl/m_vlsit_axi2tlul_wr_rob.sv:152 | TEST-007;TEST-014 | match |  |
| REQ-ERR-001 | m_vlsit_axi2tlul_rd_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:279-280;rtl/m_vlsit_axi2tlul_rd_rob.sv:285-286 | TEST-009 | match |  |
| REQ-ERR-002 | m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_wr_rob.sv:211;rtl/m_vlsit_axi2tlul_wr_rob.sv:271-272 | TEST-009 | match |  |
| REQ-ERR-003 | m_vlsit_axi2tlul_rd_req;m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_rd_req.sv:265-267;rtl/m_vlsit_axi2tlul_wr_req.sv:286-288;rtl/m_vlsit_axi2tlul_wr_req.sv:311-312 | TEST-010 | mismatch | more than one pulse if WLAST is wrong too (PB-03) |
| REQ-ERR-004 | m_vlsit_axi2tlul_rsp_dec | rtl/m_vlsit_axi2tlul_rsp_dec.sv:91;rtl/m_vlsit_axi2tlul_rsp_dec.sv:109 | TEST-016 | match |  |
| REQ-ERR-005 | m_vlsit_axi2tlul_rsp_dec | rtl/m_vlsit_axi2tlul_rsp_dec.sv:88;rtl/m_vlsit_axi2tlul_rsp_dec.sv:107-108 | TEST-016 | match |  |
| REQ-ERR-006 | m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_wr_req.sv:264;rtl/m_vlsit_axi2tlul_wr_req.sv:311-312 | TEST-017 | match | number of pulses not specified (PB-03) |
| REQ-PERF-001 | m_vlsit_axi2tlul_skid;m_vlsit_axi2tlul_rd_req;m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_skid.sv:56-57;rtl/m_vlsit_axi2tlul_rd_req.sv:239-246 | TEST-015 | match |  |
| REQ-PERF-002 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:244-296;rtl/m_vlsit_axi2tlul_wr_rob.sv:200 | TEST-015 | match |  |
| REQ-PERF-003 | m_vlsit_axi2tlul_arb;m_vlsit_axi2tlul_rd_rob | rtl/m_vlsit_axi2tlul_arb.sv:172;rtl/m_vlsit_axi2tlul_rd_rob.sv:191 | TEST-015 | match | long reads lose cycles between bursts (spec review PB-05) |
| REQ-PERF-004 | m_vlsit_axi2tlul_rd_rob;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_rd_rob.sv:341;rtl/m_vlsit_axi2tlul_wr_rob.sv:253 | TEST-007;TEST-015 | match | formal proof not run (F-06) |
| REQ-PERF-005 | m_vlsit_axi2tlul_rd_req;m_vlsit_axi2tlul_wr_req | rtl/m_vlsit_axi2tlul_rd_req.sv:261-274;rtl/m_vlsit_axi2tlul_wr_req.sv:284-296 | TEST-015 | match |  |
| REQ-RTL-001 | m_vlsit_axi2tlul_top | rtl/m_vlsit_axi2tlul_top.sv:247-480 | reading | match |  |
| REQ-RTL-002 | m_vlsit_axi2tlul_store;m_vlsit_axi2tlul_store_array | rtl/m_vlsit_axi2tlul_store.sv:46-74 | TEST-018 | match |  |
| REQ-RTL-003 | m_vlsit_axi2tlul_wr_req;m_vlsit_axi2tlul_wr_rob | rtl/m_vlsit_axi2tlul_wr_req.sv:311;rtl/m_vlsit_axi2tlul_wr_rob.sv:179 | rule check; Verilator lint | mismatch | two rule errors (F-02) and a broken lint list (F-03) |
| REQ-RTL-004 | m_vlsit_axi2tlul_store | rtl/m_vlsit_axi2tlul_store.sv:60-72 | TEST-018;reading | match |  |
| REQ-INT-001 | m_vlsit_axi2tlul_arb | rtl/m_vlsit_axi2tlul_arb.sv:155-162 | TEST-012 | match |  |
| REQ-VER-001 | verification | verification/env/tb_axi2tlul.sv:366-390;verification/tests/axi2tlul_checks.sv:1 | regression; 20 seeded faults | match | stimulus gaps in F-05 |
| REQ-DFT-001 | m_vlsit_axi2tlul_top | rtl/m_vlsit_axi2tlul_top.sv:22 | TEST-021;Yosys cell list | match | no latch among 1889 flip-flops |

### Checks repeated for this review

**EN.** All runs used a copy outside the repository. The RTL and the specification were not changed.

**VI.** Mọi lần chạy đều trên bản sao ngoài repo. RTL và đặc tả không bị sửa.

| Check | Result |
|---|---|
| Ports and parameters, specification against RTL | 65 of 65 ports and 14 of 14 parameters match |
| Verilator 5.055 `-Wall`, seven configurations | 0 errors, 0 warnings |
| Lint with the delivered `lint/filelist_lint.f` | fails, module missing (F-03) |
| House rule check `vlsit_rtl_check.py` | fails, 2 errors and 1 warning (F-02) |
| Regression, 11 configurations with 3 seeds | 33 of 33 pass |
| Waveform scenarios of the specification | 19 of 19 match |
| Seeded faults | 20 of 20 caught |
| Yosys generic netlist, default configuration | 1889 flip-flops, about 6900 gates, no latch, 84 levels |

## 2. Review items

| Item | Title | Result | Related |
|---|---|---|---|
| RI-01 | Read request engine | pass | none |
| RI-02 | Write request engine and WLAST | issue | PB-03 |
| RI-03 | Burst legality, address and byte lanes | pass | none |
| RI-04 | Arbiter and channel A register | issue | PB-01 |
| RI-05 | Response decoder | issue | PB-02 |
| RI-06 | Read reorder buffer | pass | none |
| RI-07 | Write reorder buffer | pass | none |
| RI-08 | Input slices | pass | none |
| RI-09 | Read data storage | pass | none |
| RI-10 | Status pulses | issue | PB-03 |
| RI-11 | Reset | issue | PB-02 |
| RI-12 | Parameters | issue | F-04 |
| RI-13 | Logic depth and structure | issue | F-01, F-02 |
| RI-14 | Verification environment and evidence | issue | F-03, F-05, F-06, F-07 |

### RI-01 Read request engine

- Scope: REQ-FUNC-001, 004, 006, 018, 020, REQ-PERF-001, 005
- RTL: `rtl/m_vlsit_axi2tlul_rd_req.sv:232-288`, `rtl/m_vlsit_axi2tlul_rd_req.sv:307-395`
- Behaviour: Reset puts the FSM in IDLE; the burst registers have no reset and are read only after they are loaded. In IDLE the AR beat is used directly (cut-through): a legal burst presents its first Get when the table has min(beats, slots) free entries, and AR is popped only when that Get is granted. BURST issues one Get per grant and holds address and count while there is no grant or no slot. An illegal burst is popped at once, pulses once, and ERR allocates N error slots after the same reservation. The ID stays pinned in BURST and ERR.
- Expected: N requests per burst in order, no request without a slot, illegal burst gives N error beats.
- Result: `pass`
- Related: none
- Vietnamese: FSM đọc, cut-through beat đầu, giữ chỗ slot và ghim ID đều đúng spec.

### RI-02 Write request engine and WLAST

- Scope: REQ-FUNC-002, 005, 015, REQ-ERR-003, 006
- RTL: `rtl/m_vlsit_axi2tlul_wr_req.sv:249-313`, `rtl/m_vlsit_axi2tlul_wr_req.sv:334-406`
- Behaviour: IDLE needs AW, W and a free slot before it presents the first Put; AW and W are popped together on the grant. BURST uses one W beat per grant. The burst length comes from AWLEN only, so an early or missing WLAST never changes the number of requests. DISC drops one W beat per cycle and allocates one error slot with the last beat, waiting there if no slot is free. The error event is set on the illegal AW and again on every popped W beat whose WLAST differs from the expected last flag.
- Expected: N Put requests and one B; one error pulse per illegal burst.
- Result: `issue`
- Related: PB-03
- Vietnamese: Số beat đúng theo AWLEN; riêng xung báo lỗi có thể phát nhiều lần cho một burst.

### RI-03 Burst legality, address and byte lanes

- Scope: REQ-FUNC-003, 004, 005, REQ-ERR-003
- RTL: `rtl/m_vlsit_axi2tlul_rd_req.sv:139-228`, `rtl/m_vlsit_axi2tlul_wr_req.sv:145-245`
- Behaviour: The 4 KB check adds the 17-bit byte count to the aligned page offset, so 256 beats of 128 bytes cannot overflow and an end exactly on the page boundary is legal. WRAP accepts lengths 2, 4, 8, 16 with an aligned start; the next address keeps the upper bits and wraps only the bits of the container. FIXED repeats the start address and its lanes. The first beat uses lanes from the start byte, later beats from the aligned address. PutFullData is chosen only if the mask covers the whole aligned region.
- Expected: Equations of AXI A3.4.1 and the lane rules of section 9.
- Result: `pass`
- Related: none
- Vietnamese: Công thức INCR, WRAP, FIXED, kiểm tra 4 KB và mask byte đều đúng.

### RI-04 Arbiter and channel A register

- Scope: REQ-FUNC-007, 008, 013, 014, 021, REQ-IF-004, 005
- RTL: `rtl/m_vlsit_axi2tlul_arb.sv:150-162`, `rtl/m_vlsit_axi2tlul_arb.sv:171-198`, `rtl/m_vlsit_axi2tlul_arb.sv:203-259`
- Behaviour: A grant is possible when the A register is empty or accepted in this cycle, so a stream has no bubble and a stalled request keeps its payload. Mode 0 gives the tie to the direction that was not granted last; modes 1 and 2 give it to the preferred direction until PARA_ARB_LIMIT ties were lost. The tag is slot index plus direction bit, unique because a slot is allocated once. The user field carries mubi4 True whenever AxPROT[2] is 1, for a Put as well as for a Get.
- Expected: Order, tag and stable payload as specified; user bits that OpenTitan devices accept.
- Result: `issue`
- Related: PB-01
- Vietnamese: Phân xử, tag và giữ payload đúng; instr_type trên lệnh ghi gây lỗi ở thiết bị OpenTitan.

### RI-05 Response decoder

- Scope: REQ-ERR-004, 005, REQ-IF-006, 007, REQ-RESET-003
- RTL: `rtl/m_vlsit_axi2tlul_rsp_dec.sv:78-109`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:112-117`
- Behaviour: d_ready is a flip-flop that is 0 in reset and 1 for ever after the first edge. A beat counts only with valid and ready. Any upper tag bit, or an index outside the table of its direction, makes the tag bad; a good tag with a slot that is not pending is an orphan. Both raise the orphan event and complete nothing. A wrong opcode on a pending slot completes it with an error and raises the bad-response event. The decoder has no way to tell a response of an earlier reset epoch.
- Expected: Every beat is accepted, wrong ones are reported and never corrupt a slot.
- Result: `issue`
- Related: PB-02
- Vietnamese: Giải mã tag và opcode đúng; không phân biệt được response cũ sau reset riêng bridge.

### RI-06 Read reorder buffer

- Scope: REQ-FUNC-009, 010, 017 to 020, REQ-PERF-002
- RTL: `rtl/m_vlsit_axi2tlul_rd_rob.sv:172-260`, `rtl/m_vlsit_axi2tlul_rd_rob.sv:265-395`
- Behaviour: A response bypasses to R only if its slot is the oldest of the context the R path may serve, the prefetch stage is empty and R is free; otherwise it is stored. Fetch and bypass exclude each other, so one slot retires per cycle. After the first beat the path is locked to that ID until the last flag, so bursts do not interleave. With RREADY low the data stays in the slots and channel D is still accepted. Simultaneous append and retire of a one-entry queue reloads head and tail with the new slot. Error beats return data 0.
- Expected: Order per ID, no interleaving, no loss, no deadlock.
- Result: `pass`
- Related: none
- Vietnamese: Thứ tự theo ID, không xen kẽ burst, không mất dữ liệu, không thấy deadlock khi đọc mã.

### RI-07 Write reorder buffer

- Scope: REQ-FUNC-009, 016, REQ-ERR-002, REQ-PERF-004
- RTL: `rtl/m_vlsit_axi2tlul_wr_rob.sv:133-212`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:215-312`
- Behaviour: Slots retire in order inside each ID context, one per cycle, with table slots before a bypass. A slot with the last flag also needs a free B register. The error of each retired beat is kept in the context and cleared with the last beat, so one B carries the OR of all beats, also when the last beat bypasses. The free count changes by plus one and minus one in the same cycle without loss. Bursts of different IDs may answer out of order, which AXI permits but the text of REQ-FUNC-016 forbids.
- Expected: One B per burst after all beats of that burst; order per ID.
- Result: `pass`
- Related: none
- Vietnamese: Mã đúng theo thứ tự từng ID; câu chữ REQ-FUNC-016 mới là chỗ sai (xem review đặc tả PB-03).

### RI-08 Input slices

- Scope: REQ-IF-002, 003, 008
- RTL: `rtl/m_vlsit_axi2tlul_skid.sv:54-106`
- Behaviour: The slice has two entries and a registered ready. An empty slice offers the input beat in the same cycle; if it is not taken it is stored in entry 0, a second beat goes to entry 1 and ready falls for the next cycle, so no beat is lost when the engine stalls. Ready depends only on the entry count, so AWREADY and WREADY do not depend on each other. The cut-through also means that the AXI inputs drive the engine logic directly.
- Expected: One beat per cycle, registered ready, no input-to-output path.
- Result: `pass`
- Related: none
- Vietnamese: Slice 2 entry đúng, không mất beat; đường cut-through làm dài đường vào (xem F-01).

### RI-09 Read data storage

- Scope: REQ-FUNC-010, REQ-RTL-002, 004
- RTL: `rtl/m_vlsit_axi2tlul_store.sv:46-74`, `rtl/m_vlsit_axi2tlul_rd_rob.sv:401-405`
- Behaviour: A stored beat is written with its slot index in the response cycle and read later, when the slot is done, so the same word is never read and written in one cycle. Read data is registered and stays unchanged until the next fetch, which holds the prefetched beat under back-pressure. Error slots of illegal bursts skip the read. The macro option inverts the enables for the active-low library wrapper; the macro configuration passes the same regression as the array.
- Expected: Latency of one cycle and the same behaviour for array and macro.
- Result: `pass`
- Related: none
- Vietnamese: Mảng và macro cho cùng hành vi; không có đọc ghi trùng ô nhớ.

### RI-10 Status pulses

- Scope: REQ-ERR-003 to 006
- RTL: `rtl/m_vlsit_axi2tlul_evt.sv:43-56`, `rtl/m_vlsit_axi2tlul_wr_req.sv:288`, `rtl/m_vlsit_axi2tlul_wr_req.sv:311-312`
- Behaviour: Each output is one flip-flop that copies its event of the previous cycle. Events of two consecutive cycles therefore give one level of two cycles, which a rising-edge detector counts once and a level counter counts twice. Read, write, orphan and bad events have separate outputs, so none hides another. For writes the event itself can occur several times in one burst, as described in PB-03.
- Expected: A one-cycle pulse per event, countable by software or an interrupt controller.
- Result: `issue`
- Related: PB-03
- Vietnamese: Bốn xung độc lập; các sự kiện liền nhau dính thành một mức cao dài hơn 1 chu kỳ.

### RI-11 Reset

- Scope: REQ-RESET-001 to 003, REQ-IF-006
- RTL: `rtl/m_vlsit_axi2tlul_rd_rob.sv:413-461`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:323-353`, `rtl/m_vlsit_axi2tlul_arb.sv:234-259`
- Behaviour: One asynchronous active-low reset clears all control state, the output registers and the free counts; the ID, link and burst arrays have no reset and are read only after a write. Ready outputs rise at the first edge after release. All slots are free after reset, and the lowest free slot is slot 0, so the first request after reset reuses tag 0 at once. The IP relies on the SoC to synchronise the release and to reset the device at the same time.
- Expected: Idle outputs, no slot left, late responses discarded.
- Result: `issue`
- Related: PB-02
- Vietnamese: Reset sạch trạng thái; tag 0 được dùng lại ngay nên chỉ an toàn khi reset cả thiết bị.

### RI-12 Parameters

- Scope: REQ-PARAM-001 to 003
- RTL: `rtl/m_vlsit_axi2tlul_top.sv:26-90`
- Behaviour: All 14 parameters and defaults equal section 8 of the specification, and the 65 ports match in name, direction and width. The tag, index and count widths are derived correctly for unequal read and write tables. Values outside the legal range are not rejected: 12 slots elaborates and lints without any message although the index logic assumes a power of two, and a source ID that is too narrow gives only width warnings.
- Expected: Legal values work; illegal values stop the build.
- Result: `issue`
- Related: F-04
- Vietnamese: 65 port và 14 tham số khớp; giá trị tham số sai không bị chặn khi elaborate.

### RI-13 Logic depth and structure

- Scope: REQ-IF-002, REQ-RTL-001, 003, REQ-DFT-001
- RTL: `rtl/m_vlsit_axi2tlul_skid.sv:57`, `rtl/m_vlsit_axi2tlul_rd_req.sv:214-228`, `rtl/m_vlsit_axi2tlul_arb.sv:182-183`, `rtl/m_vlsit_axi2tlul_wr_req.sv:290-293`
- Behaviour: Outputs are flip-flops and the netlist has 1889 flip-flops, no latch and no gated clock. The deepest path has 84 generic gate levels: the AR slice output goes through the read legality check, decides whether a read competes, passes the arbiter to the write grant, then the write allocation, and ends in the next write address. With an empty slice the same path starts at the AR input port. The structure rule check of the house rules also reports two errors.
- Expected: A path that fits the clock target and a clean rule check.
- Result: `issue`
- Related: F-01, F-02
- Vietnamese: 1889 flip-flop, không latch; đường sâu nhất 84 mức, đi từ AR sang phần ghi; còn 2 lỗi luật RTL.

### RI-14 Verification environment and evidence

- Scope: REQ-VER-001, REQ-RTL-003 and all planned tests
- RTL: `verification/env/tb_axi2tlul.sv:70-81`, `verification/env/tb_axi2tlul.sv:893-902`, `lint/filelist_lint.f:4-13`
- Behaviour: The bench has protocol checkers, a device model with delay, reorder and errors, and a scoreboard. On an isolated copy all 33 regression runs, 19 waveform scenarios and 20 of 20 seeded faults gave the expected result. However, several inputs are constant, two reset checks can never fail, the longest burst is 40 beats and addresses use 20 bits. The delivered lint file list misses a module. No formal, coverage, synthesis or timing result is in the repository.
- Expected: Every planned test runs with its stated stimulus and leaves evidence.
- Result: `issue`
- Related: F-03, F-05, F-06, F-07
- Vietnamese: Môi trường tốt và đều pass, nhưng có kích thích bị nối cứng, check vô nghĩa và thiếu bằng chứng formal, coverage.

## 3. Potential bugs

### PB-01 A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices

- Location: `rtl/m_vlsit_axi2tlul_arb.sv:160`, `rtl/m_vlsit_axi2tlul_wr_req.sv:223`, `rtl/m_vlsit_axi2tlul_wr_req.sv:324`
- Trigger: An AXI write with AWPROT[2] = 1 (legal in AXI, uncommon) goes to a device that uses the OpenTitan tlul_err check.
- Behaviour: The write engine passes AWPROT[2] to the arbiter, which sets instr_type to mubi4 True (4'h6) on PutFullData or PutPartialData. The OpenTitan tlul_err module treats a Put with instr_type True as an error, so the device answers d_error = 1 and does not write. The bridge then returns BRESP = SLVERR for a legal write.
- Expected: A Put carries instr_type False (4'h9). Source: OpenTitan `hw/ip/tlul/rtl/tlul_err.sv`, signal instr_wr_err (lowRISC master, read on 2026-12-26).
- Impact: Legal writes are lost with SLVERR on every OpenTitan-style peripheral. Only masters that set AWPROT[2] on writes are affected.
- Severity: `High`
- Confidence: `FACT` for the RTL and the OpenTitan source; not simulated together
- Confirm: Directed test: write with AWPROT[2] = 1 to a model that contains the tlul_err rule; expect OKAY and changed memory.
- Verdict: `fix`
- Fix: Drive mubi4 False for every Put in the arbiter, remove the unused i_wr_instr path, and change REQ-FUNC-008 and the check at `verification/env/tb_axi2tlul.sv:383` in the same step.
- Why: The device then sees a data write, which its integrity and access checks accept; reads keep the instruction type.
- Vietnamese: Lệnh ghi có AWPROT[2] = 1 được gửi với instr_type True. Thiết bị OpenTitan coi đó là lỗi nên trả d_error, lệnh ghi hợp lệ bị mất và AXI nhận SLVERR. Đề xuất: lệnh Put luôn mang instr_type False, sửa cả spec, RTL và check trong testbench.

```systemverilog
// m_vlsit_axi2tlul_arb.sv, p_com_user
w_wr_user[LPARA_USER_LOW_W-1:0] = {LPARA_MUBI_FALSE[3:0],
                                   LPARA_INTG_DEFAULT[6:0], LPARA_INTG_DEFAULT[6:0]};
```

### PB-02 After a reset of the bridge alone, an old response can be returned as the data of a new read

- Location: `rtl/m_vlsit_axi2tlul_rd_rob.sv:178-183`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:139-144`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:95-103`
- Trigger: The bridge is reset while the device keeps an outstanding request, and new traffic starts before the old response arrives.
- Behaviour: After reset all slots are free and the lowest one is taken first, so the first new read uses tag 0 again. The late response of the old read with tag 0 finds a pending slot, is accepted as the answer, and its data goes to R with OKAY. The true response arrives later and is an orphan, or matches a third request. A write can get its B response too early in the same way.
- Expected: Section 7.3 item 4 and REQ-RESET-003 say that such a response is handled as an orphan.
- Impact: Silent wrong read data or an early write response. It cannot happen if the device is reset with the bridge, as section 7.3 item 3 and DEP-006 require.
- Severity: `Medium`
- Confidence: `FACT` from the code; not simulated
- Confirm: Directed test: reset only the bridge with one read outstanding, issue a new read, then deliver the old response.
- Verdict: `fix`
- Fix: State in REQ-RESET-003 and section 7.3 that the orphan rule holds only until the tag is reused and that a common reset is mandatory. If a bridge-only reset is needed, add a drain condition outside the IP before new traffic.
- Why: The bridge has no memory across its own reset, so only the system can guarantee that no old response is left.
- Vietnamese: Nếu chỉ reset bridge mà không reset thiết bị, tag 0 được dùng lại ngay. Response cũ mang tag 0 sẽ được trả cho lệnh đọc mới với OKAY và dữ liệu sai. An toàn khi reset chung như §7.3(3) và DEP-006 yêu cầu. Đề xuất: sửa câu chữ spec thành điều kiện bắt buộc và thêm test.

### PB-03 One write burst can raise the AXI error pulse several times, and adjacent events merge

- Location: `rtl/m_vlsit_axi2tlul_wr_req.sv:311-312`, `rtl/m_vlsit_axi2tlul_wr_req.sv:288`, `rtl/m_vlsit_axi2tlul_evt.sv:43-56`
- Trigger: WLAST comes early in a burst of several beats, or an illegal write burst also has wrong WLAST values.
- Behaviour: The event is set on every popped W beat whose WLAST differs from the expected value. An early WLAST gives one event at that beat and one at the real last beat where WLAST is then 0. An illegal burst adds one at the AW beat. Events in consecutive cycles give one output level that lasts several cycles, so a counter sees one or many events depending on how it samples.
- Expected: Section 5.3 and REQ-ERR-003: one pulse per illegal burst. REQ-ERR-006 does not state a number.
- Impact: Error counters are wrong for a faulty master. Data and responses are not affected.
- Severity: `Low`
- Confidence: `FACT` from the code; the bench checks only patterns with one mismatch
- Confirm: Directed test: 4-beat write with WLAST on beat 2, and an illegal 4-beat write without WLAST; count events and cycles.
- Verdict: `fix`
- Fix: Report the first WLAST mismatch of a burst only, and none in state DISC because the illegal AW was already reported. State the number in REQ-ERR-006.
- Why: Each faulty burst then gives exactly one event, which a counter can use.
- Vietnamese: WLAST sai có thể tạo 2 xung cho một burst, burst không hợp lệ kèm WLAST sai tạo thêm xung, và các sự kiện liền nhau dính lại. Chỉ ảnh hưởng bộ đếm lỗi, không ảnh hưởng dữ liệu. Đề xuất: mỗi burst chỉ báo một lần và ghi rõ trong REQ-ERR-006.

## 4. Findings

**EN.** The reviewer writes `Pending`. The engineer replaces it with `Fix RTL`, `Update document`, `Waive` or `Need more info` and fills the last three columns.

**VI.** Người review ghi `Pending`; kỹ sư quyết định và điền ba cột cuối.

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| PB-01 | High | A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices | `rtl/m_vlsit_axi2tlul_arb.sv:160`, `rtl/m_vlsit_axi2tlul_wr_req.sv:223`, `rtl/m_vlsit_axi2tlul_wr_req.sv:324` | fix | Fix RTL | Nguyen Quan | 2026-12-26 | Put always carries instr_type False in RTL, specification and testbench; see BUG-001, branch fix/bug-001. |
| PB-02 | Medium | After a reset of the bridge alone, an old response can be returned as the data of a new read | `rtl/m_vlsit_axi2tlul_rd_rob.sv:178-183`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:139-144`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:95-103` | fix | Update document | Nguyen Quan | 2026-12-26 | Reset condition stated in REQ-RESET-003, section 7.3 and DEC-026, directed test REL-22; RTL unchanged; see BUG-002. |
| PB-03 | Low | One write burst can raise the AXI error pulse several times, and adjacent events merge | `rtl/m_vlsit_axi2tlul_wr_req.sv:311-312`, `rtl/m_vlsit_axi2tlul_wr_req.sv:288`, `rtl/m_vlsit_axi2tlul_evt.sv:43-56` | fix | Fix RTL | Nguyen Quan | 2026-12-26 | One o_evt_axi_err_wr pulse per faulty write burst in RTL, specification (DEC-027) and testbench; see BUG-003. |
| F-01 | Medium | The deepest path has 84 logic levels and links the read input to the write engine | `rtl/m_vlsit_axi2tlul_skid.sv:57`, `rtl/m_vlsit_axi2tlul_rd_req.sv:219-228`, `rtl/m_vlsit_axi2tlul_arb.sv:182-183`, `rtl/m_vlsit_axi2tlul_wr_req.sv:290-293` | fix | Pending |  |  |  |
| F-02 | Low | The current rule check reports two COM-13 errors and one R-100 warning | `rtl/m_vlsit_axi2tlul_wr_req.sv:311`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:179`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:112` | fix | Pending |  |  |  |
| F-03 | Medium | The delivered lint file list does not elaborate | `lint/filelist_lint.f:4-13` | fix | Fix RTL | Nguyen Quan | 2026-12-26 | Setup change, RTL unchanged: missing module added to the lint list, runner checks the list; see BUG-006. |
| F-04 | Low | Illegal parameter values are not rejected | `rtl/m_vlsit_axi2tlul_top.sv:54-80`, `spec/AXI2TLUL_Bridge_Design_Specification.md` section 8 | fix | Pending |  |  |  |
| F-05 | Medium | Some planned stimulus is constant and two reset checks cannot fail | `verification/env/tb_axi2tlul.sv:70-81`, `verification/env/tb_axi2tlul.sv:893`, `verification/env/tb_axi2tlul.sv:902` | fix | Fix RTL | Nguyen Quan | 2026-12-26 | Testbench change, RTL unchanged: random ignored inputs, 256 beats, full addresses, strict reset checks; see BUG-008. |
| F-06 | Medium | No formal, coverage, synthesis or timing result exists | `spec/AXI2TLUL_Bridge_Design_Specification.md:137`, `spec/AXI2TLUL_Bridge_Design_Specification.md:147`, repository file list | fix | Pending |  |  |  |
| F-07 | Low | The guide and the Makefile are out of date | `Makefile:3-4`, `Makefile:32`, `verification/docs/verification_guide.md:13` | fix | Pending |  |  |  |

### F-01 The deepest path has 84 logic levels and links the read input to the write engine

- Severity: `Medium`
- Evidence: `rtl/m_vlsit_axi2tlul_skid.sv:57`, `rtl/m_vlsit_axi2tlul_rd_req.sv:219-228`, `rtl/m_vlsit_axi2tlul_arb.sv:182-183`, `rtl/m_vlsit_axi2tlul_wr_req.sv:290-293`
- Assessment: FACT: Yosys measures 84 generic gate levels for the default configuration (generic gates, no library, so no frequency follows from it). INFERENCE: section 1.4 names a 500 MHz fabric; a path of this depth is unlikely to fit 45 % of a 2 ns period, and it starts at an input port when the slice is empty. Larger slot tables make it longer.
- Verdict: `fix`
- Fix: First set the clock target (TBD-001). Then precompute the legality and the slot need in a registered stage after the slice, or let the arbiter use a registered read request. Either change adds one cycle of request latency, so REQ-PERF-001 must change with it.
- Why: The read legality result then no longer passes through the arbiter into the write allocation in the same cycle.
- Vietnamese: Đường sâu nhất dài 84 mức cổng, đi từ AR qua kiểm tra burst đọc, arbiter rồi sang engine ghi. Chưa có mục tiêu tần số nên chưa kết luận được đạt hay không, nhưng khó đạt mức 500 MHz nêu ở §1.4. Sửa sẽ tốn thêm 1 chu kỳ trễ nên cần quyết định ở spec.

### F-02 The current rule check reports two COM-13 errors and one R-100 warning

- Severity: `Low`
- Evidence: `rtl/m_vlsit_axi2tlul_wr_req.sv:311`, `rtl/m_vlsit_axi2tlul_wr_rob.sv:179`, `rtl/m_vlsit_axi2tlul_rsp_dec.sv:112`
- Assessment: FACT: `vlsit_rtl_check.py check rtl` fails. w_evt and w_pick_src are assigned from a second top-level statement in the same process. The function is correct. reg_ready is only ever set, which REQ-IF-006 requires, so the warning is expected. REQ-RTL-003 and the README claim a clean check; the rule is newer than that run.
- Verdict: `fix`
- Fix: Compute the WLAST mismatch in its own net and OR it at the output; give the round-robin mask its own net and select with one expression. Record the reason for the R-100 warning.
- Why: Each signal then has one selection statement, which is what the rule asks, with the same logic.
- Vietnamese: Bộ kiểm luật hiện tại báo 2 lỗi COM-13 và 1 cảnh báo R-100. Chức năng không sai; cần tách tín hiệu để qua luật. Cảnh báo reg_ready là đúng theo REQ-IF-006, chỉ cần ghi lý do.

```systemverilog
assign w_evt_wlast = w_w_pop & (w_w_last != w_cur_last);
assign o_evt_axi_err = w_evt | w_evt_wlast;
```

### F-03 The delivered lint file list does not elaborate

- Severity: `Medium`
- Evidence: `lint/filelist_lint.f:4-13`
- Assessment: FACT: Verilator stops with MODMISSING for m_vlsit_axi2tlul_store_array, which `rtl/m_vlsit_axi2tlul_store.sv:47` instantiates. The lint result that the documents claim cannot be repeated with this list. With the module added, seven configurations have 0 warnings.
- Verdict: `fix`
- Fix: Add ../rtl/m_vlsit_axi2tlul_store_array.sv to the list, or include rtl/filelist.f from it.
- Why: The list then holds every module of the hierarchy, and a single source list cannot drift again.
- Vietnamese: Filelist lint đi kèm thiếu m_vlsit_axi2tlul_store_array.sv nên lint dừng ngay. Thêm file này thì 7 cấu hình đều sạch.

### F-04 Illegal parameter values are not rejected

- Severity: `Low`
- Evidence: `rtl/m_vlsit_axi2tlul_top.sv:54-80`, `spec/AXI2TLUL_Bridge_Design_Specification.md` section 8
- Assessment: FACT: PARA_NUM_RD = 12 elaborates and lints with no message although the table must be a power of two. A source ID that is too narrow gives width warnings only, and the tag would lose its direction bit. The specification admits that there is no check.
- Verdict: `fix`
- Fix: Add elaboration checks ($error in a generate if) for the slot counts, the source ID width, the user width and the data width, in a form the house rules allow.
- Why: A wrong setting then stops the build instead of producing a bridge that fails in use.
- Vietnamese: Tham số sai (ví dụ 12 slot) không bị báo. Đề xuất thêm kiểm tra khi elaborate.

### F-05 Some planned stimulus is constant and two reset checks cannot fail

- Severity: `Medium`
- Evidence: `verification/env/tb_axi2tlul.sv:70-81`, `verification/env/tb_axi2tlul.sv:893`, `verification/env/tb_axi2tlul.sv:902`
- Assessment: FACT: AxLOCK, AxCACHE, d_param, d_size, d_sink and d_user are tied to 0, so TEST-012 and part of TEST-016 are not performed. The longest burst is 40 beats, not 256. Addresses have 20 active bits. The check at line 893 accepts arready 0 or 1 and the one at line 902 accepts any pulse count. PB-01 to PB-03 pass the regression because no test looks for them.
- Verdict: `fix`
- Fix: Randomise the tied fields, run 256-beat bursts and full-width addresses, correct the two checks, and add the directed tests of PB-01 to PB-03.
- Why: Each requirement then has a stimulus that can fail, which is the purpose of the plan.
- Vietnamese: AxLOCK, AxCACHE và các trường D bị nối 0; burst dài nhất 40 beat; địa chỉ chỉ 20 bit; hai check reset luôn đúng. Vì vậy một số test trong kế hoạch chưa thực sự chạy.

### F-06 No formal, coverage, synthesis or timing result exists

- Severity: `Medium`
- Evidence: `spec/AXI2TLUL_Bridge_Design_Specification.md:137`, `spec/AXI2TLUL_Bridge_Design_Specification.md:147`, repository file list
- Assessment: FACT: the specification requires formal proof for REQ-FUNC-007, 016, 018, 020 and REQ-PERF-004, and none is in the repository. There is no coverage report, no mapped netlist and no timing report. This review measured only generic logic depth.
- Verdict: `fix`
- Fix: Prove tag uniqueness, order per ID, slot count and absence of deadlock on the smallest configuration; collect code and functional coverage; run synthesis and timing when the target is known.
- Why: Order and deadlock properties depend on interleavings that random simulation covers only in part.
- Vietnamese: Spec yêu cầu formal cho 5 yêu cầu nhưng chưa chạy; cũng chưa có coverage, tổng hợp theo thư viện hay STA.

### F-07 The guide and the Makefile are out of date

- Severity: `Low`
- Evidence: `Makefile:3-4`, `Makefile:32`, `verification/docs/verification_guide.md:13`
- Assessment: FACT: the runner has 11 configurations but the text says 8. The Makefile defaults point to a folder of another user, so make fails without overrides. The guide cites a log folder that is not in the repository.
- Verdict: `fix`
- Fix: Correct the numbers, take python and the skill path from the environment, and state that logs are not stored.
- Why: A new user can then repeat the runs from the documents.
- Vietnamese: Hướng dẫn ghi 8 cấu hình trong khi thực tế là 11; Makefile trỏ tới thư mục của người dùng khác; thư mục log được dẫn không có trong repo.

## 5. Actions

| Action | Owner | Blocks sign-off |
|---|---|---|
| Decide instr_type for Put, then change spec, RTL and test (PB-01) | specification, RTL | yes |
| Add the store array to the lint list and clear the two rule errors (F-03, F-02) | RTL | yes |
| Set the clock target, then decide on the pipeline (F-01) | specification, RTL | yes |
| Close the stimulus gaps and add the tests below (F-05) | verification | yes |
| Run formal proof, coverage, synthesis and timing (F-06) | verification | yes |
| One error event per burst, parameter checks, guide (PB-03, F-04, F-07) | RTL, verification | no |
| State the common reset as mandatory (PB-02) | specification | yes |

### Proposed tests, not run

**EN.** These tests need approval before they are added.

**VI.** Các test sau cần được duyệt trước khi thêm vào.

| Test | Shows |
|---|---|
| Write with AWPROT[2] = 1 against the tlul_err rule | PB-01 |
| Old response after a bridge-only reset with new traffic | PB-02 |
| Early WLAST, and an illegal burst with wrong WLAST | PB-03 |
| 16-beat reads back to back for 16 and 32 slots and several delays | throughput, specification review PB-05 |
| 256-beat bursts, full-width addresses, random AxLOCK, AxCACHE and ignored D fields | F-05 |
| Parameter corners, for example one ID context and 128 slots with the default source ID width | F-04 |
| Formal proof on the smallest configuration | F-06 |

### Review of the review

**EN.** Gate: `RESULT: PASS`, waivers 0 of 10, no Critical. All 10 entries were traced to their source. The deterministic sample was read again by the same reviewer, so it is not an independent audit: false positives 0 of 1, false negatives cannot be measured this way.

**VI.** Gate đạt, không có waiver. Mẫu kiểm tra lại do chính người review đọc lại nên không phải kiểm toán độc lập.

| Sampled | Title | Result |
|---|---|---|
| F-02 | The current rule check reports two COM-13 errors and one R-100 warning | tp |

## 6. Limits

**EN.**

- The potential bugs come from reading the code or the text. They were not simulated, because new tests need approval.
- No library was available, so there is no mapped area, frequency or power number.
- No formal, coverage, CDC, RDC or equivalence run was made. The IP has one clock and one reset.
- The severity and the fixes are proposals of the reviewer. The engineer decides.

**VI.**

- Các lỗi tiềm tàng được suy ra từ việc đọc mã hoặc văn bản, chưa mô phỏng vì test mới cần được duyệt.
- Không có thư viện cell nên không có diện tích, tần số, công suất thật.
- Chưa chạy formal, coverage, CDC, RDC, LEC. IP chỉ có một clock và một reset.
- Mức độ và cách sửa là đề xuất; kỹ sư là người quyết định.
