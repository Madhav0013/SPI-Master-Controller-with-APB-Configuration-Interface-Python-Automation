//-----------------------------------------------------------------------------
// Interface: spi_if
// SPI interface (master perspective)
//-----------------------------------------------------------------------------
interface spi_if(
    input logic pclk,
    input logic presetn
);

    logic sclk;
    logic mosi;
    logic miso;
    logic ss_n;

    modport master_out (
        input  sclk, mosi, ss_n, miso, pclk, presetn
    );

    modport slave_resp (
        input  sclk, mosi, ss_n, pclk, presetn,
        output miso
    );

    modport monitor (
        input sclk, mosi, miso, ss_n, pclk, presetn
    );

endinterface : spi_if
