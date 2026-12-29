---
document_type: asic_ip_design_specification
document_id: "AXI2TLUL-BRIDGE-SPEC"
title: "AXI2TLUL Bridge Design Specification"
ip_name: "AXI2TLUL Bridge"
version: "0.1"
status: "Draft"
language: "SystemVerilog IEEE 1800-2017"
rtl_rules: "VLSIT_RTL_Design_Rule.md"
csr_spec: "VLSIT_CSR_Specification_Template.xlsx"
---

# AXI2TLUL Bridge Design Specification

> **Purpose:** Normative design contract for architecture, RTL, verification, DFT, and physical integration of this IP.
>
> **Status of this draft:** The decisions DEC-001 to DEC-028 are closed: the requester took all of them except DEC-024, which records a drawing choice. ASM-002, ASM-004, ASM-006, and ASM-008 to ASM-017 are choices of the author that the requester accepted on 2026-12-29 (Section 20; ASM-001, ASM-003, and ASM-005 were closed as DEC-015 to DEC-017). The clock target is 800 MHz (given by the requester on 2026-12-28); no library, corner, area or power target is given (TBD-001, waived). The RTL is in the folder `rtl` and its verification in the folder `verification`.
>
> Requirement terms: **shall** = mandatory and testable; **should** = recommended; **may** = optional. Every mandatory requirement has a stable REQ-<AREA>-<NNN> identifier and a verification method.

## Document map

1. [Purpose, scope, and product context](#1-purpose-scope-and-product-context)
2. [Normative references and precedence](#2-normative-references-and-precedence)
3. [Requirements and traceability](#3-requirements-and-traceability)
4. [Features and configurations](#4-features-and-configurations)
5. [Architecture](#5-architecture)
6. [External interfaces and ports](#6-external-interfaces-and-ports)
7. [Clock, reset, and power](#7-clock-reset-and-power)
8. [Parameters and elaboration configurations](#8-parameters-and-elaboration-configurations)
9. [Data representation and arithmetic](#9-data-representation-and-arithmetic)
10. [Detailed functional behavior](#10-detailed-functional-behavior)
11. [Register and programming model (CSR from workbook)](#11-register-and-programming-model)
12. [Error handling and recovery](#12-error-handling-and-recovery)
13. [Performance, power, and area](#13-performance-power-and-area)
14. [RTL implementation contract](#14-rtl-implementation-contract)
15. [Verification specification](#15-verification-specification)
16. [DFT and testability](#16-dft-and-testability)
17. [Physical design and timing integration](#17-physical-design-and-timing-integration)
18. [Security, safety, and reliability](#18-security-safety-and-reliability)
19. [Requirement-to-verification traceability](#19-requirement-to-verification-traceability)
20. [Assumptions, dependencies, and decisions](#20-assumptions-dependencies-and-decisions)
21. [Glossary](#21-glossary)
22. [References used to shape this template](#22-references-used-to-shape-this-template)

## 1. Purpose, scope, and product context

### 1.1 Purpose and scope

The AXI2TLUL Bridge connects one AMBA AXI4 Manager (for example a CPU core or a DMA engine) to the TileLink Uncached Lightweight (TL-UL) bus of OpenTitan (REF-001, REF-002). On the AXI side the bridge is an AXI4 Subordinate; on the TL-UL side it is one TL-UL host. TL-UL has no bursts, so the bridge splits every AXI burst into a sequence of single-beat TL-UL requests, tags each request, and merges the TL-UL responses back into AXI read data and write responses in the order that AXI requires. The goal is high throughput and low latency: every output of the bridge comes directly from a flip-flop, and the bridge accepts and produces one beat per clock cycle when its inputs are valid and its receivers are ready.

**Included:** AXI4 read and write channels (AR, R, AW, W, B) with INCR, WRAP, and FIXED bursts of 1 to 256 beats (the limits of AXI4), narrow and unaligned transfers; one TL-UL host port (channels A and D); one clock for both sides; data width `PARA_DATA_W` equal on both sides (32, 64, 128, and wider); several outstanding beats with tagging, a slot table, and per-ID ordering of the AXI responses (AXI IDs of different bursts may complete out of order, equal IDs stay in order); arbitration between reads and writes on TL-UL channel A; error mapping of TL-UL errors and of illegal AXI bursts to SLVERR; the instruction-fetch attribute (`instr_type`) of a read from `ARPROT[2]`, and `instr_type` False on every write; four one-cycle status pulses; a storage module that can be replaced by an SRAM macro.

**Excluded:** address decoding and routing to several TL-UL devices (the TL-UL fabric does it); AXI3, AXI4-Lite, AXI5, and USER signals; exclusive-access monitoring (exclusive requests complete as normal accesses with OKAY); AXI `AxCACHE`, `AxQOS`, `AxREGION`, `ARPROT[1:0]`, and `AWPROT` (ignored); data-width conversion; clock-domain crossing; command and data integrity generation or checking (done by external OpenTitan blocks, Section 18, which assume 32-bit data); a timeout of the TL-UL device; software-visible registers.

### 1.2 Deployment assumptions

| Item | Specification |
|---|---|
| Target SoC / product class | OpenTitan-style SoC in which an AXI4 Manager must reach TL-UL devices (peripherals, SRAM, registers). The SoC itself is not fixed. |
| Technology / library assumptions | No target library is selected. The bridge is technology-independent RTL. The stand-in cell and macro models of `common_rtl/000_Common/rtl_cells` (`VLSIT_CELL_*`) are used only if the storage macro option is selected. |
| Operating modes and workload | One clock for the AXI and TL-UL sides. Mixed read and write traffic with bursts; the sustained rate is one beat per cycle per direction, limited to one TL-UL request per cycle in total. |
| Security / privilege context | `ARPROT[2]` (instruction access) is passed to the TL-UL `instr_type` attribute of a Get. A Put always has `instr_type` False. No other privilege information is passed. |
| External dependencies | An AXI4 Manager; a TL-UL fabric or device that follows REF-002; the SoC clock and reset controller; optionally the OpenTitan blocks `tlul_cmd_intg_gen` and `tlul_rsp_intg_chk` when the target devices check integrity (DEP-003). |

### 1.3 Feature summary

| Feature ID | Feature | Required / optional | Configuration condition | Requirements |
|---|---|---|---|---|
| FEAT-001 | AXI4 read and write bursts converted to single-beat TL-UL requests | Required | Always present | REQ-FUNC-001, REQ-FUNC-002 |
| FEAT-002 | INCR, WRAP, FIXED bursts, narrow and unaligned transfers | Required | Always present | REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-005 |
| FEAT-003 | Configurable data, address, ID, tag, and user widths | Required | Always present | REQ-PARAM-001, REQ-PARAM-002, REQ-PARAM-004 |
| FEAT-004 | Several outstanding beats, tag in `a_source`, reorder buffer, per-ID ordering of the AXI responses with ID contexts | Required | `PARA_NUM_RD`, `PARA_NUM_WR`, `PARA_NUM_ID_RD`, `PARA_NUM_ID_WR` | REQ-FUNC-007, REQ-FUNC-009, REQ-FUNC-010, REQ-FUNC-018, REQ-FUNC-019 |
| FEAT-005 | All outputs from flip-flops, full-throughput pipeline | Required | Always present | REQ-IF-002, REQ-IF-003, REQ-PERF-001, REQ-PERF-002, REQ-PERF-003 |
| FEAT-006 | Read and write arbitration on channel A | Required | `PARA_ARB_MODE`, `PARA_ARB_LIMIT` | REQ-FUNC-013, REQ-FUNC-014, REQ-FUNC-021 |
| FEAT-007 | Error mapping to SLVERR and status pulses | Required | Always present | REQ-ERR-001, REQ-ERR-002, REQ-ERR-003, REQ-ERR-004, REQ-ERR-005, REQ-ERR-006 |
| FEAT-008 | Replaceable storage module (array or SRAM macro) | Required | `PARA_STORE_MACRO` | REQ-RTL-002, REQ-RTL-004 |
| FEAT-009 | Exclusive access completes with OKAY; `ARPROT[2]` to `instr_type` of a Get, `instr_type` False for a Put | Required | Always present | REQ-FUNC-008, REQ-FUNC-011, REQ-INT-001 |

### 1.4 Real-world applications of the features

| Feature ID | Real-world application (named system, example product) | What the application needs from the feature | Typical values | Consequence if missing or wrong | Requirements | Source |
|---|---|---|---|---|---|---|
| FEAT-001 | A RISC-V SoC in the style of OpenTitan where an AXI4 host (a Linux-class core or a DMA) reaches TL-UL peripherals | AXI bursts become the single-beat requests that TL-UL uses | A burst of 16 beats becomes 16 TL-UL requests | A burst that is not split correctly reads or writes a wrong register | REQ-FUNC-001, REQ-FUNC-002 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-002 | A CPU that copies structures with narrow and unaligned stores, a DMA with WRAP bursts for a cache line | All AXI burst types and narrow or unaligned transfers are converted with the right address and mask | Sizes 1 to 8 bytes, bursts of 1 to 256 beats, WRAP of 2 to 16 beats | A wrong mask or address changes a neighbouring byte | REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-005 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-003 | The same bridge in a 32-bit microcontroller and in a 64-bit application processor | Widths of the data, address, ID, tag and user fields are parameters | Data 32 to 1024 bits, address 32 to 64 bits, ID 1 to 16 bits | A fixed width needs a new bridge for each product | REQ-PARAM-001, REQ-PARAM-002 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-004 | A DMA that sends many reads and writes to TL-UL peripherals with different IDs | Several requests are in flight at once and the responses come back in the order of each AXI ID | 1 to 128 outstanding beats, 1 to 16 IDs | One slow peripheral blocks all traffic, or two responses of one ID are reordered | REQ-FUNC-007, REQ-FUNC-009, REQ-FUNC-010, REQ-FUNC-018, REQ-FUNC-019 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-005 | A fabric at 500 MHz where a long combinational path from the bridge would limit the clock | All outputs come from flip-flops and the pipeline accepts one beat per cycle | 1 beat per cycle, 0 combinational input-to-output paths | The bridge sets the clock of the whole fabric or loses throughput | REQ-IF-002, REQ-IF-003, REQ-PERF-001, REQ-PERF-002, REQ-PERF-003 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-006 | A host that reads and writes at the same time, such as a DMA that copies from one peripheral to another | The bridge chooses between a read and a write on the single TL-UL request channel in a stated order | 3 modes (read first, write first, round robin), 1 request per cycle | One direction is starved and the copy stops | REQ-FUNC-013, REQ-FUNC-014 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-007 | Firmware that must know that a bus access failed, for example an access to an unmapped peripheral | A TL-UL error becomes an AXI SLVERR and a status pulse that an interrupt controller can count | 1 error response per failed beat, 1 status pulse per error | The software continues with wrong data without a fault | REQ-ERR-001, REQ-ERR-002, REQ-ERR-003, REQ-ERR-004, REQ-ERR-005, REQ-ERR-006 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-008 | Reorder storage for 64 outstanding beats in a 28 nm SoC | The storage can be a register array for a small design or an SRAM macro for a large one | 64 entries x 64 bit = 4 kbit up to 1 Mbit | The area of the storage is wrong for the product | REQ-RTL-002, REQ-RTL-004 | User confirmed 2026-11-02 (ASM-018) |
| FEAT-009 | A core that fetches from an instruction region, and a Manager that sends an exclusive access to a device that has no exclusive monitor | The instruction bit of ARPROT becomes the instruction type of a TL-UL read for a protection unit. An exclusive access completes with OKAY, which tells the Manager that the exclusive access failed; locks do not work behind the bridge (Section 6.3) | 1 bit ARPROT[2]; 0 working locks | An instruction fetch is treated as data by the protection unit, or a Manager waits for a response that never comes | REQ-FUNC-008, REQ-FUNC-011, REQ-INT-001 | User confirmed 2026-11-02 (ASM-018) |

## 2. Normative references and precedence

### 2.1 Normative references

| Ref ID | Document and revision | Applicable clauses | Authority / notes |
|---|---|---|---|
| REF-001 | Arm AMBA AXI Protocol Specification (AXI3, AXI4, AXI4-Lite, AXI5), Arm IHI 0022 Issue H.c, converted file `vlsit_axi_amba_axi_ihi0022h_c.md` | A3.1 clock and reset; A3.2 handshake; A3.3 channel relationships; A3.4 burst length, size, type, address, response; A5 identifiers; A6.5 ordering; A7.2 exclusive access responses | Protocol authority for the AXI4 side. Profile used: AXI4, no USER signals, no QoS or region functions. |
| REF-002 | OpenTitan TL-UL bus specification (lowRISC/opentitan commit `ee5f4a1abf7dcbfca031bdad5e5aa4aafaefdb33`, `hw/ip/tlul/README.md`, 2024-05-26), converted file `vlsit_tilelink_ul_opentitan_tlul.md`; protocol checker description `vlsit_tilelink_ul_protocol_checker.md` | Signals, usage of address, source and user bits, opcode, size and mask, explicit error cases, timing diagrams, bus primitives | Protocol authority for the TL-UL side. |
| REF-003 | VLSIT RTL Design Rules v2, `VLSIT_RTL_Design_Rule.md` (skill `vlsit-rtl-generator`, `spec_template`) | All applicable rules | Mandatory RTL coding, hierarchy, reset, CDC, and naming baseline. |
| REF-004 | IEEE 1800-2017 SystemVerilog | Synthesizable subset | Subject to REF-003 and the selected frontend. |
| REF-005 | VLSIT CSR Specification Template workbook | Not used | This IP has no software-visible registers (Section 11). |
| REF-006 | OpenTitan source files `tlul_pkg.sv`, `prim_mubi_pkg.sv`, `tlul_cmd_intg_gen.sv`, `tlul_cmd_intg_chk.sv`, `tlul_rsp_intg_chk.sv` (lowRISC/opentitan, branch master on 2026-10-26, Apache-2.0, stored with checksums in `research/opentitan_ref/`, log in `research/ip_research_log.md`) | `tl_a_user_t`, `tl_d_user_t`, `TL_A_USER_DEFAULT`, `BlankedAData`, mubi4 encoding, integrity generator and checkers | Source of the `a_user` layout and the mubi4 values, which the converted TL-UL document does not give (its section "Bus Integrity Scheme" is "To be filled in"). The commit hash of the download was not recorded. |

### 2.2 Source-of-truth and conflict handling

1. The AXI4 profile of REF-001 defines the behavior of the AXI side. REF-002 defines the behavior of the TL-UL side, completed by REF-006 where REF-002 is silent.
2. Approved decisions (DEC-xxx, Section 20) define product-specific behavior. Choices of the author are recorded as ASM-xxx; the requester has confirmed all that are listed in Section 20.
3. This specification defines the IP contract and shall stay consistent with REF-001, REF-002, and REF-003.
4. REF-003 is the mandatory RTL coding, hierarchy, reset, CDC, and naming baseline. A conflict is resolved by revising the requirement, not by a local RTL exception.
5. There are no software-visible registers, so REF-005 is not used.
6. A protocol statement that is not supported by REF-001, REF-002, or REF-006 is listed as an open item in Section 20.

**Naming rule:** the default naming rule of the skill `vlsit-rtl-generator` (`VLSIT_RTL_Design_Rule.md` v2, section 2), chosen by the requester on 2026-10-26, copy at `.claude/skills/vlsit-asic-ip-microspec/reference/templates/VLSIT_RTL_Design_Rule.md`, version v2 (rule R-026). The TL-UL signal names appear in the text in their protocol form (`a_valid`, `a_source`, and so on); the ports use the abbreviations of the naming rule (for example `o_tl_a_src` is the TL-UL `a_source`, `o_tl_a_addr` is `a_address`). Section 6.2 lists the mapping.

### 2.3 Compliance declaration

| Standard | Revision / profile | Role implemented | Options | Deviations |
|---|---|---|---|---|
| AMBA AXI4 | REF-001, AXI4 profile without USER signals | Subordinate (manager side of the system connects to it) | Burst lengths 1 to 256 (INCR), 1 to 16 (WRAP, FIXED); `AxLOCK`, `AxCACHE`, `AxQOS`, `AxREGION` accepted and ignored | Exclusive access is not supported: an exclusive request completes with OKAY, which REF-001 A7.2.5 defines as the response of a subordinate that does not support exclusive access. No other deviation. |
| TileLink-UL (OpenTitan) | REF-002 | Host (requester) | `a_user` with `instr_type` and default integrity bits; `a_size` up to the bus width; no bursts | Command and data integrity are not generated (DEC-009); the user bits follow REF-006. |

## 3. Requirements and traceability

Identifiers are permanent. "Applies to" lists the configurations of Section 4. Verification methods: SIM = simulation with scoreboard, CHK = protocol checker or assertion, FORMAL = formal proof, LINT = lint or elaboration check, INSP = inspection, STA = static timing analysis.

| ID | Requirement using shall/should/may | Source | Applies to | Verification method |
|---|---|---|---|---|
| REQ-FUNC-001 | When an AXI read burst of N = ARLEN + 1 beats with legal attributes is accepted, the bridge shall issue N TL-UL Get requests, one per beat in beat order, and return N R beats in the same order with RLAST = 1 on the Nth beat only. | REF-001 A3.4; DEC-003 | All configurations | SIM, CHK |
| REQ-FUNC-002 | When an AXI write burst of N = AWLEN + 1 beats with legal attributes is accepted, the bridge shall issue N TL-UL Put requests (PutFullData or PutPartialData), one per W beat in beat order, and return exactly one B response after the TL-UL response of the Nth beat. | REF-001 A3.4; REF-001 A3.3; DEC-003 | All configurations | SIM, CHK |
| REQ-FUNC-003 | The bridge shall compute the address of every beat with the FIXED, INCR, and WRAP equations of REF-001 A3.4.1 (Address_N, Aligned_Address, Wrap_Boundary) from AxADDR, AxSIZE, AxLEN, and AxBURST. | REF-001 A3.4 | All configurations | SIM, CHK |
| REQ-FUNC-004 | The bridge shall drive o_tl_a_size with AxSIZE, o_tl_a_addr with Address_N aligned down to 2^AxSIZE, and o_tl_a_mask with the byte lanes of the transfer defined in Section 9 (lanes from the byte of Address_N for the first beat and for every FIXED beat, otherwise from the start of the aligned transfer, up to the end of the aligned transfer). | REF-002 usage of opcode, size and mask; REF-001 A3.4.1 | All configurations | SIM, CHK |
| REQ-FUNC-005 | For a write beat the bridge shall drive o_tl_a_mask = WSTRB AND the lane mask, and o_tl_a_opcode = PutFullData (3'h0) when that mask covers every byte of the aligned transfer region, otherwise PutPartialData (3'h1); a non-contiguous or all-zero mask shall be forwarded unchanged. | REF-002 usage of opcode, size and mask; DEC-013 | All configurations | SIM, CHK |
| REQ-FUNC-006 | The bridge shall pass WDATA to o_tl_a_data and i_tl_d_data to RDATA without changing the byte lane; for a read request it shall drive o_tl_a_data with all ones (BlankedAData) and in every request it shall drive o_tl_a_param with 3'b000. | REF-002 signals; REF-006 BlankedAData | All configurations | SIM, CHK |
| REQ-FUNC-007 | The bridge shall give each TL-UL request a tag in o_tl_a_src: slot index in bits [LPARA_SLOT_W-1:0], 1 in bit LPARA_SLOT_W for a write slot (0 for a read slot), and 0 in all higher bits; the tag shall be unique among all outstanding requests of both directions. | REF-002 usage of source and sink ID bits; DEC-006 | All configurations | SIM, CHK, FORMAL |
| REQ-FUNC-008 | The bridge shall drive o_tl_a_user with instr_type in bits [17:14]: for a Get 4'h6 (mubi4 True) when ARPROT[2] = 1 and 4'h9 (mubi4 False) when ARPROT[2] = 0, and for a Put always 4'h9 (AWPROT is ignored), with cmd_intg and data_intg (bits [13:7] and [6:0]) at 7'h7F, and with all bits from 18 upward at 0. | REF-006 tl_a_user_t, TL_A_USER_DEFAULT, prim_mubi_pkg; OpenTitan tlul_err (instr_wr_err); DEC-008, DEC-009, DEC-025 | All configurations | SIM, CHK |
| REQ-FUNC-009 | The bridge shall return R beats and B responses with equal AXI ID in the order in which their requests left the bridge, shall return the AxID of the burst as RID and BID, and may return the responses of different IDs in any order, so that the AXI ordering per ID holds even when the TL-UL responses arrive in another order. | REF-001 A5.2, A6.5; REF-002 usage of source ID bits; DEC-015 | All configurations | SIM, CHK |
| REQ-FUNC-010 | When a TL-UL response arrives for a slot that is not the oldest slot of its ID context or not in the burst that the R path serves, the bridge shall keep it (data in the storage, flags in the slot) without loss and return it when its turn comes. | REF-002 usage of source ID bits; DEC-006 | All configurations | SIM, CHK |
| REQ-FUNC-011 | The bridge shall treat a request with AxLOCK = 1 as a normal access and shall complete it with OKAY (never EXOKAY) when no error occurs. | REF-001 A7.2.5; DEC-008 | All configurations | SIM |
| REQ-FUNC-012 | The bridge shall ignore AxCACHE, AxQOS, and AxREGION. | DEC-008 | All configurations | SIM, INSP |
| REQ-FUNC-013 | With PARA_ARB_MODE = 0 the arbiter shall grant the read request in the first tie after reset and shall alternate the direction in each following tie (a least-recently-granted order of the two directions); a single requester shall always be granted; no requester shall wait more than one grant of the other direction. | DEC-007; DEC-023 | All configurations | SIM, CHK |
| REQ-FUNC-014 | With PARA_ARB_MODE = 1 the arbiter shall grant the read request in every tie; with PARA_ARB_MODE = 2 the write request; with PARA_ARB_LIMIT = 0 this holds for every tie, otherwise REQ-FUNC-021 applies. | DEC-007; ASM-014 | All configurations | SIM |
| REQ-FUNC-021 | With PARA_ARB_MODE = 1 or 2 and PARA_ARB_LIMIT = N above 0, after N consecutive ties won by the preferred direction the next tie shall be granted to the other direction, so that the other direction waits for at most N grants of the preferred direction; a grant of the other direction, with or without a tie, restarts the count. With PARA_ARB_LIMIT = 0 the preferred direction wins every tie and the other direction may wait without bound; PARA_ARB_LIMIT has no effect with PARA_ARB_MODE = 0. | DEC-023 | All configurations | SIM |
| REQ-FUNC-015 | The bridge shall accept W beats before the AW beat (up to the depth of the W slice) and an AW beat before its W beats, and shall not make AWREADY depend on WVALID or WREADY on AWVALID. | REF-001 A3.3 | All configurations | SIM, CHK |
| REQ-FUNC-016 | The bridge shall present BVALID only after the AW beat and the last W beat were accepted, after the TL-UL response of the last beat was received, and after every earlier write beat of the same AXI ID was retired. | REF-001 A3.3 write dependencies | All configurations | SIM, CHK, FORMAL |
| REQ-FUNC-017 | A stalled R channel (RREADY = 0) or B channel (BREADY = 0) shall not stop the acceptance of TL-UL channel-D beats and shall not stop the other direction, except through exhaustion of its own slots. | DEC-006 | All configurations | SIM, CHK |
| REQ-FUNC-018 | The bridge shall track the AXI IDs that have beats in flight in at most PARA_NUM_ID_RD (read) and PARA_NUM_ID_WR (write) ID contexts; a burst whose ID has no context and finds no free context shall wait at its request engine without presenting a request; a context shall be freed when its last outstanding slot retires; no two active contexts shall hold the same ID. | DEC-015 | All configurations | SIM, CHK, FORMAL |
| REQ-FUNC-019 | On the R channel the bridge shall not interleave bursts: after the first beat of a burst, all following R beats up to RLAST shall belong to that burst; an idle R path shall choose a context whose oldest slot is done, preferring contexts whose data is in the storage (round-robin among them). | REF-001 A5.2; DEC-016 | All configurations | SIM, CHK |
| REQ-FUNC-020 | The first beat of a read burst shall be presented only when the read slot table has at least min(burst beats, PARA_NUM_RD) free slots, and an ID context shall stay allocated (pinned) while the request engine issues a burst of its ID, so that no burst waits for slots that are held by beats that the R path cannot return while it serves another burst. | DEC-016; ASM-017 | All configurations | SIM, CHK, FORMAL |
| REQ-IF-001 | The AXI port set shall be the AXI4 profile without USER signals (Section 6.2); the bridge shall follow the VALID/READY rules of REF-001 A3.2: VALID of R and B shall not wait for READY and shall stay asserted with stable payload until READY. | REF-001 A3.2 | All configurations | CHK |
| REQ-IF-002 | Every output port shall be driven directly by a flip-flop or by a constant; no combinational path shall exist from any input port to any output port. | DEC-005; REF-001 A3.1.1 | All configurations | LINT, INSP, STA |
| REQ-IF-003 | Each AXI request channel (AR, AW, W) shall accept one beat in every cycle while it is not stalled by a full slice or the engine, and the two-entry slice shall prevent a bubble when the next stage stalls for one cycle. | DEC-005 | All configurations | SIM, CHK |
| REQ-IF-004 | While o_tl_a_valid = 1 and i_tl_a_ready = 0, all o_tl_a_* outputs shall keep their values, and o_tl_a_valid shall not fall. | REF-002 signals and timing diagrams | All configurations | CHK |
| REQ-IF-005 | The bridge shall load the A register, the R register, and the B register in the same cycle in which they are taken (handshake), so that a continuous stream has no bubble. | DEC-005 | All configurations | SIM |
| REQ-IF-006 | From the second cycle after release of i_rst_n_main, o_tl_d_ready shall be 1 and shall never fall while the reset is released. | ASM-002 | All configurations | CHK |
| REQ-IF-007 | The bridge shall ignore i_tl_d_param, i_tl_d_sink, i_tl_d_user, and i_tl_d_size. | ASM-011 | All configurations | SIM, INSP |
| REQ-IF-008 | o_axi_awready shall not depend on i_axi_wvalid and o_axi_wready shall not depend on i_axi_awvalid. | REF-001 A3.3 | All configurations | CHK, INSP |
| REQ-RESET-001 | When i_rst_n_main is low the bridge shall clear all state and drive o_axi_rvalid, o_axi_bvalid, o_tl_a_valid, all ready outputs, all payload outputs, and all status pulses to 0. | REF-001 A3.1.2 | All configurations | SIM, CHK |
| REQ-RESET-002 | A reset in the middle of traffic shall abort all in-flight work without a response and shall leave no slot allocated. | REF-001 A3.1.2 | All configurations | SIM |
| REQ-RESET-003 | A TL-UL response that arrives when no matching slot is allocated (for example after a reset) shall be discarded and shall pulse o_evt_orphan_resp once per beat, where a beat is a channel-D handshake (i_tl_d_valid = 1 and o_tl_d_ready = 1). The rule covers a response of a request from before a reset only while its tag is not allocated again; the integrator shall meet the reset condition of DEC-026. | REF-002 explicit error cases; DEC-026 | All configurations | SIM |
| REQ-PARAM-001 | The bridge shall support the parameter values of Section 8 (PARA_DATA_W 32 to 1024, PARA_ADDR_W 12 to 64, PARA_AXI_ID_W 1 to 32, PARA_TL_AUSER_W 18 to 64) and shall elaborate and lint without errors and warnings for each configuration of Section 8. | DEC-003, DEC-011 | All configurations | LINT, SIM |
| REQ-PARAM-002 | PARA_TL_SRC_W shall be at least LPARA_SLOT_W + 1; the tag layout of REQ-FUNC-007 shall hold for every legal value. | DEC-006 | All configurations | LINT, SIM |
| REQ-PARAM-003 | PARA_NUM_RD and PARA_NUM_WR (powers of two from 2 to 128) shall be the maximum number of outstanding read beats and write beats, and PARA_NUM_ID_RD and PARA_NUM_ID_WR (1 up to the number of slots) the maximum number of IDs in flight. | DEC-006, DEC-011 | All configurations | SIM, CHK |
| REQ-PARAM-004 | A parameter value outside the legal range of Section 8, or a combination that breaks a dependency of Section 8, shall stop the elaboration with a message that names the parameter; a legal set shall add no logic. | DEC-003, DEC-011 (BUG-007) | All configurations | LINT, SIM |
| REQ-ERR-001 | When i_tl_d_err = 1 on the response of a read slot, the bridge shall return RRESP = SLVERR for that beat only, with RDATA = 0 (the data of the device is not forwarded) and unchanged RLAST and the other beats. | REF-001 A3.4.4; DEC-010 | All configurations | SIM |
| REQ-ERR-002 | When i_tl_d_err = 1 on any beat of a write burst, the bridge shall send every remaining beat and shall return one BRESP = SLVERR for the burst. | REF-001 A3.4.4; DEC-010 | All configurations | SIM |
| REQ-ERR-003 | For a burst with a reserved AxBURST, AxSIZE above the bus width, a WRAP length not in {2, 4, 8, 16} or an unaligned WRAP start, a FIXED length above 16, or an INCR burst that crosses a 4 KB boundary, the bridge shall send no TL-UL request, shall return SLVERR (read: AxLEN + 1 beats with RDATA 0 and RLAST on the last; write: all W beats consumed and one B), and shall pulse o_evt_axi_err_rd (read) or o_evt_axi_err_wr (write) once. | REF-001 A3.4; DEC-010 | All configurations | SIM, CHK |
| REQ-ERR-004 | When the opcode of a channel-D beat does not match the direction of its slot, the bridge shall complete the slot with SLVERR and pulse o_evt_bad_resp. | DEC-017 | All configurations | SIM |
| REQ-ERR-005 | When the tag of a channel-D beat is not an allocated slot, the bridge shall discard the beat and pulse o_evt_orphan_resp once per beat (a channel-D handshake). | REF-002 explicit error cases; ASM-004 | All configurations | SIM |
| REQ-ERR-006 | When WLAST does not match the AWLEN of the active burst, the bridge shall end the burst after AWLEN + 1 beats and pulse o_evt_axi_err_wr once for the burst, at its first beat with a wrong WLAST. A wrong WLAST in an illegal burst (REQ-ERR-003) shall give no additional pulse. | REF-001 A3.2; ASM-012; DEC-027 | All configurations | SIM |
| REQ-PERF-001 | With an idle bridge, a free slot, and i_tl_a_ready = 1, the first TL-UL request of a read burst shall appear (o_tl_a_valid = 1) in the third cycle after the AR handshake cycle, and that of a write burst in the third cycle after the first cycle in which AW and the first W beat were both accepted (handshake in cycle n, request in cycle n+3). | DEC-005, DEC-028 | All configurations | SIM |
| REQ-PERF-002 | With the R (B) register free, the first R beat of a head slot shall appear in the cycle after the channel-D handshake cycle (bypass), and the B response in the cycle after the channel-D handshake cycle of the last beat; a stored read beat shall appear 2 cycles after it became head and, with prefetch, back-to-back for the following stored beats. | DEC-005 | All configurations | SIM |
| REQ-PERF-003 | With valid inputs, ready receivers, a device that answers one beat per cycle, and enough slots (Section 13, "Slots for full rate"), each direction shall sustain one beat per cycle with no bubble inside a burst and none between consecutive bursts. | DEC-005 | All configurations | SIM |
| REQ-PERF-004 | The number of outstanding beats shall reach PARA_NUM_RD (read) and PARA_NUM_WR (write) and shall not exceed them; the engine shall wait when no slot is free. | DEC-006 | All configurations | SIM, CHK, FORMAL |
| REQ-PERF-005 | The first request of a burst shall follow the last request of the previous burst of the same direction in the next cycle when the next AR (AW) beat was already accepted and, for a read burst, the read slot table has the free slots that its first beat reserves (REQ-FUNC-020). | DEC-005 | All configurations | SIM |
| REQ-RTL-001 | The RTL shall have the hierarchy of Section 14.2 with a structural top containing instances only. | REF-003 HIE | All configurations | INSP, LINT |
| REQ-RTL-002 | The read data storage shall be a separate module with one write port, one read port, a read latency of one cycle, and the parameter PARA_STORE_MACRO selecting an inferred array (0) or the SRAM macro wrapper (1) with identical behavior. | DEC-006 | All configurations | SIM, LINT |
| REQ-RTL-003 | The RTL shall pass the rule check of the skill vlsit-rtl-generator (REF-003) and lint with 0 errors and 0 warnings. | REF-003 | All configurations | LINT |
| REQ-RTL-004 | A library cell or macro shall be instantiated only in the library wrapper m_vlsit_sfifo_ram_macro that the storage module reuses, with the instance name u_dont_touch_sram. | REF-003 NAM-09; skill rule R-028; DEC-019 | All configurations | LINT, INSP |
| REQ-INT-001 | The bridge shall not generate or check TL-UL command and data integrity; the integrity fields of o_tl_a_user follow REQ-FUNC-008 and the integration with tlul_cmd_intg_gen / tlul_rsp_intg_chk shall be as described in Section 18. | REF-006; DEC-009 | All configurations | INSP, SIM |
| REQ-VER-001 | The verification environment shall contain an AXI4 protocol checker, a TL-UL protocol checker, a TL-UL device model with random delay, reordering, and errors, and a scoreboard that checks every TL-UL request and every AXI response. | REF-001, REF-002 | All configurations | INSP |
| REQ-DFT-001 | The RTL shall contain no latch, clock gate, or internally generated clock or reset, so that all flip-flops are scan-eligible. | REF-003 | All configurations | LINT |

## 4. Features and configurations

| Configuration ID | Enabled features | Disabled features | Interfaces / widths | Intended use | Verification target |
|---|---|---|---|---|---|
| CFG-BASE | All features; defaults of Section 8 | None | DW 32, AW 32, AXI ID 8, `a_source` 8, 16 read and 16 write slots, array storage | Default OpenTitan 32-bit system | All tests of Section 15.2 |
| CFG-WIDE | All features | None | DW 256, AW 40, AXI ID 4, 32 read and 16 write slots | Wide-bus manager, narrow and unaligned transfers on a wide bus | TEST-003, TEST-007, TEST-014 |
| CFG-MACRO | Read-data storage in an SRAM macro (`PARA_STORE_MACRO` = 1) | Array storage | DW 64, 64 read slots, 16 write slots | Large reorder buffer | TEST-008, TEST-018 |
| CFG-MIN | All features | None | DW 32, AXI ID 1, 2 read and 2 write slots, 1 ID context per direction, `a_source` 2, `a_user` 18 | Smallest legal instance, stress of slot exhaustion; one ID context serializes all IDs, so it cannot show overtaking between IDs | TEST-007, TEST-014 |
| CFG-ID2 | All features | None | DW 32, AXI ID 2, 4 read and 4 write slots, 2 ID contexts per direction, `a_source` 3 | Smallest instance with overtaking between two IDs and context exhaustion | TEST-022, TEST-007 |
| CFG-RDLIM | Read priority with `PARA_ARB_LIMIT` = 3 | Round-robin mode | Defaults of CFG-BASE | Bounded wait of the write direction | TEST-011 |
| CFG-WRLIM | Write priority with `PARA_ARB_LIMIT` = 2 | Round-robin mode | Defaults of CFG-BASE | Bounded wait of the read direction | TEST-011 |

There are no optional features that are absent, tied off, or runtime-disabled: every feature is present in every configuration. The tied-off signals are the AXI sidebands `AxCACHE`, `AxQOS`, `AxREGION`, `AxLOCK`, `ARPROT[1:0]`, and `AWPROT` (accepted and ignored), the TL-UL inputs `d_param`, `d_sink`, `d_user`, and `d_size` (ignored), and the TL-UL output `a_param` (constant 0). Illegal parameter combinations are listed in Section 8.

## 5. Architecture

### 5.1 Overview and block responsibilities

The bridge has two independent request paths (read and write) that meet at one arbiter and one TL-UL channel-A output register, and two independent return paths (read and write) that start at one TL-UL channel-D input decoder. Each direction owns a slot table. A slot is reserved for every TL-UL request that is in flight, so every response has storage waiting for it and `d_ready` can stay at 1 (ASM-002). A slot also records the AXI ID and the position in the burst. Each direction also owns a small table of ID contexts (`PARA_NUM_ID_RD`, `PARA_NUM_ID_WR`, default 4): a context belongs to one AXI ID while that ID has beats in flight and keeps the slots of that ID in request order. Slots of one ID retire in request order; slots of different IDs retire independently, so a slow ID does not block a fast one, and the AXI order of REQ-FUNC-009 holds even when the TL-UL fabric returns responses in another order (DEC-015). A burst of an ID that has no context waits at its request engine when all contexts are busy.

| Block | Responsibility | Inputs / outputs | Clock/reset domain | State or storage |
|---|---|---|---|---|
| Input slices (`u_ar_skid`, `u_aw_skid`, `u_w_skid`) | Two-entry slice per AXI request channel; the ready, the valid and the payload outputs are flip-flops, so no AXI request input reaches the engine logic in the same cycle; the slice absorbs one beat when the next stage stalls | AXI AR, AW, W in; request payload out | CLK-MAIN / RST-MAIN | 2 entries per channel |
| Read request engine (`u_rd_req`) | Checks the AR burst (illegal cases of ERR-003), generates beat addresses, `a_size`, `a_mask`, and `instr_type`; builds one Get request per cycle and allocates its slot when the request slice takes it; for an illegal burst injects error slots without a TL-UL request | AR slice in; read request to the request slice; slot allocation to `u_rd_rob`; event pulse | CLK-MAIN / RST-MAIN | Burst state (address, remaining beats, size, type, ID) |
| Write request engine (`u_wr_req`) | Checks the AW burst, pairs it with W beats, generates beat addresses, mask, opcode, data; discards the W beats of an illegal burst; one Put request per cycle, whose slot is allocated when the request slice takes it | AW and W slices in; write request to the request slice; slot allocation to `u_wr_rob`; event pulse | CLK-MAIN / RST-MAIN | Burst state, beat counter |
| Request slices (`u_rd_rq_skid`, `u_wr_rq_skid`) | Two-entry slice per direction between the request engine and the arbiter; every entry already owns its slot and carries the slot index, so the slot tables do not depend on the arbiter in the same cycle | Read or write request with slot index in; the same to the arbiter | CLK-MAIN / RST-MAIN | 2 entries per direction |
| Arbiter and A register (`u_arb`) | Selects the read or the write request per `PARA_ARB_MODE`, loads the channel-A output register, holds the register until `a_ready` | Read and write requests in; TL-UL channel A out | CLK-MAIN / RST-MAIN | A output register, arbitration pointer |
| Response decoder (`u_rsp_dec`) | Accepts every channel-D beat (`d_ready` = 1), decodes the direction and the slot from `d_source`, checks that the slot is outstanding and that the opcode matches, raises the orphan and bad-response pulses | TL-UL channel D in; read or write completion out | CLK-MAIN / RST-MAIN | `d_ready` register, event registers |
| Read reorder buffer (`u_rd_rob`) | Slot table of read beats (valid, done, error, ID, last) and the table of ID contexts (ID, count, oldest and newest slot, links between slots); allocates slots and contexts, selects the burst to return; takes the data of the head slot directly from channel D when possible (bypass) and otherwise from the storage; drives the R output register | Allocation and completions in; AXI R out; storage read and write | CLK-MAIN / RST-MAIN | Flags and metadata per slot (flip-flops), R output register |
| Write tracker (`u_wr_rob`) | Slot table of write beats (valid, done, error, ID, last), table of ID contexts, sticky burst error per context; drives the B output register | Allocation and completions in; AXI B out | CLK-MAIN / RST-MAIN | Flags and metadata per slot, B output register |
| Read data storage (`u_rd_store`) | One-write-port, one-read-port storage of `PARA_NUM_RD` words of `PARA_DATA_W` bits with a read latency of one cycle; array or SRAM macro by `PARA_STORE_MACRO` | Write port from `u_rd_rob`; read port to `u_rd_rob` | CLK-MAIN | `PARA_NUM_RD` × `PARA_DATA_W` bits |
| Top (`m_vlsit_axi2tlul_top`) | Structural wrapper: ports, parameters, interconnect, instances | All ports | CLK-MAIN / RST-MAIN | None |

### 5.2 Block diagram

![Block diagram of the AXI2TLUL Bridge (draw.io source: figures/vlsit_block_diagram.drawio)](figures/vlsit_block_diagram.svg)

*Figure 5-1. Block diagram of the AXI2TLUL Bridge (draw.io source: figures/vlsit_block_diagram.drawio). Source: `figures/vlsit_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`). The frame is the top module, the blocks are its instances, each connector is one interface with its mnemonic, and the two tables under the diagram in the source file describe the blocks and the interfaces.*

### 5.3 Transaction and dataflow

**Read.** (1) The Manager presents an AR beat; the slice accepts it when `o_axi_arready` is 1. (2) `u_rd_req` checks the burst. A legal burst is split into N beats; for beat k it computes the address, size, and mask, and presents a Get request in the cycle after the handshake; `u_rd_rob` allocates a free slot (tag) and the request slice takes the request. (3) `u_arb` grants the request in the next cycle, and the A register carries it one cycle later. (4) The TL-UL device returns `AccessAckData` or an error with the tag in `d_source`. (5) `u_rsp_dec` forwards the data to `u_rd_rob`. If the slot is the head and the R register can accept, the data goes straight to the R register; otherwise it is written to the storage and the slot is marked done. (6) The R path serves one burst at a time: it takes a context whose oldest slot is done, returns that burst's beats consecutively, `o_axi_rlast` is 1 on the last beat of the burst, and releases each slot as its beat is loaded into the R register (DEC-016).

**Write.** (1) The Manager presents AW and W beats in any relative order (within the slice depth); each slice accepts when its ready is 1. (2) `u_wr_req` holds the active AW burst and pairs each W beat with the next beat address. (3) A Put request (PutFullData or PutPartialData) gets a slot from `u_wr_rob` and enters the request slice; `u_arb` grants it in the next cycle and the A register carries it one cycle later. (4) The device returns `AccessAck` or an error. (5) `u_wr_rob` marks the slot done (and records an error). (6) Slots of one ID retire in request order; error status accumulates over the burst; at the slot with the last flag the B register gets one response (OKAY or SLVERR) with the burst ID. B responses of different IDs may leave in any order.

**Illegal burst.** The engine does not send a TL-UL request. A read burst gets N error slots (data 0, SLVERR, correct last flag) that retire like normal slots; a write burst discards its W beats and gets one error slot after the last beat. `o_evt_axi_err_rd` (illegal AR) and `o_evt_axi_err_wr` (illegal AW or WLAST mismatch) pulse once per faulty burst, also when several beats of a write burst have a wrong WLAST (DEC-027); each output has one source, so two events in the same cycle give one pulse on each output and none is lost (DEC-021).

### 5.4 Invariants

1. Every allocated slot belongs to exactly one outstanding TL-UL request or to one error injection and to exactly one ID context; the number of allocated slots never exceeds `PARA_NUM_RD` (read) or `PARA_NUM_WR` (write), and the number of active contexts never exceeds `PARA_NUM_ID_RD` (read) or `PARA_NUM_ID_WR` (write).
2. The tag `o_tl_a_src` of a request is unique among all outstanding requests of both directions.
3. Slots of one ID context retire strictly in allocation order, so the AXI responses with equal ID leave in the order of their requests; no two active contexts hold the same ID; on the R channel the beats of a burst are consecutive (no interleaving of bursts).
4. A TL-UL request is never issued without a free slot; therefore `o_tl_d_ready` can be 1 at all times after reset (ASM-002).
5. While `o_tl_a_valid` = 1 and `i_tl_a_ready` = 0, all `o_tl_a_*` signals keep their value. While `o_axi_rvalid` = 1 and `i_axi_rready` = 0 (and likewise for B), the payload keeps its value.
6. No combinational path exists from any input port to any output port (REQ-IF-002).
7. B is never presented before the last W beat of the burst has been accepted and the TL-UL response of the last beat has been received.

## 6. External interfaces and ports

### 6.1 Interface inventory

| Interface ID | Type and revision | Role | Direction at IP boundary | Clock domain | Required / optional | Configurations |
|---|---|---|---|---|---|---|
| IF-001 | AMBA AXI4 (REF-001), five channels AW, W, B, AR, R, no USER signals | Subordinate | Requests in (AW, W, AR), responses out (B, R) | CLK-MAIN | Required | All |
| IF-002 | TL-UL of OpenTitan (REF-002, REF-006), channels A and D | Host | Requests out (A), responses in (D) | CLK-MAIN | Required | All |
| IF-003 | Status pulses (custom) | Source | Output | CLK-MAIN | Required | All |
| IF-004 | Clock and reset | Sink | Input | CLK-MAIN | Required | All |

### 6.2 Complete port list

Naming follows the default naming rule (Section 2.2). TL-UL names appear in the "Meaning" column in protocol form. Unless stated otherwise the clock domain is CLK-MAIN. The AXI profile has no USER signals, no AXI3 `WID`, and no `AxLOCK` wider than one bit. Widths use the parameters of Section 8: `ID_W` = `PARA_AXI_ID_W`, `AW` = `PARA_ADDR_W`, `DW` = `PARA_DATA_W`, `SB` = `LPARA_STRB_W`, `SZ` = `LPARA_SIZE_W`, `SRC` = `PARA_TL_SRC_W`, `AU` = `PARA_TL_AUSER_W`, `DU` = `PARA_TL_DUSER_W`, `SK` = `PARA_TL_SINK_W`.

| Port | Direction | Width | Meaning (function) | Clock domain | Signal type | Reset / idle value | Timing / sampling | Configurations |
|---|---|---|---|---|---|---|---|---|
| i_clk_main | Input | 1 | Clock of the AXI side and the TL-UL side (ACLK, clk_i) | CLK-MAIN | clock | Not applicable | Rising edge | All |
| i_rst_n_main | Input | 1 | Active-low reset of the whole IP (ARESETn, rst_ni) | CLK-MAIN | reset | Not applicable | Asserted asynchronously, released synchronously | All |
| i_axi_awvalid | Input | 1 | Write address valid (AWVALID) | CLK-MAIN | level | Manager drives 0 in reset | Sampled at the rising edge; handshake with o_axi_awready | All |
| o_axi_awready | Output | 1 | Write address ready (AWREADY); flip-flop output | CLK-MAIN | level | 0 | Registered; 1 from the second cycle after reset when the AW slice has room | All |
| i_axi_awid | Input | ID_W | Write ID (AWID) | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored when AWVALID = 0 | Sampled with the AW handshake | All |
| i_axi_awaddr | Input | AW | Write start address (AWADDR) | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored when AWVALID = 0 | Sampled with the AW handshake | All |
| i_axi_awlen | Input | 8 | Burst length minus one (AWLEN) | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored when AWVALID = 0 | Sampled with the AW handshake | All |
| i_axi_awsize | Input | 3 | Bytes per beat, log2 (AWSIZE) | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored when AWVALID = 0 | Sampled with the AW handshake | All |
| i_axi_awburst | Input | 2 | Burst type (AWBURST) | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored when AWVALID = 0 | Sampled with the AW handshake | All |
| i_axi_awlock | Input | 1 | Exclusive access request (AWLOCK); ignored, the access is normal | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored | Sampled with the AW handshake | All |
| i_axi_awcache | Input | 4 | Memory attributes (AWCACHE); ignored | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored | Not used | All |
| i_axi_awprot | Input | 3 | Protection (AWPROT); ignored (DEC-025) | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored when AWVALID = 0 | Sampled with the AW handshake | All |
| i_axi_awqos | Input | 4 | Quality of service (AWQOS); ignored | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored | Not used | All |
| i_axi_awregion | Input | 4 | Region identifier (AWREGION); ignored | CLK-MAIN | data (valid with i_axi_awvalid) | Ignored | Not used | All |
| i_axi_wvalid | Input | 1 | Write data valid (WVALID) | CLK-MAIN | level | Manager drives 0 in reset | Sampled at the rising edge; handshake with o_axi_wready | All |
| o_axi_wready | Output | 1 | Write data ready (WREADY); flip-flop output | CLK-MAIN | level | 0 | Registered; 1 from the second cycle after reset when the W slice has room | All |
| i_axi_wdata | Input | DW | Write data (WDATA) | CLK-MAIN | data (valid with i_axi_wvalid) | Ignored when WVALID = 0 | Sampled with the W handshake | All |
| i_axi_wstrb | Input | SB | Write strobes, one bit per byte lane (WSTRB) | CLK-MAIN | data (valid with i_axi_wvalid) | Ignored when WVALID = 0 | Sampled with the W handshake | All |
| i_axi_wlast | Input | 1 | Last beat of a write burst (WLAST) | CLK-MAIN | data (valid with i_axi_wvalid) | Ignored when WVALID = 0 | Sampled with the W handshake | All |
| o_axi_bvalid | Output | 1 | Write response valid (BVALID); flip-flop output | CLK-MAIN | level | 0 | Held until i_axi_bready = 1 | All |
| i_axi_bready | Input | 1 | Write response ready (BREADY) | CLK-MAIN | level | Any | Sampled at the rising edge; handshake with o_axi_bvalid | All |
| o_axi_bid | Output | ID_W | Write response ID (BID), the AWID of the burst | CLK-MAIN | data (valid with o_axi_bvalid) | 0 | Stable while BVALID = 1 and BREADY = 0 | All |
| o_axi_bresp | Output | 2 | Write response (BRESP): 2'b00 OKAY or 2'b10 SLVERR | CLK-MAIN | data (valid with o_axi_bvalid) | 0 | Stable while BVALID = 1 and BREADY = 0 | All |
| i_axi_arvalid | Input | 1 | Read address valid (ARVALID) | CLK-MAIN | level | Manager drives 0 in reset | Sampled at the rising edge; handshake with o_axi_arready | All |
| o_axi_arready | Output | 1 | Read address ready (ARREADY); flip-flop output | CLK-MAIN | level | 0 | Registered; 1 from the second cycle after reset when the AR slice has room | All |
| i_axi_arid | Input | ID_W | Read ID (ARID) | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored when ARVALID = 0 | Sampled with the AR handshake | All |
| i_axi_araddr | Input | AW | Read start address (ARADDR) | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored when ARVALID = 0 | Sampled with the AR handshake | All |
| i_axi_arlen | Input | 8 | Burst length minus one (ARLEN) | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored when ARVALID = 0 | Sampled with the AR handshake | All |
| i_axi_arsize | Input | 3 | Bytes per beat, log2 (ARSIZE) | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored when ARVALID = 0 | Sampled with the AR handshake | All |
| i_axi_arburst | Input | 2 | Burst type (ARBURST) | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored when ARVALID = 0 | Sampled with the AR handshake | All |
| i_axi_arlock | Input | 1 | Exclusive access request (ARLOCK); ignored, the access is normal | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored | Sampled with the AR handshake | All |
| i_axi_arcache | Input | 4 | Memory attributes (ARCACHE); ignored | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored | Not used | All |
| i_axi_arprot | Input | 3 | Protection (ARPROT); bit 2 selects the instruction attribute, bits 1 and 0 are ignored | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored when ARVALID = 0 | Sampled with the AR handshake | All |
| i_axi_arqos | Input | 4 | Quality of service (ARQOS); ignored | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored | Not used | All |
| i_axi_arregion | Input | 4 | Region identifier (ARREGION); ignored | CLK-MAIN | data (valid with i_axi_arvalid) | Ignored | Not used | All |
| o_axi_rvalid | Output | 1 | Read data valid (RVALID); flip-flop output | CLK-MAIN | level | 0 | Held until i_axi_rready = 1 | All |
| i_axi_rready | Input | 1 | Read data ready (RREADY) | CLK-MAIN | level | Any | Sampled at the rising edge; handshake with o_axi_rvalid | All |
| o_axi_rid | Output | ID_W | Read ID (RID), the ARID of the burst | CLK-MAIN | data (valid with o_axi_rvalid) | 0 | Stable while RVALID = 1 and RREADY = 0 | All |
| o_axi_rdata | Output | DW | Read data (RDATA) | CLK-MAIN | data (valid with o_axi_rvalid) | 0 | Stable while RVALID = 1 and RREADY = 0 | All |
| o_axi_rresp | Output | 2 | Read response (RRESP): 2'b00 OKAY or 2'b10 SLVERR | CLK-MAIN | data (valid with o_axi_rvalid) | 0 | Stable while RVALID = 1 and RREADY = 0 | All |
| o_axi_rlast | Output | 1 | Last beat of a read burst (RLAST) | CLK-MAIN | data (valid with o_axi_rvalid) | 0 | Stable while RVALID = 1 and RREADY = 0 | All |
| o_tl_a_valid | Output | 1 | TL-UL a_valid: request valid; flip-flop output | CLK-MAIN | level | 0 | Held with stable payload until i_tl_a_ready = 1 | All |
| i_tl_a_ready | Input | 1 | TL-UL a_ready: request accepted by the device | CLK-MAIN | level | Any | Sampled at the rising edge; handshake with o_tl_a_valid | All |
| o_tl_a_opcode | Output | 3 | TL-UL a_opcode: Get 3'h4, PutFullData 3'h0, PutPartialData 3'h1 | CLK-MAIN | data (valid with o_tl_a_valid) | 0 | Stable while a_valid = 1 and a_ready = 0 | All |
| o_tl_a_param | Output | 3 | TL-UL a_param: unused, constant 3'b000 | CLK-MAIN | static | 0 | Constant | All |
| o_tl_a_size | Output | SZ | TL-UL a_size: log2 of the bytes of the request (AxSIZE) | CLK-MAIN | data (valid with o_tl_a_valid) | 0 | Stable while a_valid = 1 and a_ready = 0 | All |
| o_tl_a_src | Output | SRC | TL-UL a_source: tag (direction bit and slot index) | CLK-MAIN | data (valid with o_tl_a_valid) | 0 | Stable while a_valid = 1 and a_ready = 0 | All |
| o_tl_a_addr | Output | AW | TL-UL a_address: beat address aligned to the size | CLK-MAIN | data (valid with o_tl_a_valid) | 0 | Stable while a_valid = 1 and a_ready = 0 | All |
| o_tl_a_mask | Output | SB | TL-UL a_mask: byte lanes of the request | CLK-MAIN | data (valid with o_tl_a_valid) | 0 | Stable while a_valid = 1 and a_ready = 0 | All |
| o_tl_a_data | Output | DW | TL-UL a_data: write data, all ones for a read | CLK-MAIN | data (valid with o_tl_a_valid) | 0 | Stable while a_valid = 1 and a_ready = 0 | All |
| o_tl_a_user | Output | AU | TL-UL a_user: instr_type, integrity default bits, reserved 0 | CLK-MAIN | data (valid with o_tl_a_valid) | 0 | Stable while a_valid = 1 and a_ready = 0 | All |
| i_tl_d_valid | Input | 1 | TL-UL d_valid: response valid | CLK-MAIN | level | Device drives 0 in reset | Sampled at the rising edge; always accepted | All |
| o_tl_d_ready | Output | 1 | TL-UL d_ready: response accepted; 1 after reset, flip-flop output | CLK-MAIN | level | 0 | Registered; 1 from the second cycle after reset release (REQ-IF-006) | All |
| i_tl_d_opcode | Input | 3 | TL-UL d_opcode: AccessAck 3'h0 or AccessAckData 3'h1 | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored when d_valid = 0 | Sampled with the D handshake | All |
| i_tl_d_param | Input | 3 | TL-UL d_param: unused, ignored | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored | Not used | All |
| i_tl_d_size | Input | SZ | TL-UL d_size: size of the response, ignored | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored | Not used | All |
| i_tl_d_src | Input | SRC | TL-UL d_source: tag of the request that is answered | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored when d_valid = 0 | Sampled with the D handshake | All |
| i_tl_d_sink | Input | SK | TL-UL d_sink: unused, ignored | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored | Not used | All |
| i_tl_d_data | Input | DW | TL-UL d_data: read data | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored when d_valid = 0 | Sampled with the D handshake | All |
| i_tl_d_user | Input | DU | TL-UL d_user: response integrity bits, ignored | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored | Not used | All |
| i_tl_d_err | Input | 1 | TL-UL d_error: the request failed | CLK-MAIN | data (valid with i_tl_d_valid) | Ignored when d_valid = 0 | Sampled with the D handshake | All |
| o_evt_orphan_resp | Output | 1 | Pulse: a channel-D beat had no outstanding slot | CLK-MAIN | pulse (1 cycle) | 0 | Flip-flop output, 1 cycle after the beat | All |
| o_evt_bad_resp | Output | 1 | Pulse: a channel-D beat had an opcode that does not match its slot | CLK-MAIN | pulse (1 cycle) | 0 | Flip-flop output, 1 cycle after the beat | All |
| o_evt_axi_err_rd | Output | 1 | Pulse: an illegal AR burst was detected | CLK-MAIN | pulse (1 cycle) | 0 | Flip-flop output, 1 cycle after the detection | All |
| o_evt_axi_err_wr | Output | 1 | Pulse: an illegal AW burst or a WLAST mismatch was detected | CLK-MAIN | pulse (1 cycle) | 0 | Flip-flop output, 1 cycle after the detection | All |

### 6.3 Protocol behavior

**AXI4 side (REF-001).** Inputs are sampled at the rising edge of `i_clk_main`. A beat transfers at an edge where VALID and READY are both 1. `o_axi_awready`, `o_axi_wready`, `o_axi_arready` come from flip-flops and do not depend on the VALID of any channel in the same cycle (A3.2, A3.3: a subordinate may wait for VALID, and the bridge never makes a ready depend on another channel's valid, so no deadlock arises). `o_axi_bvalid` and `o_axi_rvalid` stay at 1 with stable payload until `i_axi_bready` / `i_axi_rready` is 1. Write response ordering follows REF-001 A3.3: B is presented only after the last W beat and the address were accepted and after the TL-UL response of the last beat.

| Case | Legal behavior | Illegal / unsupported case | IP response | Requirement IDs |
|---|---|---|---|---|
| Burst type INCR, length 1 to 256 | Beat k at `Aligned_Address + k × 2^AxSIZE` (first beat at `AxADDR`) | Burst crosses a 4 KB boundary (`Aligned_Address[11:0] + (AxLEN+1) × 2^AxSIZE` > 4096) | SLVERR for the whole burst, no TL-UL request, `o_evt_axi_err_rd` (AR) or `o_evt_axi_err_wr` (AW) | REQ-FUNC-003, REQ-ERR-003 |
| Burst type WRAP | Length 2, 4, 8, 16; start aligned to the transfer size; address wraps at the container boundary (A3.4.1) | Length not in {2, 4, 8, 16}, or start address not aligned to `2^AxSIZE` | SLVERR for the whole burst, no TL-UL request | REQ-FUNC-003, REQ-ERR-003 |
| Burst type FIXED | Same address on every beat; same byte lanes; length 1 to 16 | Length greater than 16 | SLVERR for the whole burst | REQ-FUNC-003, REQ-ERR-003 |
| Burst type 2'b11 | None | Reserved encoding | SLVERR for the whole burst | REQ-ERR-003 |
| Transfer size | `2^AxSIZE` ≤ `SB` bytes (narrow transfers allowed) | `2^AxSIZE` > `SB` | SLVERR for the whole burst | REQ-FUNC-004, REQ-ERR-003 |
| Unaligned INCR start | First beat transfers the bytes from `AxADDR` to the end of its aligned transfer | None | TL-UL request with aligned `a_address` and a partial `a_mask` | REQ-FUNC-004 |
| Write strobes | Any `WSTRB` pattern, including non-contiguous and all-zero | None | `WSTRB` AND lane mask goes to `a_mask`; opcode PutPartialData unless the mask is full (REQ-FUNC-005); the device may answer `d_error` | REQ-FUNC-005 |
| Exclusive access (`AxLOCK` = 1) | Treated as a normal access | None | Completes with OKAY (exclusive failed in AXI terms), never EXOKAY | REQ-FUNC-011 |
| `AxCACHE`, `AxQOS`, `AxREGION` | Any value | None | Ignored | REQ-FUNC-012 |
| `ARPROT[2]` | 0 = data, 1 = instruction | None | Becomes `instr_type` of the Get (False / True) | REQ-FUNC-008 |
| `AWPROT[2]` | 0 = data, 1 = instruction | None | Ignored; `instr_type` of a Put is False (DEC-025) | REQ-FUNC-008 |
| `AxID` | Any value, any reuse | None, except that a new ID waits while all ID contexts are busy | Stored with the slot, returned as `RID` / `BID`; order kept per ID (REQ-FUNC-009) | REQ-FUNC-009, REQ-FUNC-018 |
| W data before AW | Accepted by the W slice up to its depth, then `o_axi_wready` drops | None | Held until the AW burst is active | REQ-FUNC-015 |
| `WLAST` not matching `AWLEN` | None (master error) | Last beat without `WLAST`, or `WLAST` before the last beat | The burst ends after `AWLEN`+1 beats; `o_evt_axi_err_wr` pulses once per burst, at the first wrong beat | REQ-ERR-006 |
| Early termination, narrow `AxSIZE` above bus | Not allowed by REF-001 | Master error | As the illegal cases above | REQ-ERR-003 |

**Exclusive access and locks.** The bridge has no exclusive monitor. An exclusive read or write completes with OKAY, never EXOKAY. OKAY means that the exclusive access failed, but an exclusive write is still performed as a normal write and changes the memory. A lock that is built on exclusive accesses therefore never works behind this bridge: software retries for ever, or two Managers write the same lock. The SoC shall keep such accesses away from the bridge, for example with a monitor in the interconnect in front of it, or by placing locks in a memory that supports exclusive access.

**TL-UL side (REF-002, REF-006).** The bridge drives channel A: one request per cycle at most; `o_tl_a_valid` stays 1 with stable `o_tl_a_*` until `i_tl_a_ready` is 1. It accepts channel D with `o_tl_d_ready` = 1 from the second cycle after reset release (REQ-IF-006).

| Field of channel A | Value |
|---|---|
| `a_valid` | 1 for one request, held until `a_ready` |
| `a_opcode` | read: Get (3'h4); write: PutFullData (3'h0) when the mask covers all lanes of the aligned transfer region, otherwise PutPartialData (3'h1) |
| `a_param` | 3'b000 |
| `a_size` | `AxSIZE` truncated to `LPARA_SIZE_W` bits |
| `a_source` | tag: slot index in bits [`LPARA_SLOT_W`-1:0], direction in bit `LPARA_SLOT_W` (1 = write), zeros above (Section 9) |
| `a_address` | beat address `Address_N` with the low `AxSIZE` bits cleared |
| `a_mask` | read: byte lanes of the transfer; write: byte lanes AND `WSTRB` |
| `a_data` | write: `WDATA` unchanged; read: all ones (`BlankedAData`, REF-006) |
| `a_user` | `instr_type`: from `ARPROT[2]` for a Get (mubi4 True 4'h6, False 4'h9), always False for a Put, `cmd_intg` and `data_intg` all ones (`TL_A_USER_DEFAULT`), reserved bits 0 (REF-006) |

| Case | Legal behavior | Illegal / unsupported case | IP response | Requirement IDs |
|---|---|---|---|---|
| Response `AccessAckData` (d_opcode 3'h1) for a read slot | Data goes to `RDATA` of that beat | Opcode `AccessAck` for a read slot, or `AccessAckData` for a write slot | The slot completes with error (SLVERR), `o_evt_bad_resp` pulses (ASM-003) | REQ-ERR-004 |
| `d_error` = 1 | Response with error | None | Read: that beat SLVERR; write: the burst SLVERR (sticky) | REQ-ERR-001, REQ-ERR-002 |
| `d_source` of no outstanding slot | None | Orphaned response | Discarded, `o_evt_orphan_resp` pulses (REF-002 explicit error cases) | REQ-ERR-005 |
| Responses in another order than the requests | Allowed by REF-002 | None | Stored; returned in request order per AXI ID, and independent between IDs | REQ-FUNC-009, REQ-FUNC-010 |
| `d_param`, `d_sink`, `d_user`, `d_size` | Any value | None | Ignored (ASM-011) | REQ-IF-007 |
| Integrity of the command | Bits at TL_A_USER_DEFAULT | Device that checks integrity | Requires external `tlul_cmd_intg_gen` (DEP-003, DEP-004) | REQ-INT-001 |

### 6.4 Interrupts and events

There is no interrupt. Four status pulses go to the SoC (for example to an error counter or an alert block). They are not masked and not prioritized; simultaneous events produce simultaneous pulses.

| Signal/event | Polarity | Assert condition | Clear/deassert condition | Mask/priority | Crossing | Reset state |
|---|---|---|---|---|---|---|
| `o_evt_orphan_resp` | Active high pulse, 1 cycle | A channel-D beat whose tag is not an outstanding slot | Next cycle | None | None (CLK-MAIN) | 0 |
| `o_evt_bad_resp` | Active high pulse, 1 cycle | A channel-D beat with an opcode that does not match the direction of its slot | Next cycle | None | None (CLK-MAIN) | 0 |
| `o_evt_axi_err_rd` | Active high pulse, 1 cycle | An illegal AXI burst is detected at AR decode | Next cycle | None | None (CLK-MAIN) | 0 |
| `o_evt_axi_err_wr` | Active high pulse, 1 cycle | An illegal AXI burst is detected at AW decode, or the first `WLAST` that does not match `AWLEN` in a legal burst; one cycle per faulty burst | Next cycle | None | None (CLK-MAIN) | 0 |

## 7. Clock, reset, and power

### 7.1 Clock domains

| Domain | Clock port | Edge | Frequency range | Source | Relationship to other clocks | Gating policy |
|---|---|---|---|---|---|---|
| CLK-MAIN | `i_clk_main` | Rising | 800 MHz target | SoC clock controller | Single clock for the AXI side and the TL-UL side; the Manager and the device shall use the same clock | No clock gating inside the IP |

### 7.2 CDC and RDC

**N/A (DEC-004):** the AXI side and the TL-UL side use one clock, so there is no clock-domain crossing. A different clock for the TL-UL side needs an external TL-UL asynchronous FIFO (`tlul_fifo_async` of REF-002) or an AXI clock-crossing block.

The reset has one domain, so there is no reset-domain crossing inside the IP.

### 7.3 Reset domains and sequencing

| Reset ID | Port | Polarity / assertion | Sync or async | Scope | Deassertion | Reset value |
|---|---|---|---|---|---|---|
| RST-MAIN | `i_rst_n_main` | Active-low | Asynchronous assertion; deassertion shall be synchronous to `i_clk_main` (REF-001 A3.1.2), provided by the SoC reset controller | Whole IP | Synchronous release by the reset controller | All state is cleared: no outstanding slot, no burst active, all valid outputs 0, all ready outputs 0, payload outputs 0, pulse outputs 0 |

Reset behavior: (1) During reset the bridge drives `o_axi_rvalid`, `o_axi_bvalid`, and `o_tl_a_valid` low (REF-001 A3.1.2); the ready outputs are also 0. (2) Cycle 1 is the cycle that ends at the first rising edge of `i_clk_main` at which `i_rst_n_main` is sampled high; a TL-UL beat presented in cycle 1 is not accepted and has no effect until cycle 2. Cycle 1 is the first cycle with `o_axi_arready`, `o_axi_awready`, `o_axi_wready`, and `o_tl_d_ready` still 0 because they are flip-flops that are set by the first edge after release; they are 1 from the second cycle after release. (3) A reset aborts all in-flight work without a response. The AXI Manager and the TL-UL device shall be reset together with the bridge (DEP-006). This is a mandatory integration condition, because the bridge keeps no record of its requests across its own reset. (4) A TL-UL response that arrives after a reset for a request of the previous epoch is handled as an orphaned response (REQ-ERR-005) only while its tag is not allocated. The tag carries no epoch, and the lowest free slot is allocated first (DEC-020), so the first new request can take the same tag. The bridge then accepts the old response as the answer to the new request: a read returns the old data with OKAY, or a write gets its B response too early, without a status pulse for that beat. If the bridge has to be reset without the device, the system shall hold back every new AXI request until the device has returned the responses of all TL-UL requests that it accepted before the reset (DEC-026); each of them then gives one orphan beat. (5) There is no software reset, partial reset, or retention reset. Interrupt and status: the pulses are 0 in reset.

### 7.4 Power intent (if applicable)

**N/A (ASM-016):** the IP is assumed to have one power domain with no isolation, retention, or low-power state; power intent is owned by the SoC.

## 8. Parameters and elaboration configurations

All parameters are declared as `parameter logic [31:0]` with a name that starts with `PARA_`, with the three comment lines of the rule file immediately above each one. Derived local parameters (`localparam logic [31:0]`, names starting with `LPARA_`) follow the overridable parameters in the parameter port list. The port list is static for a given parameter set; parameter values change port widths only.

| Parameter | Purpose | Default | Legal values / range | Dependencies / invalid combinations | Effect |
|---|---|---|---|---|---|
| `PARA_DATA_W` | Data width of AXI `WDATA` / `RDATA` and TL-UL `a_data` / `d_data` (one value for both sides, DEC-003) | 32 | 32, 64, 128, 256, 512, 1024 | Power of two, multiple of 8; sets `LPARA_STRB_W`, `LPARA_SIZE_W` | Port widths, storage width, lane mask width |
| `PARA_ADDR_W` | Address width of `AxADDR` and `a_address` | 32 | 12 to 64 | At least 12 (the 4 KB boundary check uses bits [11:0]) | Port widths, address logic |
| `PARA_AXI_ID_W` | Width of `AxID`, `RID`, `BID` | 8 | 1 to 32 | None | Port widths, slot metadata |
| `PARA_TL_SRC_W` | Width of `a_source` / `d_source` | 8 | 2 to 32 | At least `LPARA_SLOT_W` + 1 | Tag width |
| `PARA_TL_AUSER_W` | Width of `a_user` | 18 | 18 to 64 | At least 18 (instr_type 4 + cmd_intg 7 + data_intg 7); bits above 17 are reserved and driven 0 | Port width |
| `PARA_TL_DUSER_W` | Width of the ignored `d_user` input | 14 | 1 to 64 | None | Port width |
| `PARA_TL_SINK_W` | Width of the ignored `d_sink` input | 1 | 1 to 8 | None | Port width |
| `PARA_NUM_RD` | Read slots = outstanding read beats | 16 | 2, 4, 8, 16, 32, 64, 128 | Power of two; at most 2^(`PARA_TL_SRC_W` − 1) | Read slot table, storage depth |
| `PARA_NUM_WR` | Write slots = outstanding write beats | 16 | 2, 4, 8, 16, 32, 64, 128 | Power of two; at most 2^(`PARA_TL_SRC_W` − 1) | Write slot table |
| `PARA_NUM_ID_RD` | ID contexts of the read direction = AXI IDs that can have read beats in flight at the same time | 4 | 1 to `PARA_NUM_RD` | At most `PARA_NUM_RD`; 1 serializes all IDs into one queue | Context table size |
| `PARA_NUM_ID_WR` | ID contexts of the write direction | 4 | 1 to `PARA_NUM_WR` | At most `PARA_NUM_WR` | Context table size |
| `PARA_ARB_MODE` | Arbitration between read and write requests | 0 | 0 = round-robin, 1 = read priority, 2 = write priority | None | Arbiter behavior |
| `PARA_ARB_LIMIT` | Bound of the wait of the non-preferred direction in the priority modes: ties the preferred direction may win in a row (REQ-FUNC-021) | 0 | 0 to 255 | Ignored with `PARA_ARB_MODE` = 0; 0 = fixed priority, no bound | Counter in the arbiter (width clog2(`PARA_ARB_LIMIT` + 1)); none when 0 |
| `PARA_STORE_MACRO` | Implementation of the read data storage | 0 | 0 = inferred array, 1 = SRAM macro wrapper | Macro model `VLSIT_CELL_SRAM_1W1R` of `common_rtl/000_Common` or the real macro | Storage module only; no change of ports or behavior |

| Derived parameter | Definition | Use |
|---|---|---|
| `LPARA_STRB_W` | `PARA_DATA_W` / 8 | Strobe and mask width |
| `LPARA_SIZE_W` | clog2(clog2(`LPARA_STRB_W`) + 1) | Width of `a_size` |
| `LPARA_BYTE_W` | clog2(`LPARA_STRB_W`) | Width of the byte offset |
| `LPARA_RD_IDX_W`, `LPARA_WR_IDX_W` | clog2(`PARA_NUM_RD`), clog2(`PARA_NUM_WR`) | Slot index widths |
| `LPARA_SLOT_W` | the larger of the two index widths | Position of the direction bit in the tag |

In words: `LPARA_STRB_W` = `PARA_DATA_W` / 8; `LPARA_SIZE_W` = clog2(clog2(`LPARA_STRB_W`) + 1) (2 bits for 32 bits, REF-002 "Signals"); `LPARA_BYTE_W` = clog2(`LPARA_STRB_W`); `LPARA_RD_IDX_W` = clog2(`PARA_NUM_RD`); `LPARA_WR_IDX_W` = clog2(`PARA_NUM_WR`); `LPARA_SLOT_W` = the larger of the two index widths.

| Configuration | Parameter overrides | Features/interfaces | Expected hierarchy | Elaboration/lint/synthesis target |
|---|---|---|---|---|
| CFG-BASE | Defaults | All | Section 14.2 | Elaborate, lint (0 errors, 0 warnings), synthesize |
| CFG-WIDE | `PARA_DATA_W` 256, `PARA_ADDR_W` 40, `PARA_AXI_ID_W` 4, `PARA_NUM_RD` 32 | All | Section 14.2 | Elaborate, lint |
| CFG-MACRO | `PARA_DATA_W` 64, `PARA_NUM_RD` 64, `PARA_STORE_MACRO` 1 | All | Storage module instantiates the macro wrapper | Elaborate, lint, synthesize with the macro model |
| CFG-ID2 | `PARA_AXI_ID_W` 2, `PARA_TL_SRC_W` 3, `PARA_NUM_RD` 4, `PARA_NUM_WR` 4, `PARA_NUM_ID_RD` 2, `PARA_NUM_ID_WR` 2 | All | Section 14.2 | Elaborate, lint |
| CFG-RDLIM | `PARA_ARB_MODE` 1, `PARA_ARB_LIMIT` 3 | All | Section 14.2 | Elaborate, lint |
| CFG-WRLIM | `PARA_ARB_MODE` 2, `PARA_ARB_LIMIT` 2 | All | Section 14.2 | Elaborate, lint |
| CFG-MIN | `PARA_AXI_ID_W` 1, `PARA_TL_SRC_W` 2, `PARA_NUM_RD` 2, `PARA_NUM_WR` 2, `PARA_NUM_ID_RD` 1, `PARA_NUM_ID_WR` 1 | All | Section 14.2 | Elaborate, lint |

A value outside the legal range, or a combination that breaks a dependency, stops the elaboration (REQ-PARAM-004). The module `m_vlsit_axi2tlul_param_chk` holds one check per parameter. A failed check instantiates a module that is deliberately not defined, so every simulation, lint, and synthesis tool stops with an unknown module whose name gives the parameter, for example `m_illegal_para_num_rd`. With legal values the module is empty. The checks do not cover an environment that breaks the protocol.

## 9. Data representation and arithmetic

Bit 0 is the least significant bit. Byte lane `i` of a data bus carries bits [8i+7:8i]; the byte lane of an address is `Address mod LPARA_STRB_W`. The bridge does not shift data: AXI and TL-UL use the same lane for the same address because both buses have the same width.

The slot index in `a_source` is implementation-defined (DEC-020): the bridge gives a request the lowest free slot of its direction, so a tag can be reused as soon as the response of its previous owner has retired. A tag is unique only among the outstanding requests (REQ-FUNC-007). The waveforms show the tags that this allocation produces.

| Quantity | Width | Encoding / range | Extension / truncation | Overflow / invalid behavior |
|---|---:|---|---|---|
| `AxLEN` | 8 | Beats = `AxLEN` + 1 (1 to 256) | None | WRAP not in {2, 4, 8, 16} beats, FIXED above 16 beats: illegal burst |
| `AxSIZE` | 3 | Bytes per beat `B` = 2^`AxSIZE` | Low `LPARA_SIZE_W` bits go to `a_size` | `B` > `LPARA_STRB_W`: illegal burst |
| `AxBURST` | 2 | 2'b00 FIXED, 2'b01 INCR, 2'b10 WRAP, 2'b11 reserved | None | 2'b11: illegal burst |
| Beat address `Address_N` | `PARA_ADDR_W` | `Address_1` = `AxADDR`; INCR: `Aligned_Address + (N−1)·B`; FIXED: `AxADDR`; WRAP: wraps at `Wrap_Boundary` (REF-001 A3.4.1 equations) | None | The address never leaves the 4 KB page of a legal burst |
| `a_address` | `PARA_ADDR_W` | `Address_N` with the low `AxSIZE` bits cleared | Bits [`AxSIZE`−1:0] cleared | None |
| Lane mask `lanes` | `LPARA_STRB_W` | With `off` = `Address_N` mod `LPARA_STRB_W` and `lo` = `off` for the first beat and for every beat of a FIXED burst, `lo` = `off` aligned down to `B` for all other beats, `hi` = (`off` aligned down to `B`) + `B` − 1: bit i is 1 when `lo` ≤ i ≤ `hi` | None | None |
| `a_mask` read | `LPARA_STRB_W` | `lanes` | None | None |
| `a_mask` write | `LPARA_STRB_W` | `WSTRB` AND `lanes` | None | Non-contiguous or zero mask is forwarded; the device decides (DEC-013) |
| Full region | `LPARA_STRB_W` | Bits [(`off` aligned down to `B`) + `B` − 1 : `off` aligned down to `B`] set | None | PutFullData when `a_mask` equals the full region, else PutPartialData |
| `a_source` / `d_source` | `PARA_TL_SRC_W` | Bit `LPARA_SLOT_W` = 1 for a write slot, bits [`LPARA_SLOT_W`−1:0] = slot index (read index zero-extended from `LPARA_RD_IDX_W`, write index from `LPARA_WR_IDX_W`), bits above = 0 | Zero extension | A response tag whose upper bits are not 0, or whose index is not outstanding, is an orphaned response |
| `a_user` | `PARA_TL_AUSER_W` | Packed, most significant first: reserved, `instr_type`, `cmd_intg`, `data_intg` (`tl_a_user_t` of REF-006); the four fields follow | None | None |
| `a_user[6:0]` | 7 | `data_intg` = 7'h7F | None | None |
| `a_user[13:7]` | 7 | `cmd_intg` = 7'h7F | None | None |
| `a_user[17:14]` | 4 | `instr_type` mubi4: for a Get 4'h6 (True) when `ARPROT[2]` = 1 and 4'h9 (False) when 0; for a Put always 4'h9 | None | None |
| `a_user[PARA_TL_AUSER_W−1:18]` | `PARA_TL_AUSER_W` − 18 | Reserved, 0 | None | None |
| `a_opcode` | 3 | Get 3'h4, PutFullData 3'h0, PutPartialData 3'h1 | None | Other values are never driven |
| `d_opcode` | 3 | AccessAck 3'h0 (write), AccessAckData 3'h1 (read) | None | Other values, or the wrong one for the slot: bad response |
| `RRESP`, `BRESP` | 2 | 2'b00 OKAY, 2'b10 SLVERR | None | EXOKAY (2'b01) and DECERR (2'b11) are never produced |
| `RDATA` of a beat with TL-UL error | `PARA_DATA_W` | 0 (DEC-022) | The `d_data` of the device is dropped | OpenTitan devices return all ones (`DataWhenError`, REF-006); the bridge does not forward it |
| `RDATA` of a beat of an illegal burst | `PARA_DATA_W` | 0 | None | None |

## 10. Detailed functional behavior

### 10.1 Modes and state transitions

The IP has no operating modes. Its sequencing is held in six state machines. The read and write request engines are explicit FSMs with an enumerated state register (`ENUM_ST_*`). The other four are lifecycles encoded by flag registers (valid, busy, pending, done, active) and not by an enumerated register; they are documented as FSMs because their flags fix the order of the responses, and their state names (`VREG_*`, `SLOT_*`, `CTX_*`, `RPATH_*`) are names given by this specification, not RTL identifiers. Every FSM runs on `i_clk_main` and is reset by the active-low asynchronous reset `i_rst_n_main` (Section 7.3); each figure draws that reset entry.

Each figure shows the state changes only. A state that stays in place while none of its exit conditions is true holds by default; this hold is described in the column "Hold behavior" and is not drawn as a loop (decision of the requester, 2026-11-29: the drawing tool cannot close the geometry rules with hold loops, so FSM drawing rule FSM-005 is not followed). The short transition labels are mapped to the exact RTL conditions in the tab CONDITION_MAPPING of the editable `.drawio` file and in the transition tables below.

| FSM ID | FSM | Owning block | States | Instances | Figure |
|---|---|---|---:|---|---|
| FSM-001 | Read request engine | `u_rd_req` (`m_vlsit_axi2tlul_rd_req`) | 3 | 1 | `figures/vlsit_fsm_rd_engine.svg` |
| FSM-002 | Write request engine | `u_wr_req` (`m_vlsit_axi2tlul_wr_req`) | 3 | 1 | `figures/vlsit_fsm_wr_engine.svg` |
| FSM-003 | Output register (A, R, B) | `u_arb` (A register), `u_rd_rob` (R register), `u_wr_rob` (B register) | 2 | 3, one per register | `figures/vlsit_fsm_out_reg.svg` |
| FSM-004 | Reorder slot | `u_rd_rob`, `u_wr_rob` | 3 | `PARA_NUM_RD` + `PARA_NUM_WR` | `figures/vlsit_fsm_slot.svg` |
| FSM-005 | ID context | `u_rd_rob`, `u_wr_rob` | 2 | `PARA_NUM_ID_RD` + `PARA_NUM_ID_WR` | `figures/vlsit_fsm_id_ctx.svg` |
| FSM-006 | R path | `u_rd_rob` | 2 | 1 | `figures/vlsit_fsm_r_path.svg` |

#### FSM-001 Read request engine

Purpose: turn each accepted AR burst into Get requests, or inject error beats for an illegal AR burst (REQ-ERR-003). Reset state: `ENUM_ST_IDLE`.

<!-- FSM-DIAGRAM:read request engine -->
![FSM state diagram of the read request engine](figures/vlsit_fsm_rd_engine.svg)

*Figure 10-1. FSM-001, read request engine (draw.io source: figures/vlsit_fsm_rd_engine.drawio).*

| Mode/state | Entry condition | Behavior | Exit condition | Outputs / side effects | Hold behavior |
|---|---|---|---|---|---|
| `ENUM_ST_IDLE` | Reset, or the last beat of a burst was issued, or the last error slot was allocated | Waits for an AR beat from the slice. A legal burst presents its first Get request in the first cycle in which the slice shows the beat, when the read slot table has min(burst beats, `PARA_NUM_RD`) free slots (REQ-FUNC-020) and the request slice has room; an illegal burst is taken without a request | T-RD-1 or T-RD-2 | Get request and slot allocation of the first beat; `o_evt_axi_err_rd` pulse when an illegal burst is taken | Holds while no AR beat is present, or while a free slot or room in the request slice is missing. A single-beat legal burst is issued and finished in this state without entering `ENUM_ST_BURST` |
| `ENUM_ST_BURST` | The first beat of a legal burst with more beats was issued | Issues one Get request per cycle when the request slice has room and a read slot is free; updates the address and the remaining count | T-RD-3 | Get request, slot allocation | Holds while room in the request slice or a free slot is missing |
| `ENUM_ST_ERR` | An illegal AR beat was taken | Allocates one error slot per cycle (RDATA 0, SLVERR, correct last flag) as long as read slots are free, for `AxLEN`+1 beats | T-RD-4 | Error slot allocation | Holds while no read slot is free |

| Transition | From | To | Trigger | Exact condition | Priority |
|---|---|---|---|---|---|
| T-RD-1 | `ENUM_ST_IDLE` | `ENUM_ST_ERR` | An illegal AR beat is present | `i_ar_valid & w_illegal` | Evaluated first |
| T-RD-2 | `ENUM_ST_IDLE` | `ENUM_ST_BURST` | The first beat of a legal burst was issued and beats remain | `w_alloc_en & ~w_cur_last` (T-RD-1 not taken) | After T-RD-1 |
| T-RD-3 | `ENUM_ST_BURST` | `ENUM_ST_IDLE` | The last beat was issued | `w_alloc_en & w_cur_last` | Only exit |
| T-RD-4 | `ENUM_ST_ERR` | `ENUM_ST_IDLE` | The last error slot was allocated | `w_alloc_en & w_cur_last` | Only exit |

#### FSM-002 Write request engine

Purpose: pair each AW burst with its W beats and issue Put requests, or discard the W beats of an illegal AW burst and return one error slot (REQ-ERR-003, REQ-ERR-006). Reset state: `ENUM_ST_IDLE`.

<!-- FSM-DIAGRAM:write request engine -->
![FSM state diagram of the write request engine](figures/vlsit_fsm_wr_engine.svg)

*Figure 10-2. FSM-002, write request engine (draw.io source: figures/vlsit_fsm_wr_engine.drawio).*

| Mode/state | Entry condition | Behavior | Exit condition | Outputs / side effects | Hold behavior |
|---|---|---|---|---|---|
| `ENUM_ST_IDLE` | Reset, or the last beat of a burst was issued, or the error slot was allocated | Waits for an AW beat. A legal burst presents its first Put request when an AW beat and a W beat are present, a write slot is free and the request slice has room; an illegal burst is taken without a request | T-WR-1 or T-WR-2 | Put request and slot allocation of the first beat; `o_evt_axi_err_wr` pulse when an illegal burst is taken | Holds while no AW beat is present, or while the W beat, a free slot or room in the request slice is missing. A single-beat legal burst is issued and finished in this state |
| `ENUM_ST_BURST` | The first beat of a legal burst with more beats was issued | Pairs each W beat with the next beat address; issues one Put request per W beat when the request slice has room and a write slot is free | T-WR-3 | Put request, slot allocation; `o_evt_axi_err_wr` pulse at the first `WLAST` of the burst that does not match the burst length | Holds while the W beat, room in the request slice or a free slot is missing |
| `ENUM_ST_DISC` | An illegal AW beat was taken | Accepts and drops one W beat per cycle; with the beat counted as the last one, allocates one error slot (needs a free write slot) | T-WR-4 | W beats consumed, error slot allocation | Holds while no W beat is present, or at the last beat while no write slot is free |

| Transition | From | To | Trigger | Exact condition | Priority |
|---|---|---|---|---|---|
| T-WR-1 | `ENUM_ST_IDLE` | `ENUM_ST_DISC` | An illegal AW beat is present | `i_aw_valid & w_illegal` | Evaluated first |
| T-WR-2 | `ENUM_ST_IDLE` | `ENUM_ST_BURST` | The first beat of a legal burst was issued and beats remain | `w_alloc_en & ~w_cur_last` (T-WR-1 not taken) | After T-WR-1 |
| T-WR-3 | `ENUM_ST_BURST` | `ENUM_ST_IDLE` | The last beat was issued | `w_alloc_en & w_cur_last` | Only exit |
| T-WR-4 | `ENUM_ST_DISC` | `ENUM_ST_IDLE` | The error slot was allocated with the last dropped W beat | `w_alloc_en` | Only exit |

#### FSM-003 Output register (A, R, B)

Purpose: hold one beat with stable payload until its receiver takes it, and accept the next beat in the cycle of the handshake (REQ-IF-004, REQ-IF-005). The same two states describe the A register (TL-UL channel A, flag `o_tl_a_valid`), the R register (`o_axi_rvalid`), and the B register (`o_axi_bvalid`). Reset state: `VREG_EMPTY`.

<!-- FSM-DIAGRAM:output register -->
![FSM state diagram of the output register](figures/vlsit_fsm_out_reg.svg)

*Figure 10-3. FSM-003, output register (draw.io source: figures/vlsit_fsm_out_reg.drawio).*

| Mode/state | Entry condition | Behavior | Exit condition | Outputs / side effects | Hold behavior |
|---|---|---|---|---|---|
| `VREG_EMPTY` | Reset, or the beat was taken and nothing was loaded | Accepts a new beat | T-REG-1 | The valid output is 0 | Holds while nothing is loaded |
| `VREG_FULL` | A beat was loaded | Holds the beat with stable payload until the receiver takes it: `i_tl_a_ready` for the A register, `i_axi_rready` for the R register, `i_axi_bready` for the B register. A new beat can be loaded in the cycle in which the old one is taken; the state then stays `VREG_FULL` with the new payload | T-REG-2 | The valid output is 1 | Holds until the receiver takes the beat |

| Transition | From | To | Trigger | Exact condition | Priority |
|---|---|---|---|---|---|
| T-REG-1 | `VREG_EMPTY` | `VREG_FULL` | A beat is loaded: the arbiter grants a request (A), a bypass or prefetch load (R), the slot with the last flag retires (B) | `w_load` (A: `w_gnt_rd` or `w_gnt_wr`; R: `w_bypass` or `w_load_pf`; B: retirement of the slot with the last flag) | Only entry |
| T-REG-2 | `VREG_FULL` | `VREG_EMPTY` | The receiver takes the beat and no new beat is loaded | `w_taken & ~w_load` (`w_taken`: `i_tl_a_ready`, `i_axi_rready`, `i_axi_bready`) | A new load in the same cycle keeps `VREG_FULL` |

#### FSM-004 Reorder slot

Purpose: follow one TL-UL request from allocation to retirement; one instance per slot of the read table and of the write table (REQ-FUNC-007, REQ-FUNC-010). Reset state: `SLOT_FREE`.

<!-- FSM-DIAGRAM:reorder slot -->
![FSM state diagram of the reorder slot](figures/vlsit_fsm_slot.svg)

*Figure 10-4. FSM-004, reorder slot (draw.io source: figures/vlsit_fsm_slot.drawio).*

| Mode/state | Entry condition | Behavior | Exit condition | Outputs / side effects | Hold behavior |
|---|---|---|---|---|---|
| `SLOT_FREE` | Reset, or the slot retired | Available; the lowest free slot of the direction is allocated (DEC-020) | T-SLOT-1 or T-SLOT-2 | None | Holds while no request is taken by the request slice and no error beat is injected |
| `SLOT_ALLOCATED` | A request was taken by the request slice; its slot index is the tag | Waits for the TL-UL response with this tag | T-SLOT-3 or T-SLOT-4 | None | Holds until the response arrives |
| `SLOT_DONE` | An error beat was injected, or the response was stored | The data (read) and the error flag wait until the slot is the oldest of its ID context and the output path can take it; slots of one ID retire in allocation order | T-SLOT-5 | R or B register loaded at retirement | Holds until the slot is the oldest of its context and the R path (read) or the B register (write) can take it |

| Transition | From | To | Trigger | Exact condition | Priority |
|---|---|---|---|---|---|
| T-SLOT-1 | `SLOT_FREE` | `SLOT_ALLOCATED` | The request slice takes a request | `w_do_alloc & ~i_alloc_gen` | None |
| T-SLOT-2 | `SLOT_FREE` | `SLOT_DONE` | An error beat of an illegal burst is injected | `w_do_alloc & i_alloc_gen` | None |
| T-SLOT-3 | `SLOT_ALLOCATED` | `SLOT_DONE` | The response arrives and cannot be returned at once; the data goes to the storage (read) | `i_cmp_valid & w_cmp_pend & ~w_bypass` | Exclusive with T-SLOT-4 |
| T-SLOT-4 | `SLOT_ALLOCATED` | `SLOT_FREE` | The response arrives, the slot is the oldest of its context and the output can take it in the same cycle (bypass) | `w_bypass` | Exclusive with T-SLOT-3 |
| T-SLOT-5 | `SLOT_DONE` | `SLOT_FREE` | The stored slot is retired | `w_fetch` (read table), `w_q_vld` (write table) | None |

#### FSM-005 ID context

Purpose: bind one AXI ID to the ordered queue of its slots (REQ-FUNC-009, REQ-FUNC-018); one instance per context of the read and of the write direction. Reset state: `CTX_FREE`.

<!-- FSM-DIAGRAM:ID context -->
![FSM state diagram of the ID context](figures/vlsit_fsm_id_ctx.svg)

*Figure 10-5. FSM-005, ID context (draw.io source: figures/vlsit_fsm_id_ctx.drawio).*

| Mode/state | Entry condition | Behavior | Exit condition | Outputs / side effects | Hold behavior |
|---|---|---|---|---|---|
| `CTX_FREE` | Reset, or the queue emptied and the ID is not pinned | Holds no ID. A burst whose ID has no context takes a free context; when none is free the burst waits at its request engine | T-CTX-1 | None | Holds while no burst of a new ID is allocated |
| `CTX_ACTIVE` | A burst of a new ID took the context | Keeps the ID and the allocation order of its slots; stays allocated while the request engine is issuing a burst of its ID (pin, REQ-FUNC-020) | T-CTX-2 | None | Holds while the context has an outstanding slot or is pinned |

| Transition | From | To | Trigger | Exact condition | Priority |
|---|---|---|---|---|---|
| T-CTX-1 | `CTX_FREE` | `CTX_ACTIVE` | A new ID takes this free context | `w_do_alloc`, no context holds the ID (every bit of `w_ctx_hit` is 0), and `w_ctx_free_oh[ctx]` | None |
| T-CTX-2 | `CTX_ACTIVE` | `CTX_FREE` | The queue is empty and the ID is not pinned | The queue is empty (`reg_ctx_empty[ctx]`, or the last slot retires: `w_retire & w_ret_ctx[ctx]` with `reg_ctx_head[ctx] == reg_ctx_tail[ctx]`), and not `w_do_alloc & w_ctx_hit[ctx]`, and not pinned (`i_pin_valid & reg_ctx_id[ctx] == i_pin_id`) | An allocation of the same ID in the same cycle keeps `CTX_ACTIVE` |

#### FSM-006 R path

Purpose: serve one read burst at a time on the R channel so that bursts do not interleave (REQ-FUNC-019). Reset state: `RPATH_IDLE`.

<!-- FSM-DIAGRAM:R path -->
![FSM state diagram of the R path](figures/vlsit_fsm_r_path.svg)

*Figure 10-6. FSM-006, R path (draw.io source: figures/vlsit_fsm_r_path.drawio).*

| Mode/state | Entry condition | Behavior | Exit condition | Outputs / side effects | Hold behavior |
|---|---|---|---|---|---|
| `RPATH_IDLE` | Reset, or the beat with the last flag was taken | Chooses the next context whose oldest slot is done (round-robin among the contexts with stored data), or passes a response straight through | T-RP-1 | R register loaded, `o_axi_rvalid` | Holds while no beat is taken. A single-beat burst is taken in this state, because its beat has the last flag |
| `RPATH_BURST` | The first beat of a burst with more beats was taken | Returns only beats of the ID context of that burst, waiting for a beat that is not yet done | T-RP-2 | R register loaded, `o_axi_rvalid` | Holds while the next beat of the burst is not done or the R register cannot take it |

| Transition | From | To | Trigger | Exact condition | Priority |
|---|---|---|---|---|---|
| T-RP-1 | `RPATH_IDLE` | `RPATH_BURST` | The first beat of a multi-beat burst is taken | `w_retire & ~reg_last[w_ret_slot]` | Exclusive with T-RP-2 |
| T-RP-2 | `RPATH_BURST` | `RPATH_IDLE` | The beat with the last flag is taken | `w_retire & reg_last[w_ret_slot]` | Exclusive with T-RP-1 |

### 10.2 Operations

One row per outcome that can be observed at the ports. "All configurations" means the configurations of Section 4. All inputs are sampled at the rising edge of `i_clk_main`; the cycle numbers are counted as in Section 10.3. Simultaneous events are in Section 10.4.

| Operation / scenario ID | Feature / TOP REQ IDs | Inputs, configuration and prior DUT state | Sampled trigger / acceptance and processing | Expected changes and new values | Expected holds | Clock edge, latency and ordering | SVA applicability |
|---|---|---|---|---|---|---|---|
| OP-001 | Read burst: REQ-FUNC-001, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-008, REQ-PERF-001, REQ-PERF-002 | All configurations. AR beat with legal attributes (Section 6.3); an ID context for `ARID` (held or free) and min(`ARLEN`+1, `PARA_NUM_RD`) free read slots | AR handshake (`i_axi_arvalid` = 1 and `o_axi_arready` = 1). The burst is split into `ARLEN`+1 beats; each beat is accepted when the request slice takes its request, which allocates its slot and tag | One Get per beat on `o_tl_a_*`: address, size, and mask of the beat, `o_tl_a_data` all ones, `o_tl_a_src` = slot index, instr_type from `ARPROT[2]`. One R beat per response: `RID` = `ARID`, `RDATA` = `i_tl_d_data`, `RRESP` = OKAY, `RLAST` = 1 on beat `ARLEN`+1 only. The slot is free after its beat left the slot table | No status pulse; B channel and write slots unchanged; `ARLOCK`, `ARCACHE`, `ARQOS`, `ARREGION`, and `ARPROT[1:0]` have no effect; without a free context or enough free slots no request is presented and the AR beat stays in the slice (COL-009) | First Get 3 cycles after the AR handshake cycle; an R beat 1 cycle after its channel-D handshake cycle (bypass), 2 cycles after its slot became the oldest (storage); one beat per cycle; in order per ID | Required |
| OP-002 | Write burst: REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-005, REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-008, REQ-FUNC-016, REQ-PERF-001, REQ-PERF-002 | All configurations. AW beat with legal attributes and `AWLEN`+1 W beats; an ID context for `AWID` (held or free) and one free write slot per beat | AW handshake, and one W handshake per beat. A beat is accepted when the request slice takes its request; the AW beat leaves its slice with the first W beat | One Put per W beat on `o_tl_a_*`: address and size of the beat, mask = `WSTRB` AND the lane mask, PutFullData for a full region and PutPartialData otherwise, `o_tl_a_data` = `WDATA`, `o_tl_a_src` = slot index with the direction bit 1, instr_type False. One B response: `BID` = `AWID`, `BRESP` = OKAY | No status pulse; R channel and read slots unchanged; `AWLOCK`, `AWCACHE`, `AWQOS`, `AWREGION`, and `AWPROT` have no effect; `o_axi_bvalid` stays 0 until the response of the last beat arrived and all older beats of the same ID retired | First Put 3 cycles after the first cycle in which AW and the first W beat were both accepted; B 1 cycle after the channel-D handshake cycle of the last beat; one beat per cycle; in order per ID | Required |
| OP-003 | Illegal read burst rejection: REQ-ERR-003 | All configurations. AR beat with an illegal attribute (Section 6.3) | AR handshake; the engine takes the AR beat from the slice and allocates `ARLEN`+1 error slots, one per cycle, when slots and a context are free | `ARLEN`+1 R beats with `RID` = `ARID`, `RRESP` = SLVERR, `RDATA` = 0, `RLAST` = 1 on the last; `o_evt_axi_err_rd` = 1 for one cycle | No TL-UL request: `o_tl_a_valid` is not set for this burst; the read data storage is not written; `o_evt_axi_err_wr` stays 0 | Pulse 1 cycle after the engine took the AR beat (2 cycles after the AR handshake cycle in an idle bridge); first R beat 5 cycles after the AR handshake cycle in an idle bridge; in order with the other bursts of the same ID | Required |
| OP-004 | Response collection: REQ-FUNC-009, REQ-FUNC-010, REQ-FUNC-017, REQ-FUNC-019, REQ-IF-006 | All configurations. At least one allocated slot that waits for its response | Channel-D handshake (`i_tl_d_valid` = 1 and `o_tl_d_ready` = 1) with the tag of that slot and the right opcode | Read slot that is the oldest of the context that the R path serves, with the R path free: the beat goes to the R register (bypass) and the slot is free. Any other read slot: the data goes to the storage and the slot becomes DONE. Write slot: it retires when it is the oldest of its context, otherwise it becomes DONE | `o_tl_d_ready` stays 1; the other slots, the order of the slots of an ID, and a burst that is already on R are not changed | Taken at the rising edge of the handshake cycle; one beat per cycle, in any order of the tags; R beats of one burst are consecutive | Required |
| OP-005 | Reset: REQ-RESET-001, REQ-RESET-002, REQ-RESET-003 | All configurations. Any state, with or without traffic in flight | `i_rst_n_main` = 0, taken at once (asynchronous assertion); released synchronously to `i_clk_main` | All control state is cleared (Section 7.3): no slot, no context, empty slices; every output is 0. After the release `o_axi_arready`, `o_axi_awready`, `o_axi_wready`, and `o_tl_d_ready` become 1. A response of a request from before the reset is orphaned (OP-010) | No R beat, B response, or TL-UL request of the traffic from before the reset appears; the payload of slots and storage is not reset and is not read before it is written | Outputs 0 without a clock edge; ready outputs 0 in the first and 1 from the second cycle after the release | Required |
| OP-006 | Arbitration: REQ-FUNC-013 | CFG-BASE, CFG-WIDE, CFG-MACRO, CFG-MIN, CFG-ID2. Round-robin mode (`PARA_ARB_MODE` = 0); a read request, a write request, or both in the request slices. The priority modes are in COL-002 | The A register is empty or its request is taken (`i_tl_a_ready` = 1) in this cycle | One request is granted and loaded into the A register: the only request, or in a tie the direction that was not granted last (the read request in the first tie after reset). The granted direction gets the lower priority for the next tie | A request that is not granted stays in its slice unchanged; without a request, or while the A register is stalled, the priority keeps its value | Grant in one cycle, `o_tl_a_valid` = 1 in the next cycle; at most one grant per cycle; a direction waits for at most one grant of the other one | Required |
| OP-007 | Illegal write burst rejection: REQ-ERR-003 | All configurations. AW beat with an illegal attribute (Section 6.3) and `AWLEN`+1 W beats | AW handshake; the engine takes the AW beat from the slice, drops one W beat per cycle, and allocates one error slot with the last W beat | One B response with `BID` = `AWID` and `BRESP` = SLVERR; `o_evt_axi_err_wr` = 1 for one cycle | No TL-UL request: `o_tl_a_valid` is not set for this burst; the value of `WLAST` has no effect (COL-013); `o_evt_axi_err_rd` stays 0 | Pulse 1 cycle after the engine took the AW beat (2 cycles after the AW handshake cycle in an idle bridge); B 3 cycles after the handshake cycle of the last W beat when the W beats arrive after the engine took the AW beat | Required |
| OP-008 | Device error: REQ-ERR-001, REQ-ERR-002 | All configurations. An allocated slot that waits for its response | Channel-D handshake with the tag of that slot and `i_tl_d_err` = 1 | Read: this R beat has `RRESP` = SLVERR and `RDATA` = 0. Write: the error is kept for the burst (sticky) and its one B response has `BRESP` = SLVERR | Read: `RID`, `RLAST`, and the other beats of the burst are not changed. Write: the remaining beats are still sent. No status pulse | Same latency and order as in OP-004; the sticky error is cleared when the last beat of the burst retires | Required |
| OP-009 | Wrong response opcode: REQ-ERR-004 | All configurations. An allocated slot that waits for its response | Channel-D handshake with the tag of that slot and an opcode that does not fit its direction (read: not AccessAckData; write: not AccessAck) | The slot completes as with a device error (OP-008); `o_evt_bad_resp` = 1 for one cycle | `o_evt_orphan_resp` stays 0; the other slots are not changed | Pulse in the cycle after the channel-D handshake cycle; response latency and order as in OP-004 | Required |
| OP-010 | Orphaned response: REQ-ERR-005, REQ-RESET-003 | All configurations. A tag with a bit above the direction bit set, a slot index out of range, or a slot that does not wait for a response | Channel-D handshake with that tag | The beat is discarded; `o_evt_orphan_resp` = 1 for one cycle per beat | No slot, storage word, R beat, or B response changes; `o_evt_bad_resp` stays 0, also with a wrong opcode | Pulse in the cycle after the channel-D handshake cycle; consecutive orphaned beats give consecutive pulse cycles | Required |
| OP-011 | Backpressure hold: REQ-IF-001, REQ-IF-004 | All configurations. An output register holds a beat: `o_tl_a_valid`, `o_axi_rvalid`, or `o_axi_bvalid` = 1 | The receiver is not ready at the rising edge: `i_tl_a_ready`, `i_axi_rready`, or `i_axi_bready` = 0 | None on the stalled channel. The stages before it fill, then the ready output of their AXI input falls (Section 10.4) | VALID stays 1 and every payload output of the stalled channel keeps its value; no beat is lost or duplicated | From the first stalled cycle until the cycle of the handshake, without a limit | Required |

### 10.3 Cycle-level behavior

**Conventions.** Cycle `cN` is the clock period that ends at the Nth rising edge shown in the waveform. A value is "sampled" at the rising edge that ends its cycle. A handshake takes place in the cycle in which VALID and READY are both 1. A signal that "appears in the next cycle" is the output of a flip-flop loaded at the edge that ends the current cycle.

**Waveform plan (rule R-024).** The requester confirmed on 2026-10-26 the list below (option A: all proposed waveforms; WF-019 was added after the per-ID ordering decision DEC-015). It covers every operation of 10.2, the success and the error case of the AXI and the TL-UL interface, and the special cases (reset, backpressure, back-to-back bursts, reordering, arbitration). On 2026-12-29 the function names of WF-006, WF-011 to WF-014, and WF-018 were adapted to the operation IDs of Section 10.2; the scenarios and the figures did not change. Every figure is drawn from the cycle behavior of this section; its WaveJSON source is beside it in `figures/`.

| Waveform ID | Function / operation | Scenario (success / error / corner) | Signals shown | Figure | Confirmed by user |
|---|---|---|---|---|---|
| WF-001 | OP-005 Reset | Corner: reset in the middle of traffic, release, ready outputs rise in the second cycle | i_rst_n_main, AXI VALID and READY, o_tl_a_valid, o_tl_d_ready | ![WF-001](figures/wf-001.svg); [WaveJSON](figures/wf-001.json) | 2026-10-26 |
| WF-002 | OP-001 Read burst | Success: single read beat, latency 3 + 1 cycles | AR, TL-UL A, TL-UL D, R | ![WF-002](figures/wf-002.svg); [WaveJSON](figures/wf-002.json) | 2026-10-26 |
| WF-003 | OP-001 Read burst | Success: four-beat INCR read at full rate | AR, TL-UL A, TL-UL D, R, RLAST | ![WF-003](figures/wf-003.svg); [WaveJSON](figures/wf-003.json) | 2026-10-26 |
| WF-004 | OP-001 Read burst | Corner: WRAP burst from the middle of the container, then FIXED burst, no bubble between bursts | araddr, o_tl_a_addr, tag | ![WF-004](figures/wf-004.svg); [WaveJSON](figures/wf-004.json) | 2026-10-26 |
| WF-005 | OP-001 Read burst | Corner: unaligned and narrow transfers (size, aligned address, lane mask) | o_tl_a_size, o_tl_a_addr, o_tl_a_mask | ![WF-005](figures/wf-005.svg); [WaveJSON](figures/wf-005.json) | 2026-10-26 |
| WF-006 | OP-011 Backpressure hold (read burst) | Corner: backpressure on i_tl_a_ready and i_axi_rready | TL-UL A, ready, R | ![WF-006](figures/wf-006.svg); [WaveJSON](figures/wf-006.json) | 2026-10-26 |
| WF-007 | OP-002 Write burst | Success: single write beat, AW and W in the same cycle | AW, W, TL-UL A, TL-UL D, B | ![WF-007](figures/wf-007.svg); [WaveJSON](figures/wf-007.json) | 2026-10-26 |
| WF-008 | OP-002 Write burst | Success: four-beat INCR write at full rate | AW, W, TL-UL A, TL-UL D, B | ![WF-008](figures/wf-008.svg); [WaveJSON](figures/wf-008.json) | 2026-10-26 |
| WF-009 | OP-002 Write burst | Corner: W before AW, then AW before W | AWVALID, WVALID, TL-UL A | ![WF-009](figures/wf-009.svg); [WaveJSON](figures/wf-009.json) | 2026-10-26 |
| WF-010 | OP-002 Write burst | Corner: WSTRB patterns select PutFullData and PutPartialData, non-contiguous strobes | wstrb, o_tl_a_opcode, o_tl_a_mask | ![WF-010](figures/wf-010.svg); [WaveJSON](figures/wf-010.json) | 2026-10-26 |
| WF-011 | OP-008 Device error | Error: i_tl_d_err on the third beat of a read burst gives SLVERR and RDATA 0 for that beat (DEC-022) | TL-UL D, R, rresp | ![WF-011](figures/wf-011.svg); [WaveJSON](figures/wf-011.json) | 2026-10-26 |
| WF-012 | OP-008 Device error | Error: i_tl_d_err on the second beat of a write burst gives SLVERR on B | TL-UL D, B, bresp | ![WF-012](figures/wf-012.svg); [WaveJSON](figures/wf-012.json) | 2026-10-26 |
| WF-013 | OP-003 Illegal read burst rejection | Error: read burst across a 4 KB boundary, no TL-UL request, SLVERR beats | AR, o_tl_a_valid, o_evt_axi_err_rd, R | ![WF-013](figures/wf-013.svg); [WaveJSON](figures/wf-013.json) | 2026-10-26 |
| WF-014 | OP-007 Illegal write burst rejection | Error: write burst with WRAP length 3, W beats dropped, SLVERR on B | AW, W, o_evt_axi_err_wr, B | ![WF-014](figures/wf-014.svg); [WaveJSON](figures/wf-014.json) | 2026-10-26 |
| WF-015 | OP-004 Response collection | Corner: two IDs, TL-UL responses in reverse order, the later ID overtakes | arid, TL-UL A, TL-UL D, rid, R | ![WF-015](figures/wf-015.svg); [WaveJSON](figures/wf-015.json) | 2026-10-26 |
| WF-016 | OP-006 Arbitration | Corner: read and write streams share channel A, round-robin | AR, AW, W, TL-UL A | ![WF-016](figures/wf-016.svg); [WaveJSON](figures/wf-016.json) | 2026-10-26 |
| WF-017 | OP-001 Read burst | Corner: exclusive read gives OKAY, ARPROT[2] sets instr_type | arlock, arprot, o_tl_a_user, R | ![WF-017](figures/wf-017.svg); [WaveJSON](figures/wf-017.json) | 2026-10-26 |
| WF-019 | OP-004 Response collection | Corner: one ID, TL-UL responses in reverse order, storage, R in request order | arid, TL-UL A, TL-UL D, rid, R | ![WF-019](figures/wf-019.svg); [WaveJSON](figures/wf-019.json) | 2026-10-26 |
| WF-018 | OP-009 Wrong response opcode, OP-010 Orphaned response | Error: wrong response opcode and orphaned response, two status pulses | TL-UL D, o_evt_bad_resp, o_evt_orphan_resp, R | ![WF-018](figures/wf-018.svg); [WaveJSON](figures/wf-018.json) | 2026-10-26 |

The cycle tables below are the reference for the waveforms. They assume that the TL-UL device has `i_tl_a_ready` = 1 and answers with `i_tl_d_valid` in the cycle after it accepted the request, that the AXI Manager has `i_axi_rready` = 1, and that the bridge is idle.

*Single read beat (OP-001, WF-002):*

| Cycle / event | Input condition | State/action | Output condition |
|---|---|---|---|
| c1 | `i_axi_arvalid` = 1, `o_axi_arready` = 1 | AR beat taken into the input slice at the end of c1 | `o_axi_arready` stays 1 |
| c2 | None | The engine checks the burst; read slot 0 is allocated and the request enters the read request slice at the end of c2 | None |
| c3 | None | The arbiter grants the request; the A register is loaded at the end of c3 | None |
| c4 | `i_tl_a_ready` = 1 | Request accepted at the end of c4 | `o_tl_a_valid` = 1, Get, `o_tl_a_src` = slot 0 |
| c5 | `i_tl_d_valid` = 1 (AccessAckData, tag slot 0, data) | Slot 0 is head and the R register is free: data goes to the R register at the end of c5 (bypass), slot 0 released | `o_tl_d_ready` = 1 |
| c6 | `i_axi_rready` = 1 | Handshake at the end of c6 | `o_axi_rvalid` = 1, `o_axi_rlast` = 1, `o_axi_rresp` = 00 |

*Four-beat INCR read, full rate (WF-003):* AR in c1; Get requests with tags 0, 1, 2, 3 in c4 to c7 (the slot of tag 0 is free again for a fifth request, DEC-020) (addresses A, A+4, A+8, A+12); channel-D beats in c5 to c8; R beats in c6 to c9 with `RLAST` in c9. One beat per cycle at every stage.

*Single write beat (OP-002, WF-007):* AW and W valid in c1 (both ready); Put request in c4; AccessAck in c5; `o_axi_bvalid` in c6.

*Four-beat INCR write, full rate (WF-008):* AW and W0 in c1, W1 to W3 in c2 to c4 (`WLAST` in c4); Put requests (write tags 0, 1, 2, 3, DEC-020) in c4 to c7; AccessAck in c5 to c8; `o_axi_bvalid` in c9.

*Illegal bursts (OP-003 with WF-013, OP-007 with WF-014):* the slice takes the AR (AW) beat in c1 and the engine takes it in c2; `o_evt_axi_err_rd` (read) or `o_evt_axi_err_wr` (write) pulses in c3; no `o_tl_a_valid`. A read gets its error beats in c6 to c9 (4 beats, `RLAST` in c9), 5 cycles after the AR handshake cycle: the engine allocates one error slot per cycle from c3, and the slots leave through the prefetch stage like stored beats. For a write burst of 3 beats whose first W beat arrives with the AW beat, the W handshakes take place in c1, c2 and c4: the W slice is full in c3, because the engine drops the first W beat in c3. The engine drops one W beat per cycle from c3, allocates the error slot with the last W beat in c5, and `o_axi_bvalid` appears in c7. When the W beats arrive after the engine took the AW beat, each W beat is dropped in the cycle after its handshake cycle and `o_axi_bvalid` appears 3 cycles after the handshake cycle of the last W beat.

*Different IDs, responses in reverse order (WF-015):* two single-beat reads with ARID 1 (tag 0, request in c4) and ARID 2 (tag 1, request in c5); the device answers tag 1 in c6 and tag 0 in c8. The context of ID 2 has its oldest slot done and the R path is idle, so the data goes straight to the R register in c6 and the R beat of ID 2 appears in c7. The R beat of ID 1 appears in c9 (bypass of the data that arrived in c8). The responses leave in a different order than the requests, which AXI allows for different IDs.

*Same ID, responses in reverse order (WF-019):* one read burst of 2 beats with one ARID: tags 0 and 1 are issued in c4 and c5; the device answers tag 1 in c6 and tag 0 in c8. The data of tag 1 goes to the storage in c6 (not the oldest slot of its context). The data of tag 0 goes to the R register in c8 (bypass); R beat 0 appears in c9. The oldest slot of the context is then the one of tag 1 and it is done; its data is read from the storage in c9 and R beat 1 appears in c11, 2 cycles after the slot became the oldest (PERF-002).

### 10.4 Arbitration, buffering, and throughput

**Arbitration.** Only requests in the request slices compete, and only in a cycle in which the A register can be loaded. A request enters its slice when it has a slot: a read request needs a free read slot, a write request needs a free write slot and a W beat. Two requests that enter the slices in the same cycle are a tie one cycle later. With `PARA_ARB_MODE` = 0 (round-robin) the grant alternates: after reset the first tie goes to the read request, and after each grant the other direction has priority in the next tie. A single requester always wins. With `PARA_ARB_MODE` = 1 the read request wins every tie, with 2 the write request wins every tie. With `PARA_ARB_LIMIT` = 0 a continuous stream of the preferred direction can starve the other one (the integrator should use a priority mode without a limit only with that knowledge); with `PARA_ARB_LIMIT` = N above 0 the next tie goes to the other direction after N consecutive ties won by the preferred direction, so the other direction waits for at most N grants (REQ-FUNC-021, DEC-023). The round-robin mode is the least-recently-granted order: the direction that was granted last has the lower priority in the next tie, so it needs no limit.

**Buffering.** The three input slices hold two beats each and the two request slices hold two requests each. The A register, the R register, and the B register each hold one beat. The slot tables hold `PARA_NUM_RD` and `PARA_NUM_WR` beats. When the A register is FULL and `i_tl_a_ready` is 0, the request slices fill, then the engines stall and the input slices fill; `o_axi_arready` / `o_axi_awready` / `o_axi_wready` fall when a slice has no room (one cycle in advance, because they are registered). The channel-D path never stalls (`o_tl_d_ready` = 1) because a slot is reserved for every request.

**Throughput.** In each direction the bridge accepts, issues, and returns one beat per cycle. The A channel carries at most one request per cycle for both directions together. A slot is occupied for at least four cycles (request slice, request on channel A, response, reuse), so one beat per cycle needs `PARA_NUM_RD` (or `PARA_NUM_WR`) of at least 4 plus the number of extra cycles that the device needs to answer and the Manager needs to accept (REQ-PERF-004).

**Ordering.** Slots of one AXI ID retire in allocation order, so R beats and B responses with equal ID leave in the order of their requests (REF-001 A5.2, A6.5). Slots of different IDs retire independently: a burst of ID 2 may be returned before an earlier burst of ID 1 (DEC-015). R beats of different bursts are never interleaved: once the first beat of a burst is on R, only that burst is served until `RLAST` (DEC-016). There is no ordering between reads and writes except the order in which the arbiter placed the requests on channel A; a dependency between a read and a write is the Manager's responsibility (REF-001 A6). Limits: a burst of a new ID waits when all ID contexts are busy (REQ-FUNC-018), and a burst that has started on R waits for its own slow beat without serving other IDs.

**Context allocation.** At the first beat of a burst the engine looks for a context that holds the same ID; if none, it takes a free context; if none is free, the engine waits and presents no request. The context is freed when its last outstanding slot retires. A burst of an ID that already has a context joins it, so beats of equal IDs stay in one queue. The context is pinned while the request engine still issues a burst of its ID: it stays allocated, with an empty queue if needed, until the last beat of the burst was allocated, so the sticky error of a write burst and the position of a read burst are kept and the context cannot be taken by another ID in the middle of a burst.

**Slot reservation.** The first beat of a read burst is presented only when the read slot table has at least as many free slots as the burst has beats (at most the table size); a burst longer than the table waits until the table is empty. The reservation guarantees that the beats of a burst that the R path serves can always be issued, which makes a deadlock between the burst lock of the R path and the slots held by other IDs impossible (REQ-FUNC-020). The cost is that a burst waits at its engine while older beats hold too many slots.

**Retirement.** At most one slot retires per cycle in each direction. *Read:* when the R path is IDLE it chooses a context whose oldest slot is done, giving priority to contexts whose data is in the storage (round-robin among them) and otherwise taking the context of the beat that arrives from channel D; that context's burst is then returned beat by beat until the beat with the last flag. A beat is loaded into the R register directly from channel D (bypass) when its slot is the oldest of the chosen context and the R register can accept in that cycle, and from the storage otherwise. A read of the storage for the next beat may be issued in the cycle in which the previous beat is loaded (prefetch), so that stored beats return back-to-back after a start-up of one cycle. *Write:* each context retires its oldest slot when it is done; one slot per cycle over all contexts (round-robin); the slot with the last flag loads the B register in the same edge if the B register is free or is being taken, otherwise only the retirement of that slot waits.

**Simultaneous events (rule R-091).** All state changes at the rising edge of `i_clk_main`. A decision uses the registered state of the slots, the contexts, and the free counts, so a resource that is released at an edge is available from the next cycle.

| Collision ID | Events and coincidence condition | State, configuration and clock edge | Priority / combined action | Final values, holds and observation cycle | Governing requirement / section | SVA applicability |
|---|---|---|---|---|---|---|
| COL-001 | Read request and write request in the request slices in the same cycle (tie), round-robin mode | CFG-BASE, CFG-WIDE, CFG-MACRO, CFG-MIN, CFG-ID2. `PARA_ARB_MODE` = 0; the A register can be loaded at this edge | One winner: the direction that was not granted last; the read request in the first tie after reset | The winner is in the A register in the next cycle; the loser stays in its slice and wins the next tie | REQ-FUNC-013; Section 10.4, Arbitration | Required |
| COL-002 | The same tie in a priority mode | CFG-RDLIM, CFG-WRLIM. `PARA_ARB_MODE` = 1 or 2 with `PARA_ARB_LIMIT` = N above 0; the A register can be loaded at this edge. A mode without a limit (N = 0) has no configuration of its own in Section 4 | One winner: the preferred direction; after N consecutive ties won by it, the other direction. With N = 0 the preferred direction wins every tie | The winner is in the A register in the next cycle. A tie won by the preferred direction adds 1 to the count of lost ties, a grant of the other direction sets it to 0, any other cycle holds it; the count never exceeds N | REQ-FUNC-014, REQ-FUNC-021; Section 10.4, Arbitration | Required |
| COL-003 | AW beat and first W beat of a burst arrive in the same cycle, or either one before the other | CFG-BASE. Write input slices not full. The behavior does not depend on a parameter | Both are accepted independently; `o_axi_awready` does not depend on `i_axi_wvalid`, and `o_axi_wready` does not depend on `i_axi_awvalid` | The first Put appears 3 cycles after the first cycle in which both were accepted; the beat that came first waits in its slice, W beats up to the depth of the slice | REQ-FUNC-015, REQ-FUNC-016, REQ-IF-008; Section 6.2; REF-001 A3.3 | Alternative: TEST-005 - the independence of the ready outputs is a structural property of registered outputs, and the arrival orders are covered by directed stimulus with the scoreboard |
| COL-004 | A slot is allocated and another slot of the same direction retires at the same edge | All configurations. Free count of at least the number of slots that the new beat needs | Both take effect | The free count does not change; the new slot is occupied and the retired slot is free in the next cycle | REQ-PERF-004, REQ-PARAM-003; Section 10.4, Buffering | Required |
| COL-005 | A slot retires in the cycle in which a beat waits for a free slot | All configurations. Free count below the number of slots that the beat needs | The retirement takes effect; the allocation is deferred, because it uses the registered free count | The free count rises by 1 at this edge; the waiting beat can be allocated from the next cycle | REQ-PERF-004, REQ-PARAM-003; Section 10.4, Slot reservation | Required |
| COL-006 | The only slot of an ID context retires and a beat with the same ID is allocated at the same edge | All configurations. The context holds one slot | Both take effect; the context is not released | The context stays allocated with its ID and the new slot is its oldest and newest slot; the order of the ID is kept | REQ-FUNC-009, REQ-FUNC-018; Section 10.4, Context allocation | Required |
| COL-007 | A response for the oldest slot of one context arrives while stored data (read) or a done slot (write) of another context can retire | All configurations. No burst is on the R path (read); at most one slot retires per direction at an edge | The stored beat has priority; the arriving beat is not dropped, it is stored | The stored beat retires; the slot of the arriving beat becomes DONE and retires later in the order of its ID | REQ-FUNC-009, REQ-FUNC-010, REQ-FUNC-016, REQ-FUNC-019; Section 10.4, Retirement | Required |
| COL-008 | An output register is taken and its next beat is ready in the same cycle (A, R, and B register) | All configurations. VALID and READY of the output are 1 | Both take effect: unload and load at the same edge | VALID stays 1 with the new payload in the next cycle; no bubble | REQ-IF-005, REQ-PERF-003, REQ-PERF-005; Section 10.4, Throughput | Required |
| COL-009 | A new burst reaches the head of its request engine while its resources are in use | All configurations. All ID contexts belong to other IDs, or (read) fewer free slots than min(burst beats, `PARA_NUM_RD`) | The burst is deferred at its engine, without a request and without an event. A context released at an edge can be used from the next cycle | No slot, context, or output changes for the waiting burst; it starts in the first cycle in which the registered state offers a context and the slots | REQ-FUNC-018, REQ-FUNC-020, REQ-PERF-004; Section 10.4, Context allocation and Slot reservation | Required |
| COL-010 | A channel-D beat arrives while the R or the B register is full and its READY is 0 | All configurations. `o_axi_rvalid` = 1 with `i_axi_rready` = 0, or `o_axi_bvalid` = 1 with `i_axi_bready` = 0 | The beat is accepted and stored; the stall does not reach channel D | `o_tl_d_ready` stays 1; the slot becomes DONE; the R or B register keeps its value | REQ-FUNC-017, REQ-IF-006; Section 10.4, Buffering | Required |
| COL-011 | `i_tl_d_err` = 1 and a wrong opcode in the same channel-D beat | All configurations. The tag is a slot that waits for its response | The causes are combined into one error | One SLVERR (R beat, or B of the burst); `o_evt_bad_resp` = 1 for one cycle in the next cycle; `o_evt_orphan_resp` stays 0 | REQ-ERR-004; Section 12, ERR-001, ERR-002, ERR-004 | Required |
| COL-012 | A W beat of a legal burst has a `WLAST` that does not fit its position (0 on beat `AWLEN`+1, or 1 earlier) | All configurations. Write engine in a legal burst | `AWLEN` has priority; `WLAST` does not change the length of the burst | The burst ends after `AWLEN`+1 beats with its normal B response; `o_evt_axi_err_wr` = 1 for one cycle, in the cycle after the first beat with a wrong `WLAST` was taken by the engine; further wrong beats of this burst give no pulse | REQ-ERR-006; Section 12, ERR-006 | Required |
| COL-013 | A wrong `WLAST` inside an illegal write burst | All configurations. Write engine drops the W beats of an illegal burst | The illegal attribute has priority; the wrong `WLAST` is ignored | Exactly one pulse of `o_evt_axi_err_wr` for the burst, the one of OP-007; one B with SLVERR | REQ-ERR-003, REQ-ERR-006; Section 12, ERR-003, ERR-006 | Required |
| COL-014 | A stray response carries the tag of a slot that is allocated at the same edge, or whose request has not been accepted yet | All configurations. Same edge: the slot is still free. Later: the slot waits for its response. The device breaks the TL-UL rules, or a response is left from before a reset | Same edge: the response is orphaned and the allocation takes effect. After that edge the bridge cannot tell the stray response from the right one and takes it | Same edge: `o_evt_orphan_resp` = 1 in the next cycle and the new slot waits for its own response. Later: the slot completes with the stray data; the integrator prevents this with the reset condition of DEC-026 | REQ-ERR-005, REQ-RESET-003; Section 12, ERR-005; DEC-026 | Required |
| COL-015 | Reset is asserted in a cycle with a handshake on any channel | All configurations. `i_rst_n_main` falls | Reset has priority over every other event | All control state and all outputs are 0; the transfer of an edge that comes after the assertion has no effect | REQ-RESET-001, REQ-RESET-002; Section 7.3 | Required |
| COL-016 | A read and a write of the same word of the read data storage | CFG-BASE, CFG-MACRO. Array storage and macro storage | Impossible: a word is written when its response arrives and read only after the slot is DONE, in a later cycle | Not applicable: there is no coincidence and therefore no final value to define | REQ-FUNC-010, REQ-RTL-002; Section 10.5 | Alternative: TEST-018 - the same stimulus on both storages gives identical outputs with right data; the storage is internal and has no port to observe |

### 10.5 Memories and storage

| Storage ID | Kind | Depth × width | Ports | Read latency | Write mask | Reset/init | ECC/parity | Implementation |
|---|---|---|---|---|---|---|---|---|
| MEM-001 | Read data storage (`u_rd_store`) | `PARA_NUM_RD` × `PARA_DATA_W` | 1 write, 1 read | 1 cycle (registered read data) | None (whole word) | None; a word is read only after it was written (validity by the DONE flag) | None | Inferred array when `PARA_STORE_MACRO` = 0; wrapper of an SRAM macro when 1 |
| MEM-002 | Read slot table and ID context table | `PARA_NUM_RD` × (`PARA_AXI_ID_W` + 6 flags (busy, pending, done, error, error beat of an illegal burst, last) + link to the next slot of the context) and `PARA_NUM_ID_RD` × (`PARA_AXI_ID_W` + 2 flags (valid, empty) + oldest and newest slot); one free-slot counter | Flip-flops | Combinational | None | Reset to free | None | Flip-flops |
| MEM-003 | Write slot table and ID context table | `PARA_NUM_WR` × (`PARA_AXI_ID_W` + 5 flags (busy, pending, done, error, last) + link) and `PARA_NUM_ID_WR` × (`PARA_AXI_ID_W` + 3 flags (valid, empty, sticky error) + oldest and newest slot); one free-slot counter | Flip-flops | Combinational | None | Reset to free | None | Flip-flops |

A read and a write of the same word cannot happen in the same cycle: a word is written when its response arrives and read only after the slot is DONE, in a later cycle. The storage module has no collision behavior to specify. With `PARA_STORE_MACRO` = 1 the storage module instantiates the library wrapper `m_vlsit_sfifo_ram_macro` (`common_rtl/000_Common/rtl_lib`, reused by decision DEC-019), which instantiates only the cell `VLSIT_CELL_SRAM_1W1R` (the stand-in macro model) with the whole word written (`BWEB` = 0); the read enable is high only in the cycles in which a stored beat is fetched, so the read data stays unchanged between fetches. A real macro is mapped in that wrapper. The rest of the IP does not change when the storage is replaced.

## 11. Register and programming model

**Not required (confirmed by user, 2026-10-26):** the IP has no software-visible registers; the status outputs are four pulses (Section 6.4) and the configuration is by parameters.

## 12. Error handling and recovery

| Error ID | Detection condition | Observable response/status | Interrupt | Clear/recovery | Reset behavior |
|---|---|---|---|---|---|
| ERR-001 | `d_error` = 1 on the response of a read slot | `RRESP` = SLVERR for that beat only, `RDATA` = 0 (DEC-022); other beats and `RLAST` unchanged | None (no event pulse: a bus error is reported through AXI) | None needed | Slot cleared |
| ERR-002 | `d_error` = 1 on the response of any beat of a write burst | One `BRESP` = SLVERR for the burst (sticky over the beats); all beats are still sent | None | None needed | Cleared |
| ERR-003 | Illegal AR or AW attribute: reserved burst, size above bus, WRAP length or alignment, FIXED above 16 beats, INCR across 4 KB | No TL-UL request. Read: `AxLEN`+1 R beats, SLVERR, data 0, `RLAST` on the last. Write: W beats dropped, one B with SLVERR. `o_evt_axi_err_rd` (read) or `o_evt_axi_err_wr` (write) | Pulse | None needed | Cleared |
| ERR-004 | `d_opcode` not equal to AccessAckData (read slot) or AccessAck (write slot) | The slot completes with SLVERR, `o_evt_bad_resp` | Pulse | None needed | Cleared |
| ERR-005 | Channel-D beat whose tag has an upper bit set, a slot index out of range, or a slot that is not ALLOCATED | The beat is discarded, `o_evt_orphan_resp` | Pulse | None needed | Cleared |
| ERR-006 | `WLAST` = 0 on the `AxLEN`+1th W beat, or `WLAST` = 1 earlier | The burst length of AW is kept; `o_evt_axi_err_wr` once per burst, none in addition to ERR-003 | Pulse | None needed | Cleared |

Resource exhaustion (no free slot) is not an error: the engines wait. Simultaneous causes in one beat (for example `d_error` and a wrong opcode) give one SLVERR; the pulses of all detected causes are raised. The bridge has no timeout: a device that never answers keeps its slots allocated and blocks the retirement of that direction until reset (DEC-010). The AXI response codes DECERR and EXOKAY are never produced.

## 13. Performance, power, and area

The latency and throughput figures are hard requirements and hold for every configuration with at least four slots per direction; with fewer slots the latency still holds and the throughput is slots / 4 beats per cycle. The frequency goal is 800 MHz for up to 32 read slots and 16 write slots, the largest tables that meet it in the estimate; 128 slots are not covered by the goal (DEC-028), and sizes in between were not measured. No library, corner, area or power target is given (TBD-001); the timing evidence is the estimate with a generated library in `synth/timing_report.md`.

| Metric ID | Metric | Target / limit | Conditions | Measurement method | Hard / goal |
|---|---|---|---|---|---|
| PERF-001 | Request latency: cycles from the AR (or AW with its first W beat) handshake cycle to the first cycle with `o_tl_a_valid` = 1 | 3 cycles (a_valid in the third cycle after the handshake) | Idle bridge, `i_tl_a_ready` = 1, free slot, arbiter not busy with the other direction | Simulation cycle count (WF-002, WF-007) | Hard |
| PERF-002 | Response latency: cycles from the channel-D handshake cycle of a head slot to the first cycle with `o_axi_rvalid` = 1 (read) or, for the last beat, `o_axi_bvalid` = 1 (write) | 1 cycle (bypass); 2 cycles for a stored read beat | `i_axi_rready` / `i_axi_bready` low or high, R and B register free | Simulation cycle count | Hard |
| PERF-003 | Sustained throughput per direction | 1 beat per cycle (0 bubbles between beats of a burst and between consecutive bursts) | Inputs valid, receivers ready, device answers one beat per cycle, enough slots: for reads `PARA_NUM_RD` ≥ L + 3 + k, for writes `PARA_NUM_WR` ≥ 4 + k ("Slots for full rate" below) | Simulation throughput run (TEST-015) | Hard |
| PERF-004 | Outstanding capacity | `PARA_NUM_RD` read beats and `PARA_NUM_WR` write beats, over at most `PARA_NUM_ID_RD` and `PARA_NUM_ID_WR` different IDs; full rate inside a burst needs `PARA_NUM_RD` ≥ 4 + extra device and Manager delay in cycles, full rate over consecutive read bursts needs the larger number of PERF-003, and a stream of at most `PARA_NUM_ID_RD` IDs | Round trip = device delay + 4 | Analysis and TEST-015 | Hard |
| PPA-001 | Maximum frequency | 800 MHz | Up to 32 read and 16 write slots (DEC-028); generated library, no real corner (TBD-001) | Estimate with Yosys and OpenSTA, `synth/timing_report.md` | Goal |
| PPA-002 | Area | TBD-001 | Library to be set | Cell area | Goal |
| PPA-003 | Dynamic and leakage power | TBD-001 | Activity and corner to be set | Power analysis | Goal |

**Slots for full rate.** L is the number of beats of a read burst and k the number of extra cycles that the device needs to answer (0 = the answer comes in the cycle after the request). A slot is used again 4 + k cycles after its request.

- *Inside a burst, and for writes:* the rate is min(1, slots / (4 + k)) beats per cycle.
- *Consecutive read bursts:* the first beat of a burst waits for min(L, `PARA_NUM_RD`) free slots (REQ-FUNC-020). There is no gap between two bursts when `PARA_NUM_RD` ≥ L + 3 + k. A burst that fills the table (L = `PARA_NUM_RD`) always has a gap of 3 + k cycles, because the table has to be empty first.
- *Choice of the table:* the default of 16 read slots does not give the full rate for a stream of 16-beat reads. A system that needs it sets `PARA_NUM_RD` = 32, which also meets 800 MHz in the estimate.

Measured with `burst_rate` of the testbench (REL-28): four consecutive read bursts, one ID, ready receivers. The request times agree with the rules above in every cycle.

| Burst length L | Read slots | k = 1 | k = 4 | k = 8 |
|---:|---:|---|---|---|
| 16 | 16 (default) | 1 burst per 20 cycles, 0.80 beats per cycle | 23 cycles, 0.70 | 27 cycles, 0.59 |
| 16 | 32 | 16 cycles, 1.00 | 16 cycles, 1.00 | 16 cycles, 1.00 |
| 12 | 16 | 12 cycles, 1.00 | 15 cycles, 0.80 | 19 cycles, 0.63 |
| 8 | 16 | 8 cycles, 1.00 | 8 cycles, 1.00 | 19 cycles for 2 bursts (alternately 11 and 8), 0.84 |

### 13.1 Frequency and combinational logic depth targets

FO4 is the delay of an inverter that drives four copies of itself. The conversion uses FO4 = 10 ps, the assumption of the generated library, so one period is 125 FO4.

| Target ID | Clock domain | Target frequency (period) | Hard / goal | Usable logic time per stage | Maximum combinational depth per register-to-register stage | Input and output logic budget | Technology basis | Source |
|---|---|---|---|---|---|---|---|---|
| FREQ-001 | CLK-MAIN | 800 MHz (1.25 ns) | Goal, up to 32 read and 16 write slots | 1.25 ns, setup included; no clock uncertainty is modeled | 125 FO4 | Inputs 45 % of the period (56 FO4), ready inputs 35 % (43 FO4); outputs 60 % (75 FO4), as in the delivered SDC | Generated library, FO4 = 10 ps assumed, no wires and no corners | Requester 2026-12-28 (frequency) and 2026-12-29 (library, size limit); DEC-028 |

### 13.2 Deep combinational paths and architecture decisions

| Path ID | Block / function | Start register -> end register | Estimated depth (method) | Target | Decision | Latency or interface impact | Requirement |
|---|---|---|---|---|---|---|---|
| DP-001 | Burst check, slot check, arbitration, next address | AXI request inputs -> request engine address | 59 to 67 FO4 before DEC-028 (Yosys, OpenSTA) | FREQ-001, input budget | Pipeline stage: registered input slices and a request slice per direction | +2 cycles of request latency | REQ-PERF-001, REQ-IF-003 |
| DP-002 | Next address of a burst | Input slice -> request engine address | 41 to 45 FO4 (`min`, `base`) | FREQ-001 | Meets the target | None | REQ-FUNC-003 |
| DP-003 | Response decode into the slot links | `i_tl_d_src` -> `u_rd_rob` slot links | 35 FO4 (`base`) | FREQ-001, input budget | Meets the target | None | REQ-PERF-002 |
| DP-004 | Retirement and slot links of the write table | `i_axi_bready` -> `u_wr_rob` slot links | 41 FO4 (`wide`); 70 FO4 with 128 slots | FREQ-001, budget of the ready inputs (43 FO4) | Meets the target up to `wide`, with about 3 FO4 of margin; 128 slots are excluded from the goal (DEC-028) | None | REQ-PERF-002 |
| DP-005 | Oldest-slot pointer of a context | Inside `u_rd_rob` | 153 FO4 with 128 slots | FREQ-001 | Over the target: 128 slots are excluded from the goal (DEC-028) | None | REQ-FUNC-009 |

Timing closure is not claimed from RTL synthesis; the constraints of Section 17 and the SDC delivered with the RTL are the basis for the analysis.

## 14. RTL implementation contract

### 14.1 Required coding baseline

The VLSIT RTL Design Rules v2 (REF-003) are the mandatory RTL coding authority; the RTL of this IP shall comply with them without project-local exceptions (REQ-RTL-003). The rules that shape this IP most: one synthesizable module per file; a structural top; ANSI port lists with `input wire` and `output logic`; the port naming of Section 2.2; `parameter logic [31:0]` parameters named `PARA_...` with the three comment lines; registers named with the prefix `reg_`, nets with the prefix `w_`; `always_ff` with one clock per process; no latch, no `initial`, no delay, no macro in the design files; cell and macro instances named with the prefix `u_dont_touch_` and only in wrapper modules (R-028 of the skill). The slices, engines, and tables are plain RTL; the only library cell instance is the SRAM macro cell in the wrapper of Section 10.5.

### 14.2 RTL hierarchy

Files of the IP are in `common_rtl/008_AXI2TLUL_Bridge/rtl`; the macro wrapper is shared library RTL in `common_rtl/000_Common/rtl_lib`; the cell model is in `common_rtl/000_Common/rtl_cells`.

| Module | Responsibility | Parent / instance | Clock/reset domains | Interface |
|---|---|---|---|---|
| `m_vlsit_axi2tlul_top` | Structural top: ports, parameters, interconnect, instances only | (top) | CLK-MAIN / RST-MAIN | Section 6.2 |
| `m_vlsit_axi2tlul_skid` | Two-entry slice with registered ready, valid and payload | top / `u_ar_skid`, `u_aw_skid`, `u_w_skid`, `u_rd_rq_skid`, `u_wr_rq_skid` | CLK-MAIN / RST-MAIN | Valid/ready in and out, payload of `PARA_PAYLOAD_W` bits |
| `m_vlsit_axi2tlul_rd_req` | AR burst check, address and mask generation, Get request, error injection | top / `u_rd_req` | CLK-MAIN / RST-MAIN | AR slice, read request, allocation, event |
| `m_vlsit_axi2tlul_wr_req` | AW burst check, W pairing, address, mask, opcode, Put request, discard | top / `u_wr_req` | CLK-MAIN / RST-MAIN | AW and W slices, write request, allocation, event |
| `m_vlsit_axi2tlul_arb` | Arbitration, A output register, tag assembly | top / `u_arb` | CLK-MAIN / RST-MAIN | Two requests in, TL-UL channel A out, grants |
| `m_vlsit_axi2tlul_rsp_dec` | Channel D acceptance, tag decode, opcode and outstanding checks, events | top / `u_rsp_dec` | CLK-MAIN / RST-MAIN | TL-UL channel D in, read and write completions out |
| `m_vlsit_axi2tlul_rd_rob` | Read slot table, ID context table, burst selection, bypass, retirement, R output register | top / `u_rd_rob` | CLK-MAIN / RST-MAIN | Allocation, completion, storage ports, AXI R |
| `m_vlsit_axi2tlul_wr_rob` | Write slot table, ID context table, sticky error, B output register | top / `u_wr_rob` | CLK-MAIN / RST-MAIN | Allocation, completion, AXI B |
| `m_vlsit_axi2tlul_store` | Read data storage, structural: the array module or the macro wrapper by `PARA_STORE_MACRO` | top / `u_rd_store` | CLK-MAIN | 1 write port, 1 read port, read latency 1 |
| `m_vlsit_axi2tlul_store_array` | Inferred array of the storage (`PARA_STORE_MACRO` = 0) | store / `u_store_array` | CLK-MAIN | 1 write port, 1 read port, read latency 1 |
| `m_vlsit_sfifo_ram_macro` (library, `000_Common/rtl_lib`) | Reused wrapper of the SRAM macro cell | store / `u_vlsit_sfifo_ram_macro` (macro option only) | CLK-MAIN | Memory ports; the only module with a cell instance (`u_dont_touch_sram`) |
| `m_vlsit_axi2tlul_param_chk` | Elaboration checks of the parameters, empty for a legal set | top / `u_param_chk` | None | Parameters only, no port |
| `m_vlsit_axi2tlul_evt` | Registers the four status pulses | top / `u_evt` | CLK-MAIN / RST-MAIN | Conditions in, `o_evt_*` out |

The functional logic is in the children; the top contains instances only. The three register-level state owners are `u_rd_rob`, `u_wr_rob` (slot tables, output registers) and `u_arb` (A register).

### 14.3 Synthesis assumptions

| Item | Value / source |
|---|---|
| Top / source file list | `m_vlsit_axi2tlul_top`; `rtl/filelist.f` of the IP plus, for `PARA_STORE_MACRO` = 1, `000_Common/rtl_lib/m_vlsit_sfifo_ram_macro.sv` and `000_Common/rtl_cells/VLSIT_CELL_SRAM_1W1R.sv` (the lint file list of the IP names them) |
| Frontend version and options | Verilator and slang for lint, Yosys for elaboration; the version of the frontend in use is recorded in the lint log of the delivery |
| Parameters/configuration | CFG-BASE for the reference run; every configuration of Section 8 for elaboration |
| Libraries/corners | TBD-001 |
| Memory flow | Array inferred by the frontend, or the macro of the memory compiler through the wrapper |
| Lint rule configuration | Lint rules of the skill `vlsit-rtl-generator` (script `vlsit_lint_rtl.py`); 0 errors and 0 warnings required |

## 15. Verification specification

### 15.1 Scope and strategy

Levels: block simulation of the whole bridge against an AXI4 Manager model and a TL-UL device model with programmable delay, reordering, and errors; protocol checkers (AXI4 checker, and the TL-UL rules of REF-002 and `vlsit_tilelink_ul_protocol_checker.md`); a scoreboard that predicts the TL-UL requests from the AXI stimulus and the AXI responses from the device responses; formal proofs of the invariants on the minimum configuration; lint and elaboration of every configuration. CDC and RDC are not applicable (one clock, DEC-004). The testbench, checkers, and assertions are outside the design file set. Runs are reproducible: every random test prints its seed and a failing seed re-runs the same stimulus. Configurations: CFG-BASE for the regression, CFG-WIDE, CFG-MACRO, and CFG-MIN for the tests named in Section 4.

### 15.2 Requirement-based test plan

| Test ID | Requirements | Scenario / stimulus | Expected result | Test type | Configuration |
|---|---|---|---|---|---|
| TEST-001 | REQ-FUNC-001, REQ-FUNC-004, REQ-FUNC-006, REQ-FUNC-008, REQ-PERF-001, REQ-PERF-002 | Single-beat reads of every legal size at several addresses, including data and instruction PROT | TL-UL Get with size, aligned address, mask, tag, user as specified; R beat with RLAST, latency 3 + 1 cycles | Directed | CFG-BASE |
| TEST-002 | REQ-FUNC-001, REQ-FUNC-003, REQ-PERF-005 | INCR read bursts of 1, 2, 16, 17, and 256 beats, ending exactly at a 4 KB boundary, back to back | Beats in address order, no bubble between bursts, RLAST on the last beat | Directed, random | CFG-BASE |
| TEST-003 | REQ-FUNC-003, REQ-FUNC-004 | WRAP (2, 4, 8, 16), FIXED, narrow, and unaligned bursts for every size up to the bus width | Addresses and masks equal the model of REF-001 A3.4.1; lanes unchanged | Directed, random | CFG-BASE, CFG-WIDE |
| TEST-004 | REQ-FUNC-002, REQ-FUNC-006, REQ-FUNC-016, REQ-PERF-001 | Write bursts of 1, 4, 16, and 256 beats; B response checks | One Put request per W beat in order; B after the last response; latency as specified | Directed, random | CFG-BASE |
| TEST-005 | REQ-FUNC-015, REQ-FUNC-016, REQ-IF-008 | W beats before AW, AW before W, W and AW in the same cycle, long gaps between W beats | No deadlock; requests only when AW and W are both present; ready signals independent | Directed, random | CFG-BASE |
| TEST-006 | REQ-FUNC-005 | Every WSTRB pattern for sizes 0 to the bus width, including 0 and non-contiguous | a_mask = WSTRB AND lanes; PutFullData only for a full region | Directed, exhaustive for 32-bit | CFG-BASE, CFG-WIDE |
| TEST-007 | REQ-FUNC-017, REQ-IF-001, REQ-IF-003, REQ-IF-004, REQ-PARAM-003, REQ-PERF-004 | Random READY on all channels (including RREADY = 0, BREADY = 0, i_tl_a_ready = 0 for long periods) with slot exhaustion | No loss, no duplication, payload stable, outstanding limit respected, no deadlock | Random | CFG-BASE, CFG-WIDE, CFG-MIN |
| TEST-008 | REQ-FUNC-007, REQ-FUNC-009, REQ-FUNC-010, REQ-PERF-002 | TL-UL device model with random delay and reordering of the responses of different tags, with equal and with different AXI IDs | Equal IDs: R and B in request order; different IDs: any order but each beat correct; RID and BID correct; stored beats returned back-to-back | Random | CFG-BASE, CFG-MACRO |
| TEST-009 | REQ-ERR-001, REQ-ERR-002 | d_error on a single beat, on the first, middle, and last beat of read and write bursts | Read: SLVERR on that beat only; write: one SLVERR B; no beat lost | Directed | CFG-BASE |
| TEST-010 | REQ-ERR-003 | Every illegal burst condition on AR and on AW (reserved burst, size above bus, WRAP length and alignment, FIXED above 16, INCR across 4 KB) | No TL-UL request; SLVERR on every beat (read) or one B (write); W beats consumed; one pulse on o_evt_axi_err_rd (AR) or o_evt_axi_err_wr (AW) | Directed | CFG-BASE, CFG-WIDE |
| TEST-011 | REQ-FUNC-013, REQ-FUNC-014, REQ-FUNC-021 | Simultaneous read and write streams under each PARA_ARB_MODE, and under modes 1 and 2 with PARA_ARB_LIMIT above 0 | Grant pattern as specified; no starvation in mode 0; with a limit the other direction is granted in every (N+1)th tie | Directed, random | CFG-BASE, CFG-RDLIM, CFG-WRLIM |
| TEST-012 | REQ-FUNC-008, REQ-FUNC-011, REQ-FUNC-012, REQ-INT-001 | AxLOCK = 1, all AxPROT values, random AxCACHE, AxQOS, AxREGION | Normal access with OKAY; instr_type of a Get follows ARPROT[2]; a write with AWPROT[2] = 1 is a Put with instr_type False, gets OKAY from a device with the OpenTitan tlul_err rule and changes the memory; integrity bits at default; other sidebands without effect | Directed | CFG-BASE |
| TEST-013 | REQ-RESET-001, REQ-RESET-002, REQ-RESET-003, REQ-IF-006 | Reset values; reset in the middle of read and write traffic; late device responses after reset; reset of the bridge alone with two reads outstanding at the device, new traffic after the drain of DEC-026 | Idle outputs; no slot left; late responses discarded with o_evt_orphan_resp; the first read after the drain gets its own data; ready timing | Directed | CFG-BASE |
| TEST-014 | REQ-PARAM-001, REQ-PARAM-002, REQ-PARAM-003, REQ-PARAM-004, REQ-FUNC-007 | Sweep of PARA_DATA_W, PARA_ADDR_W, PARA_AXI_ID_W, PARA_TL_SRC_W, PARA_TL_AUSER_W, PARA_NUM_RD, PARA_NUM_WR over the legal ranges; 29 sets that each break one rule of Section 8 (`vlsit_run_sim.py params`) | A legal set elaborates, is lint clean, and has the tag layout and widths as specified; an illegal set does not elaborate and the message names the parameter | Elaboration, directed | All |
| TEST-015 | REQ-PERF-001, REQ-PERF-002, REQ-PERF-003, REQ-PERF-004, REQ-PERF-005, REQ-IF-003, REQ-IF-005 | Cycle counting of latency and throughput with an ideal device (answer in the next cycle) and with a device of k extra cycles | 3 + 1 cycle latency; 1 beat per cycle sustained when slots are sufficient; throughput equals slots/(4 + k) otherwise | Directed | CFG-BASE |
| TEST-016 | REQ-ERR-004, REQ-ERR-005, REQ-IF-007, REQ-RESET-003 | Responses with a wrong opcode, alone and together with d_error, an unused tag, a tag with upper bits set, the tag of a slot that is allocated at the same edge, and random d_param, d_sink, d_user, d_size | Wrong opcode: SLVERR and o_evt_bad_resp; orphan: discarded with o_evt_orphan_resp; ignored fields have no effect | Directed | CFG-BASE |
| TEST-017 | REQ-ERR-006 | WLAST early, WLAST missing, several wrong beats in one burst, wrong WLAST in an illegal burst, and a correct burst after a faulty one | Burst length from AWLEN; o_evt_axi_err_wr is 1 for exactly one cycle per faulty burst and 0 for a correct burst | Directed | CFG-BASE |
| TEST-018 | REQ-FUNC-010, REQ-RTL-002, REQ-RTL-004 | Same stimulus on the array storage and on the macro storage | Identical outputs cycle by cycle | Directed, random | CFG-BASE, CFG-MACRO |
| TEST-019 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-009, REQ-VER-001 | Constrained-random mix of read and write bursts of all types and sizes with random delays, errors, and reordering, many seeds | Scoreboard and protocol checkers report no error | Random regression | CFG-BASE, CFG-WIDE, CFG-MACRO |
| TEST-020 | REQ-IF-002, REQ-RTL-001, REQ-RTL-003, REQ-RTL-004 | Rule check, lint, structural check of paths from inputs to outputs, hierarchy inspection | 0 rule errors, 0 lint errors and warnings, no input-to-output combinational path | Static | All |
| TEST-021 | REQ-DFT-001 | Search for latches, clock gates, and generated clocks or resets in the RTL | None found | Static | All |
| TEST-022 | REQ-FUNC-018, REQ-FUNC-019, REQ-FUNC-020, REQ-FUNC-010 | More distinct IDs than contexts (PARA_NUM_ID_RD, PARA_NUM_ID_WR from 1 to the maximum), bursts of different IDs with reversed responses, reuse of an ID after its context was freed, no interleaving check on R | A new ID waits when no context is free; equal-ID order kept; different IDs may overtake; R beats of one burst consecutive; no deadlock | Directed, random | CFG-BASE, CFG-ID2, CFG-MIN (one context: IDs serialized, no overtaking) |

Reset, release, minimum and maximum parameters, backpressure, simultaneous events, ordering, errors, and invalid inputs are covered by the tests above; low-power transitions do not exist (Section 7.4).

### 15.3 Assertions and coverage

Assertions and coverage are verification code, kept outside the synthesis RTL. They are active after reset release and disabled while `i_rst_n_main` = 0, except the reset checks of SVA-009 and SVA-012. Payload signals are checked for X only while their VALID is 1; the bridge resets all outputs, so no payload is resetless.

The checks are clocked checks in the simulation testbench (the names AXI-nn, TL-nn, and REL-nn are the entries of its assertion table) and SystemVerilog assertions in the formal environment. All sources are in `verification/env` and `verification/tests`. A row with a formal source is proven on CFG-MIN and CFG-ID2 only; the limits of the proofs are in the formal report.

| SVA ID | TOP REQ IDs and behavior / collision | Sampled trigger or invariant condition | Required or forbidden observable outcome | Response cycle or allowed window | Clock / edge and reset, disable or re-enable conditions | Modes / configurations | Checker owner / source set and acceptance criterion |
|---|---|---|---|---|---|---|---|
| SVA-001 | REQ-IF-001 / OP-011 | `o_axi_rvalid` = 1 and `i_axi_rready` = 0; the same for B. The AXI inputs AR, AW, and W are checked with the same rule as a condition on the Manager | VALID stays 1; ID, data, response, and last flag keep their values | Next cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, AXI-01 to AXI-10. No violation; the condition occurs in every configuration of the row |
| SVA-002 | REQ-IF-004 / OP-011 | `o_tl_a_valid` = 1 and `i_tl_a_ready` = 0 | `o_tl_a_valid` stays 1 and every `o_tl_a_*` output keeps its value | Next cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, TL-01 to TL-08. No violation; the condition occurs in every configuration of the row |
| SVA-003 | REQ-FUNC-017, REQ-IF-006 / OP-004, COL-010 | Every cycle from the second one after the release | `o_tl_d_ready` = 1, also while R or B is stalled; it never falls | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, TL-21, TL-22. No violation; the condition occurs in every configuration of the row |
| SVA-004 | REQ-PARAM-003, REQ-PERF-004 / COL-004, COL-005, COL-009 | Invariant | Outstanding read (write) requests never exceed `PARA_NUM_RD` (`PARA_NUM_WR`) | Every cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-11. Formal: `axi2tlul_formal.sv`, `as_cnt`; free count and age order of the slots: `axi2tlul_formal_helpers.sv`. No violation; the condition occurs in every configuration of the row, proof on CFG-MIN and CFG-ID2 |
| SVA-005 | REQ-FUNC-007 / OP-001, OP-002 | `o_tl_a_valid` = 1; channel-A handshake | The tag has the direction bit, a slot index in range, and zeros above; it is not the tag of an outstanding request | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, TL-16, TL-17. Formal: `axi2tlul_formal.sv`, `as_tag`. No violation; the condition occurs in every configuration of the row, proof on CFG-MIN and CFG-ID2 |
| SVA-006 | REQ-FUNC-001 / OP-001 | R handshake | The beat belongs to an accepted AR burst; `RLAST` = 1 exactly on beat `ARLEN`+1 | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, AXI-15, AXI-17, REL-04. No violation; the condition occurs in every configuration of the row |
| SVA-007 | REQ-FUNC-002, REQ-FUNC-016 / OP-002, COL-007 | B handshake | The AW beat and the last W beat of the burst were accepted and the responses of all its beats arrived; exactly one B per accepted AW beat | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, AXI-16, AXI-20, REL-04. Formal: `axi2tlul_formal.sv`, `as_b_order`, `as_b_owed`. No violation; the condition occurs in every configuration of the row, proof on CFG-MIN and CFG-ID2 |
| SVA-008 | REQ-FUNC-009, REQ-FUNC-010 / OP-004, COL-006, COL-007 | R handshake; B handshake | Responses with equal ID come in the order of their requests, with the right RID or BID and the data of their own request | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-06 and the data compare of the scoreboard. Formal: `axi2tlul_formal.sv`, `as_r_order`, `as_r_owed`, `as_b_order`. No violation; the condition occurs in every configuration of the row, proof on CFG-MIN and CFG-ID2 |
| SVA-009 | REQ-ERR-003, REQ-ERR-004, REQ-ERR-005, REQ-ERR-006, REQ-RESET-003 / OP-003, OP-007, OP-009, OP-010, COL-011, COL-012, COL-013, COL-014 | The condition of a status pulse is true in a cycle | The pulse is 1 for one cycle per condition: `o_evt_axi_err_rd`, `o_evt_axi_err_wr` once per faulty burst, `o_evt_bad_resp`, `o_evt_orphan_resp` once per beat. The last two are never 1 together. An orphaned beat gives no AXI response | Next cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release; the pulses are 0 in reset | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-07 to REL-09, REL-21, REL-23, REL-29, REL-30. No violation; the condition occurs in every configuration of the row |
| SVA-010 | REQ-FUNC-005 / OP-002 | `o_tl_a_valid` = 1 with a Put opcode | PutFullData only with a mask that covers the whole region; the mask is a subset of the region | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, TL-13, TL-14. No violation; the condition occurs in every configuration of the row |
| SVA-011 | REQ-FUNC-003, REQ-FUNC-004 / OP-001, OP-002 | `o_tl_a_valid` = 1 | `o_tl_a_addr` is aligned to 2^`o_tl_a_size`; the size does not exceed the bus width; a Get mask is exactly the lanes of the beat, inside the region | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, TL-11 to TL-13, TL-15. No violation; the condition occurs in every configuration of the row |
| SVA-012 | REQ-RESET-001 / OP-005, COL-015 | `i_rst_n_main` = 0; after the release: VALID of a channel is 1 | All outputs are 0 in reset; no payload output is X while its VALID is 1 | Same cycle | `i_clk_main` rising edge; the reset part is active only while `i_rst_n_main` = 0 | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-24, AXI-11, AXI-21, AXI-22, TL-23 to TL-25. No violation; the condition occurs in every configuration of the row |
| SVA-013 | REQ-FUNC-018, REQ-FUNC-019, REQ-FUNC-020 / OP-004, COL-006, COL-007, COL-009 | Invariant; R handshake; a burst that waits for a context | No two active contexts hold the same ID; R beats of a burst are consecutive up to `RLAST`; a waiting burst presents no request and completes later | Every cycle; the wait ends when the resources are free and the device answers | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, AXI-19, REL-17 to REL-19. Formal: `axi2tlul_formal.sv`, `as_rd_prog`; unique IDs: `axi2tlul_formal_helpers.sv`, `h_id`. No violation; the condition occurs in every configuration of the row, proof on CFG-MIN and CFG-ID2 |
| SVA-014 | REQ-FUNC-001, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-006, REQ-FUNC-008 / OP-001 | Channel-A handshake with opcode Get | Address, size, mask, and instr_type equal the next expected read beat of the reference model; `o_tl_a_data` is all ones, `o_tl_a_param` is 0, the integrity bits have their default value | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-01, TL-10, TL-18 to TL-20. No violation; the condition occurs in every configuration of the row |
| SVA-015 | REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-005, REQ-FUNC-006, REQ-FUNC-008 / OP-002 | Channel-A handshake with a Put opcode | Address, size, mask, opcode, and data equal the next expected write beat of the reference model; instr_type is False, `o_tl_a_param` is 0 | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-02, TL-10, TL-19, TL-28. No violation; the condition occurs in every configuration of the row |
| SVA-016 | REQ-PERF-001, REQ-PERF-002 / OP-001, OP-002 | AR handshake, or the first cycle with AW and the first W beat both accepted, in an idle bridge with `i_tl_a_ready` = 1; channel-D handshake of a single-beat burst with the R (B) register free | `o_tl_a_valid` = 1; `o_axi_rvalid` (`o_axi_bvalid`) = 1 | Exactly 3 cycles after the request; exactly 1 cycle after the response | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-10. The latency of stored beats is measured by TEST-008 and TEST-015. No violation; the condition occurs in every configuration of the row |
| SVA-017 | REQ-ERR-003 / OP-003, OP-007, COL-013 | An illegal burst was accepted | No TL-UL request for it; `ARLEN`+1 R beats with SLVERR and data 0, or one B with SLVERR after all W beats | Until the response of the burst is complete; no fixed number of cycles | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-03 to REL-05, REL-20. No violation; the condition occurs in every configuration of the row |
| SVA-018 | REQ-ERR-001, REQ-ERR-002, REQ-ERR-004 / OP-008, OP-009, COL-011 | R or B handshake of a beat or burst whose response had `i_tl_d_err` = 1 or a wrong opcode | SLVERR on exactly this R beat, with `RDATA` = 0, or on the B response of the burst; every other response is OKAY | Same cycle | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-05, REL-08, REL-20, REL-29. No violation; the condition occurs in every configuration of the row |
| SVA-019 | REQ-FUNC-013 / OP-006, COL-001 | Read and write requests wait together, round-robin mode | The granted direction alternates, with the read request first after reset; a single requester is granted | Each grant | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | CFG-BASE, CFG-WIDE, CFG-MACRO, CFG-MIN, CFG-ID2 | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-15. Formal: `axi2tlul_formal.sv`, `as_wr_prog`. No violation; the condition occurs in every configuration of the row, proof on CFG-MIN and CFG-ID2 |
| SVA-020 | REQ-FUNC-014, REQ-FUNC-021 / COL-002 | Read and write requests wait together, priority mode | The preferred direction is granted in N consecutive ties, then the other direction in one tie (N = `PARA_ARB_LIMIT`) | Each grant | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | CFG-RDLIM, CFG-WRLIM | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-15; the simulation configurations `rdprio` and `wrprio` check the modes without a limit. No violation; the condition occurs in every configuration of the row |
| SVA-021 | REQ-IF-005, REQ-PERF-003, REQ-PERF-005 / COL-008 | Bursts with valid inputs, ready receivers, and a device with k extra cycles | Channel-A requests follow each other at the rate of Section 13: one per cycle without a bubble when the slots are sufficient, otherwise slots per (4 + k) cycles; R beats without a bubble | Each request of the measured bursts | `i_clk_main` rising edge; off while `i_rst_n_main` = 0, on again after the release | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-12, REL-27, REL-28. No violation; the condition occurs in every configuration of the row |
| SVA-022 | REQ-RESET-002, REQ-RESET-003 / OP-005, OP-010, COL-014, COL-015 | Reset with read and write traffic in flight, then release | Ready outputs 0 in the first and 1 in the second cycle; one `o_evt_orphan_resp` pulse per response that the device still owes; no R beat, B response, or TL-UL request from before the reset | From the first cycle after the release until the device owes no response | `i_clk_main` rising edge; starts at the release of `i_rst_n_main` | All configurations | Simulation: `axi2tlul_checks.sv` and `tb_axi2tlul.sv`, REL-14, REL-16, REL-22, REL-25. No violation; the condition occurs in every configuration of the row |

**Functional coverage.** The points are in `verification/env/axi2tlul_cov.sv`. COV-005, COV-007, COV-011, and COV-012 are not used: the properties with the same number are invariants or reset checks without a scenario of their own.

| Coverage ID | Intent / sample condition | Requirements / scenario IDs | Configuration | Acceptance criterion |
|---|---|---|---|---|
| COV-001 | Length of a stall at the moment it ends, for each of AW, W, AR, R, B: 1, 2, and more than 8 cycles | REQ-IF-001 / OP-011 | Hit in at least one configuration | Every channel with every length |
| COV-002 | The same for channel A | REQ-IF-004 / OP-011 | Hit in at least one configuration | Every length |
| COV-003 | A channel-D beat is accepted while R is stalled | REQ-FUNC-017 / COL-010 | Hit in at least one configuration | Covered |
| COV-004 | All slots of a direction are occupied | REQ-PERF-004 / COL-005 | Hit in at least one configuration | Read table and write table covered |
| COV-006 | Accepted legal bursts: burst type x size x length group, for read and write | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003 / OP-001, OP-002 | Hit in at least one configuration | Every legal combination |
| COV-008 | A response overtakes 1, 2, or more older requests of its direction; a burst of one ID completes before an earlier burst of another ID | REQ-FUNC-009, REQ-FUNC-010 / OP-004 | Hit in at least one configuration | Every depth; overtaking in both directions |
| COV-009 | Each of the four status pulses is 1 | REQ-ERR-003, REQ-ERR-004, REQ-ERR-005, REQ-ERR-006 / OP-003, OP-007, OP-009, OP-010, COL-012 | Hit in at least one configuration | All four pulses |
| COV-010 | Accepted requests by opcode: Get, PutFullData, PutPartialData | REQ-FUNC-005 / OP-001, OP-002 | Hit in at least one configuration | All three opcodes |
| COV-013 | More IDs in flight than contexts, read and write | REQ-FUNC-018 / COL-009 | Hit in at least one configuration | Both directions |

### 15.4 Formal, CDC, and RDC

| Analysis | Scope | Assumptions / constraints | Evaluation method |
|---|---|---|---|
| Formal | Safety properties SVA-004, SVA-005, SVA-007, and SVA-008 on CFG-MIN and CFG-ID2; bounded progress for SVA-013 and SVA-019: every accepted request gets a response when the environment is fair. SVA-001 and SVA-002 are checked in simulation only | AXI Manager and TL-UL device are constrained to obey their protocols; the device answers every request within a bound | Bounded model checking and unbounded proof where possible; result recorded in the verification report |
| CDC / RDC | Not applicable | One clock, one reset (DEC-004) | Not run |

## 16. DFT and testability

| Topic | Requirement / decision |
|---|---|
| Scan architecture and scan eligibility | All flip-flops are scan-eligible. There is no latch, no clock gating, and no clock or reset generated inside the IP, so full scan insertion is possible without exceptions (REQ-DFT-001). |
| Scan/test clocks, controls, reset behavior | The IP has no test port. Scan clock, scan enable, and the asynchronous reset override are applied by the SoC DFT flow; asynchronous-reset flops follow the SoC rule for reset control in test mode. |
| Test-mode entry/exit and safe state | Not applicable inside the IP; test mode has priority over the functional reset in the SoC wrapper (REF-003). |
| MBIST, memory repair, LBIST | For `PARA_STORE_MACRO` = 1 the macro is wrapped with the MBIST of the memory compiler by the SoC. For the array option the storage is flip-flops and scan covers it. LBIST: not planned. |
| Test access, wrappers, test points | None required. |
| Clock-gating test enable | Not applicable: no clock gating. |
| ATPG constraints and exclusions | None. |
| DFT insertion architecture and generated test artifacts | Owned by the SoC DFT flow. |

## 17. Physical design and timing integration

### 17.1 Timing constraints and budgets

The IP is single-clock and fully synchronous. The clock target is 800 MHz (`T_MAIN` = 1.25 ns); the corners and the I/O delays are not provided (TBD-001); the structure of the constraint file that the IP delivers is fixed here, with the period as a variable. Constraints are owned by the IP except the I/O delays and the clock definition on the SoC side.

#### 17.1.1 Clock and analysis scenarios

| Clock ID | Port / source object | Primary/generated and master | Period, waveform, phase / ratio | Latency / uncertainty / transition | Clock group / mode | Constraint source |
|---|---|---|---|---|---|---|
| CLK-MAIN | `i_clk_main` | Primary | Period `T_MAIN` = 1.25 ns (800 MHz), 50 % duty | Set by the SoC | Single group, single mode | `sdc/axi2tlul_bridge.sdc` |

#### 17.1.2 Interface timing budgets

All outputs are flip-flop outputs, so the budget of an output path inside the IP is the clock-to-output delay. The AR/AW/W inputs go only into the registers of their input slice. The other input paths are the critical ones: `i_tl_a_ready` and `i_axi_rready` go into the register enables and the pointer updates; the channel-D inputs go through the tag decode into the R register and the slot flags. In each row external delay + IP budget = one period, and the delivered SDC uses the same numbers. They are goals of this IP; the SoC integrator replaces the external delays by the real ones.

| Interface / port group | Direction | Reference clock | External min / max delay | Input transition / output load | IP timing budget | Mode / condition | Constraint source |
|---|---|---|---|---|---|---|---|
| AXI AR, AW, W inputs | Input | CLK-MAIN | Max 55 % of `T_MAIN`, min 0 | Driver and load by the SoC | 45 % of `T_MAIN` from port to register, setup included | Functional | `set_input_delay` in the SDC |
| AXI `i_axi_bready`, `i_axi_rready` | Input | CLK-MAIN | Max 65 % of `T_MAIN`, min 0 | As above | 35 % of `T_MAIN`, setup included | Functional | `set_input_delay` |
| TL-UL `i_tl_a_ready` | Input | CLK-MAIN | Max 65 % of `T_MAIN`, min 0 | As above | 35 % of `T_MAIN`, setup included | Functional | `set_input_delay` |
| TL-UL channel D inputs | Input | CLK-MAIN | Max 55 % of `T_MAIN`, min 0 | As above | 45 % of `T_MAIN`, setup included | Functional | `set_input_delay` |
| All outputs | Output | CLK-MAIN | Max 40 % of `T_MAIN`, min 0 | Load by the SoC | 60 % of `T_MAIN`; the path is clock-to-output only (registered) | Functional | `set_output_delay` |

Maximum transition, capacitance, fanout, and driving-cell assumptions are those of the SoC library (TBD-001). The registers that fan out widely are `i_tl_a_ready`-dependent enables and the slot pointers; the implementation may duplicate them.

#### 17.1.3 Timing exception inventory

There is no timing exception: no false path, multicycle path, minimum or maximum delay, clock group, case analysis, or disabled arc. Every path is single-cycle and synchronous. The reset input is asynchronous at assertion and is constrained by the SoC reset-controller timing (recovery and removal checks on all flops).

| Exception ID | Type / SDC command | From | Through | To | Value and setup/hold/min/max meaning | Mode / condition | Technical rationale |
|---|---|---|---|---|---|---|---|
| EXC-001 | None | Not applicable | Not applicable | Not applicable | Not applicable | Not applicable | The design is a single-clock synchronous design; an exception would hide a real path. |

Constraints of the delivered SDC (`T_MAIN` is set by the integrator; confirm the syntax for the selected tool):

~~~tcl
create_clock -name CLK_MAIN -period $T_MAIN [get_ports i_clk_main]
set_input_delay  -clock CLK_MAIN -max [expr {$T_MAIN * 0.55}] [get_ports {i_axi_ar* i_axi_aw* i_axi_w* i_tl_d_*}]
set_input_delay  -clock CLK_MAIN -max [expr {$T_MAIN * 0.65}] [get_ports {i_axi_rready i_axi_bready i_tl_a_ready}]
set_input_delay  -clock CLK_MAIN -min 0.0 [get_ports {i_axi_* i_tl_*}]
set_output_delay -clock CLK_MAIN -max [expr {$T_MAIN * 0.40}] [get_ports {o_axi_* o_tl_* o_evt_*}]
set_output_delay -clock CLK_MAIN -min 0.0 [get_ports {o_axi_* o_tl_* o_evt_*}]
~~~

### 17.2 Physical assumptions

| Topic | Requirement / assumption |
|---|---|
| Hard/memory macros and views | None for `PARA_STORE_MACRO` = 0. For 1 the macro views come from the memory compiler through the wrapper. |
| Floorplan, placement region, pin placement | Place the AXI pins on one side and the TL-UL pins on the opposite side if possible; the three input slices and the A register are the cells nearest to the pins; the two request slices lie between the engines and the arbiter. |
| Utilization/congestion target | TBD-001. |
| Power intent, clock/reset trees | One clock tree and one reset tree; no gating. |
| High-fanout controls, physical-only cells | Slot pointers and the A-register enable have high fanout; duplicate when needed. |
| ECO/spare cells | By the SoC flow. |
| Extraction and timing-analysis corners | TBD-001. |
| Delivery form: RTL/netlist/hardened layout | Soft RTL. The requirements above are guidance for the SoC; the I/O budgets are SoC requirements. |

## 18. Security, safety, and reliability

| Topic | Requirement / rationale | Verification method / expected behavior |
|---|---|---|
| Security boundary and threat assumptions | The bridge is not a security boundary. It passes `ARPROT[2]` as `instr_type` of a Get and marks every Put as a data access. It does not check or enforce access rights. | Inspection; TEST-012 |
| Access control / privilege | N/A: the bridge has no access-control function; the SoC policy is applied by TL-UL devices from `instr_type` and by the AXI interconnect. | Inspection |
| Secure clearing / zeroization | None required: the storage is not cleared on completion; a stored word is overwritten by the next response and is not visible to the Manager before it is written (validity by the DONE flag). | Inspection |
| Information leakage / side channels | An illegal burst returns data 0, not stale data. A read beat of a TL-UL error returns data 0 as well (DEC-022), so the data of a failed access never reaches the Manager. | TEST-009, TEST-010 |
| ECC/parity and fault detection | The bridge does not generate or check TL-UL command and data integrity (DEC-009). `a_user.cmd_intg` and `data_intg` carry the OpenTitan default value (all ones). A system that checks integrity shall connect `tlul_cmd_intg_gen` after the bridge and `tlul_rsp_intg_chk` on the response (REF-006, DEP-003). The OpenTitan integrity blocks assume 32-bit data (`DataMaxWidth` is 32 and `data_intg` has 7 bits in `tlul_pkg.sv`, REF-006): for `PARA_DATA_W` above 32 the integrity fields stay at their default value and the target device shall not check integrity. No parity or ECC on the internal storage. | Inspection; TEST-012 |
| Safety goal / integrity level | N/A: no safety goal or integrity level is claimed for this IP. | Inspection |
| Diagnostics, fail-safe state, recovery | Four pulses (Section 6.4). No timeout; a missing response stalls the direction until reset (DEC-010). | TEST-016 |

## 19. Requirement-to-verification traceability

A requirement has one row for its tests and one row for each set of checks with the same source and configurations. FORMAL in a row of checks means that the proofs on CFG-MIN and CFG-ID2 support them. The configurations of the tests are those of Section 15.2.

| Requirement ID | RTL module/location | Test/property | Verification method / analysis | Configuration | Behavior / collision |
|---|---|---|---|---|---|
| REQ-FUNC-001 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_rd_rob | TEST-001, TEST-002, TEST-019 | SIM | CFG-BASE | OP-001 |
| REQ-FUNC-001 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_rd_rob | SVA-006, SVA-014 | CHK | All configurations | OP-001 |
| REQ-FUNC-002 | m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_wr_rob | TEST-004, TEST-019 | SIM | CFG-BASE | OP-002 |
| REQ-FUNC-002 | m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_wr_rob | SVA-007 | CHK, FORMAL | All configurations | OP-002 |
| REQ-FUNC-002 | m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_wr_rob | SVA-015 | CHK | All configurations | OP-002 |
| REQ-FUNC-003 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | TEST-002, TEST-003 | SIM | CFG-BASE, CFG-WIDE | OP-001, OP-002 |
| REQ-FUNC-003 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | SVA-011, SVA-014, SVA-015 | CHK | All configurations | OP-001, OP-002 |
| REQ-FUNC-004 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | TEST-001, TEST-003 | SIM | CFG-BASE, CFG-WIDE | OP-001, OP-002 |
| REQ-FUNC-004 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | SVA-011, SVA-014, SVA-015 | CHK | All configurations | OP-001, OP-002 |
| REQ-FUNC-005 | m_vlsit_axi2tlul_wr_req | TEST-006 | SIM | CFG-BASE, CFG-WIDE | OP-002 |
| REQ-FUNC-005 | m_vlsit_axi2tlul_wr_req | SVA-010, SVA-015 | CHK | All configurations | OP-002 |
| REQ-FUNC-006 | m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_arb | TEST-001, TEST-004 | SIM | CFG-BASE | OP-001, OP-002 |
| REQ-FUNC-006 | m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_arb | SVA-014, SVA-015 | CHK | All configurations | OP-001, OP-002 |
| REQ-FUNC-007 | m_vlsit_axi2tlul_arb, m_vlsit_axi2tlul_rsp_dec | TEST-008, TEST-014 | SIM | CFG-BASE, CFG-MIN | OP-001, OP-002 |
| REQ-FUNC-007 | m_vlsit_axi2tlul_arb, m_vlsit_axi2tlul_rsp_dec | SVA-005 | CHK, FORMAL | All configurations | OP-001, OP-002 |
| REQ-FUNC-008 | m_vlsit_axi2tlul_arb | TEST-001, TEST-012 | SIM | CFG-BASE | OP-001, OP-002 |
| REQ-FUNC-008 | m_vlsit_axi2tlul_arb | SVA-014, SVA-015 | CHK | All configurations | OP-001, OP-002 |
| REQ-FUNC-009 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-008, TEST-019 | SIM | CFG-BASE | OP-004, COL-006, COL-007 |
| REQ-FUNC-009 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-008 | CHK, FORMAL | All configurations | OP-004, COL-006, COL-007 |
| REQ-FUNC-010 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob, m_vlsit_axi2tlul_store | TEST-008, TEST-018, TEST-022 | SIM | CFG-BASE, CFG-MACRO | OP-004, COL-007, COL-016 |
| REQ-FUNC-010 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob, m_vlsit_axi2tlul_store | SVA-008 | CHK, FORMAL | All configurations | OP-004, COL-007 |
| REQ-FUNC-011 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-012 | SIM | CFG-BASE | OP-001, OP-002 |
| REQ-FUNC-012 | m_vlsit_axi2tlul_top | TEST-012 | SIM, INSP | CFG-BASE | OP-001, OP-002 |
| REQ-FUNC-013 | m_vlsit_axi2tlul_arb | TEST-011 | SIM | CFG-BASE | OP-006, COL-001 |
| REQ-FUNC-013 | m_vlsit_axi2tlul_arb | SVA-019 | CHK, FORMAL | CFG-BASE, CFG-WIDE, CFG-MACRO, CFG-MIN, CFG-ID2 | OP-006, COL-001 |
| REQ-FUNC-014 | m_vlsit_axi2tlul_arb | TEST-011 | SIM | CFG-BASE | COL-002 |
| REQ-FUNC-014 | m_vlsit_axi2tlul_arb | SVA-020 | CHK | CFG-RDLIM, CFG-WRLIM | COL-002 |
| REQ-FUNC-021 | m_vlsit_axi2tlul_arb | TEST-011 | SIM | CFG-RDLIM, CFG-WRLIM | COL-002 |
| REQ-FUNC-021 | m_vlsit_axi2tlul_arb | SVA-020 | CHK | CFG-RDLIM, CFG-WRLIM | COL-002 |
| REQ-FUNC-015 | m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_skid | TEST-005 | SIM, CHK | CFG-BASE | COL-003 |
| REQ-FUNC-016 | m_vlsit_axi2tlul_wr_rob | TEST-004, TEST-005 | SIM | CFG-BASE | OP-002, COL-003, COL-007 |
| REQ-FUNC-016 | m_vlsit_axi2tlul_wr_rob | SVA-007 | CHK, FORMAL | All configurations | OP-002, COL-007 |
| REQ-FUNC-017 | m_vlsit_axi2tlul_rsp_dec, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-007 | SIM | CFG-BASE, CFG-MIN | OP-004, COL-010 |
| REQ-FUNC-017 | m_vlsit_axi2tlul_rsp_dec, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-003 | CHK | All configurations | OP-004, COL-010 |
| REQ-FUNC-018 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-022, TEST-007 | SIM | CFG-BASE, CFG-MIN | COL-006, COL-009 |
| REQ-FUNC-018 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-013 | CHK, FORMAL | All configurations | COL-006, COL-009 |
| REQ-FUNC-019 | m_vlsit_axi2tlul_rd_rob | TEST-022, TEST-019 | SIM | CFG-BASE | OP-004, COL-007 |
| REQ-FUNC-019 | m_vlsit_axi2tlul_rd_rob | SVA-013 | CHK, FORMAL | All configurations | OP-004, COL-007 |
| REQ-FUNC-020 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_rd_rob | TEST-022, TEST-007 | SIM | CFG-BASE, CFG-MIN | COL-009 |
| REQ-FUNC-020 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_rd_rob | SVA-013 | CHK, FORMAL | All configurations | COL-009 |
| REQ-IF-001 | m_vlsit_axi2tlul_top, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-007 | SIM | CFG-BASE | OP-011 |
| REQ-IF-001 | m_vlsit_axi2tlul_top, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-001 | CHK | All configurations | OP-011 |
| REQ-IF-002 | All modules | TEST-020 | LINT, INSP, STA | All | No own scenario: structural, parameter, or process requirement |
| REQ-IF-003 | m_vlsit_axi2tlul_skid | TEST-007, TEST-015 | SIM, CHK | CFG-BASE | OP-011 |
| REQ-IF-004 | m_vlsit_axi2tlul_arb | TEST-007 | SIM | CFG-BASE | OP-011 |
| REQ-IF-004 | m_vlsit_axi2tlul_arb | SVA-002 | CHK | All configurations | OP-011 |
| REQ-IF-005 | m_vlsit_axi2tlul_arb, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-015 | SIM | CFG-BASE | COL-008 |
| REQ-IF-005 | m_vlsit_axi2tlul_arb, m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-021 | CHK | All configurations | COL-008 |
| REQ-IF-006 | m_vlsit_axi2tlul_rsp_dec | TEST-013 | SIM | CFG-BASE | OP-004, COL-010 |
| REQ-IF-006 | m_vlsit_axi2tlul_rsp_dec | SVA-003 | CHK | All configurations | OP-004, COL-010 |
| REQ-IF-007 | m_vlsit_axi2tlul_rsp_dec | TEST-016 | SIM, INSP | CFG-BASE | OP-004 |
| REQ-IF-008 | m_vlsit_axi2tlul_skid | TEST-005 | CHK, INSP | CFG-BASE | COL-003 |
| REQ-RESET-001 | All modules | TEST-013 | SIM | CFG-BASE | OP-005, COL-015 |
| REQ-RESET-001 | All modules | SVA-012 | CHK | All configurations | OP-005, COL-015 |
| REQ-RESET-002 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-013 | SIM | CFG-BASE | OP-005, COL-015 |
| REQ-RESET-002 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-022 | CHK | All configurations | OP-005, COL-015 |
| REQ-RESET-003 | m_vlsit_axi2tlul_rsp_dec | TEST-013, TEST-016 | SIM | CFG-BASE | OP-005, OP-010, COL-014 |
| REQ-RESET-003 | m_vlsit_axi2tlul_rsp_dec | SVA-009, SVA-022 | CHK | All configurations | OP-005, OP-010, COL-014 |
| REQ-PARAM-001 | m_vlsit_axi2tlul_top | TEST-014 | LINT, SIM | All | No own scenario: structural, parameter, or process requirement |
| REQ-PARAM-002 | m_vlsit_axi2tlul_arb, m_vlsit_axi2tlul_rsp_dec | TEST-014 | LINT, SIM | CFG-BASE, CFG-MIN | No own scenario: structural, parameter, or process requirement |
| REQ-PARAM-003 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-007, TEST-014 | SIM | CFG-BASE, CFG-MIN, CFG-MACRO | COL-004, COL-005 |
| REQ-PARAM-003 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-004 | CHK, FORMAL | All configurations | COL-004, COL-005 |
| REQ-PARAM-004 | m_vlsit_axi2tlul_param_chk | TEST-014 | LINT, SIM | All | No own scenario: structural, parameter, or process requirement |
| REQ-ERR-001 | m_vlsit_axi2tlul_rd_rob | TEST-009 | SIM | CFG-BASE | OP-008 |
| REQ-ERR-001 | m_vlsit_axi2tlul_rd_rob | SVA-018 | CHK | All configurations | OP-008 |
| REQ-ERR-002 | m_vlsit_axi2tlul_wr_rob | TEST-009 | SIM | CFG-BASE | OP-008 |
| REQ-ERR-002 | m_vlsit_axi2tlul_wr_rob | SVA-018 | CHK | All configurations | OP-008 |
| REQ-ERR-003 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | TEST-010 | SIM | CFG-BASE, CFG-WIDE | OP-003, OP-007, COL-013 |
| REQ-ERR-003 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | SVA-009, SVA-017 | CHK | All configurations | OP-003, OP-007, COL-013 |
| REQ-ERR-004 | m_vlsit_axi2tlul_rsp_dec | TEST-016 | SIM | CFG-BASE | OP-009, COL-011 |
| REQ-ERR-004 | m_vlsit_axi2tlul_rsp_dec | SVA-009, SVA-018 | CHK | All configurations | OP-009, COL-011 |
| REQ-ERR-005 | m_vlsit_axi2tlul_rsp_dec | TEST-016, TEST-013 | SIM | CFG-BASE | OP-010, COL-014 |
| REQ-ERR-005 | m_vlsit_axi2tlul_rsp_dec | SVA-009 | CHK | All configurations | OP-010, COL-014 |
| REQ-ERR-006 | m_vlsit_axi2tlul_wr_req | TEST-017 | SIM | CFG-BASE | COL-012, COL-013 |
| REQ-ERR-006 | m_vlsit_axi2tlul_wr_req | SVA-009 | CHK | All configurations | COL-012, COL-013 |
| REQ-PERF-001 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_skid, m_vlsit_axi2tlul_arb | TEST-001, TEST-004, TEST-015 | SIM | CFG-BASE | OP-001, OP-002 |
| REQ-PERF-001 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req, m_vlsit_axi2tlul_skid, m_vlsit_axi2tlul_arb | SVA-016 | CHK | All configurations | OP-001, OP-002 |
| REQ-PERF-002 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-001, TEST-008, TEST-015 | SIM | CFG-BASE | OP-001, OP-002 |
| REQ-PERF-002 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-016 | CHK | All configurations | OP-001, OP-002 |
| REQ-PERF-003 | All request and return modules | TEST-015 | SIM | CFG-BASE | COL-008 |
| REQ-PERF-003 | All request and return modules | SVA-021 | CHK | All configurations | COL-008 |
| REQ-PERF-004 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | TEST-007, TEST-015 | SIM | CFG-MIN, CFG-BASE | COL-004, COL-005, COL-009 |
| REQ-PERF-004 | m_vlsit_axi2tlul_rd_rob, m_vlsit_axi2tlul_wr_rob | SVA-004 | CHK, FORMAL | All configurations | COL-004, COL-005, COL-009 |
| REQ-PERF-005 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | TEST-015, TEST-002 | SIM | CFG-BASE | COL-008 |
| REQ-PERF-005 | m_vlsit_axi2tlul_rd_req, m_vlsit_axi2tlul_wr_req | SVA-021 | CHK | All configurations | COL-008 |
| REQ-RTL-001 | m_vlsit_axi2tlul_top | TEST-020 | INSP, LINT | All | No own scenario: structural, parameter, or process requirement |
| REQ-RTL-002 | m_vlsit_axi2tlul_store, m_vlsit_axi2tlul_store_array, m_vlsit_sfifo_ram_macro (library) | TEST-018 | SIM, LINT | CFG-BASE, CFG-MACRO | COL-016 |
| REQ-RTL-003 | All modules | TEST-020 | LINT | All | No own scenario: structural, parameter, or process requirement |
| REQ-RTL-004 | m_vlsit_sfifo_ram_macro (library) | TEST-020, TEST-018 | LINT, INSP | CFG-MACRO | No own scenario: structural, parameter, or process requirement |
| REQ-INT-001 | m_vlsit_axi2tlul_arb | TEST-012 | INSP, SIM | CFG-BASE | OP-001, OP-002 |
| REQ-VER-001 | Verification environment | TEST-019 | INSP | CFG-BASE | No own scenario: structural, parameter, or process requirement |
| REQ-DFT-001 | All modules | TEST-021 | LINT | All | No own scenario: structural, parameter, or process requirement |

## 20. Assumptions, dependencies, and decisions

Decisions (DEC) were taken by the requester in the question rounds of 2026-10-26. Assumptions (ASM) are choices of the author on points the requester did not decide; the last column shows how each was confirmed or closed. Dependencies (DEP) and open items (TBD) complete the list.

| ID | Type | Assumption / dependency / unresolved decision | Technical impact / version / configuration | Resolution / status |
|---|---|---|---|---|
| DEC-001 | Decision | Naming rule: the default rule of the skill vlsit-rtl-generator (VLSIT_RTL_Design_Rule.md v2, section 2), chosen by the requester | All names; TL-UL names are abbreviated (a_source to o_tl_a_src, a_address to o_tl_a_addr, d_error to i_tl_d_err) | Closed 2026-10-26 |
| DEC-002 | Decision | Folder of this IP is common_rtl/008_AXI2TLUL_Bridge | File locations | Closed 2026-10-26 |
| DEC-003 | Decision | Scope: AXI4 full (INCR, WRAP, FIXED, narrow) Subordinate to one TL-UL host; data width is one parameter PARA_DATA_W (32, 64, 128 or wider) equal on both sides, no width converter | Ports, lane handling | Closed 2026-10-26 |
| DEC-004 | Decision | One clock for the AXI side and the TL-UL side; no CDC | Section 7 | Closed 2026-10-26 |
| DEC-005 | Decision | Every output comes from a flip-flop and the pipeline is continuous: with valid inputs and ready receivers each stage moves one beat per cycle | Slices, output registers, latency of Section 13 | Closed 2026-10-26; latency changed by DEC-028 |
| DEC-006 | Decision | Several outstanding beats, configurable; a_source carries a tag; large storage is a separate module that can be replaced by an SRAM macro | Slot tables, store module, PARA_NUM_RD, PARA_NUM_WR, PARA_STORE_MACRO | Closed 2026-10-26 |
| DEC-007 | Decision | All three burst types and narrow transfers; round-robin read/write arbitration on channel A, priority modes by parameter | Engines, arbiter | Closed 2026-10-26 |
| DEC-008 | Decision | Exclusive access completes with OKAY; ARPROT[2] goes to instr_type of a Get (writes: DEC-025); AxCACHE, AxQOS, AxREGION ignored | Section 6.3 | Closed 2026-10-26 |
| DEC-009 | Decision | No integrity generation or check in the bridge; integrity fields at TL_A_USER_DEFAULT (all ones); external tlul_cmd_intg_gen and tlul_rsp_intg_chk when the device checks integrity | o_tl_a_user, integration notes (Section 18) | Closed 2026-10-26; replaces the earlier choice of zeros |
| DEC-010 | Decision | d_error maps to SLVERR (the beat for reads, the burst for writes); illegal AXI bursts map to SLVERR; no timeout | Section 12 | Closed 2026-10-26 |
| DEC-011 | Decision | Defaults: PARA_DATA_W 32, PARA_ADDR_W 32, PARA_AXI_ID_W 8, PARA_TL_SRC_W 8, 16 read and 16 write outstanding beats | Section 8 | Closed 2026-10-26 |
| DEC-012 | Decision | Status pulses of one cycle: o_evt_orphan_resp, o_evt_bad_resp, and the AXI error pulse (split into o_evt_axi_err_rd and o_evt_axi_err_wr by DEC-021); no CSR | Section 6.4 | Closed 2026-10-26 |
| DEC-013 | Decision | A non-contiguous or all-zero WSTRB is forwarded unchanged to a_mask (PutPartialData); the device reports an error with d_error if it does not support it | Section 6.3, REQ-FUNC-005 | Closed 2026-10-26 |
| DEC-014 | Decision | Download of OpenTitan tlul_pkg.sv, prim_mubi_pkg.sv, tlul_cmd_intg_gen.sv, tlul_cmd_intg_chk.sv, and tlul_rsp_intg_chk.sv approved and done | REF-006 | Closed 2026-10-26 |
| DEC-015 | Decision | The AXI responses are ordered per AXI ID: slots of equal ID retire in request order; bursts of different IDs may overtake each other. The bridge tracks at most PARA_NUM_ID_RD (read) and PARA_NUM_ID_WR (write) active IDs in ID contexts (default 4); a burst of a new ID waits when no context is free. The write direction uses the same mechanism for B | Sections 5, 8, 10.4, 10.5; REQ-FUNC-009, REQ-FUNC-018 | Closed 2026-10-26; replaces ASM-001 |
| DEC-016 | Decision | No interleaving of R beats of different bursts: a burst is returned consecutively once its first beat is on R | Section 10.4; REQ-FUNC-019 | Closed 2026-10-26 |
| DEC-017 | Decision | A response with the wrong opcode completes the slot with SLVERR and pulses o_evt_bad_resp (not discarded) | ERR-004; REQ-ERR-004 | Closed 2026-10-26; confirms ASM-003 |
| DEC-018 | Decision | a_address is aligned down to the transfer size and a_mask carries the real byte lanes for an unaligned first beat. TBD-001 (frequency, library) stays open and the timing budgets stay fractions of the clock period | Section 9; Section 17; confirms ASM-005 | Closed 2026-10-26; TBD-001 remains open by decision |
| DEC-019 | Decision | The storage macro option reuses the library wrapper m_vlsit_sfifo_ram_macro (common_rtl/000_Common/rtl_lib) instead of a new wrapper, by the reuse rule of the RTL generator (R-037); its parameter names carry the word SFIFO but the function (SRAM with one write port, one read port, read latency 1) is the same | Section 10.5, Section 14.2, REQ-RTL-004 | Closed 2026-10-27 |
| DEC-020 | Decision | The tag (a_source slot index) that the bridge allocates to a request is implementation-defined: the lowest free slot of its direction, so a tag can be reused as soon as its response has retired. The tag is unique among the outstanding requests only (REQ-FUNC-007); the figures show the tags that the delivered RTL allocates | Section 9; WF-003, WF-006, WF-008, WF-009, WF-011, WF-012 | Closed 2026-10-27 |
| DEC-021 | Decision | The AXI error pulse is split into two outputs, o_evt_axi_err_rd (illegal AR) and o_evt_axi_err_wr (illegal AW or WLAST mismatch). Each output has one source, so one pulse per event is kept even when a read event and a write event occur in the same cycle; this amends DEC-012 | Section 6.4, REQ-ERR-003, REQ-ERR-006 | Closed 2026-10-27 |
| DEC-024 | Decision | The six FSM figures of Section 10.1 show state changes only; the hold of a state is described in the table column "Hold behavior" and is not drawn as a self-loop, because the drawing tool cannot close its geometry rules with the loops. This is a known deviation from FSM drawing rule FSM-005 of the skill vlsit-asic-ip-microspec | Section 10.1 | Closed 2026-11-29 |
| DEC-023 | Decision | Round-robin arbitration is a least-recently-granted order of the two directions (the direction granted last has the lower priority in the next tie), so each direction waits for at most one grant of the other. The priority modes get the parameter PARA_ARB_LIMIT (0 to 255, default 0): after N consecutive ties won by the preferred direction the next tie goes to the other direction; 0 keeps the fixed priority of the earlier version. The least-recently-granted idea follows the balanced round-robin arbiter of the author's arbiter collection (ArbBalanceRR), reduced to two requesters; no code is reused | Sections 8, 10.4; REQ-FUNC-013, REQ-FUNC-014, REQ-FUNC-021 | Closed 2026-11-29 |
| DEC-022 | Decision | RDATA is 0 for a read beat that completes with SLVERR, whether the error comes from the device (`d_error`), from a wrong response opcode, or from an illegal burst. The `d_data` of a failed access is not forwarded: it is device-defined (OpenTitan returns all ones) and could carry stale data. This replaces ASM-007 | Section 9, REQ-ERR-001, REQ-ERR-004, ERR-001 | Closed 2026-11-29 |
| DEC-025 | Decision | A Put always carries `instr_type` False (4'h9) and AWPROT is ignored. OpenTitan devices report an error for a Put with `instr_type` True (`tlul_err`, signal `instr_wr_err`), so passing AWPROT[2] would turn a legal AXI write into SLVERR. This amends DEC-008 (BUG-001) | REQ-FUNC-008, Section 6.3 | Closed 2026-12-26 |
| DEC-026 | Decision | A common reset of the Manager, the bridge, and the TL-UL device is mandatory. A reset of the bridge alone is allowed only if the system sends no new AXI request until the device has answered every TL-UL request that it accepted before the reset. The bridge does not detect a violation: an old response whose tag is in use again is returned as the answer to the new request (BUG-002) | Section 7.3, REQ-RESET-003, DEP-006 | Closed 2026-12-26 |
| DEC-028 | Decision | To reach 800 MHz (BUG-004) the input slices have no cut-through, and one request slice per direction lies between the request engine and the arbiter. The first request appears 3 cycles after the handshake (before: 1), and full rate needs 4 slots plus the extra delay (before: 3). A slot is reserved when its request enters the request slice, up to several cycles before the request is on channel A; a wrong response with the tag of such a slot is therefore taken as its answer and is not seen as orphaned (the same class of device error as in DEC-026). The goal covers up to 32 read and 16 write slots, the largest measured tables that meet it; 128 slots need another structure of the slot tables, and sizes in between were not measured | REQ-PERF-001, PERF-001, PERF-004, Sections 5, 10.3, 10.4, 13 | Closed 2026-12-29 |
| DEC-027 | Decision | o_evt_axi_err_wr reports a faulty write burst once: at AW decode for an illegal burst, otherwise at the first beat with a wrong WLAST. Two faulty bursts in consecutive cycles (single-beat bursts) keep the output at 1 for two cycles, so a counter shall count the cycles in which the output is 1, not its rising edges; this holds for all four status outputs (BUG-003) | Section 6.4, REQ-ERR-003, REQ-ERR-006 | Closed 2026-12-26 |
| ASM-001 | Assumption | Slots of one direction retire in allocation order (global order) | Replaced by the per-ID ordering of DEC-015 | Closed: superseded by DEC-015 |
| ASM-002 | Assumption | o_tl_d_ready is 1 at all times after reset, because a slot is reserved for every request. A device or fabric that needs d_ready to fall for flow control is not supported | Channel D never stalls | Confirmed by the requester, 2026-12-29 |
| ASM-003 | Assumption | A response with the wrong opcode completes the slot with SLVERR and pulses o_evt_bad_resp. REF-002 says a host discards such a response; discarding would leave the slot allocated for ever and hang the AXI Manager, so the bridge completes it | ERR-004 | Closed: confirmed by the requester as DEC-017 (2026-10-26) |
| ASM-004 | Assumption | An orphaned response (no allocated slot) is discarded and pulses o_evt_orphan_resp; after a reset this holds only until the tag is allocated again (DEC-026) | ERR-005 | Confirmed by the requester, 2026-12-29 |
| ASM-005 | Assumption | a_address is the beat address aligned down to the transfer size and a_mask carries the byte lanes (so an unaligned first beat has a partial mask). REF-002 requires consistent address, size, and mask; alternatives (sending the unaligned address) can give d_error in OpenTitan devices | Section 9 | Closed: confirmed by the requester as DEC-018 (2026-10-26) |
| ASM-006 | Assumption | PutFullData only when a_mask covers the whole aligned transfer region; otherwise PutPartialData | REQ-FUNC-005 | Confirmed by the requester, 2026-12-29 |
| ASM-007 | Assumption | RDATA is 0 for a beat of an illegal burst and is d_data for a TL-UL error beat | Section 9 | Closed 2026-11-29: replaced by DEC-022 (RDATA is 0 for a TL-UL error beat too) |
| ASM-008 | Assumption | The write engine processes one AW burst at a time; the next AW waits in its slice; W beats of the next burst wait in the W slice | Section 5.1 | Confirmed by the requester, 2026-12-29 |
| ASM-009 | Assumption | Channel-D inputs are not registered before the logic (input-to-register paths). The AXI request inputs are registered since DEC-028 | Section 17.1.2 | Confirmed by the requester, 2026-12-29 |
| ASM-010 | Assumption | Default PARA_TL_AUSER_W is 18 (the minimum of the struct tl_a_user_t of REF-006: 4 + 7 + 7 bits); the real top_pkg::TL_AUW of a project (not read) is set by the integrator | Port width | Confirmed by the requester, 2026-12-29; the integrator checks the width against the `top_pkg` of the target SoC |
| ASM-011 | Assumption | d_param, d_sink, d_user, and d_size are ignored; d_size is not compared with a_size | REQ-IF-007 | Confirmed by the requester, 2026-12-29 |
| ASM-012 | Assumption | The burst length of a write is taken from AWLEN; a WLAST mismatch only raises o_evt_axi_err_wr | ERR-006 | Confirmed by the requester, 2026-12-29 |
| ASM-013 | Assumption | All ready outputs reset to 0 and become 1 from the second cycle after release (one cycle later than the minimum) | Section 7.3 | Confirmed by the requester, 2026-12-29 |
| ASM-014 | Assumption | PARA_ARB_MODE has the three values 0 (round-robin), 1 (read priority), 2 (write priority) | Section 10.4 | Confirmed by the requester, 2026-12-29; the wait bound of modes 1 and 2 is DEC-023 |
| ASM-015 | Assumption | Payload registers reset to 0 (not resetless), which costs some area but avoids X on the outputs | Section 15.3 | Confirmed by the requester, 2026-12-29 |
| ASM-016 | Assumption | The IP has one power domain and no low-power state | Section 7.4 | Confirmed by the requester, 2026-12-29 |
| ASM-017 | Assumption | Found while writing the RTL: to keep the no-interleave rule of DEC-016 free of deadlock, the first beat of a read burst waits for min(beats, PARA_NUM_RD) free read slots, and an ID context is pinned while its burst is issued. Effect: consecutive read bursts have no gap only when PARA_NUM_RD ≥ burst beats + 3 + extra device cycles (Section 13, "Slots for full rate") | Sections 10.4, 13; REQ-FUNC-020, REQ-PERF-005 | Confirmed by the requester, 2026-12-29 |
| ASM-018 | Assumption | The real-world applications of section 1.4 are proposed by the author from the common industrial use of this kind of block and confirmed by the user | Section 1.4 only; no requirement depends on them | Confirmed by the user, 2026-11-02 |
| DEP-001 | Dependency | AXI4 Manager that obeys REF-001 (including the 4 KB rule); violations are reported as SLVERR and o_evt_axi_err_rd or o_evt_axi_err_wr | Section 6.3 | External |
| DEP-002 | Dependency | TL-UL fabric or device that answers every request exactly once with the same d_source; OpenTitan sockets return responses in order, which makes reordering rare (REF-002 bus primitives) | Section 10.4 | External |
| DEP-003 | Dependency | tlul_cmd_intg_gen (after the bridge) and tlul_rsp_intg_chk (on the response) of OpenTitan when the target devices check integrity. The blocks assume 32-bit data, so the dependency applies to `PARA_DATA_W` = 32 only; for a wider bus the target device shall not check integrity (to be confirmed at integration, with DEP-004) | Section 18 | External |
| DEP-004 | Dependency | Reaction of OpenTitan devices to a request with an invalid integrity code was not verified (only the generator and checker modules were read, not the device files) | REQ-INT-001 | Open, to verify at integration |
| DEP-005 | Dependency | Stand-in macro model VLSIT_CELL_SRAM_1W1R (common_rtl/000_Common/rtl_cells) until a real macro is mapped | MEM-001 | Available |
| DEP-006 | Dependency | SoC reset controller that releases i_rst_n_main synchronously, and a reset that also resets the Manager and the device (mandatory; the only exception is the drain of DEC-026) | Section 7.3, DEC-026 | External |
| TBD-001 | Unresolved decision | The frequency target is set: 800 MHz (requester, 2026-12-28). Area and power targets, library, corner, and the I/O delay budgets are not provided. Impact: PPA-002 and PPA-003 have no target, and the fractions of Section 17.1.2 are goals only. The requester has no library target and accepted the estimate with the generated library as evidence (2026-12-29, BUG-009, BUG-013); an integrator sets library, corner and I/O delays for the own technology | Sections 13 and 17 | Waived by the requester 2026-12-29 |

### 20.1 Assumptions by risk

No assumption is open. The requester accepted the 13 assumptions of groups A and B on 2026-12-29 (BUG-017). They are grouped by what a later change would affect; the first group is behavior that software or the SoC can see.

| Group | Assumptions | Effect of a later change | Answer of the requester |
|---|---|---|---|
| A: visible behavior | ASM-002 (`o_tl_d_ready` always 1), ASM-004 (orphaned response discarded and counted), ASM-012 (burst length from AWLEN), ASM-017 (a read burst waits until the table has room for all its beats) | A device or fabric that needs `d_ready` to fall, a different reaction to a stray response, a different WLAST rule, or lower throughput for long bursts | Accepted, 2026-12-29 |
| B: choices of implementation | ASM-006, ASM-008, ASM-009, ASM-010, ASM-011, ASM-013, ASM-014 (the three modes), ASM-015, ASM-016 | Area, one cycle of latency, or a port width that the integrator sets differently | Accepted, 2026-12-29; check ASM-010 against the `top_pkg` of the target SoC at integration |
| Closed by a decision | ASM-001, ASM-003, ASM-005 (DEC-015 to DEC-017), ASM-007 (DEC-022), the wait bound of ASM-014 (DEC-023), ASM-018 (confirmed by the user, 2026-11-02) | None | None |

## 21. Glossary

| Term / acronym | Definition |
|---|---|
| AXI4 | AMBA AXI protocol, fourth generation; five channels AW, W, B, AR, R; bursts up to 256 beats (INCR). |
| TL-UL | TileLink Uncached Lightweight; the bus of OpenTitan; two channels A (request) and D (response); no bursts. |
| Beat | One data transfer: one W or R beat in AXI, one request or response in TL-UL. |
| Slot | One entry of the read or write slot table; reserved for one outstanding TL-UL request; its index is the tag. |
| Tag | The value of `a_source` / `d_source` that identifies a slot (and the direction). |
| Bypass | Direct path from channel D to the R register for the head slot, without the storage. |
| Slice (skid) | Two-entry buffer with registered ready that sustains one beat per cycle. |
| Request slice | Slice between a request engine and the arbiter; its entries already own a slot (DEC-028). |
| `instr_type` | OpenTitan attribute in `a_user` that marks an instruction fetch (mubi4). |
| mubi4 | OpenTitan 4-bit multi-bit boolean: True 4'h6, False 4'h9. |
| Orphaned response | A channel-D beat for which no request is outstanding. |
| Narrow transfer | A beat whose size is smaller than the data bus width. |

## 22. References used to shape this template

These sources informed the document organization. The exact protocol manuals are REF-001 and REF-002 of Section 2.1.

1. Arm, *Introducing the Arm architecture*: distinguishes architecture specifications, product-specific Technical Reference Manuals (TRMs), and Configuration/Integration Manuals (CIMs), with CIMs aimed at SoC integration.  
   [Arm architecture PDF](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/Learn%20the%20Architecture/Introducing%20the%20Arm%20architecture.pdf)
2. Arm, *CoreLink SIE-200 System IP for Embedded Technical Reference Manual*, DDI 0571: functional-description example includes function, port list, bus properties, and read/write timing.  
   [Arm DDI 0571](https://developer.arm.com/documentation/ddi0571/latest/functional-description/ahb5-to-internal-sram-interface-module)
3. Synopsys, *DesignWare DW_axi IP Directory*: lists Databook, Installation Guide, Release Notes, and User Guide as distinct documents.  
   [Synopsys DW_axi](https://www.synopsys.com/dw/ipdir.php?c=DW_axi)
4. Synopsys, *Using DW_ahb_dmac in an AXI Subsystem*: references Databook functional-description and integration-considerations chapters; discusses configuration, interface propagation, subsystem connections, clock assumptions, performance/area trade-offs, and integration.  
   [Synopsys DW_ahb_dmac](https://www.synopsys.com/dw/dwtb/ahb_dmac/ahb_dmac.html)
5. Synopsys, *What Is Static Timing Analysis?*: overview of static timing analysis and definitions of false-path and multicycle-path concepts.  
   [Synopsys STA glossary](https://www.synopsys.com/glossary/what-is-static-timing-analysis.html)
