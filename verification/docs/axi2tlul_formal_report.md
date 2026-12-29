# Formal verification report: AXI2TLUL bridge

Terms: BMC = bounded model checking (every trace up to a number of cycles); PDR = property directed reachability (a proof with no limit on time); k-induction = a proof with no limit on time, from k good cycles to the next one; helper = an extra assertion on internal state that supports a main property and is proven with it; cover = a scenario that the solver must show to be possible; slot = table entry of one outstanding beat; RTL = register-transfer level.

> **Two RTL versions.** BUG-004 (DEC-028, commit e54a258) added register slices, so the proofs made on commit c24a09e do not carry over. Section 1 gives the state of the current RTL. Sections 2 to 10 describe the results on the RTL before BUG-004 unless they say otherwise.

## 1. Current RTL, commit e54a258

No property failed. The main properties, assumptions, limits and configurations are the approved ones, unchanged. The helpers do not cover the new register slices, so no run used them.

| Property | CFG-MIN | CFG-ID2 | Depth required by the inventory |
|---|---|---|---:|
| `as_tag` | PROVEN (`abc pdr`) | BOUNDED (not proven), 15 cycles, too short | 20 |
| `as_cnt` | PROVEN (`abc pdr`) | BOUNDED (not proven), 15 cycles, too short | 20 |
| `as_r_order` | BOUNDED (not proven), 15 cycles, too short | BOUNDED (not proven), 13 cycles, too short | 30 |
| `as_r_owed` | BOUNDED (not proven), 16 cycles, too short | BOUNDED (not proven), 13 cycles, too short | 30 |
| `as_b_order` | BOUNDED (not proven), 14 cycles, too short | BOUNDED (not proven), 12 cycles, too short | 30 |
| `as_b_owed` | BOUNDED (not proven), 18 cycles, too short | BOUNDED (not proven), 13 cycles, too short | 30 |
| `as_rd_prog` | BOUNDED (not proven), 38 cycles | BOUNDED (not proven), 35 cycles | 35 |
| `as_wr_prog` | BOUNDED (not proven), 36 cycles | BOUNDED (not proven), 34 cycles, too short | 35 |

- Bounded runs used `abc bmc3`. Except for `as_rd_prog` on CFG-ID2, each stopped at its time limit; only finished cycles are counted. Cycles are counted from the start state, the reset cycle included.
- An unbounded proof of `as_tag` and `as_cnt` on CFG-ID2 gave no answer within one hour each.
- All covers were reached: 10 of 10 on CFG-MIN and 11 of 11 on CFG-ID2, at steps 7 to 14.
- The required depths were set for the RTL before BUG-004. The first request now comes 2 cycles later, so a depth equal to the requirement leaves less margin than before.

**What is weaker than before BUG-004**

| Goal | Before, c24a09e | Now, e54a258 |
|---|---|---|
| Unique tags, slot count | PROVEN on both configurations | PROVEN on CFG-MIN; bounded on CFG-ID2 |
| Order per ID, reads and writes | PROVEN on both configurations | Bounded only, 12 to 18 cycles |
| Progress (no deadlock) | Bounded, 40 and 35 cycles | Bounded, 36 to 38 and 34 to 35 cycles |

The cause is the missing helper support, not a failure. Order per ID on the current RTL rests on these short bounded runs and on simulation (33 of 33 regression runs pass). To prove it again, the helpers need terms for the register slices; that is a change after an RTL change and needs a new approval (amendment A-2, section 5).

The injected faults of section 9 were not run again on the current RTL.

## 2. Summary, RTL before BUG-004

| Item | Value |
|---|---|
| Design | `m_vlsit_axi2tlul_top`, RTL of commit c24a09e, before BUG-004 |
| Plan | [axi2tlul_formal_test_plan.md](axi2tlul_formal_test_plan.md) with amendments A-1 and A-2, approved in chat on 2026-12-26 and 2026-12-28 |
| Tool | SymbiYosys with yosys-slang, OSS CAD Suite, yosys 0.72+51; `abc pdr`, `smtbmc bitwuzla`, `abc bmc3` |
| Finished | 2026-12-29 |
| Failed properties on the real RTL | 0 |
| New RTL bugs | 0 |

| Goal | CFG-MIN | CFG-ID2 |
|---|---|---|
| Unique tags | PROVEN | PROVEN |
| Slot count | PROVEN | PROVEN |
| Order per ID, reads and writes | PROVEN (bursts of 1 to 4 beats) | PROVEN (bursts of 1 to 4 beats) |
| Read progress (no deadlock) | BOUNDED (not proven), 40 cycles | BOUNDED (not proven), 35 cycles |
| Write progress (no deadlock) | BOUNDED (not proven), 40 cycles | BOUNDED (not proven), 35 cycles |

**Absence of deadlock is not proven for all time.** The acceptance criteria of plan section 10 are met for tags, slot count and order. They are not met for progress: CFG-MIN asks for a proof and CFG-ID2 for 40 cycles.

## 3. Results per property, RTL before BUG-004

| Property | Configuration | Verdict | Method | Helpers | Clean cycles |
|---|---|---|---|---|---|
| `as_tag` | CFG-MIN | PROVEN | `abc pdr` | no | all |
| `as_tag` | CFG-ID2 | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_cnt` | CFG-MIN | PROVEN | `abc pdr` | no | all |
| `as_cnt` | CFG-ID2 | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_r_order` | CFG-MIN | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_r_order` | CFG-ID2 | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_r_owed` | CFG-MIN | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_r_owed` | CFG-ID2 | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_b_order` | CFG-MIN | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_b_order` | CFG-ID2 | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_b_owed` | CFG-MIN | PROVEN | `abc pdr` | no | all |
| `as_b_owed` | CFG-ID2 | PROVEN | k-induction, k = 3 | version 1 | all |
| `as_rd_prog` | CFG-MIN | BOUNDED (not proven) | BMC, `smtbmc bitwuzla` | no | 40 |
| `as_rd_prog` | CFG-ID2 | BOUNDED (not proven) | BMC, `smtbmc bitwuzla` | no | 35 |
| `as_wr_prog` | CFG-MIN | BOUNDED (not proven) | BMC, `smtbmc bitwuzla` | no | 40 |
| `as_wr_prog` | CFG-ID2 | BOUNDED (not proven) | BMC, `smtbmc bitwuzla` | no | 35 |

- Cycles are counted from the start state, the reset cycle included.
- All covers were reached: 10 of 10 on CFG-MIN and 11 of 11 on CFG-ID2, at steps 5 to 12.
- Run name and log digest of each result: [axi2tlul_formal_results.csv](axi2tlul_formal_results.csv).

Four results need an explanation:

| Result | Explanation |
|---|---|
| `as_rd_prog`, CFG-MIN | The solver log ends with "Status: passed" for all 40 cycles. The time limit ended the task seconds later, so the runner recorded TIMEOUT. The solver's verdict is used here. |
| `as_rd_prog`, CFG-ID2 | The 4-hour limit ended the run while it checked cycle 36. The table counts finished cycles only. |
| `as_wr_prog`, CFG-ID2 | The first run stopped at the 4-hour limit after 34 cycles. A rerun with a bound of 35 cycles and the same setup passed after 3 hours. |
| `as_b_owed`, CFG-MIN | Two earlier runs had the same problem. A third run was recorded as a normal pass after 2.5 hours. |

### Helper versions

| Version | SHA-256 of `axi2tlul_formal_helpers.sv` | Result |
|---|---|---|
| 1 | `e3da0010b8477b9120cbbb5f60fdb8862be7042f4db7f371ec1dc53a5bad8659` | All helpers hold together with the main properties; no correction was needed |

The first trial used k = 1 and did not pass: only the induction step failed, starting from a state that the design cannot reach. With k = 3 the same file passes. A helper that is wrong makes the run fail, because helpers are proven and never assumed.

## 4. Verdict per requirement, RTL before BUG-004

| Requirement | Verdict | Remark |
|---|---|---|
| REQ-FUNC-007 | PROVEN | Bursts of 1 to 256 beats |
| REQ-PERF-004, REQ-PARAM-003 | PROVEN | Outstanding limit only; bursts of 1 to 256 beats |
| REQ-FUNC-009 | PROVEN | Bursts of 1 to 4 beats |
| REQ-FUNC-016 | PROVEN for the per-ID rule | The literal text, all earlier slots of all IDs, is not what was proven; see BUG-011 |
| REQ-FUNC-001, 002; REQ-ERR-001 to 004 | PROVEN for the part in `as_r_order` and `as_b_order` | Read data, response codes, RLAST, merged write error. Other clauses stay with simulation |
| REQ-FUNC-020 | BOUNDED (not proven) | 40 cycles on CFG-MIN, 35 on CFG-ID2 |
| REQ-FUNC-013, 015 | BOUNDED (not proven) | Progress part only: 40 cycles on CFG-MIN, 35 on CFG-ID2 |
| REQ-FUNC-018 | Not a planned property (FR-02) | Supporting evidence only: helper `h_id`, no two active contexts with the same ID, holds in both configurations |

## 5. Compliance with the standards, RTL before BUG-004

The clause numbers are those cited by the specification. The standard documents were not opened.

| Standard | Clause | Verdict |
|---|---|---|
| REF-001 (AXI4) | A5.2, A6.5 order per ID | PROVEN, bursts of 1 to 4 beats |
| REF-001 (AXI4) | A3.3 write response dependencies | PROVEN, bursts of 1 to 4 beats |
| REF-001 (AXI4) | A3.4 burst length, through RLAST and the number of beats | PROVEN, bursts of 1 to 4 beats |
| REF-002 (TL-UL) | Usage of source ID bits | PROVEN |
| All other clauses | - | Not verified here |

## 6. Failures and counterexamples

None on the real RTL, before or after BUG-004. No property, assumption or limit was changed to get a pass.

## 7. Assumptions used

| Assumption | Used in | Meaning |
|---|---|---|
| `am_reset`, `am_quiet` | All runs | Reset in the first cycle only; no VALID during reset |
| `am_ar_hold`, `am_aw_hold`, `am_w_hold` | All runs | The manager holds VALID and payload until READY |
| `am_d_owed` | All runs | The device answers only a request that it has received, once |
| `am_len` | All runs | Bursts of 1 to 256 beats for tags and slot count, 1 to 4 beats for order and progress |
| `am_a_fair`, `am_d_fair`, `am_r_fair`, `am_b_fair` | Progress only | A partner stalls for at most 2 cycles |

## 8. Not run, inconclusive and excluded

| Item | State | Reason |
|---|---|---|
| `as_rd_prog`, `as_wr_prog`, unbounded | INCONCLUSIVE | PDR did not finish; no helper set exists for progress |
| Internal ID contexts (REQ-FUNC-018) | Excluded by the plan | Not visible at the ports |
| All other requirements | Excluded by the plan | Simulation, lint or inspection evidence |

The [inventory](axi2tlul_formal_inventory.csv) has one row for both configurations. The inventory checker reports `ACTIVATION UNCHECKED` for `as_rd_prog` and `as_wr_prog`: the approved rows plan an unbounded proof, and the script cannot compare a bounded pass with that entry. The covers `c_rd_prog` and `c_wr_prog` were reached at step 7 in both configurations (step 7 or 8 on the current RTL), inside the checked depth.

## 9. Strength of the properties

This section measures what the properties notice. It is not evidence that the design is correct. One fault at a time was injected into a copy of the RTL.

| Fault | Property | Without helpers |
|---|---|---|
| `tag_no_direction` | `as_tag` | Caught at step 4 |
| `tag_early_reuse` | `as_tag` | Caught at step 5 |
| `rd_no_slot_check`, `wr_no_slot_check` | `as_cnt` | Caught at step 6 |
| `rd_error_data_kept` | `as_r_order` | Caught at step 5 |
| `rd_bypass_not_oldest` | `as_r_order` | Caught at step 6 |
| `rd_beat_repeated` | `as_r_owed` | Caught at step 6 |
| `wr_error_lost`, `wr_retire_not_oldest` | `as_b_order` | Caught at step 6 |
| `wr_b_repeated` | `as_b_owed` | Caught at step 6 |
| `rd_need_uncapped` | `as_rd_prog` | Caught at step 24 |
| `rd_slot_leak` | `as_rd_prog` | Caught at step 26 |
| `wr_slot_leak` | `as_wr_prog` | Caught at step 26 |
| `rd_no_reservation` | `as_rd_prog`, CFG-ID2 | **Not caught** in 36 cycles |

- 13 of 14 faults were caught. `abc bmc3` caught all 9 that it was given.
- With helpers, the 10 faults in tags, slot count and order were tried on CFG-MIN. None of them got a proof.
- `rd_no_reservation` removes the slot reservation of REQ-FUNC-020. Analysis: the burst that the R path serves frees its own slots as it advances, so it can go on without the reservation. This suggests that the reservation is not what prevents a deadlock, as specification section "Slot reservation" says. It is an analysis plus a bounded run, not a proof, and it asks for no RTL change.

## 10. Limits of this report

- Two small configurations: 2+2 slots with 1+1 ID contexts, and 4+4 slots with 2+2. Data width is 32 and address width 12. Nothing is shown for larger values.
- Order is proven for bursts of 1 to 4 beats only.
- Progress holds only for the cycles in sections 1 and 3, partner stalls of at most 2 cycles and a progress limit of 20 cycles.
- Reset during traffic, event outputs, attribute mapping, lane masks and timing are not covered.
- The helpers follow the internal logic and the flip-flop read storage (`PARA_STORE_MACRO` = 0). They must be updated when that logic changes.
- Section 1 compares the two RTL versions.

### Related files

| File | Purpose |
|---|---|
| [coverage_report.md](../../coverage/coverage_report.md) | Cover goals, calculation and exclusions |
| [axi2tlul_formal_test_plan.md](axi2tlul_formal_test_plan.md), [axi2tlul_formal_amendment_a2.md](axi2tlul_formal_amendment_a2.md) | Approved scope and method |
| [axi2tlul_formal_approval.json](axi2tlul_formal_approval.json) | Approvals and file digests |
| [axi2tlul_formal_inventory.csv](axi2tlul_formal_inventory.csv) | Properties, requirements and status |
| [axi2tlul_formal_results.csv](axi2tlul_formal_results.csv) | One row per result, with RTL commit, run name and SHA-256 of the log |
| [axi2tlul_formal.sv](../env/axi2tlul_formal.sv), [axi2tlul_formal_helpers.sv](../env/axi2tlul_formal_helpers.sv) | Main properties, reference models and helpers |
| [vlsit_run_formal.py](../tests/vlsit_run_formal.py) | Runner; `--help` lists the options |
| [Formal bug report](../../bug_report/vlsit_axi2tlul_bridge_formal_verification.md) | Bugs found by this step: none |

The solver logs are not in the repository. They are in the working folder of the review session and are identified by run name and digest.
