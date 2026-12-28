# Amendment A-2 to the formal test plan: helper properties

**Status: approved on 2026-12-28 by the user, in chat ("Approve A-2"), with the permission of section 5.** It is part of `axi2tlul_formal_test_plan.md`.

Terms: helper = an extra assertion about internal state that supports a main property; k-induction = a proof for all time: the property holds in the first k cycles, and k good cycles are always followed by another good one.

## 1. Why
Seen only from the ports, five checks do not finish. Both bounded solvers slow down several times per extra cycle at about the same depth.

| Property | Configuration | Clean up to cycle | Depth needed |
|---|---|---|---|
| `as_r_order` | CFG-MIN | 14 | 30 |
| `as_r_owed` | CFG-MIN | 18 | 30 |
| `as_b_order` | CFG-MIN | 13 | 30 |
| `as_tag`, `as_cnt` | CFG-ID2 | 13 | 20 |

## 2. What changes
| Item | Now | With A-2 |
|---|---|---|
| Property files | `axi2tlul_formal.sv` | The same file, unchanged, plus `axi2tlul_formal_helpers.sv` |
| Internal signals | Not used | Read by the helpers only. The eight main properties still read ports only |
| Proof method | `abc pdr` | Also k-induction (`smtbmc bitwuzla`, k from 1 to 5), and `abc pdr` with the helpers |
| Properties proven this way | - | The five checks above, then `as_r_order`, `as_r_owed`, `as_b_order`, `as_b_owed` on CFG-ID2 |

Not changed: the eight main properties, the 11 assumptions, the covers, the stall and progress limits, the configurations, the required depths and the RTL. `as_rd_prog` and `as_wr_prog` keep their bounded result.

## 3. Why this cannot hide a bug
- The helpers contain no assumption and drive nothing. They keep one record of their own, the age order of the slots.
- A main property and its helpers are proven together in one run. The run passes only when every one of them holds, so a wrong helper makes it fail.
- The strength check already done on the main properties stays valid, because those properties do not change.

## 4. The helpers
Number of helpers in a run: 25 for `as_tag` and `as_cnt`, 19 for the read properties, 23 for the write properties.

| Helper | Statement |
|---|---|
| `hr_table.h_flags`, `hw_table.h_flags` | A busy slot is either pending or done; a free slot is not pending |
| `*.h_free` | The free counter equals the number of free slots |
| `*.h_old` | The age relation is a strict total order of the busy slots |
| `*.h_id`, `*.h_own` | No two active contexts hold the same ID; every busy slot belongs to an active context |
| `*.h_head`, `*.h_tail`, `*.h_link` | Head, tail and links of a context follow the age order of its slots |
| `hc_areg` | A request in the channel-A register has a legal opcode and a tag of its direction |
| `hr_tag`, `hw_tag` | A slot is pending exactly while its request is in the channel-A register or waits for its response, never both |
| `hr_cnt`, `hw_cnt` | The two port models of waiting requests agree |
| `hr_slice`, `hw_slice`, `hr_state`, `hw_state` | The input slices hold at most two entries; the engines stay in legal states |
| `hr_len`, `hw_len` | Stored burst lengths respect `am_len` |
| `hr_gen` | An error beat of an illegal burst is done and marked as an error |
| `hr_owed` | R beats owed = beats in the R register, prefetch stage, slots, engine and slice |
| `hr_get`, `hw_put`, `hw_led` | Requests and W beats still to come = beats in the channel-A register, engine and slices |
| `hr_idle`, `hw_idle` | The models of the tracked burst are clear before tracking starts |
| `hr_beat` | The tracked R beat is at the place that its position gives, with the right data, error, last flag and tag |
| `hw_ctx`, `hw_pin` | The sticky error is clear between bursts; an issuing engine keeps its context |
| `hw_anew` | While a burst is issued, a write request in the channel-A register is its newest beat |
| `hw_owed` | B responses owed = bursts in the B register, slots, engine and slice |
| `hw_wbeat` | The W beats missing for the tracked burst match the engine and the slices |
| `hw_burst` | The tracked write burst is at the place that its position gives, with the right slots and merged error |

## 5. When a run does not pass
| Case | Meaning | Action |
|---|---|---|
| A main property fails from reset | A real violation | Keep the waveform, record a bug, stop |
| A helper fails from reset | The helper is wrong, or the RTL has a bug | Compare the waveform with the specification first. A bug is recorded; only a wrong helper is corrected |
| Only the induction step fails | A helper is missing or too weak | Add or strengthen a helper |

**Permission given:** helpers may be corrected, added or removed without a new approval for each edit, because each version is proven in full. Every version that counts is listed with its digest in the approval file and the report. Any change of a main property, assumption, limit, configuration or the RTL still needs a new approval.

## 6. Limits
- The helpers follow the slot tables, engines and slices of the RTL and must be updated when that logic changes.
- They support the flip-flop read storage (`PARA_STORE_MACRO` = 0) used in both configurations.
- A result holds for the two configurations of the plan, not for larger parameter values.
- The helpers are a first version. They load with the RTL in both configurations, but some may need correction (section 5).
- One hour per run. A property that still does not finish is reported with the depth that was reached.
