//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// This RTL source code and the associated design are the proprietary
// and confidential information of [original rights holder].
// Any unauthorized use, reproduction, or disclosure is strictly prohibited.
//------------------------------------------------------------------------------
// Author          : Tan Luc
// Email           : [contact removed]
// Created Date    : 2026-03-24
// Description     : Miscellaneous GPIO logic.
//
// Evolution History:
// -----------------------------------------------------------------------------
// Date         Version    Author           Description
// 2026-04-17   1.1        Duy Truong    Update GPIO logic.
// 2026-10-11   2.0        Tan Luc       Update Feature GPIO
// 2026-11-21   2.1        Claude (AI flow) Hold events while the OSC domain has no valid sample (OSC-only reset).
// This section is not intended for routine updates or minor design changes.
// A new version is strictly reserved for major architectural shifts
// that require software modifications across different chip generations.
//------------------------------------------------------------------------------
module m_legacy_gpio_misc (
    input  logic       i_osc_clk,
    input  logic       i_osc_rstn,
    input  logic       i_bus_clk,
    input  logic       i_bus_rstn,
    input  logic       i_gpio_pad_di,
    input  logic       i_gpio_ctl_sync_en,
    input  logic       i_gpio_int_en,
    input  logic       i_gpio_raw_int,
    input  logic       i_gpio_int_inj,
    // tanld16: "F005: chọn mode ngắt từng pin: 00 cạnh lên, 01 cạnh xuống, 10 mức cao, 11 mức thấp."
    input  logic [1:0] i_gpio_int_mode,
    // tanld16: "F009: CSR bật đếm và chọn cạnh đếm cho pin này."
    input  logic       i_gpio_cnt_en,
    input  logic       i_gpio_cnt_fall,
    output logic       o_gpio_raw_int_we,
    output logic       o_gpio_raw_int_wdata,
    output logic       o_gpio_int_sta,
    output logic       o_gpio_interrupt,
    output logic       o_gpio_in,
    // tanld16: "F009: xuất xung cạnh hợp lệ để CSR cập nhật bộ đếm 32 bit của pin này."
    output logic       o_gpio_count_event
);

    // Internal signals
    logic reg_gpio_di_sync;
    logic w_gpio_di_osc_sync;
    logic reg_gpio_di_osc_sync0;
    logic reg_gpio_di_osc_sync1;
    logic reg_event_in;
    logic reg_event_in_sync0;
    logic reg_event_in_sync1;
    logic reg_event_in_sync2;
    logic [2:0] reg_event_warm;
    logic reg_event_vld;
    logic reg_event_vld_sync0;
    logic reg_event_vld_sync1;
    logic reg_event_vld_sync2;
    logic w_event_run;
    logic w_event_in_sync;
    // tanld16: "Phát hiện cạnh xuống và tạo event ngắt/đếm độc lập."
    logic w_event_fall;
    logic w_gpio_int_event;
    logic w_gpio_count_event;

    // -------------------------------------------------------------------------
    // Synchronize Pad Input to Bus Domain
    // -------------------------------------------------------------------------
    m_legacy_lib_sync_rising_edge_async_reset_n u_pad_di_sync (
        .i_clk           (i_bus_clk),
        .i_async         (i_gpio_pad_di),
        .i_async_reset_n (i_bus_rstn),
        .o_sync          (reg_gpio_di_sync)
    );

    // GPIO input status — sync hoặc async tùy ctl_sync_en
    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) begin
        if (!i_bus_rstn)
            o_gpio_in <= 1'b0;
        else
            o_gpio_in <= i_gpio_ctl_sync_en ? reg_gpio_di_sync : i_gpio_pad_di;
    end

    // -------------------------------------------------------------------------
    // Event Capture in OSC Clock Domain
    // -------------------------------------------------------------------------
    m_legacy_lib_sync_rising_edge_async_reset_n u_osc_clk_sync (
        .i_clk           (i_osc_clk),
        .i_async         (i_gpio_pad_di),
        .i_async_reset_n (i_osc_rstn),
        .o_sync          (reg_gpio_di_osc_sync0)
    );

    always_ff @(posedge i_osc_clk or negedge i_osc_rstn) begin
        if (!i_osc_rstn)
            reg_gpio_di_osc_sync1 <= 1'b0;
        else
            reg_gpio_di_osc_sync1 <= reg_gpio_di_osc_sync0;
    end

    // Stable khi 2 FF bằng nhau (không đang chuyển)
    assign w_gpio_di_osc_sync = ~(reg_gpio_di_osc_sync0 ^ reg_gpio_di_osc_sync1);

    // Capture giá trị khi tín hiệu stable
    always_ff @(posedge i_osc_clk or negedge i_osc_rstn) begin
        if (!i_osc_rstn)
            reg_event_in <= 1'b0;
        else if (w_gpio_di_osc_sync)
            reg_event_in <= reg_gpio_di_osc_sync1;
    end

    // Warm-up: three OSC cycles after reset fill the synchronizer chain with real pad samples (both flops reset to 0 look stable).
    always_ff @(posedge i_osc_clk or negedge i_osc_rstn) begin
        if (!i_osc_rstn)
            reg_event_warm <= 3'b000;
        else
            reg_event_warm <= {reg_event_warm[1:0], 1'b1};
    end

    // Valid flag: set with the first real captured sample after an OSC reset, so the bus side can ignore the reset value.
    always_ff @(posedge i_osc_clk or negedge i_osc_rstn) begin
        if (!i_osc_rstn)
            reg_event_vld <= 1'b0;
        else if (w_gpio_di_osc_sync & reg_event_warm[2])
            reg_event_vld <= 1'b1;
    end

    // -------------------------------------------------------------------------
    // Synchronize Event back to Bus Domain
    // -------------------------------------------------------------------------
    m_legacy_lib_sync_rising_edge_async_reset_n u_event_in_sync (
        .i_clk           (i_bus_clk),
        .i_async         (reg_event_in),
        .i_async_reset_n (i_bus_rstn),
        .o_sync          (reg_event_in_sync0)
    );

    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) begin
        if (!i_bus_rstn)
            reg_event_in_sync1 <= 1'b0;
        else
            reg_event_in_sync1 <= reg_event_in_sync0;
    end

    m_legacy_lib_sync_rising_edge_async_reset_n u_event_vld_sync (
        .i_clk           (i_bus_clk),
        .i_async         (reg_event_vld),
        .i_async_reset_n (i_bus_rstn),
        .o_sync          (reg_event_vld_sync0)
    );

    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) begin
        if (!i_bus_rstn) begin
            reg_event_vld_sync1 <= 1'b0;
            reg_event_vld_sync2 <= 1'b0;
        end else begin
            reg_event_vld_sync1 <= reg_event_vld_sync0;
            reg_event_vld_sync2 <= reg_event_vld_sync1;
        end
    end

    // Events are valid only while the OSC domain has held a captured sample for three bus cycles.
    assign w_event_run = reg_event_vld_sync0 & reg_event_vld_sync1 & reg_event_vld_sync2;

    // The previous level is held while the event path is not valid, so an OSC-only reset makes no false edge.
    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) begin
        if (!i_bus_rstn)
            reg_event_in_sync2 <= 1'b0;
        else if (w_event_run)
            reg_event_in_sync2 <= reg_event_in_sync1;
    end

    // Rising edge detection trong bus domain
    assign w_event_in_sync = w_event_run & reg_event_in_sync1 & ~reg_event_in_sync2;
    // tanld16: "Bổ sung detector cạnh xuống từ mức đã đồng bộ về pclk và mẫu trễ một chu kỳ."
    assign w_event_fall = w_event_run & ~reg_event_in_sync1 & reg_event_in_sync2;

    // tanld16: "F005: chọn nguồn event riêng từng pin theo bốn mode; mode 00 giữ hành vi cạnh lên cũ."
    // tanld16: "Mode mức yêu cầu set pending mỗi chu kỳ còn active; INT_EN chỉ mask IRQ ở đường ra."
    always_comb begin
        case (i_gpio_int_mode)
            2'b00: w_gpio_int_event = w_event_in_sync;
            2'b01: w_gpio_int_event = w_event_fall;
            2'b10: w_gpio_int_event = w_event_run & reg_event_in_sync1;
            2'b11: w_gpio_int_event = w_event_run & ~reg_event_in_sync1;
            default: w_gpio_int_event = 1'b0;
        endcase
    end

    // tanld16: "F009: CNT_FALL=0 chọn cạnh lên; CNT_FALL=1 chọn cạnh xuống."
    // tanld16: "Chỉ xuất event của pad sau lọc/đồng bộ khi CNT_EN=1; độc lập với INT_MODE, INT_EN và INT_INJ."
    assign w_gpio_count_event = i_gpio_cnt_en &
                                (i_gpio_cnt_fall ? w_event_fall : w_event_in_sync);
    // tanld16: "CSR là nơi lưu counter 32 bit; misc chỉ xuất xung để CSR tăng counter."
    logic reg_m_ce;
    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) if (!i_bus_rstn) reg_m_ce <= 1'b0; else reg_m_ce <= w_gpio_count_event;
    assign o_gpio_count_event = reg_m_ce;

    // -------------------------------------------------------------------------
    // Raw Interrupt — HW write back lên CSR
    // -------------------------------------------------------------------------
    // tanld16: "Sửa nguồn HW set từ chỉ cạnh lên sang event F005 đã chọn mode, vẫn OR với injection cũ."
    // WE và WDATA cùng giá trị: bit nào có event thì set bit đó trong CSR
    assign o_gpio_raw_int_we    = w_gpio_int_event | i_gpio_int_inj;
    assign o_gpio_raw_int_wdata = w_gpio_int_event | i_gpio_int_inj;

    // -------------------------------------------------------------------------
    // Interrupt Output
    // -------------------------------------------------------------------------
    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) begin
        if (!i_bus_rstn)
            o_gpio_interrupt <= 1'b0;
        else
            o_gpio_interrupt <= i_gpio_raw_int & i_gpio_int_en;
    end

    // Interrupt status
    assign o_gpio_int_sta = i_gpio_raw_int & i_gpio_int_en;

endmodule