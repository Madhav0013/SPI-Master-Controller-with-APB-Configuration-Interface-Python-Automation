//-----------------------------------------------------------------------------
// Package: spi_apb_pkg
// Shared parameters and types for SPI master + APB slave
//-----------------------------------------------------------------------------
package spi_apb_pkg;

    // APB register offsets
    typedef enum logic [7:0] {
        REG_CTRL    = 8'h00,
        REG_CLK_DIV = 8'h04,
        REG_TX_DATA = 8'h08,
        REG_RX_DATA = 8'h0C,
        REG_STATUS  = 8'h10
    } reg_addr_t;

    // CTRL bit positions
    parameter int CTRL_ENABLE    = 0;
    parameter int CTRL_START     = 1;
    parameter int CTRL_CPOL      = 2;
    parameter int CTRL_CPHA      = 3;
    parameter int CTRL_LSB_FIRST = 4;
    parameter int CTRL_LEN_LSB   = 8;
    parameter int CTRL_LEN_MSB   = 15;

    // STATUS bit positions
    parameter int STATUS_BUSY  = 0;
    parameter int STATUS_DONE  = 1;
    parameter int STATUS_ERROR = 2;

    parameter int NUM_REGS = 5;

endpackage : spi_apb_pkg
//-----------------------------------------------------------------------------
// Module: spi_master_apb_slave
// Description: SPI master controller with APB slave configuration interface.
//              Register writes via APB configure mode, clock divider, data.
//              Setting CTRL.start=1 triggers an SPI transaction.
//-----------------------------------------------------------------------------
module spi_master_apb_slave
    import spi_apb_pkg::*;
#(
    parameter int APB_ADDR_WIDTH = 8,
    parameter int APB_DATA_WIDTH = 32
)(
    // Clock and reset
    input  logic                        pclk,
    input  logic                        presetn,

    // APB slave interface
    input  logic                        psel,
    input  logic                        penable,
    input  logic                        pwrite,
    input  logic [APB_ADDR_WIDTH-1:0]   paddr,
    input  logic [APB_DATA_WIDTH-1:0]   pwdata,
    output logic [APB_DATA_WIDTH-1:0]   prdata,
    output logic                        pready,
    output logic                        pslverr,

    // SPI master interface
    output logic                        sclk,
    output logic                        mosi,
    input  logic                        miso,
    output logic                        ss_n
);

    // =========================================================================
    // Register file
    // =========================================================================
    logic [31:0] ctrl_reg;
    logic [31:0] clk_div_reg;
    logic [31:0] tx_data_reg;
    logic [31:0] rx_data_reg;
    logic [31:0] status_reg;

    // Unpack CTRL fields
    wire        ctrl_enable    = ctrl_reg[CTRL_ENABLE];
    wire        ctrl_start     = ctrl_reg[CTRL_START];
    wire        ctrl_cpol      = ctrl_reg[CTRL_CPOL];
    wire        ctrl_cpha      = ctrl_reg[CTRL_CPHA];
    wire        ctrl_lsb_first = ctrl_reg[CTRL_LSB_FIRST];
    wire [7:0]  ctrl_len       = ctrl_reg[CTRL_LEN_MSB:CTRL_LEN_LSB];

    // =========================================================================
    // APB slave FSM
    // =========================================================================
    logic apb_addr_valid;
    assign apb_addr_valid = (paddr == REG_CTRL)    ||
                            (paddr == REG_CLK_DIV) ||
                            (paddr == REG_TX_DATA) ||
                            (paddr == REG_RX_DATA) ||
                            (paddr == REG_STATUS);

    // pready: always 1 for this simple slave (1-cycle response)
    assign pready = psel && penable;

    // pslverr: assert on invalid address
    assign pslverr = psel && penable && !apb_addr_valid;

    // APB write logic
    logic apb_wr_pulse;
    assign apb_wr_pulse = psel && penable && pwrite && pready && apb_addr_valid;

    // Auto-clear of CTRL.start after one cycle
    logic start_pulse;

    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            ctrl_reg    <= 32'h0;
            clk_div_reg <= 32'h10;
            tx_data_reg <= 32'h0;
            start_pulse <= 1'b0;
        end else begin
            // Auto-clear start bit one cycle after it is written
            if (start_pulse) begin
                ctrl_reg[CTRL_START] <= 1'b0;
                start_pulse <= 1'b0;
            end

            if (apb_wr_pulse) begin
                case (paddr)
                    REG_CTRL: begin
                        ctrl_reg <= pwdata;
                        if (pwdata[CTRL_START]) start_pulse <= 1'b1;
                    end
                    REG_CLK_DIV: clk_div_reg <= pwdata;
                    REG_TX_DATA: tx_data_reg <= pwdata;
                    default: ;
                endcase
            end
        end
    end

    // APB read mux
    always_comb begin
        prdata = 32'h0;
        if (psel && penable && !pwrite && apb_addr_valid) begin
            case (paddr)
                REG_CTRL:    prdata = ctrl_reg;
                REG_CLK_DIV: prdata = clk_div_reg;
                REG_TX_DATA: prdata = tx_data_reg;
                REG_RX_DATA: prdata = rx_data_reg;
                REG_STATUS:  prdata = status_reg;
                default:     prdata = 32'h0;
            endcase
        end
    end

    // =========================================================================
    // SPI master FSM
    // =========================================================================
    typedef enum logic [1:0] {
        SPI_IDLE      = 2'b00,
        SPI_ASSERT    = 2'b01,
        SPI_SHIFT     = 2'b10,
        SPI_DEASSERT  = 2'b11
    } spi_state_t;

    spi_state_t      spi_state, spi_next;
    logic [31:0]     shift_reg;
    logic [31:0]     rx_shift_reg;
    logic [7:0]      bit_count;
    logic [15:0]     clk_div_counter;
    logic            sclk_int;
    logic            sclk_enable;
    logic            sclk_edge;  // toggles every CLK_DIV pclk cycles
    logic [7:0]      shift_count;

    // Clock divider for SCLK generation
    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            clk_div_counter <= '0;
            sclk_edge       <= 1'b0;
        end else if (sclk_enable) begin
            if (clk_div_counter == (clk_div_reg[15:0] - 1)) begin
                clk_div_counter <= '0;
                sclk_edge       <= 1'b1;
            end else begin
                clk_div_counter <= clk_div_counter + 1;
                sclk_edge       <= 1'b0;
            end
        end else begin
            clk_div_counter <= '0;
            sclk_edge       <= 1'b0;
        end
    end

    // FSM state register
    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn)
            spi_state <= SPI_IDLE;
        else
            spi_state <= spi_next;
    end

    // FSM next state
    always_comb begin
        spi_next = spi_state;
        case (spi_state)
            SPI_IDLE: begin
                if (ctrl_enable && ctrl_start)
                    spi_next = SPI_ASSERT;
            end
            SPI_ASSERT: begin
                spi_next = SPI_SHIFT;
            end
            SPI_SHIFT: begin
                if (shift_count >= (ctrl_len * 2))  // 2 edges per bit
                    spi_next = SPI_DEASSERT;
            end
            SPI_DEASSERT: begin
                spi_next = SPI_IDLE;
            end
        endcase
    end

    // FSM outputs and datapath
    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            shift_reg    <= 32'h0;
            rx_shift_reg <= 32'h0;
            shift_count  <= 8'h0;
            sclk_int     <= 1'b0;  // idle level set based on CPOL in IDLE
            sclk_enable  <= 1'b0;
            ss_n         <= 1'b1;
            rx_data_reg  <= 32'h0;
            status_reg   <= 32'h0;
        end else begin
            case (spi_state)
                SPI_IDLE: begin
                    ss_n        <= 1'b1;
                    sclk_int    <= ctrl_cpol;
                    sclk_enable <= 1'b0;
                    shift_count <= 8'h0;
                    status_reg[STATUS_BUSY] <= 1'b0;
                    // STATUS.done is sticky — cleared only by W1C (not implemented here)
                    if (ctrl_enable && ctrl_start) begin
                        shift_reg <= tx_data_reg;
                        rx_shift_reg <= 32'h0;
                    end
                end
                SPI_ASSERT: begin
                    ss_n <= 1'b0;
                    status_reg[STATUS_BUSY] <= 1'b1;
                    status_reg[STATUS_DONE] <= 1'b0;
                    sclk_enable <= 1'b1;
                end
                SPI_SHIFT: begin
                    if (sclk_edge) begin
                        sclk_int    <= ~sclk_int;
                        shift_count <= shift_count + 1;

                        // Shift out MOSI on one edge, sample MISO on the other
                        // Mode 0 (CPOL=0, CPHA=0): shift out on falling, sample on rising
                        // Implementation: toggle shift_reg on every other edge
                        if (shift_count[0] == 1'b1) begin
                            // Shift data
                            if (ctrl_lsb_first) begin
                                shift_reg <= {1'b0, shift_reg[31:1]};
                            end else begin
                                shift_reg <= {shift_reg[30:0], 1'b0};
                            end
                        end else begin
                            // Sample MISO
                            if (ctrl_lsb_first) begin
                                rx_shift_reg <= {miso, rx_shift_reg[31:1]};
                            end else begin
                                rx_shift_reg <= {rx_shift_reg[30:0], miso};
                            end
                        end
                    end
                end
                SPI_DEASSERT: begin
                    ss_n <= 1'b1;
                    sclk_enable <= 1'b0;
                    sclk_int <= ctrl_cpol;
                    rx_data_reg <= rx_shift_reg;
                    status_reg[STATUS_BUSY] <= 1'b0;
                    status_reg[STATUS_DONE] <= 1'b1;
                end
            endcase
        end
    end

    // Drive outputs
    assign sclk = sclk_int;
    assign mosi = ctrl_lsb_first ? shift_reg[0] : shift_reg[31];

endmodule : spi_master_apb_slave
