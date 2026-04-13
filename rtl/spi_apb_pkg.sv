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
