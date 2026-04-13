`timescale 1ns/1ps

module tb_top;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import spi_apb_tb_pkg::*;

    logic pclk = 0;
    logic presetn;

    initial forever #5 pclk = ~pclk;  // 100 MHz
    initial begin
        presetn = 0;
        #50 presetn = 1;
    end

    apb_if #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) apb_vif (.pclk(pclk), .presetn(presetn));
    spi_if                                     spi_vif (.pclk(pclk), .presetn(presetn));

    spi_master_apb_slave #(.APB_ADDR_WIDTH(8), .APB_DATA_WIDTH(32)) dut (
        .pclk    (pclk),
        .presetn (presetn),
        .psel    (apb_vif.psel),
        .penable (apb_vif.penable),
        .pwrite  (apb_vif.pwrite),
        .paddr   (apb_vif.paddr),
        .pwdata  (apb_vif.pwdata),
        .prdata  (apb_vif.prdata),
        .pready  (apb_vif.pready),
        .pslverr (apb_vif.pslverr),
        .sclk    (spi_vif.sclk),
        .mosi    (spi_vif.mosi),
        .miso    (spi_vif.miso),
        .ss_n    (spi_vif.ss_n)
    );

    // SVA assertions
    spi_apb_assertions #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) sva_inst (
        .pclk    (pclk),
        .presetn (presetn),
        .psel    (apb_vif.psel),
        .penable (apb_vif.penable),
        .pwrite  (apb_vif.pwrite),
        .paddr   (apb_vif.paddr),
        .pwdata  (apb_vif.pwdata),
        .prdata  (apb_vif.prdata),
        .pready  (apb_vif.pready),
        .pslverr (apb_vif.pslverr),
        .sclk    (spi_vif.sclk),
        .mosi    (spi_vif.mosi),
        .miso    (spi_vif.miso),
        .ss_n    (spi_vif.ss_n)
    );

    initial begin
        uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif", apb_vif);
        uvm_config_db#(virtual spi_if)::set(null, "*", "spi_vif", spi_vif);
        run_test();
    end

    initial begin
        #2000000;  // 2ms watchdog
        `uvm_fatal("TIMEOUT", "Simulation timeout")
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_top);
    end

endmodule
