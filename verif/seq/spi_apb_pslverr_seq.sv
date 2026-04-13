class spi_apb_pslverr_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_apb_pslverr_seq)
    function new(string name = "spi_apb_pslverr_seq"); super.new(name); endfunction
    task body();
        write_reg(8'h40, 32'h12345678);  // Invalid
        read_reg(8'h80);                  // Invalid
        read_reg(8'hFC);                  // Invalid
    endtask
endclass
