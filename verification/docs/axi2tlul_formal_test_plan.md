# Formal test plan: AXI2TLUL bridge

Terms: AXI = Advanced eXtensible Interface; TL-UL = TileLink Uncached Lightweight; RTL = register-transfer level; BMC = bounded model checking (every trace up to a number of cycles); PDR = property directed reachability (a proof with no limit on time); cover = a scenario that the solver must show to be possible; Get / Put = TL-UL read / write request; slot = table entry of one outstanding beat.

## 1. Summary
| Item | Value |
|---|---|
| Design | `m_vlsit_axi2tlul_top`, RTL of commit c24a09e |
| Specification | `spec/AXI2TLUL_Bridge_Design_Specification.md` of the same commit; the only source of the expected behavior |
| Purpose | Formal part of BUG-009: unique tags, order per ID, slot count, no deadlock |
| Properties | 8 assertions, 11 input assumptions, 11 covers in `verification/env/axi2tlul_formal.sv`; list in `axi2tlul_formal_inventory.csv` |
| Tool | SymbiYosys with yosys-slang, `abc pdr`, `smtbmc bitwuzla`, `abc bmc3` (OSS CAD Suite, yosys 0.72+51); runner `verification/tests/vlsit_run_formal.py` |
| Not shown | Larger parameter values, timing, event outputs, attribute mapping, lane masks (section 7) |

## 2. Specification facts
| Topic | Fact | Locator |
|---|---|---|
| Ports | 65 (40 inputs, 25 outputs), used by their specification names | Section 6 |
| Clock, reset | `i_clk_main`; `i_rst_n_main`, asynchronous, active low | Section 7 |
| Tag | Slot index, then 1 for a write, then zeros; unique among outstanding requests | REQ-FUNC-007 |
| Outstanding beats | At most `PARA_NUM_RD` reads and `PARA_NUM_WR` writes | REQ-PERF-004, REQ-PARAM-003 |
| Order | R beats and B responses of one ID in request order; other IDs in any order | REQ-FUNC-009, DEC-015 |
| B response | After AW, the last W beat and all responses of the burst | REQ-FUNC-002, REQ-FUNC-016 |
| Errors | SLVERR and read data 0 for a device error, a wrong opcode and an illegal burst; an illegal burst sends no request | REQ-ERR-001 to 004, DEC-022 |
| No deadlock | A burst reserves its slots at its first beat; its ID context stays allocated while it is issued | REQ-FUNC-020 |
| Limitation | After a reset, a late response to an old request is discarded only until its tag is used again | ASM-004, DEC-026 |

## 3. Specification review
| ID | Severity | Finding | Risk if not updated | Interim handling |
|---|---|---|---|---|
| FR-01 | Major | REQ-FUNC-016 asks that every earlier slot of the write table was retired before BVALID, for all IDs. REQ-FUNC-009 and DEC-015 order per ID only. Already recorded as BUG-011, open. | A property from the literal text of REQ-FUNC-016 fails with two write IDs | The B properties use the per-ID rule |
| FR-02 | Minor | REQ-FUNC-018 and part of REQ-FUNC-020 describe ID contexts, which no port shows | A port-level proof cannot show the number of contexts or their unique IDs | Their visible effects are proven: order per ID and progress. The internal statements stay with simulation (SVA-013) |
| FR-03 | Minor | No maximum latency for pending work | "No deadlock" has no testable number of cycles | Bounded partner stalls and a progress limit (section 5) |

No finding is a blocker.

## 4. Standards and compliance matrix
Only the clauses that the specification cites for the four goals. The clause numbers are those of the specification; the standard documents were not opened for this plan.
| Standard | Clause cited by the specification | Property |
|---|---|---|
| REF-001 (AXI4) | A5.2, A6.5 order per ID | `as_r_order`, `as_r_owed`, `as_b_order`, `as_b_owed` |
| REF-001 (AXI4) | A3.3 write response dependencies, A3.4 burst length | `as_b_order`, `as_r_order` |
| REF-002 (TL-UL) | Usage of source ID bits | `as_tag` |
| All other clauses | - | Not verified here; simulation checks |

## 5. Formal configuration
| Config | Parameter values | Purpose | Not checked in this size |
|---|---|---|---|
| CFG-MIN | Data 32, address 12, AXI ID 1, `a_source` 2, 2+2 slots, 1+1 ID contexts, round-robin | Smallest legal size; the main proof | Overtaking between IDs |
| CFG-ID2 | As CFG-MIN with AXI ID 2, `a_source` 3, 4+4 slots, 2+2 ID contexts | Second step: overtaking and waiting for a context | Larger tables, wider data |

- CFG-MIN of the specification has a 32-bit address. The proof uses 12, the smallest legal value, which still holds the whole 4 KB rule.
- Burst length: 1 to 256 beats in group 1 (`as_tag`, `as_cnt`), 1 to 4 beats in groups 2 and 3.
- Start state: reset active in the first cycle, then released. A reset during traffic is not covered here (simulation REL tests cover it).
- Progress: each partner stalls at most 2 cycles (`STALL`); pending work must move within 20 cycles (`LIMIT`). The sum of the longest waits is about 17: another request on channel A 3, own channel-A stall 3, response 4, output stall 3, internal stages 4.

Reference models, driven only by ports and by each other:
| Model | What it remembers | Locator |
|---|---|---|
| `m_out`, `m_nrd`, `m_nwr` | Tags and number of requests that wait for a response | REQ-FUNC-007, REQ-PERF-004 |
| `m_get_q`, `m_put_q`, `m_rall_q`, `m_ball_q`, `m_w_led` | Work accepted on AXI and not yet done | REQ-FUNC-001, 002, 015 |
| `rt_*`, `m_rid_q` | One freely chosen beat of one freely chosen read burst: its request, response, error and one data bit | REQ-FUNC-001, 009, REQ-ERR-001, 003, 004 |
| `wt_*`, `m_bid_q` | One freely chosen write burst: its W beats, requests and responses | REQ-FUNC-002, 009, 016, REQ-ERR-002 to 004 |
| `s_*` | Length of the current stalls | FR-03 |

Tool form: the front end reads clocked immediate assertions (`always @(posedge i_clk_main)`), so each check fits in one cycle and the history is in the models.

Loaded project: all three groups compile on a stub made from the port list, and load with the real RTL; no property was checked. Differences from `rtl/filelist.f`: two files of `000_Common` (`m_vlsit_sfifo_ram_macro.sv`, `VLSIT_CELL_SRAM_1W1R.sv`), needed by an unused parameter branch; the define `VLSIT_SYNTHESIS`, which selects the synthesizable code.

## 6. Environment assumptions
| Assumption | Source | Why it is legal |
|---|---|---|
| `am_reset`, `am_quiet` | Section 7; REF-001 A3.1 | Start with reset; no VALID during reset |
| `am_ar_hold`, `am_aw_hold`, `am_w_hold` | REF-001 A3.2 | A manager holds VALID and payload until READY |
| `am_d_owed` | REF-002; ASM-004 | A device answers only a request that it has received, once; also in the same cycle. Orphaned responses are excluded |
| `am_len` | This plan | Limits the burst length to the values of section 5 |
| `am_a_fair`, `am_d_fair`, `am_r_fair`, `am_b_fair` | FR-03 | Group 3 only: partners stall at most `STALL` cycles; both directions get responses |

All drivers of these inputs are outside the bridge. Write data may arrive late without limit: the progress check of writes pauses while the manager owes W data. WLAST, burst type, size, address, response opcode and response error are free, so illegal bursts and errors are included.

## 7. Property plan
| Plan ID | Requirement | Behavior | Property | Engine | Required depth if only bounded |
|---|---|---|---|---|---|
| P-TAG | REQ-FUNC-007 | A presented tag has the right direction and slot range, and no waiting request uses it | `as_tag` | PDR | 20: fill and reuse 2+2 slots |
| P-CNT | REQ-PERF-004, REQ-PARAM-003 | Waiting beats never exceed the slots of the direction | `as_cnt` | PDR | 20: as above |
| P-RORD | REQ-FUNC-001, 009; REQ-ERR-001, 003, 004 | Each R beat comes in order of its ID, after its response, with its data bit, response code and RLAST; no R beat without a request | `as_r_order`, `as_r_owed` | PDR | 30: two bursts of 4 beats through 2 slots |
| P-BORD | REQ-FUNC-002, 009, 016; REQ-ERR-002, 003, 004 | Each B comes in order of its ID, after the last W beat and all responses of its burst, with the merged error; no B without a request | `as_b_order`, `as_b_owed` | PDR | 30: as above |
| P-RPRG | REQ-FUNC-020 | Pending read work moves within `LIMIT` cycles | `as_rd_prog` | PDR | 35: fill the table, then `LIMIT` |
| P-WPRG | REQ-FUNC-013, 015 | Pending write work moves within `LIMIT` cycles | `as_wr_prog` | PDR | 35: as above |

Out of scope of this plan (reason class `out_of_scope`): all other requirements of the specification, which keep their simulation, lint or inspection evidence. This includes the internal ID contexts of REQ-FUNC-018 (FR-02).

## 8. Cover plan
| Cover | Pairs with | What it shows |
|---|---|---|
| `c_tag` | `as_tag` | A read request is presented while requests of both directions wait |
| `c_cnt` | `as_cnt` | Both tables are full |
| `c_r_order`, `c_r_err`, `c_r_ill` | `as_r_order`, `as_r_owed` | Third or later beat of a burst returned; device error; illegal burst |
| `c_r_overtake` | `as_r_order` in CFG-ID2 | A later burst of another ID returns first |
| `c_b_order`, `c_b_err`, `c_b_ill` | `as_b_order`, `as_b_owed` | Good, failed and illegal write burst |
| `c_rd_prog`, `c_wr_prog` | `as_rd_prog`, `as_wr_prog` | Work completes after a wait, with more work pending than the slots or bursts in service |

## 9. Proof strategy
1. CFG-MIN: covers first (BMC, 40 cycles), because a proof counts only when its covers are reached. Then each assertion with PDR, one task per property, 4 at a time.
2. An assertion that PDR does not finish runs with BMC to 40 cycles and is reported as bounded, not as proven. BMC uses `smtbmc bitwuzla` or `abc bmc3` (amendment A-1). `abc bmc3` counts for a property only after it has caught the injected faults of that property. A depth below section 7 is reported as too short.
3. CFG-ID2: the same steps.
4. A failure is kept with its waveform, analyzed and reported. No property, assumption or limit is changed without a new approval.
5. Strength check on copies of the RTL: injected faults in tag, slot count, order and reservation must make a property fail.

## 10. Acceptance criteria
- CFG-MIN: every assertion proven by PDR and every cover reached.
- CFG-ID2: proven, or no violation in 40 cycles and reported as bounded.
- Every injected fault is caught, or explained.

## 11. Open questions
| ID | Question | Recommended answer |
|---|---|---|
| Q-01 | Is SymbiYosys accepted as the tool, with clocked immediate assertions? | Yes; Q3AFORMAL is not installed |
| Q-02 | Is the per-ID rule right for B (FR-01, BUG-011)? | Yes, as in REQ-FUNC-009 and DEC-015 |
| Q-03 | May ID contexts stay with simulation (FR-02)? | Yes for this step; a proof needs access to internal signals |
| Q-04 | Are the stall and progress limits accepted (FR-03)? | Yes: 2 and 20 cycles |

Approval of this plan accepts the recommended answers unless stated otherwise.

## 12. Approval record
The approval, with name, date and file digests, is in `axi2tlul_formal_approval.json`.

| Date | Approved by | What |
|---|---|---|
| 2026-12-26 | The user, in chat | This plan, its properties and the answers of section 11 |
| 2026-12-28 | The user, in chat | Amendment A-1: `abc bmc3` as a second solver for bounded checks. Reason: `smtbmc bitwuzla` reached 15 cycles for `as_r_order` and 19 for `as_r_owed` in about a day; 30 are needed. Properties, assumptions, limits and required depths are unchanged |
| 2026-12-28 | The user, in chat | Amendment A-2: helper properties on internal signals and k-induction, `axi2tlul_formal_amendment_a2.md`. Main properties, assumptions, limits and required depths are unchanged |
| 2026-12-29 | The user, in chat | Amendment A-3: helpers for the register slices of BUG-004, `axi2tlul_formal_amendment_a3.md`. Main properties, assumptions, limits and required depths are unchanged |
