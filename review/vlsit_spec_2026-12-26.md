# Specification review of AXI2TLUL_Bridge - 2026-12-26

## 1. Summary

| Item | Value |
|---|---|
| Design | `m_vlsit_axi2tlul_top`, repository commit `592af61` |
| Specification | `spec/AXI2TLUL_Bridge_Design_Specification.md` |
| Reviewer | Claude Opus 5.6 (AI) |
| Date | 2026-12-26 |
| Verdict | Conditional, 3.2 of 5 |
| Review items | 14 |
| Items with issues | 11 |
| Potential bugs | 5 |
| Findings | 6 |
| Critical | 0 |
| High | 1 |
| Medium | 2 |
| Low | 3 |
| Waivable | 0 |
| Fixable | 5 |
| Engineer confirmed | 3 |
| Pending confirmation | 8 |

The severity rows count the findings `F-NN` only; each potential bug has its own severity in section 3.

**EN.** The specification is precise and every requirement has a test. The verdict is **Conditional** (score 3.2 of 5). There is no clock, area or power target, so the timing cannot be judged. Five statements would lead to a wrong design or a wrong system: instr_type on writes, the reset promise, the order rule of REQ-FUNC-016, the number of error pulses and the throughput limit.

**VI.** Đặc tả viết chặt chẽ, yêu cầu nào cũng có test. Kết luận: **Conditional** (điểm 3.2/5). Chưa có mục tiêu tần số, diện tích, công suất nên không đánh giá được timing. Năm phát biểu có thể dẫn tới thiết kế hoặc tích hợp sai: instr_type cho lệnh ghi, cam kết về reset, quy tắc thứ tự ở REQ-FUNC-016, số xung lỗi và cam kết thông lượng.

### Scorecard

| Area | Weight | Score | Reason |
|---|---:|---:|---|
| application_fit | 1 | 4 | Clear use and neighbours; the lock example is misleading |
| features | 1 | 4 | Complete for a TL-UL bridge |
| functions | 1.5 | 3 | Precise, except the contradiction in REQ-FUNC-016 |
| interfaces | 1.5 | 3 | Complete port and handshake rules; instr_type on Put is wrong for OpenTitan |
| clock_reset_cdc | 1.5 | 3 | Simple; the late-response promise is unsafe |
| parameters | 1 | 4 | Ranges and derived widths complete; no guard required |
| data_representation | 0.5 | 5 | Lanes, alignment and tags fully defined |
| asic_feasibility | 1.5 | 3 | Structure defined; the cut-through path is long |
| sdc_timing | 1.5 | 2 | No period and contradictory budgets |
| area_power | 1 | 1 | All targets are TBD-001 |
| performance | 1.5 | 3 | Numbers are given; the throughput limit contradicts the reservation rule |
| software_ease | 1 | 4 | No software duty; pulses need an SoC counter |
| dft | 1 | 4 | Scan rule stated; memory test left to the SoC |
| security_ras | 1 | 3 | Limits stated; no timeout |
| verification_quality | 1.5 | 4 | All 53 requirements have a test |
| documentation | 0.5 | 3 | Traceable, with six stale places |
| integration_effort | 1 | 3 | External duties listed; open assumptions |
| market_position | 1 | 3 | Reorder and bursts exceed the open bridge found; no commercial data |

### Standards

| Topic | Source | Statement | Verdict |
|---|---|---|---|
| Burst address and lanes | AXI IHI 0022H A3.4 | REQ-FUNC-003, 004 | compliant |
| Handshake dependencies | AXI IHI 0022H A3.3 | REQ-FUNC-015, REQ-IF-008 | compliant |
| Order per ID | AXI IHI 0022H A5 | REQ-FUNC-009; REQ-FUNC-016 is stricter | contradiction, PB-03 |
| Exclusive access without support | AXI IHI 0022H A7.2.5 | REQ-FUNC-011 | compliant, wording in F-02 |
| Put with instr_type | OpenTitan `tlul_err.sv`, master, read 2026-12-26 | REQ-FUNC-008 | deviation, PB-01 |
| Wrong response opcode | OpenTitan TL-UL protocol checker document | completed with SLVERR (DEC-017) | recorded deviation |

### Market comparison

**EN.** The search on 2026-12-26 gave open sources only; no commercial datasheet of an AXI to TL-UL bridge was found, so no commercial number is given.

**VI.** Tra cứu ngày 2026-12-26 chỉ cho nguồn mở, không có datasheet thương mại nên không đưa số liệu thương mại.

| Design | Public fact | This IP | Source |
|---|---|---|---|
| Kelvin `Axi2TLUL` (Chisel) | Gives reads priority; a later revision asserts that read bursts are not supported | Bursts supported, three arbitration modes | [OpenSecura repository](https://opensecura.googlesource.com/hw/kelvin/+/98e88c479e8f4f73e4b7e4a41e30b4b7f50c15ff/hdl/chisel/src/bus/Axi2TLUL.scala), search result of 2026-12-26 |
| Rocket Chip `AXI4ToTL` | Users report no reorder logic for several requests of one ID | Reorder storage per ID | [Chipyard forum, 2020](https://groups.google.com/g/chipyard/c/dGCYZZB12is), search result of 2026-12-26 |

## 2. Review items

| Item | Title | Result | Related |
|---|---|---|---|
| RI-01 | Application fit and features | issue | F-02 |
| RI-02 | Burst conversion and byte lanes | pass | none |
| RI-03 | Instruction type and user bits | issue | PB-01 |
| RI-04 | Ordering and write response | issue | PB-03 |
| RI-05 | Slot reservation and throughput | issue | PB-05 |
| RI-06 | Errors and status pulses | issue | PB-04 |
| RI-07 | Reset | issue | PB-02 |
| RI-08 | Arbitration | pass | none |
| RI-09 | Parameters and memory description | issue | F-04 |
| RI-10 | Clock, constraints and timing | issue | F-01, F-03 |
| RI-11 | Area and power | issue | F-01 |
| RI-12 | Verification plan and traceability | issue | F-04, F-05 |
| RI-13 | Software, security and fault handling | issue | F-06 |
| RI-14 | Design for test | pass | none |

### RI-01 Application fit and features

- Scope: Sections 1.1 to 1.4, FEAT-001 to FEAT-009
- Behaviour: The document names the neighbours, the traffic and the exclusions of the bridge. Bursts, narrow and unaligned transfers, several outstanding beats and per-ID order are all needed by a Linux-class core or a DMA on an OpenTitan-style fabric. One row promises support for atomic operations on a lock, but the bridge answers every exclusive access with OKAY, which means failure to an AXI master, and still performs the write.
- Expected: Each application row is served by the stated behaviour.
- Result: `issue`
- Related: F-02
- Vietnamese: Ứng dụng rõ ràng; riêng dòng FEAT-009 về lock atomic gây hiểu nhầm.

### RI-02 Burst conversion and byte lanes

- Scope: REQ-FUNC-001 to 006, section 9
- Behaviour: The specification defines the beat address with the AXI equations, aligns a_address down, and gives the lane rule for the first, the later and the FIXED beats. Boundary cases are stated: the end on a 4 KB boundary, WRAP lengths, FIXED above 16 beats and an all-zero strobe, which is forwarded. A non-contiguous partial mask is forwarded too; OpenTitan devices may reject it, and the document leaves this to the device.
- Expected: AXI IHI 0022H A3.4 and the TL-UL size and mask rules.
- Result: `pass`
- Related: none
- Vietnamese: Quy tắc chuyển burst, địa chỉ và mask đầy đủ, đúng chuẩn.

### RI-03 Instruction type and user bits

- Scope: REQ-FUNC-008, REQ-INT-001, section 18
- Behaviour: AxPROT[2] sets instr_type for both directions and the integrity bits have fixed default values. For a Get this is what OpenTitan expects. For a Put the same source library reports an error if instr_type is True. The document does not mention this case, and it does not list AxPROT[1:0] among the ignored inputs. Integrity generation is external and defined only for 32-bit data.
- Expected: User bits that the target devices accept for every request.
- Result: `issue`
- Related: PB-01
- Vietnamese: Ánh xạ AxPROT[2] đúng cho đọc, sai cho ghi đối với thiết bị OpenTitan.

### RI-04 Ordering and write response

- Scope: REQ-FUNC-009, 010, 016, 018, 019, DEC-015
- Behaviour: Responses keep their order per AXI ID and different IDs may pass each other. The B response needs the AW beat, the last W beat and the last TL-UL response. REQ-FUNC-016 adds that every earlier slot of the write table is retired, which would order all IDs. The two statements exclude each other when a slow write of one ID is followed by a fast write of another.
- Expected: One consistent ordering rule.
- Result: `issue`
- Related: PB-03
- Vietnamese: REQ-FUNC-016 mâu thuẫn với quy tắc thứ tự theo từng ID.

### RI-05 Slot reservation and throughput

- Scope: REQ-FUNC-020, REQ-PERF-001 to 005, section 13, ASM-017
- Behaviour: The first beat of a read burst waits for enough free slots for the whole burst, which removes a deadlock. A consequence is that a burst longer than half the table cannot overlap the previous one. With 16 slots and 16-beat bursts the next burst starts about two cycles late with an ideal device and later with a slow one. Section 13 still calls one beat per cycle a hard limit for every configuration with at least three slots.
- Expected: Performance numbers that the reservation rule permits.
- Result: `issue`
- Related: PB-05
- Vietnamese: Quy tắc giữ chỗ làm mất chu kỳ giữa các burst dài, trái với cam kết ở §13.

### RI-06 Errors and status pulses

- Scope: REQ-ERR-001 to 006, section 5.3, section 11
- Behaviour: Device errors map to SLVERR per read beat and once per write burst, and error data is 0. Illegal bursts never reach TL-UL and all their beats are answered. The orphan and bad-opcode cases are defined. The number of pulses for a WLAST mismatch is not stated, section 5.3 says once per illegal burst, and nothing says what happens if two events are in adjacent cycles.
- Expected: A defined number of pulses for every error.
- Result: `issue`
- Related: PB-04
- Vietnamese: Ánh xạ lỗi rõ ràng; số xung khi WLAST sai chưa được định nghĩa.

### RI-07 Reset

- Scope: REQ-RESET-001 to 003, section 7.3, DEP-006
- Behaviour: The document defines output values in reset, the first active cycle and the abort of all work. It requires a common reset with the master and the device, and then also promises that a response of the previous epoch is an orphan. That promise holds only until the tag is used again, which happens with the first new request. The two statements invite an integrator to reset the bridge alone.
- Expected: A reset rule that is safe as written.
- Result: `issue`
- Related: PB-02
- Vietnamese: Cam kết xử lý response cũ là orphan không đúng khi tag được dùng lại.

### RI-08 Arbitration

- Scope: REQ-FUNC-013, 014, 021, DEC-023
- Behaviour: Round robin gives the first tie to the read and then to the direction not granted last, so each side waits for at most one grant. Priority modes have an optional limit that bounds the wait; with the default 0 the other direction can starve, and the document says so. The word alternate in REQ-FUNC-013 is less exact than the text in brackets, because a grant without a tie also moves the pointer.
- Expected: A stated order and a stated wait bound for each mode.
- Result: `pass`
- Related: none
- Vietnamese: Ba chế độ phân xử rõ ràng, có giới hạn chờ.

### RI-09 Parameters and memory description

- Scope: Section 8, REQ-PARAM-001 to 003, MEM-001 to 003
- Behaviour: Ranges, defaults and derived widths are complete, and the storage has a clear rule against a read and a write of one word in the same cycle. The memory table describes a counter per context and three flags per slot, while the design uses an empty flag and five or six flags. There is no requirement to reject illegal values at elaboration, and the document says that it is left to the integrator.
- Expected: Tables that agree with the design.
- Result: `issue`
- Related: F-04
- Vietnamese: Bảng tham số đầy đủ; bảng bộ nhớ mô tả lệch với thiết kế.

### RI-10 Clock, constraints and timing

- Scope: Section 17, SDC, REQ-IF-002
- Behaviour: One clock, no crossing and registered outputs make the clocking simple. The input budget is stated in three ways: the IP may use up to 45 %, the external delay shall leave at least 55 %, and the SDC gives 55 % to the outside. For the ready inputs the text allows 35 % and the SDC allows 45 %. The longest register path goes from the AR slice to the write engine, which the section does not mention.
- Expected: One budget per path and a clock period.
- Result: `issue`
- Related: F-01, F-03
- Vietnamese: Ngân sách timing mâu thuẫn giữa văn bản và SDC, chưa có chu kỳ clock.

### RI-11 Area and power

- Scope: PPA-001 to PPA-003, TBD-001
- Behaviour: The document gives no frequency, area or power number and marks them as goals to be set. A structural proxy from this review for the default configuration is 1889 flip-flops and about 6900 generic gates, measured with Yosys and without a library, so it is not a mapped area. Of these, 512 flip-flops are the read data storage. No clock gating is planned, so idle power depends on the enable structure.
- Expected: Targets with library, corner and configuration.
- Result: `issue`
- Related: F-01
- Vietnamese: Chưa có mục tiêu PPA; ước lượng cấu trúc: 1889 flip-flop, khoảng 6900 cổng generic.

### RI-12 Verification plan and traceability

- Scope: Sections 16 and 19, TEST-001 to TEST-022
- Behaviour: All 53 requirements name at least one test, and the plan covers directed, random, exhaustive and static methods. The plan demands formal proof for the order, tag and slot properties, which suits this design. Some traceability entries are stale: one module name does not exist, one decision is missing from the header range, and one assumption is confirmed in one place and open in another.
- Expected: Every requirement has a test and correct links.
- Result: `issue`
- Related: F-04, F-05
- Vietnamese: 53 yêu cầu đều có test; một số liên kết truy vết đã cũ.

### RI-13 Software, security and fault handling

- Scope: Sections 11 and 18, DEC-008 to DEC-010
- Behaviour: The IP has no register, so it needs no driver or initialisation; firmware sees only SLVERR and four pulses that the SoC must capture. It is stated not to be a security boundary, and the privilege and secure bits are dropped. A device that never answers blocks its direction until reset, by a closed decision, so the system needs its own watchdog. Data of failed accesses is never forwarded.
- Expected: Clear duties for the integrator.
- Result: `issue`
- Related: F-06
- Vietnamese: Không có thanh ghi; không có timeout nên hệ thống cần watchdog riêng.

### RI-14 Design for test

- Scope: REQ-DFT-001
- Behaviour: The document forbids latches, clock gates and internal clocks or resets, so every flip-flop is accessible to scan. The storage can be a macro, for which memory test is left to the SoC wrapper. The synthesis run of this review found only flip-flops with one clock and one asynchronous reset, which agrees with the requirement. No scan or test port is defined, which is usual for a small soft IP.
- Expected: Full scan access and a named owner of memory test.
- Result: `pass`
- Related: none
- Vietnamese: Không latch, một clock, một reset; phù hợp quét scan.

## 3. Potential bugs

### PB-01 A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices

- Location: REQ-FUNC-008 (`spec/AXI2TLUL_Bridge_Design_Specification.md:138`)
- Trigger: An AXI write with AWPROT[2] = 1 (legal in AXI, uncommon) goes to a device that uses the OpenTitan tlul_err check.
- Behaviour: REQ-FUNC-008 applies the mapping AxPROT[2] = 1 to mubi4 True to every request. A designer who follows it sends a PutFullData with instr_type True. The OpenTitan library flags this as an error, the device answers d_error and the bridge returns SLVERR for a legal AXI write.
- Expected: A Put carries instr_type False (4'h9). Source: OpenTitan `hw/ip/tlul/rtl/tlul_err.sv`, signal instr_wr_err (lowRISC master, read on 2026-12-26).
- Impact: Legal writes are lost with SLVERR on every OpenTitan-style peripheral. Only masters that set AWPROT[2] on writes are affected.
- Severity: `High`
- Confidence: `FACT` for the RTL and the OpenTitan source; not simulated together
- Confirm: Directed test: write with AWPROT[2] = 1 to a model that contains the tlul_err rule; expect OKAY and changed memory.
- Verdict: `fix`
- Fix: Limit the mapping to Get requests and require mubi4 False for PutFullData and PutPartialData in REQ-FUNC-008, FEAT-009 and TEST-012; then change the RTL.
- Why: The device then sees a data write, which its integrity and access checks accept; reads keep the instruction type.
- Vietnamese: Lệnh ghi có AWPROT[2] = 1 được gửi với instr_type True. Thiết bị OpenTitan coi đó là lỗi nên trả d_error, lệnh ghi hợp lệ bị mất và AXI nhận SLVERR. Đề xuất: lệnh Put luôn mang instr_type False, sửa cả spec, RTL và check trong testbench.

### PB-02 After a reset of the bridge alone, an old response can be returned as the data of a new read

- Location: REQ-RESET-003 (`spec/AXI2TLUL_Bridge_Design_Specification.md:162`), section 7.3 (`spec/AXI2TLUL_Bridge_Design_Specification.md:399`)
- Trigger: The bridge is reset while the device keeps an outstanding request, and new traffic starts before the old response arrives.
- Behaviour: Section 7.3 item 4 promises that a response of the previous epoch has no slot. The tag rule of REQ-FUNC-007 has no epoch, and slots are reused at once, so the first new request may hold the same tag. The old response is then a legal answer to the new request.
- Expected: Section 7.3 item 4 and REQ-RESET-003 say that such a response is handled as an orphan.
- Impact: Silent wrong read data or an early write response. It cannot happen if the device is reset with the bridge, as section 7.3 item 3 and DEP-006 require.
- Severity: `Medium`
- Confidence: `FACT` from the code; not simulated
- Confirm: Directed test: reset only the bridge with one read outstanding, issue a new read, then deliver the old response.
- Verdict: `fix`
- Fix: State in REQ-RESET-003 and section 7.3 that the orphan rule holds only until the tag is reused and that a common reset is mandatory. If a bridge-only reset is needed, add a drain condition outside the IP before new traffic.
- Why: The bridge has no memory across its own reset, so only the system can guarantee that no old response is left.
- Vietnamese: Nếu chỉ reset bridge mà không reset thiết bị, tag 0 được dùng lại ngay. Response cũ mang tag 0 sẽ được trả cho lệnh đọc mới với OKAY và dữ liệu sai. An toàn khi reset chung như §7.3(3) và DEP-006 yêu cầu. Đề xuất: sửa câu chữ spec thành điều kiện bắt buộc và thêm test.

### PB-03 REQ-FUNC-016 orders all write IDs and contradicts the per-ID rule

- Location: REQ-FUNC-016 (`spec/AXI2TLUL_Bridge_Design_Specification.md:147`), REQ-FUNC-009 (`spec/AXI2TLUL_Bridge_Design_Specification.md:139`), DEC-015
- Trigger: A write of ID 1 to a slow device is followed by a write of ID 2 to a fast device.
- Behaviour: REQ-FUNC-016 allows BVALID only after every earlier slot of the write table was retired, so ID 2 must wait for ID 1. REQ-FUNC-009 and DEC-015 let different IDs return in any order, so ID 2 may answer first. The RTL and the testbench follow the second reading.
- Expected: AXI requires order only between transactions with the same ID.
- Impact: A formal property or another implementation written from REQ-FUNC-016 fails or loses the benefit of the ID contexts.
- Severity: `Medium`
- Confidence: `FACT` (both texts and `rtl/m_vlsit_axi2tlul_wr_rob.sv:165-168`)
- Confirm: Question to the owner: is the order per ID intended? The existing random test already shows B responses that pass each other.
- Verdict: `fix`
- Fix: Replace the last clause with: and every earlier beat of the same AXI ID was retired.
- Why: The requirement then states the rule that DEC-015 decided and that the design implements.
- Vietnamese: REQ-FUNC-016 đòi mọi slot ghi trước đó phải hoàn tất, tức là ép thứ tự giữa mọi ID, trái với REQ-FUNC-009 và DEC-015. RTL đang làm theo từng ID, đúng chuẩn AXI. Đề xuất sửa câu chữ của yêu cầu.

### PB-04 One write burst can raise the AXI error pulse several times, and adjacent events merge

- Location: REQ-ERR-006 (`spec/AXI2TLUL_Bridge_Design_Specification.md:171`), section 5.3 (`spec/AXI2TLUL_Bridge_Design_Specification.md:229`)
- Trigger: WLAST comes early in a burst of several beats, or an illegal write burst also has wrong WLAST values.
- Behaviour: REQ-ERR-006 asks for a pulse but gives no number. Section 5.3 says once per illegal burst. An early WLAST gives two mismatching beats, so one implementation may pulse once and another twice, and adjacent pulses join into one level.
- Expected: Section 5.3 and REQ-ERR-003: one pulse per illegal burst. REQ-ERR-006 does not state a number.
- Impact: Error counters are wrong for a faulty master. Data and responses are not affected.
- Severity: `Low`
- Confidence: `FACT` from the code; the bench checks only patterns with one mismatch
- Confirm: Directed test: 4-beat write with WLAST on beat 2, and an illegal 4-beat write without WLAST; count events and cycles.
- Verdict: `fix`
- Fix: State one event per faulty burst in REQ-ERR-006 and define how adjacent events appear on the output.
- Why: Each faulty burst then gives exactly one event, which a counter can use.
- Vietnamese: WLAST sai có thể tạo 2 xung cho một burst, burst không hợp lệ kèm WLAST sai tạo thêm xung, và các sự kiện liền nhau dính lại. Chỉ ảnh hưởng bộ đếm lỗi, không ảnh hưởng dữ liệu. Đề xuất: mỗi burst chỉ báo một lần và ghi rõ trong REQ-ERR-006.

### PB-05 The hard throughput limit cannot be met by long reads in the default configuration

- Location: Section 13 (`spec/AXI2TLUL_Bridge_Design_Specification.md:725`), REQ-PERF-003 (`spec/AXI2TLUL_Bridge_Design_Specification.md:174`), REQ-FUNC-020 (`spec/AXI2TLUL_Bridge_Design_Specification.md:151`), ASM-017 (`spec/AXI2TLUL_Bridge_Design_Specification.md:1025`)
- Trigger: Back-to-back 16-beat reads (a normal cache line or DMA burst) with the default 16 read slots.
- Behaviour: The first beat of the second burst must wait until all 16 slots are free. The last slot is released two cycles after its request even with a device that answers in the next cycle, so about two cycles are lost per burst, and k more with k extra cycles of device delay. The rate is about 16 / (18 + k) beats per cycle.
- Expected: Section 13 states one beat per cycle without bubbles between bursts as a hard limit for every configuration with at least three slots.
- Impact: About 11 % less read bandwidth with an ideal device and more with a slow one; the integrator sizes the table wrongly.
- Severity: `Medium`
- Confidence: `INFERENCE`, calculated from the code; the continuity test uses 8-beat bursts only
- Confirm: Throughput test with 16-beat reads for 16 and 32 slots and device delays from 0 to 8 cycles.
- Verdict: `fix`
- Fix: State in section 13 that back-to-back reads need PARA_NUM_RD of at least twice the burst length plus the round trip, and add a table of the expected rate. Consider 32 slots as the default.
- Why: The limit then agrees with the reservation rule that prevents the deadlock.
- Vietnamese: Với 16 slot và burst đọc 16 beat, burst sau phải chờ cả 16 slot trống nên mất khoảng 2 chu kỳ mỗi burst (nhiều hơn khi thiết bị chậm). §13 lại cam kết 1 beat/chu kỳ cho mọi cấu hình từ 3 slot. Đây là số tính từ mã, chưa mô phỏng.

## 4. Findings

**EN.** The reviewer writes `Pending`. The engineer replaces it with `Update specification`, `Fix RTL`, `Waive` or `Need more info` and fills the last three columns.

**VI.** Người review ghi `Pending`; kỹ sư quyết định và điền ba cột cuối.

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| PB-01 | High | A write with AWPROT[2] = 1 is sent as an instruction access and is rejected by OpenTitan devices | REQ-FUNC-008 (`spec/AXI2TLUL_Bridge_Design_Specification.md:138`) | fix | Fix RTL | Nguyen Quan | 2026-12-26 | Put always carries instr_type False in RTL, specification and testbench; see BUG-001, branch fix/bug-001. |
| PB-02 | Medium | After a reset of the bridge alone, an old response can be returned as the data of a new read | REQ-RESET-003 (`spec/AXI2TLUL_Bridge_Design_Specification.md:162`), section 7.3 (`spec/AXI2TLUL_Bridge_Design_Specification.md:399`) | fix | Update specification | Nguyen Quan | 2026-12-26 | Reset condition stated in REQ-RESET-003, section 7.3 and DEC-026, directed test REL-22; RTL unchanged; see BUG-002. |
| PB-03 | Medium | REQ-FUNC-016 orders all write IDs and contradicts the per-ID rule | REQ-FUNC-016 (`spec/AXI2TLUL_Bridge_Design_Specification.md:147`), REQ-FUNC-009 (`spec/AXI2TLUL_Bridge_Design_Specification.md:139`), DEC-015 | fix | Pending |  |  |  |
| PB-04 | Low | One write burst can raise the AXI error pulse several times, and adjacent events merge | REQ-ERR-006 (`spec/AXI2TLUL_Bridge_Design_Specification.md:171`), section 5.3 (`spec/AXI2TLUL_Bridge_Design_Specification.md:229`) | fix | Fix RTL | Nguyen Quan | 2026-12-26 | One o_evt_axi_err_wr pulse per faulty write burst in RTL, specification (DEC-027) and testbench; see BUG-003. |
| PB-05 | Medium | The hard throughput limit cannot be met by long reads in the default configuration | Section 13 (`spec/AXI2TLUL_Bridge_Design_Specification.md:725`), REQ-PERF-003 (`spec/AXI2TLUL_Bridge_Design_Specification.md:174`), REQ-FUNC-020 (`spec/AXI2TLUL_Bridge_Design_Specification.md:151`), ASM-017 (`spec/AXI2TLUL_Bridge_Design_Specification.md:1025`) | fix | Pending |  |  |  |
| F-01 | High | No clock, library, area or power target (TBD-001) | `spec/AXI2TLUL_Bridge_Design_Specification.md:733-735`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1033` | fix | Pending |  |  |  |
| F-02 | Medium | FEAT-009 suggests that a lock works, but an exclusive access never succeeds | `spec/AXI2TLUL_Bridge_Design_Specification.md:92`, `spec/AXI2TLUL_Bridge_Design_Specification.md:141`, DEC-008 | fix | Pending |  |  |  |
| F-03 | Medium | The timing budgets of section 17 and the SDC contradict each other | `spec/AXI2TLUL_Bridge_Design_Specification.md:870-873`, `sdc/axi2tlul_bridge.sdc:17-20` | fix | Pending |  |  |  |
| F-04 | Low | Several statements are out of date | `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, `spec/AXI2TLUL_Bridge_Design_Specification.md:666`, `spec/AXI2TLUL_Bridge_Design_Specification.md:702-703`, `spec/AXI2TLUL_Bridge_Design_Specification.md:972`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1042` | fix | Pending |  |  |  |
| F-05 | Low | Thirteen assumptions still wait for confirmation | `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, section 20 | fix | Pending |  |  |  |
| F-06 | Low | No timeout: a silent device blocks its direction until reset | `spec/AXI2TLUL_Bridge_Design_Specification.md:919`, DEC-010 | none | Pending |  |  |  |

### F-01 No clock, library, area or power target (TBD-001)

- Severity: `High`
- Evidence: `spec/AXI2TLUL_Bridge_Design_Specification.md:733-735`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1033`
- Assessment: FACT: every PPA entry is TBD-001. Timing, area and power cannot be judged, and the SDC stops without a period. This review measured 84 generic logic levels (see implementation review F-01), so the target decides whether the pipeline must change.
- Verdict: `fix`
- Fix: Set the target frequency, technology, corner and the reference configuration before RTL freeze.
- Why: The latency requirement and the pipeline structure depend on this number.
- Vietnamese: Chưa có tần số, thư viện, diện tích, công suất mục tiêu. Đường logic dài 84 mức nên con số này quyết định có phải đổi pipeline hay không.

### F-02 FEAT-009 suggests that a lock works, but an exclusive access never succeeds

- Severity: `Medium`
- Evidence: `spec/AXI2TLUL_Bridge_Design_Specification.md:92`, `spec/AXI2TLUL_Bridge_Design_Specification.md:141`, DEC-008
- Assessment: FACT: an exclusive access always gets OKAY, which AXI A7.2.5 defines as no exclusive support, and the write is still performed. INFERENCE: a RISC-V core that maps LR/SC to exclusive accesses would retry for ever, and the memory already changed. The decision itself is closed; only the application text is misleading.
- Verdict: `fix`
- Fix: State that locks behind this bridge are not supported and that software or the interconnect must keep exclusive accesses away.
- Why: The integrator then does not place lock variables behind the bridge.
- Vietnamese: Truy cập exclusive luôn nhận OKAY, tức là thất bại, nhưng lệnh ghi vẫn được thực hiện. Dòng ứng dụng nói về lock atomic làm người tích hợp hiểu sai; cần ghi rõ là không hỗ trợ.

### F-03 The timing budgets of section 17 and the SDC contradict each other

- Severity: `Medium`
- Evidence: `spec/AXI2TLUL_Bridge_Design_Specification.md:870-873`, `sdc/axi2tlul_bridge.sdc:17-20`
- Assessment: FACT: the IP may use 45 % of the period, but the text and the SDC comment say that the outside leaves 55 % to the IP, while the SDC value gives 55 % to the outside. The ready inputs have a 35 % budget in the text and 45 % in the SDC, which calls it a first estimate. The SDC is also described as still to be delivered.
- Verdict: `fix`
- Fix: Choose one split, write it as external delay and internal budget for each group, and use separate SDC lines for the ready inputs.
- Why: The timing run then checks the numbers that the specification promises.
- Vietnamese: Văn bản, chú thích SDC và giá trị SDC cho ba cách chia khác nhau (45 % hay 55 %); READY ghi 35 % nhưng SDC cho 45 %.

### F-04 Several statements are out of date

- Severity: `Low`
- Evidence: `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, `spec/AXI2TLUL_Bridge_Design_Specification.md:666`, `spec/AXI2TLUL_Bridge_Design_Specification.md:702-703`, `spec/AXI2TLUL_Bridge_Design_Specification.md:972`, `spec/AXI2TLUL_Bridge_Design_Specification.md:1042`
- Assessment: FACT: slot 0 is released at the end of c3, not c4. The memory table names a count and three flags. REQ-RTL-002 traces to m_vlsit_axi2tlul_ram_macro, which does not exist. The header stops at DEC-023 although DEC-024 exists. ASM-018 is confirmed but still in an open group. AxPROT[1:0] is not in the list of ignored inputs.
- Verdict: `fix`
- Fix: Correct the six places in the next revision.
- Why: The document then matches the design and its own decision log.
- Vietnamese: Sáu chỗ mô tả đã cũ: thời điểm giải phóng slot, bảng bộ nhớ, tên module truy vết, phạm vi DEC, ASM-018, AxPROT[1:0].

### F-05 Thirteen assumptions still wait for confirmation

- Severity: `Low`
- Evidence: `spec/AXI2TLUL_Bridge_Design_Specification.md:17`, section 20
- Assessment: FACT: the header lists ASM-002, ASM-004 and ASM-006 to ASM-017 as choices of the author. Four of them change visible behaviour: d_ready always 1, orphan handling, length from AWLEN and the slot reservation.
- Verdict: `fix`
- Fix: Confirm or change the four visible ones first (ASM-002, 004, 012, 017), then close the rest.
- Why: The RTL already depends on them, so a late change costs a design change.
- Vietnamese: Các giả định của tác giả chưa được xác nhận; nên chốt trước bốn giả định ảnh hưởng hành vi: ASM-002, 004, 012, 017.

### F-06 No timeout: a silent device blocks its direction until reset

- Severity: `Low`
- Evidence: `spec/AXI2TLUL_Bridge_Design_Specification.md:919`, DEC-010
- Assessment: FACT: this is a closed decision and is documented. It is recorded so that the SoC plans a watchdog. A bridge-only reset is not a safe recovery (PB-02).
- Verdict: `none`
- Vietnamese: Không có timeout theo quyết định DEC-010. Chỉ ghi nhận để SoC có watchdog; không cần sửa.

## 5. Actions

| Action | Owner | Blocks sign-off |
|---|---|---|
| Set frequency, library and area targets (F-01) | specification | yes |
| Correct REQ-FUNC-008 for Put (PB-01) | specification | yes |
| Correct REQ-FUNC-016 and REQ-RESET-003 (PB-03, PB-02) | specification | yes |
| Align section 13 with REQ-FUNC-020 (PB-05) | specification | yes |
| One timing budget in text and SDC (F-03) | SDC/timing | yes |
| Confirm the four visible assumptions first (F-05) | specification | yes |
| Pulse count, lock example, stale text (PB-04, F-02, F-04) | specification | no |

### Review of the review

**EN.** Gate: `RESULT: PASS`, waivers 0 of 10, no Critical. All 11 entries were traced to their source. The deterministic sample was read again by the same reviewer, so it is not an independent audit: false positives 0 of 2, false negatives cannot be measured this way.

**VI.** Gate đạt, không có waiver. Mẫu kiểm tra lại do chính người review đọc lại nên không phải kiểm toán độc lập.

| Sampled | Title | Result |
|---|---|---|
| F-02 | FEAT-009 suggests that a lock works, but an exclusive access never succeeds | tp |
| F-06 | No timeout: a silent device blocks its direction until reset | tp |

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
