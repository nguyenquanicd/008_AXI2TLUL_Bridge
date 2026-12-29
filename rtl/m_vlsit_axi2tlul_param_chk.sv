/*
 * Project      : VLSIT Common RTL library
 * Author       : Nguyen Quan and Claude Opus 5.6 (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-29
 * Description  : Elaboration checks of the parameters of the AXI2TLUL bridge (section 8 of the
 *                specification). Every generate block below exists only for an illegal value. It
 *                instantiates a module that is deliberately not defined, so every simulation, lint,
 *                and synthesis tool stops with "unknown module m_illegal_para_<name>". With legal
 *                values the module is empty: it has no port, no cell, and no simulation activity.
 */
`timescale 1ns/1ps

module m_vlsit_axi2tlul_param_chk #(
  // Parameter Description: width of the data buses, value of the top module.
  // Parameter values: 32, 64, 128, 256, 512, or 1024; default is 32.
  // Parameter unit: bit
  parameter logic [31:0] PARA_DATA_W = 32,
  // Parameter Description: width of the addresses, value of the top module.
  // Parameter values: 12 to 64; default is 32.
  // Parameter unit: bit
  parameter logic [31:0] PARA_ADDR_W = 32,
  // Parameter Description: width of the AXI IDs, value of the top module.
  // Parameter values: 1 to 32; default is 8.
  // Parameter unit: bit
  parameter logic [31:0] PARA_AXI_ID_W = 8,
  // Parameter Description: width of the TL-UL source field, value of the top module.
  // Parameter values: at least LPARA_SLOT_W + 1, at most 32; default is 8.
  // Parameter unit: bit
  parameter logic [31:0] PARA_TL_SRC_W = 8,
  // Parameter Description: width of the TL-UL a_user field, value of the top module.
  // Parameter values: 18 to 64; default is 18.
  // Parameter unit: bit
  parameter logic [31:0] PARA_TL_AUSER_W = 18,
  // Parameter Description: width of the TL-UL d_user input, value of the top module.
  // Parameter values: 1 to 64; default is 14.
  // Parameter unit: bit
  parameter logic [31:0] PARA_TL_DUSER_W = 14,
  // Parameter Description: width of the TL-UL d_sink input, value of the top module.
  // Parameter values: 1 to 8; default is 1.
  // Parameter unit: bit
  parameter logic [31:0] PARA_TL_SINK_W = 1,
  // Parameter Description: number of read slots, value of the top module.
  // Parameter values: power of two from 2 to 128; default is 16.
  // Parameter unit: count
  parameter logic [31:0] PARA_NUM_RD = 16,
  // Parameter Description: number of write slots, value of the top module.
  // Parameter values: power of two from 2 to 128; default is 16.
  // Parameter unit: count
  parameter logic [31:0] PARA_NUM_WR = 16,
  // Parameter Description: number of read ID contexts, value of the top module.
  // Parameter values: 1 to PARA_NUM_RD; default is 4.
  // Parameter unit: count
  parameter logic [31:0] PARA_NUM_ID_RD = 4,
  // Parameter Description: number of write ID contexts, value of the top module.
  // Parameter values: 1 to PARA_NUM_WR; default is 4.
  // Parameter unit: count
  parameter logic [31:0] PARA_NUM_ID_WR = 4,
  // Parameter Description: arbitration mode, value of the top module.
  // Parameter values: 0, 1, or 2; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ARB_MODE = 0,
  // Parameter Description: tie limit of the priority modes, value of the top module.
  // Parameter values: 0 to 255; default is 0.
  // Parameter unit: count
  parameter logic [31:0] PARA_ARB_LIMIT = 0,
  // Parameter Description: implementation of the read data storage, value of the top module.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_STORE_MACRO = 0,
  localparam logic [31:0] LPARA_SLOT_W =
    (PARA_NUM_RD > PARA_NUM_WR) ? $clog2(PARA_NUM_RD) : $clog2(PARA_NUM_WR),
  localparam logic [31:0] LPARA_DATA_MIN = 32,
  localparam logic [31:0] LPARA_DATA_MAX = 1024,
  localparam logic [31:0] LPARA_ADDR_MIN = 12,
  localparam logic [31:0] LPARA_ADDR_MAX = 64,
  localparam logic [31:0] LPARA_ID_MAX = 32,
  localparam logic [31:0] LPARA_SRC_MAX = 32,
  localparam logic [31:0] LPARA_AUSER_MIN = 18,
  localparam logic [31:0] LPARA_USER_MAX = 64,
  localparam logic [31:0] LPARA_SINK_MAX = 8,
  localparam logic [31:0] LPARA_NUM_MIN = 2,
  localparam logic [31:0] LPARA_NUM_MAX = 128,
  localparam logic [31:0] LPARA_MODE_MAX = 2,
  localparam logic [31:0] LPARA_LIMIT_MAX = 255,
  localparam logic [31:0] LPARA_ONE = 1
) ();

  // Data width: a power of two in the range.
  if ((PARA_DATA_W < LPARA_DATA_MIN) || (PARA_DATA_W > LPARA_DATA_MAX) ||
      ((PARA_DATA_W & (PARA_DATA_W - LPARA_ONE)) != '0)) begin : gen_chk_data_w
    m_illegal_para_data_w u_illegal_para_data_w ();
  end

  // Address width: the 4 KB boundary check needs bits 11 to 0.
  if ((PARA_ADDR_W < LPARA_ADDR_MIN) || (PARA_ADDR_W > LPARA_ADDR_MAX)) begin : gen_chk_addr_w
    m_illegal_para_addr_w u_illegal_para_addr_w ();
  end

  // AXI ID width.
  if ((PARA_AXI_ID_W == '0) || (PARA_AXI_ID_W > LPARA_ID_MAX)) begin : gen_chk_axi_id_w
    m_illegal_para_axi_id_w u_illegal_para_axi_id_w ();
  end

  // Source width: the tag is the slot index of the larger table plus the direction bit.
  if ((PARA_TL_SRC_W <= LPARA_SLOT_W) || (PARA_TL_SRC_W > LPARA_SRC_MAX)) begin : gen_chk_tl_src_w
    m_illegal_para_tl_src_w u_illegal_para_tl_src_w ();
  end

  // a_user width: instr_type, cmd_intg, and data_intg need 18 bits.
  if ((PARA_TL_AUSER_W < LPARA_AUSER_MIN) ||
      (PARA_TL_AUSER_W > LPARA_USER_MAX)) begin : gen_chk_tl_auser_w
    m_illegal_para_tl_auser_w u_illegal_para_tl_auser_w ();
  end

  // d_user width.
  if ((PARA_TL_DUSER_W == '0) || (PARA_TL_DUSER_W > LPARA_USER_MAX)) begin : gen_chk_tl_duser_w
    m_illegal_para_tl_duser_w u_illegal_para_tl_duser_w ();
  end

  // d_sink width.
  if ((PARA_TL_SINK_W == '0) || (PARA_TL_SINK_W > LPARA_SINK_MAX)) begin : gen_chk_tl_sink_w
    m_illegal_para_tl_sink_w u_illegal_para_tl_sink_w ();
  end

  // Read slots: a power of two in the range.
  if ((PARA_NUM_RD < LPARA_NUM_MIN) || (PARA_NUM_RD > LPARA_NUM_MAX) ||
      ((PARA_NUM_RD & (PARA_NUM_RD - LPARA_ONE)) != '0)) begin : gen_chk_num_rd
    m_illegal_para_num_rd u_illegal_para_num_rd ();
  end

  // Write slots: a power of two in the range.
  if ((PARA_NUM_WR < LPARA_NUM_MIN) || (PARA_NUM_WR > LPARA_NUM_MAX) ||
      ((PARA_NUM_WR & (PARA_NUM_WR - LPARA_ONE)) != '0)) begin : gen_chk_num_wr
    m_illegal_para_num_wr u_illegal_para_num_wr ();
  end

  // Read ID contexts.
  if ((PARA_NUM_ID_RD == '0) || (PARA_NUM_ID_RD > PARA_NUM_RD)) begin : gen_chk_num_id_rd
    m_illegal_para_num_id_rd u_illegal_para_num_id_rd ();
  end

  // Write ID contexts.
  if ((PARA_NUM_ID_WR == '0) || (PARA_NUM_ID_WR > PARA_NUM_WR)) begin : gen_chk_num_id_wr
    m_illegal_para_num_id_wr u_illegal_para_num_id_wr ();
  end

  // Arbitration mode.
  if (PARA_ARB_MODE > LPARA_MODE_MAX) begin : gen_chk_arb_mode
    m_illegal_para_arb_mode u_illegal_para_arb_mode ();
  end

  // Tie limit of the priority modes.
  if (PARA_ARB_LIMIT > LPARA_LIMIT_MAX) begin : gen_chk_arb_limit
    m_illegal_para_arb_limit u_illegal_para_arb_limit ();
  end

  // Implementation of the read data storage.
  if (PARA_STORE_MACRO > LPARA_ONE) begin : gen_chk_store_macro
    m_illegal_para_store_macro u_illegal_para_store_macro ();
  end

endmodule
