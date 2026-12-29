# 008_AXI2TLUL_Bridge

## IP overview and status

Bridge from AXI4 transactions to the TileLink-UL (TL-UL) protocol.

**Status (2026-11-29):** the specification (v0.1 draft) passes `vlsit_spec_tool.py check`. The RTL has 11 files: the VLSIT rule check passes with no warning, and Verilator `-Wall` lint gives no warning in three configurations. The simulation regression passes for 11 configurations with 3 seeds each, the 19 waveform scenarios match the figures of the specification, and 20 of 20 injected bugs are caught. Not run: formal proof, STA, synthesis, coverage; clock-domain and reset-domain crossing checks do not apply (one clock, one reset). Review report: `review/axi2tlul_review_2026-11-29.md`.

**Update (2026-12-26, BUG-001):** a TL-UL Put now always carries `instr_type` False and AWPROT is ignored, because OpenTitan devices reject a Put marked as an instruction access; ARPROT[2] still sets `instr_type` of a Get. With the fix the regression passes for 11 configurations with 3 seeds each, the 19 waveform scenarios match, and 21 of 21 injected bugs are caught. Bugs: `spec/VLSIT_AXI2TLUL_BRIDGE_BUG_REPORT.md`.

**Update (2026-12-26, BUG-003, DEC-027):** `o_evt_axi_err_wr` is 1 for one cycle per faulty write burst, also when WLAST is wrong on several beats. Count the cycles in which a status output is 1, not its rising edges. Full run of 2026-12-26 with the stronger testbench of BUG-008: 33/33 regression runs PASS (11 configurations, seeds 1 to 3); 19/19 waveform scenarios MATCH; 29/29 injected bugs caught.

**Update (2026-12-29, BUG-004, DEC-028):** the target is 800 MHz. The bridge now registers its AXI request inputs and has a request slice per direction before the arbiter. The first TL-UL request appears 3 cycles after the AXI handshake (before: 1), and full rate needs at least 4 slots per direction (before: 3). An estimate with a generated library meets 800 MHz for up to 32 read and 16 write slots, not for 128 slots; it is not sign-off (`synth/timing_report.md`). 33/33 regression runs PASS, 19/19 waveform scenarios MATCH, 33/33 injected bugs caught. Coverage: `coverage/coverage_report.md`. Formal: `verification/docs/axi2tlul_formal_report.md`.

**Update (2026-12-29, BUG-005 to BUG-016):** an illegal parameter value now stops the build and the tool names the parameter (`m_vlsit_axi2tlul_param_chk`). Unique tags, slot count, order per ID and absence of deadlock are proven by formal verification for the current RTL, on two small configurations (bursts of 1 to 4 beats for order and deadlock, partner stalls of at most 2 cycles). The SDC gives the ready inputs 35 % of the period, as the specification says; the estimate still meets 800 MHz, for `wide` with 0.028 ns of margin. For consecutive reads without a gap, `PARA_NUM_RD` has to be at least burst beats + 3 + extra device cycles: the default of 16 slots gives 0.80 beats per cycle for 16-beat reads, 32 slots give 1.00. Locks built on exclusive accesses do not work behind the bridge.

**Update (2026-12-30, tests only, RTL unchanged):** two directed tests close the last open collision cases of the specification: a device error together with a wrong response opcode (COL-011), and a stray response for a slot that is allocated at the same edge (COL-014). 33/33 regression runs PASS, 19/19 waveform scenarios MATCH, 38/38 injected bugs caught. Coverage was measured again: `coverage/coverage_report.md`.

**Integration condition (BUG-002, DEC-026):** reset the AXI Manager, the bridge and the TL-UL device together. After a reset of the bridge alone, send no new AXI request until the device has answered every request from before the reset; otherwise an old response can be returned as the data of a new read.

## Standard directory structure

~~~text
<IP>/
├── README.md             Overall IP description and current status
├── LICENSE               Usage terms and retained upstream notices
├── spec/
│   ├── README.md          Index of key specifications, registers, and figures
│   └── figures/           Block diagrams, waveforms, and specification figures
├── rtl/                   Active synthesizable RTL; the sole filelist is filelist.f
├── lint/                  Lint setup and retained lint evidence
├── cdc/                   Clock-domain-crossing analysis and reports
├── rdc/                   Reset-domain-crossing analysis and reports
├── sdc/                   Timing constraints and timing collateral
├── syn/                   Synthesis setup and evidence
├── research/              Source research and external references
├── verification/          Exactly five direct categories
│   ├── docs/              Flat folder for plans, reports, and documentation
│   ├── tests/             Reusable testcase sources and generators
│   ├── models/            Independent reference models
│   ├── env/               Testbench, BFMs, scripts, and configuration
│   └── sim/               Isolated runs and preserved run archives
├── review/
│   ├── reference/         Supporting review evidence
│   └── *.md               One Markdown report per review step
└── archive/               Historical source snapshots and inactive collateral
~~~

000_Common is a shared-library exception and does not use this per-IP layout. Existing self-contained simulation workspaces remain atomic under verification/sim/ where moving their internal files would invalidate recorded run inputs or relative-path assumptions. formal/ is used when a standalone formal environment can be separated safely; otherwise formal collateral remains inside that self-contained verification package.

## Tổng quan IP và trạng thái

Bridge from AXI4 transactions to the TileLink-UL (TL-UL) protocol.

**Trạng thái (2026-11-29):** đặc tả (bản nháp v0.1) qua `vlsit_spec_tool.py check`. RTL có 11 file: rule check VLSIT không có cảnh báo, lint Verilator `-Wall` không có cảnh báo ở ba cấu hình. Regression mô phỏng pass 11 cấu hình, mỗi cấu hình 3 seed; 19 waveform scenario khớp hình của đặc tả; bắt được 20 trên 20 lỗi cài vào. Chưa chạy: formal, STA, synthesis, coverage; kiểm tra crossing clock và reset không áp dụng (một clock, một reset). Báo cáo review: `review/axi2tlul_review_2026-11-29.md`.

**Cập nhật (2026-12-26, BUG-001):** lệnh Put trên TL-UL luôn mang `instr_type` False và AWPROT bị bỏ qua, vì thiết bị OpenTitan từ chối lệnh Put được đánh dấu là truy cập lệnh; ARPROT[2] vẫn quyết định `instr_type` của lệnh Get. Sau khi sửa, regression pass 11 cấu hình, mỗi cấu hình 3 seed, 19 waveform scenario khớp và bắt được 21 trên 21 lỗi cài vào. Danh sách lỗi: `spec/VLSIT_AXI2TLUL_BRIDGE_BUG_REPORT.md`.

**Cập nhật (2026-12-26, BUG-003, DEC-027):** `o_evt_axi_err_wr` bằng 1 đúng một chu kỳ cho mỗi burst ghi bị lỗi, kể cả khi WLAST sai ở nhiều beat. Hãy đếm số chu kỳ mà đầu ra trạng thái bằng 1, không đếm cạnh lên. Lần chạy đầy đủ ngày 2026-12-26 với testbench đã tăng cường (BUG-008): 33/33 lượt regression PASS (11 cấu hình, seed 1 đến 3); 19/19 dạng sóng khớp; bắt được 29/29 lỗi cài thử.

**Cập nhật (2026-12-29, BUG-004, DEC-028):** mục tiêu là 800 MHz. Bridge giờ chốt các ngõ vào lệnh AXI bằng thanh ghi và có thêm một tầng thanh ghi lệnh cho mỗi chiều trước arbiter. Lệnh TL-UL đầu tiên xuất hiện 3 chu kỳ sau handshake AXI (trước đây là 1), và cần ít nhất 4 slot mỗi chiều để chạy đủ tốc độ (trước đây là 3). Ước lượng với thư viện tự tạo đạt 800 MHz cho tối đa 32 slot đọc và 16 slot ghi, không đạt với 128 slot; đây không phải kết quả sign-off (`synth/timing_report.md`). 33/33 lượt regression PASS, 19/19 dạng sóng khớp, bắt được 33/33 lỗi cài thử. Coverage: `coverage/coverage_report.md`. Formal: `verification/docs/axi2tlul_formal_report.md`.

**Cập nhật (2026-12-29, BUG-005 đến BUG-016):** giá trị tham số không hợp lệ giờ làm dừng quá trình build và công cụ báo tên tham số (`m_vlsit_axi2tlul_param_chk`). Tag duy nhất, số slot, thứ tự theo từng ID và việc không bị deadlock đã được chứng minh bằng formal cho RTL hiện tại, trên hai cấu hình nhỏ (thứ tự và deadlock: burst 1 đến 4 beat, đối tác dừng tối đa 2 chu kỳ). SDC dành cho các ngõ vào READY 35 % chu kỳ, đúng như đặc tả; ước lượng vẫn đạt 800 MHz, riêng `wide` chỉ dư 0,028 ns. Để các burst đọc liên tiếp không có khoảng trống, `PARA_NUM_RD` phải ít nhất bằng số beat của burst + 3 + số chu kỳ trễ thêm của thiết bị: mặc định 16 slot cho 0,80 beat mỗi chu kỳ với burst đọc 16 beat, 32 slot cho 1,00. Lock dựa trên truy cập exclusive không hoạt động phía sau bridge.

**Cập nhật (2026-12-30, chỉ thêm test, RTL không đổi):** hai directed test đóng các trường hợp va chạm cuối cùng còn mở của đặc tả: lỗi từ device cùng lúc với opcode phản hồi sai (COL-011), và phản hồi lạc cho một slot được cấp phát ở cùng cạnh clock (COL-014). 33/33 lượt regression PASS, 19/19 dạng sóng khớp, bắt được 38/38 lỗi cài thử. Coverage đã được đo lại: `coverage/coverage_report.md`.

**Điều kiện tích hợp (BUG-002, DEC-026):** phải reset AXI Manager, bridge và thiết bị TL-UL cùng lúc. Nếu chỉ reset bridge, không gửi lệnh AXI mới cho đến khi thiết bị đã trả lời hết các lệnh có từ trước khi reset; nếu không, response cũ có thể được trả làm dữ liệu của lệnh đọc mới.

## Cấu trúc thư mục chuẩn

~~~text
<IP>/
├── README.md             Mô tả IP và trạng thái có bằng chứng
├── LICENSE               Điều khoản sử dụng và thông báo nguồn
├── spec/
│   ├── README.md          Chỉ mục đặc tả, thanh ghi và hình vẽ chính
│   └── figures/           Sơ đồ khối, waveform và hình của đặc tả
├── rtl/                   RTL tổng hợp được; filelist duy nhất là filelist.f
├── lint/                  Cấu hình lint và bằng chứng lint
├── cdc/                   Phân tích và báo cáo crossing clock domain
├── rdc/                   Phân tích và báo cáo crossing reset domain
├── sdc/                   Ràng buộc và tài liệu timing
├── syn/                   Cấu hình và bằng chứng synthesis
├── research/              Nghiên cứu nguồn và tài liệu tham khảo
├── verification/          Đúng năm loại thư mục trực tiếp
│   ├── docs/              Thư mục phẳng chứa plan, report và tài liệu
│   ├── tests/             Testcase và script sinh testcase
│   ├── models/            Reference model độc lập
│   ├── env/               Testbench, BFM, script và cấu hình
│   └── sim/               Run mô phỏng và archive được giữ lại
├── review/
│   ├── reference/         Bằng chứng hỗ trợ review
│   └── *.md               Mỗi bước review có một report Markdown
└── archive/               Snapshot RTL cũ và tài liệu không còn hoạt động
~~~


Specification of a high-performance, low-latency bridge from AMBA AXI4 (Subordinate) to OpenTitan TL-UL (host), one clock, configurable data width, all outputs from flip-flops.

| Item | File |
|---|---|
| Design specification (22 sections, REQ-xxx, 19 waveforms, 6 FSMs) | `spec/AXI2TLUL_Bridge_Design_Specification.md` |
| Block diagram (draw.io, SVG, diagram spec) | `spec/figures/vlsit_block_diagram.*` |
| Waveforms (WaveJSON and SVG), FSM figures | `spec/figures/wf-001` to `spec/figures/wf-019`, `spec/figures/vlsit_fsm_*` |
| Reference IP research log and OpenTitan source files with checksums | `research/` |
| Verification guide (testbench, runner, configurations) | `verification/docs/verification_guide.md` |
| Review report of 2026-11-29 | `review/axi2tlul_review_2026-11-29.md` |

**Status (2026-11-29):** the specification (v0.1 draft) passes `vlsit_spec_tool.py check`. The RTL has 11 files: the VLSIT rule check passes with no warning, and Verilator `-Wall` lint gives no warning in three configurations. The simulation regression passes for 11 configurations with 3 seeds each, the 19 waveform scenarios match the figures of the specification, and 20 of 20 injected bugs are caught. Not run: formal proof, STA, synthesis, coverage; clock-domain and reset-domain crossing checks do not apply (one clock, one reset). Review report: `review/axi2tlul_review_2026-11-29.md`.

**Update (2026-12-26, BUG-001):** a TL-UL Put now always carries `instr_type` False and AWPROT is ignored, because OpenTitan devices reject a Put marked as an instruction access; ARPROT[2] still sets `instr_type` of a Get. With the fix the regression passes for 11 configurations with 3 seeds each, the 19 waveform scenarios match, and 21 of 21 injected bugs are caught. Bugs: `spec/VLSIT_AXI2TLUL_BRIDGE_BUG_REPORT.md`.

**Update (2026-12-26, BUG-003, DEC-027):** `o_evt_axi_err_wr` is 1 for one cycle per faulty write burst, also when WLAST is wrong on several beats. Count the cycles in which a status output is 1, not its rising edges. Full run of 2026-12-26 with the stronger testbench of BUG-008: 33/33 regression runs PASS (11 configurations, seeds 1 to 3); 19/19 waveform scenarios MATCH; 29/29 injected bugs caught.

**Update (2026-12-29, BUG-004, DEC-028):** the target is 800 MHz. The bridge now registers its AXI request inputs and has a request slice per direction before the arbiter. The first TL-UL request appears 3 cycles after the AXI handshake (before: 1), and full rate needs at least 4 slots per direction (before: 3). An estimate with a generated library meets 800 MHz for up to 32 read and 16 write slots, not for 128 slots; it is not sign-off (`synth/timing_report.md`). 33/33 regression runs PASS, 19/19 waveform scenarios MATCH, 33/33 injected bugs caught. Coverage: `coverage/coverage_report.md`. Formal: `verification/docs/axi2tlul_formal_report.md`.

**Update (2026-12-29, BUG-005 to BUG-016):** an illegal parameter value now stops the build and the tool names the parameter (`m_vlsit_axi2tlul_param_chk`). Unique tags, slot count, order per ID and absence of deadlock are proven by formal verification for the current RTL, on two small configurations (bursts of 1 to 4 beats for order and deadlock, partner stalls of at most 2 cycles). The SDC gives the ready inputs 35 % of the period, as the specification says; the estimate still meets 800 MHz, for `wide` with 0.028 ns of margin. For consecutive reads without a gap, `PARA_NUM_RD` has to be at least burst beats + 3 + extra device cycles: the default of 16 slots gives 0.80 beats per cycle for 16-beat reads, 32 slots give 1.00. Locks built on exclusive accesses do not work behind the bridge.

**Update (2026-12-30, tests only, RTL unchanged):** two directed tests close the last open collision cases of the specification: a device error together with a wrong response opcode (COL-011), and a stray response for a slot that is allocated at the same edge (COL-014). 33/33 regression runs PASS, 19/19 waveform scenarios MATCH, 38/38 injected bugs caught. Coverage was measured again: `coverage/coverage_report.md`.

**Integration condition (BUG-002, DEC-026):** reset the AXI Manager, the bridge and the TL-UL device together. After a reset of the bridge alone, send no new AXI request until the device has answered every request from before the reset; otherwise an old response can be returned as the data of a new read.
