module spi_apb_assertions #(
    parameter int ADDR_WIDTH = 8,
    parameter int DATA_WIDTH = 32
)(
    input logic pclk, presetn,
    input logic psel, penable, pwrite, pready, pslverr,
    input logic [ADDR_WIDTH-1:0] paddr,
    input logic [DATA_WIDTH-1:0] pwdata, prdata,
    input logic sclk, mosi, miso, ss_n
);

    // A1: PSEL stable until PREADY
    A1_PSEL_STABLE: assert property (
        @(posedge pclk) disable iff (!presetn)
        (psel && penable && !pready) |=> psel
    ) else $error("[SVA A1] PSEL dropped before PREADY");

    // A2: PENABLE follows PSEL (one cycle delay from SETUP to ACCESS)
    A2_PENABLE_AFTER_PSEL: assert property (
        @(posedge pclk) disable iff (!presetn)
        ($rose(psel) && !penable) |=> penable
    ) else $error("[SVA A2] PENABLE did not follow PSEL");

    // A3: PADDR stable during access
    A3_PADDR_STABLE: assert property (
        @(posedge pclk) disable iff (!presetn)
        (psel && !pready) |=> $stable(paddr)
    ) else $error("[SVA A3] PADDR changed during access");

    // A4: No X on control signals when PSEL asserted
    A4_NO_X_PADDR: assert property (
        @(posedge pclk) disable iff (!presetn)
        psel |-> !$isunknown(paddr)
    );

    // A5: SS_N must be high when idle (SPI not active)
    // Cover: full transaction observed
    C1_FULL_SPI_XFER: cover property (
        @(posedge pclk) $fell(ss_n) ##[1:$] $rose(ss_n)
    );

    // Cover: PSLVERR asserted
    C2_PSLVERR_HIT: cover property (
        @(posedge pclk) psel && penable && pready && pslverr
    );

    // Cover: each mode seen
    C3_MODE_0: cover property (@(posedge pclk) $rose(ss_n));
    C4_APB_WRITE: cover property (@(posedge pclk) psel && penable && pready && pwrite);
    C5_APB_READ:  cover property (@(posedge pclk) psel && penable && pready && !pwrite);

endmodule
