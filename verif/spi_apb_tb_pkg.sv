package spi_apb_tb_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import spi_apb_pkg::*;

    // Analysis imp declarations at package scope
    `uvm_analysis_imp_decl(_apb)
    `uvm_analysis_imp_decl(_spi)
    `uvm_analysis_imp_decl(_apb_cov)
    `uvm_analysis_imp_decl(_spi_cov)

    `include "apb_agent/apb_seq_item.sv"
    `include "apb_agent/apb_sequencer.sv"
    `include "apb_agent/apb_driver.sv"
    `include "apb_agent/apb_monitor.sv"
    `include "apb_agent/apb_agent.sv"
    `include "spi_agent/spi_seq_item.sv"
    `include "spi_agent/spi_monitor.sv"
    `include "spi_agent/spi_agent.sv"
    `include "env/spi_apb_scoreboard.sv"
    `include "env/spi_apb_coverage.sv"
    `include "env/spi_apb_env.sv"
    `include "seq/spi_apb_base_seq.sv"
    `include "seq/spi_apb_smoke_seq.sv"
    `include "seq/spi_apb_all_regs_seq.sv"
    `include "seq/spi_apb_pslverr_seq.sv"
    `include "test/spi_apb_base_test.sv"
    `include "test/spi_apb_smoke_test.sv"
    `include "test/spi_apb_all_regs_test.sv"
    `include "test/spi_apb_pslverr_test.sv"
endpackage
