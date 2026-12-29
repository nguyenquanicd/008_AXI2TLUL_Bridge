# Amendment A-3 to the formal test plan: helpers for the register slices

**Status: approved on 2026-12-29 by the user, in chat ("Fix all bugs").** The instruction followed a list of the open bugs, which said for BUG-009 that a new proof needs updated helper properties and an approval. It is part of `axi2tlul_formal_test_plan.md`.

Terms: helper = an extra assertion about internal state that supports a main property; request slice = the two-entry register stage between a request engine and the arbiter; slot = table entry of one outstanding beat.

## 1. Why
BUG-004 (DEC-028) added one request slice per direction. The helpers of amendment A-2 say that a pending request is either in the channel-A register or waits for its response. That is no longer true, because it can also be in a request slice. No proof with the helpers was possible on that RTL.

## 2. What changes
| Item | With A-2 | With A-3 |
|---|---|---|
| RTL that is checked | Before BUG-004 | With the register slices, the write-context choice of BUG-005 and the parameter check module of BUG-007 |
| Helper file | Version 1 | Version 2, listed with its digest in the approval file |
| Proof method | k-induction and `abc pdr` | Unchanged; progress uses k = 24, because its limit is 20 cycles |
| Progress properties | No helpers, bounded only | Helpers of section 4 |

Not changed: the eight main properties, the 11 assumptions, the covers, the stall and progress limits, the configurations and the required depths. The helpers still contain no assumption and drive nothing. The permission of A-2, section 5, stays valid for corrections of the helpers.

## 3. Helpers that change
| Helper | New statement |
|---|---|
| `hr_tag`, `hw_tag` | A pending slot is in exactly one place: a request slice, the channel-A register, or waiting for its response |
| `hr_slice` | The entry count and the ready rule also hold for the read request slice |
| `hc_wrq` (new) | The same two rules for the write request slice, and a stored write request has a write opcode |
| `hr_get`, `hw_put` | Requests still to come include the ones in the request slices |
| `hr_beat` | A tracked read request that has not left is preceded by as many requests as its place says |
| `hw_anew` | Write requests that have not left are in the age order of their slots and younger than every request that left. Bursts are not interleaved. While a burst is issued, the last of these requests is one of its beats; otherwise it ends its burst |
| `hw_burst` | The tracked burst may have several beats that have not left, with other requests in front of them |

## 4. Helpers for progress (new)
BUG-009 asks for a proof that there is no deadlock. These helpers are active only for `as_rd_prog` and `as_wr_prog`.

| Helper | Statement |
|---|---|
| `hc_stall` | The stall counters of the partners stay inside the approved limit |
| `hr_plen`, `hw_plen` | Stored burst lengths respect the approved limit |
| `hr_pall`, `hw_pall`, `hw_pled` | The R beats, B responses and W beats that the port models still expect are equal to the work found inside the bridge |
| `hr_lock` | When the R path is locked on a burst, a next beat of that ID is in a slot, or the engine is placing the beats of that ID |
| `hr_ptail`, `hw_ptail` | The newest slot of an ID is not the last beat exactly while the engine is placing a burst of that ID |
| `hr_ppin`, `hw_ppin` | An engine that is placing beats keeps the ID context of its burst |
| `hr_resv` | While the engine places a burst, enough slots are free for the rest of it, or all used slots belong to its ID (REQ-FUNC-020) |

## 5. Approval of the content
The approval is the instruction "Fix all bugs". The user has not reviewed the text of the helpers. A wrong helper cannot hide a bug: each helper is an assertion that has to hold as well, and none of them restricts the inputs.
