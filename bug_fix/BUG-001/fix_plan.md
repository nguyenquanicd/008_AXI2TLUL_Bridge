# Fix plan - BUG-001

Approval: the user approved the change in chat on 2026-12-26: a Put always carries `instr_type` False in the specification, the RTL and the testbench, with one test that reproduces the bug. The removal of the unused write path is the direct consequence of that choice; it avoids unused-signal lint warnings.

| Item | Value |
|---|---|
| Root cause | `rtl/m_vlsit_axi2tlul_arb.sv:160` (commit `592af61`) maps `i_wr_instr` to mubi4 True for a Put. The value comes from AWPROT[2] through `rtl/m_vlsit_axi2tlul_top.sv:268` and `rtl/m_vlsit_axi2tlul_wr_req.sv:223`, `:261`, `:324`, `:389`. The RTL follows REQ-FUNC-008, so the specification is wrong as well. |
| Requirement clauses | REQ-FUNC-008: (1) `instr_type` of a Get from ARPROT[2] - covered, unchanged; (2) `instr_type` of a Put - this bug; (3) `cmd_intg` and `data_intg` at 7'h7F - covered by TL-19, unchanged; (4) bits from 18 upward at 0 - out of scope, driven by the `'0` default of the arbiter; no configuration of the testbench has `PARA_TL_AUSER_W` above 18, so it is not simulated |
| Similar-bug sweep | `similar.txt`: the only other use of the attribute is the read path (`m_vlsit_axi2tlul_rd_req.sv`, arbiter line 158) - not a defect, a Get with True is legal for an instruction fetch. No new bug. |
| Change | Arbiter: `w_wr_user` uses `LPARA_MUBI_FALSE`, port `i_wr_instr` removed. Write engine: `reg_instr`, `w_instr_nxt`, `w_aw_prot2`, `w_cur_instr`, `o_req_instr` and `LPARA_LSB_PROT2` removed, AW payload one bit narrower. Top: AW slice width `LPARA_AW_W` = ID + address + 13, AWPROT not used. |
| Side effects | Timing and handshake: none, no control signal changes. Ports of the top module: unchanged; `i_axi_awprot` stays and is ignored (low risk, listed with the other ignored inputs). A device can no longer see that a write had AWPROT[2] = 1 (intended). |
| Behavior choices for the engineer | None open |
| Documents | Specification: REQ-FUNC-008, FEAT-009, scope, security rows, port and field tables, TEST-012, DEC-008, new DEC-025. README: status. Verification guide: new test. Bug report and review registers. |
| Stimulus / oracle / coverage | Device model answers a Put with `instr_type` True with `d_error` and does not write (rule of OpenTitan `tlul_err`). New task `instr_access`, assertions TL-28 and REL-13, expected value 4'h9 in REL-02, injected bug `put_instr_true`. |
| Testcases (<= 5) | TEST-012 inside `tb_axi2tlul`, seed 1, configurations base, wide, macro, min - bug test, fail before and pass after; SCENARIOS - 19 figures, base; MUTANT-put_instr_true - base, the test has to fail |
| Files to change | `rtl/m_vlsit_axi2tlul_arb.sv`, `rtl/m_vlsit_axi2tlul_wr_req.sv`, `rtl/m_vlsit_axi2tlul_top.sv`, `verification/env/tb_axi2tlul.sv`, `verification/tests/axi2tlul_checks.sv`, `verification/tests/vlsit_run_sim.py`, `verification/docs/verification_guide.md`, `spec/AXI2TLUL_Bridge_Design_Specification.md`, `spec/VLSIT_AXI2TLUL_BRIDGE_BUG_REPORT.md`, `README.md`, `bug_report/vlsit_axi2tlul_bridge_impl_review.md`, `review/` registers, `bug_fix/BUG-001/` |
