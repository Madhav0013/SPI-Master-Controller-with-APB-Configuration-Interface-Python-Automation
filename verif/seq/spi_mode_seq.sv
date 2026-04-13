class spi_mode_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_mode_seq)
    rand bit cpol, cpha;
    function new(string name = "spi_mode_seq"); super.new(name); endfunction
    task body();
        spi_xfer(32'hA5, cpol, cpha, 8, 16'h04);
        spi_xfer(32'h5A, cpol, cpha, 8, 16'h04);
    endtask
endclass
