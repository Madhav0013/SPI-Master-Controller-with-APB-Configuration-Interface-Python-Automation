class spi_apb_all_regs_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_apb_all_regs_seq)
    function new(string name = "spi_apb_all_regs_seq"); super.new(name); endfunction
    task body();
        write_reg(8'h00, 32'hA0000001);
        write_reg(8'h04, 32'h00000020);
        write_reg(8'h08, 32'hDEADBEEF);
        read_reg(8'h00);
        read_reg(8'h04);
        read_reg(8'h08);
        read_reg(8'h0C);
        read_reg(8'h10);
    endtask
endclass
