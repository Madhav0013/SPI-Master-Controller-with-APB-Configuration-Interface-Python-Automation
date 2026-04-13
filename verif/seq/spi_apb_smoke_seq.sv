class spi_apb_smoke_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_apb_smoke_seq)
    function new(string name = "spi_apb_smoke_seq"); super.new(name); endfunction
    task body();
        `uvm_info("SEQ", "Smoke: write CTRL, read back", UVM_LOW)
        write_reg(8'h00, 32'h00000001);
        read_reg(8'h00);
    endtask
endclass
