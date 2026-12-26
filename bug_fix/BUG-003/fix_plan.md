# Fix plan - BUG-003

Approval: the user asked on 2026-12-26 to fix BUG-003, whose report proposes this change: report the first WLAST mismatch of a burst only, none in state DISC, and state the number in REQ-ERR-006.

| Item | Value |
|---|---|
| Root cause | `rtl/m_vlsit_axi2tlul_wr_req.sv:302` (commit `50c0f53`) compares WLAST on every popped W beat in every state and has no memory of an earlier mismatch; an illegal AW was already reported at line 279 |
| Requirement clauses | REQ-ERR-003 one pulse per illegal write burst - violated when WLAST is wrong too, this bug; illegal read burst - covered, unchanged. REQ-ERR-006 burst ends after AWLEN + 1 beats - covered, unchanged; number of pulses - not stated, newly defined |
| Similar-bug sweep | `similar.txt`: the read engine raises its event only when it takes an illegal AR, once per burst - not a defect. The orphan and bad-response events are one per channel-D beat by requirement - not a defect |
| Change | `w_evt` is set in the case branches: IDLE on an illegal AW or on a wrong WLAST of the first beat, BURST on the first wrong WLAST only, DISC never. New flop `reg_wlast_err` remembers a reported mismatch of the active burst |
| Side effects | `reg_wlast_err` has no reset like the other burst registers: it is loaded when a burst enters BURST and read only there. Data, responses and handshakes do not change. The second statement for `w_evt` disappears, so its COM-13 finding of BUG-005 disappears too |
| Behavior choices for the engineer | None open. Events of two different faulty bursts can still be in consecutive cycles (single-beat bursts); the output is then high for two cycles. The specification states that each high cycle is one event |
| Documents | REQ-ERR-006, section 5.3, sideband tables, ERR-003, ERR-006, TEST-017, SVA-009, new DEC-027; README; verification guide; bug report and review registers |
| Stimulus / oracle / coverage | Task `wlast_events` with 7 bursts, assertion REL-23; the random batches get a third WLAST pattern and expect one event per faulty burst; injected bug `wlast_event_repeated` |
| Testcases (<= 5) | TEST-017 inside `tb_axi2tlul`, seed 1, configurations base, min, wide - fail before and pass after; SCENARIOS, base; MUTANT-wlast_event_repeated, base; MUTANT-illegal_event_lost, base |
| Files to change | `rtl/m_vlsit_axi2tlul_wr_req.sv`, the testbench, checks and runner, the documents above, `bug_fix/BUG-003/` |
