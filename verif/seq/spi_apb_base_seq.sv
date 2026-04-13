class spi_apb_base_seq extends uvm_sequence #(apb_seq_item);

    `uvm_object_utils(spi_apb_base_seq)

    function new(string name = "spi_apb_base_seq");
        super.new(name);
    endfunction

    task write_reg(bit [7:0] addr, bit [31:0] data);
        apb_seq_item t;
        t = apb_seq_item::type_id::create("t");
        start_item(t);
        if (!t.randomize() with {t.write == 1; t.addr == addr; t.data == data;})
            `uvm_error("SEQ", "Randomization failed")
        finish_item(t);
    endtask

    task read_reg(bit [7:0] addr);
        apb_seq_item t;
        t = apb_seq_item::type_id::create("t");
        start_item(t);
        if (!t.randomize() with {t.write == 0; t.addr == addr;})
            `uvm_error("SEQ", "Randomization failed")
        finish_item(t);
    endtask

endclass
