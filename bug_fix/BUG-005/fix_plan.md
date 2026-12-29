# Fix plan - BUG-005

Status: **APPROVED, 2026-12-29** (Nguyen Quan, in chat: "Fix all bugs"). Implemented.

## Root cause
`rtl/m_vlsit_axi2tlul_wr_rob.sv:175-180` assigned `w_pick_src` in two independent statements of one process: first the candidates above the round-robin pointer, then all candidates when there was none. The logic is correct, but rule COM-13 asks for one selection per signal. The same finding in `m_vlsit_axi2tlul_wr_req.sv` had already gone with BUG-003.

## Change
A new net `w_cand_hi` holds the candidates above the pointer. One expression selects: `w_pick_src = (w_cand_hi != '0) ? w_cand_hi : w_cand;`. No register, port or cycle changes.

## R-100 warning
`reg_ready` in `m_vlsit_axi2tlul_rsp_dec.sv` is only ever set, because REQ-IF-006 asks for `o_tl_d_ready` = 1 at all times after reset. The RTL stays as it is. The full reason is in `lint/rtl_rule_check_report.md`.

## Similar code
`p_com_pick` in `m_vlsit_axi2tlul_rd_rob.sv` has the same two-step form inside one `if` branch. The rule check accepts it, so it is not changed.

## Evidence
| Check | Before | After |
|---|---|---|
| VLSIT rule check | 1 error (COM-13), 1 warning: `rule_check_before.txt` | 0 errors, 1 warning with a recorded reason: `rule_check_after.txt` |
| Yosys equivalence of the module, old and new | - | Proven for 2, 4, 16 and 16 slots with 1, 2, 4 and 8 ID contexts |
| Verilator lint, `base`, `min`, `wide`, `macro` | 0 warnings | 0 warnings |
