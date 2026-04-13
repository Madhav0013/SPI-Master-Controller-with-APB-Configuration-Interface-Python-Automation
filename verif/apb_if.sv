//-----------------------------------------------------------------------------
// Interface: apb_if
// AMBA APB3 interface
//-----------------------------------------------------------------------------
interface apb_if #(
    parameter int ADDR_WIDTH = 8,
    parameter int DATA_WIDTH = 32
)(
    input logic pclk,
    input logic presetn
);

    logic                      psel;
    logic                      penable;
    logic                      pwrite;
    logic [ADDR_WIDTH-1:0]     paddr;
    logic [DATA_WIDTH-1:0]     pwdata;
    logic [DATA_WIDTH-1:0]     prdata;
    logic                      pready;
    logic                      pslverr;

    modport master (
        output psel, penable, pwrite, paddr, pwdata,
        input  prdata, pready, pslverr, pclk, presetn
    );

    modport monitor (
        input psel, penable, pwrite, paddr, pwdata,
              prdata, pready, pslverr, pclk, presetn
    );

endinterface : apb_if
