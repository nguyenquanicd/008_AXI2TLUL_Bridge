# axi2tlul_bridge - Bug Report - spec_review

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_axi2tlul_bridge_spec_review.md` |
| IP | AXI2TLUL_Bridge |
| Top module and RTL baseline | `m_vlsit_axi2tlul_top`, commit `592af61` |
| Version | draft specification of commit `592af61` |
| Date | 2026-12-26 |
| Author | Claude Opus 5.6 (AI) |
| Evidence documents | `review/vlsit_impl_2026-12-26.md`, `review/vlsit_spec_2026-12-26.md` |

**How to read this report.** It holds the bugs found by the step `spec_review`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-011 | REQ-FUNC-016 orders all write IDs and contradicts the per-ID rule | Medium | Specification defect | Update document | Update document | Closed |
| BUG-012 | The hard throughput limit cannot be met by long reads in the default configuration | Medium | Specification defect | Update document | Update document | Closed |
| BUG-013 | No clock, library, area or power target (TBD-001) | High | Specification ambiguity | Need more info | Waive | Closed |
| BUG-014 | FEAT-009 suggests that a lock works, but an exclusive access never succeeds | Medium | Specification defect | Update document | Update document | Closed |
| BUG-015 | The timing budgets of section 17 and the SDC contradict each other | Medium | Constraint defect | Fix SDC | Fix SDC | Fixed - awaiting regression |
| BUG-016 | Several statements are out of date | Low | Specification defect | Update document | Update document | Closed |
| BUG-017 | Thirteen assumptions still wait for confirmation | Low | Specification ambiguity | Need more info | Update document | Closed |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 7 |
| Critical | 0 |
| High | 1 |
| Medium | 4 |
| Low | 2 |
| Pending confirmation | 0 |
| Engineer confirmed | 7 |
| Closed | 6 |

## 3. Bugs

### BUG-011 REQ-FUNC-016 orders all write IDs and contradicts the per-ID rule

| Field | Value |
|---|---|
| ID | BUG-011 |
| Title | REQ-FUNC-016 orders all write IDs and contradicts the per-ID rule |
| Source ID | vlsit_spec_2026-12-26.md#PB-03 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | specification review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | A write of ID 1 to a slow device is followed by a write of ID 2 to a fast device. |
| Symptom | REQ-FUNC-016 allows BVALID only after every earlier slot of the write table was retired, so ID 2 must wait for ID 1. REQ-FUNC-009 and DEC-015 let different IDs return in any order, so ID 2 may answer first. The RTL and the testbench follow the second reading. |
| Expected | AXI requires order only between transactions with the same ID. |
| Root-cause analysis | The clause at `spec/AXI2TLUL_Bridge_Design_Specification.md:147` was not updated when the ID contexts were introduced |
| Evidence | REQ-FUNC-016 (`spec/AXI2TLUL_Bridge_Design_Specification.md:147`), REQ-FUNC-009 (`spec/AXI2TLUL_Bridge_Design_Specification.md:139`), DEC-015 |
| Classification | Specification defect |
| Confidence | FACT (both texts and rtl/m_vlsit_axi2tlul_wr_rob.sv:165-168) |
| Severity | Medium. A formal property or another implementation written from REQ-FUNC-016 fails or loses the benefit of the ID contexts. |
| Proposed action | Update document: Replace the last clause with: and every earlier beat of the same AXI ID was retired. Confirm with: Question to the owner: is the order per ID intended? The existing random test already shows B responses that pass each other. |
| Conclusion | REQ-FUNC-016 orders all write IDs and contradicts the per-ID rule. Proposed: Update document. VI: REQ-FUNC-016 đòi mọi slot ghi trước đó phải hoàn tất, tức là ép thứ tự giữa mọi ID, trái với REQ-FUNC-009 và DEC-015. RTL đang làm theo từng ID, đúng chuẩn AXI. Đề xuất sửa câu chữ của yêu cầu. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `spec/AXI2TLUL_Bridge_Design_Specification.md`, version 0.1, text of 2026-12-29: REQ-FUNC-016 now asks for the order per AXI ID only, as AXI, REQ-FUNC-009 and DEC-015 do. No RTL change. |
| Status | Closed |

### BUG-012 The hard throughput limit cannot be met by long reads in the default configuration

| Field | Value |
|---|---|
| ID | BUG-012 |
| Title | The hard throughput limit cannot be met by long reads in the default configuration |
| Source ID | vlsit_spec_2026-12-26.md#PB-05 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | specification review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Back-to-back 16-beat reads (a normal cache line or DMA burst) with the default 16 read slots. |
| Symptom | The first beat of the second burst must wait until all 16 slots are free. The last slot is released two cycles after its request even with a device that answers in the next cycle, so about two cycles are lost per burst, and k more with k extra cycles of device delay. The rate is about 16 / (18 + k) beats per cycle. |
| Expected | Section 13 states one beat per cycle without bubbles between bursts as a hard limit for every configuration with at least three slots. |
| Root-cause analysis | The reservation at `spec/AXI2TLUL_Bridge_Design_Specification.md:151` was added after the performance text at `spec/AXI2TLUL_Bridge_Design_Specification.md:725` |
| Evidence | Section 13 (`spec/AXI2TLUL_Bridge_Design_Specification.md:725`), REQ-PERF-003 (`spec/AXI2TLUL_Bridge_Design_Specification.md:174`), REQ-FUNC-020 (`spec/AXI2TLUL_Bridge_Design_Specification.md:151`), ASM-017 (`spec/AXI2TLUL_Bridge_Design_Specification.md:1025`) |
| Classification | Specification defect |
| Confidence | INFERENCE, calculated from the code; the continuity test uses 8-beat bursts only |
| Severity | Medium. About 11 % less read bandwidth with an ideal device and more with a slow one; the integrator sizes the table wrongly. |
| Proposed action | Update document: State in section 13 that back-to-back reads need PARA_NUM_RD of at least twice the burst length plus the round trip, and add a table of the expected rate. Consider 32 slots as the default. Confirm with: Throughput test with 16-beat reads for 16 and 32 slots and device delays from 0 to 8 cycles. |
| Conclusion | The hard throughput limit cannot be met by long reads in the default configuration. Proposed: Update document. VI: Với 16 slot và burst đọc 16 beat, burst sau phải chờ cả 16 slot trống nên mất khoảng 2 chu kỳ mỗi burst (nhiều hơn khi thiết bị chậm). §13 lại cam kết 1 beat/chu kỳ cho mọi cấu hình từ 3 slot. Đây là số tính từ mã, chưa mô phỏng. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `spec/AXI2TLUL_Bridge_Design_Specification.md`, version 0.1, text of 2026-12-29: section 13 gives the slot rule and a table of the rates. Consecutive reads have no gap when `PARA_NUM_RD` is at least L + 3 + k. The testbench task `burst_rate` (REL-28) measures the table; every request time agrees. The default of 16 slots is kept, 32 slots are named as the choice for a stream of 16-beat reads. |
| Status | Closed |

### BUG-013 No clock, library, area or power target (TBD-001)

| Field | Value |
|---|---|
| ID | BUG-013 |
| Title | No clock, library, area or power target (TBD-001) |
| Source ID | vlsit_spec_2026-12-26.md#F-01 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | specification review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `spec/AXI2TLUL_Bridge_Design_Specification.md:733-735`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1033` |
| Symptom | FACT: every PPA entry is TBD-001. Timing, area and power cannot be judged, and the SDC stops without a period. This review measured 84 generic logic levels (see implementation review F-01), so the target decides whether the pipeline must change. |
| Expected | After the change: The latency requirement and the pipeline structure depend on this number. |
| Root-cause analysis | The decision is open at `spec/AXI2TLUL_Bridge_Design_Specification.md:1033` |
| Evidence | `spec/AXI2TLUL_Bridge_Design_Specification.md:733-735`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1033` |
| Classification | Specification ambiguity |
| Confidence | FACT (see the assessment) |
| Severity | High. No clock, library, area or power target (TBD-001). |
| Proposed action | Need more info: Set the target frequency, technology, corner and the reference configuration before RTL freeze. |
| Conclusion | No clock, library, area or power target (TBD-001). Proposed: Need more info. Update 2026-12-28: the requester set the clock target to 800 MHz; library, corner, area and power targets are still open. VI: Chưa có tần số, thư viện, diện tích, công suất mục tiêu. Đường logic dài 84 mức nên con số này quyết định có phải đổi pipeline hay không. Update 2026-12-29: waived by the engineer. VI: Kỹ sư chấp nhận bỏ qua vì không có thư viện mục tiêu. |
| Engineer Confirmation | Waive |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | Waiver WVR-001: the engineer has no library target and asked to ignore this point (chat, 2026-12-29). The clock target is 800 MHz. The timing evidence is the estimate with the generated library in `synth/timing_report.md`; it is not sign-off. TBD-001 of the specification is marked as waived. No RTL change. |
| Status | Closed |

### BUG-014 FEAT-009 suggests that a lock works, but an exclusive access never succeeds

| Field | Value |
|---|---|
| ID | BUG-014 |
| Title | FEAT-009 suggests that a lock works, but an exclusive access never succeeds |
| Source ID | vlsit_spec_2026-12-26.md#F-02 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | specification review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `spec/AXI2TLUL_Bridge_Design_Specification.md:92`, `spec/AXI2TLUL_Bridge_Design_Specification.md:141`, DEC-008 |
| Symptom | FACT: an exclusive access always gets OKAY, which AXI A7.2.5 defines as no exclusive support, and the write is still performed. INFERENCE: a RISC-V core that maps LR/SC to exclusive accesses would retry for ever, and the memory already changed. The decision itself is closed; only the application text is misleading. |
| Expected | After the change: The integrator then does not place lock variables behind the bridge. |
| Root-cause analysis | The application row at `spec/AXI2TLUL_Bridge_Design_Specification.md:92` does not match DEC-008 |
| Evidence | `spec/AXI2TLUL_Bridge_Design_Specification.md:92`, `spec/AXI2TLUL_Bridge_Design_Specification.md:141`, DEC-008 |
| Classification | Specification defect |
| Confidence | FACT (see the assessment) |
| Severity | Medium. FEAT-009 suggests that a lock works, but an exclusive access never succeeds. |
| Proposed action | Update document: State that locks behind this bridge are not supported and that software or the interconnect must keep exclusive accesses away. |
| Conclusion | FEAT-009 suggests that a lock works, but an exclusive access never succeeds. Proposed: Update document. VI: Truy cập exclusive luôn nhận OKAY, tức là thất bại, nhưng lệnh ghi vẫn được thực hiện. Dòng ứng dụng nói về lock atomic làm người tích hợp hiểu sai; cần ghi rõ là không hỗ trợ. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `spec/AXI2TLUL_Bridge_Design_Specification.md`, version 0.1, text of 2026-12-29: FEAT-009 and section 6.3 say that locks built on exclusive accesses do not work behind the bridge, and that software or the interconnect has to keep such accesses away. |
| Status | Closed |

### BUG-015 The timing budgets of section 17 and the SDC contradict each other

| Field | Value |
|---|---|
| ID | BUG-015 |
| Title | The timing budgets of section 17 and the SDC contradict each other |
| Source ID | vlsit_spec_2026-12-26.md#F-03 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | specification review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `spec/AXI2TLUL_Bridge_Design_Specification.md:870-873`, `sdc/axi2tlul_bridge.sdc:17-20` |
| Symptom | FACT: the IP may use 45 % of the period, but the text and the SDC comment say that the outside leaves 55 % to the IP, while the SDC value gives 55 % to the outside. The ready inputs have a 35 % budget in the text and 45 % in the SDC, which calls it a first estimate. The SDC is also described as still to be delivered. |
| Expected | After the change: The timing run then checks the numbers that the specification promises. |
| Root-cause analysis | The value at `sdc/axi2tlul_bridge.sdc:20` disagrees with the comment at `sdc/axi2tlul_bridge.sdc:17` |
| Evidence | `spec/AXI2TLUL_Bridge_Design_Specification.md:870-873`, `sdc/axi2tlul_bridge.sdc:17-20` |
| Classification | Constraint defect |
| Confidence | FACT (see the assessment) |
| Severity | Medium. The timing budgets of section 17 and the SDC contradict each other. |
| Proposed action | Fix SDC: Choose one split, write it as external delay and internal budget for each group, and use separate SDC lines for the ready inputs. |
| Conclusion | The timing budgets of section 17 and the SDC contradict each other. Proposed: Fix SDC. VI: Văn bản, chú thích SDC và giá trị SDC cho ba cách chia khác nhau (45 % hay 55 %); READY ghi 35 % nhưng SDC cho 45 %. |
| Engineer Confirmation | Fix SDC |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `sdc/axi2tlul_bridge.sdc` and section 17 of the specification use one split: request and response inputs 55 % outside and 45 % inside, ready inputs 65 % and 35 %, outputs 40 % and 60 %. The timing estimate ran without a constraint warning other than the reset, which is an exception by intent. `min`, `base` and `wide` meet 800 MHz, `wide` with 0.028 ns of slack (`synth/timing_report.md`). Not committed yet (branch `fix/open-bugs`). |
| Status | Fixed - awaiting regression |

### BUG-016 Several statements are out of date

| Field | Value |
|---|---|
| ID | BUG-016 |
| Title | Several statements are out of date |
| Source ID | vlsit_spec_2026-12-26.md#F-04 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | specification review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, `spec/AXI2TLUL_Bridge_Design_Specification.md:666`, `spec/AXI2TLUL_Bridge_Design_Specification.md:702-703`, `spec/AXI2TLUL_Bridge_Design_Specification.md:972`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1042` |
| Symptom | FACT: slot 0 is released at the end of c3, not c4. The memory table names a count and three flags. REQ-RTL-002 traces to m_vlsit_axi2tlul_ram_macro, which does not exist. The header stops at DEC-023 although DEC-024 exists. ASM-018 is confirmed but still in an open group. AxPROT[1:0] is not in the list of ignored inputs. |
| Expected | After the change: The document then matches the design and its own decision log. |
| Root-cause analysis | Text not updated after RTL changes, for example `spec/AXI2TLUL_Bridge_Design_Specification.md:972` |
| Evidence | `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, `spec/AXI2TLUL_Bridge_Design_Specification.md:666`, `spec/AXI2TLUL_Bridge_Design_Specification.md:702-703`, `spec/AXI2TLUL_Bridge_Design_Specification.md:972`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1042` |
| Classification | Specification defect |
| Confidence | FACT (see the assessment) |
| Severity | Low. Several statements are out of date. |
| Proposed action | Update document: Correct the six places in the next revision. |
| Conclusion | Several statements are out of date. Proposed: Update document. VI: Sáu chỗ mô tả đã cũ: thời điểm giải phóng slot, bảng bộ nhớ, tên module truy vết, phạm vi DEC, ASM-018, AxPROT[1:0]. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `spec/AXI2TLUL_Bridge_Design_Specification.md`, version 0.1, text of 2026-12-29: the six places are corrected (slot release time, memory table, trace of REQ-RTL-002, range of the decisions, ASM-018, AxPROT[1:0]). |
| Status | Closed |

### BUG-017 Thirteen assumptions still wait for confirmation

| Field | Value |
|---|---|
| ID | BUG-017 |
| Title | Thirteen assumptions still wait for confirmation |
| Source ID | vlsit_spec_2026-12-26.md#F-05 |
| Found on | 2026-12-26 |
| Level | review |
| Found by | specification review, item analysis |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Inspect `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, section 20 |
| Symptom | FACT: the header lists ASM-002, ASM-004 and ASM-006 to ASM-017 as choices of the author. Four of them change visible behaviour: d_ready always 1, orphan handling, length from AWLEN and the slot reservation. |
| Expected | After the change: The RTL already depends on them, so a late change costs a design change. |
| Root-cause analysis | Open rows in section 20 of `spec/AXI2TLUL_Bridge_Design_Specification.md` |
| Evidence | `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, section 20 |
| Classification | Specification ambiguity |
| Confidence | FACT (see the assessment) |
| Severity | Low. Thirteen assumptions still wait for confirmation. |
| Proposed action | Need more info: Confirm or change the four visible ones first (ASM-002, 004, 012, 017), then close the rest. |
| Conclusion | Thirteen assumptions still wait for confirmation. Proposed: Need more info. VI: Các giả định của tác giả chưa được xác nhận; nên chốt trước bốn giả định ảnh hưởng hành vi: ASM-002, 004, 012, 017. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | The engineer accepted all 13 assumptions in chat on 2026-12-29 ("Accept all 13"). `spec/AXI2TLUL_Bridge_Design_Specification.md`, version 0.1, text of 2026-12-29: section 20 records the confirmation for each. No design change. ASM-010 (user field width) is still to be checked against the `top_pkg` of the target SoC at integration. |
| Status | Closed |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.
