//=============================================================================
// Interface: spi_if
// SPI interface (master perspective)
//=============================================================================
interface spi_if(
    input logic pclk,
    input logic presetn
);

    logic sclk;
    logic mosi;
    logic miso;
    logic ss_n;

    modport monitor (
        input sclk, mosi, miso, ss_n, pclk, presetn
    );

endinterface : spi_if
