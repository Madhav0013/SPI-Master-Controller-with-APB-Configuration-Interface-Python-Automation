class spi_apb_base_seq extends uvm_sequence #(apb_seq_item);

    `uvm_object_utils(spi_apb_base_seq)

    function new(string name = "spi_apb_base_seq");
        super.new(name);
    endfunction

    task write_reg(bit [7:0] addr, bit [31:0] data);
        apb_seq_item t = apb_seq_item::type_id::create("t");
        start_item(t);
        assert(t.randomize() with {t.write == 1; t.addr == addr; t.data == data;});
        finish_item(t);
    endtask

    task read_reg(bit [7:0] addr);
        apb_seq_item t = apb_seq_item::type_id::create("t");
        start_item(t);
        assert(t.randomize() with {t.write == 0; t.addr == addr;});
        finish_item(t);
    endtask

    // Helper: configure and start an SPI transaction
    task spi_xfer(bit [31:0] tx_data, bit cpol, bit cpha, bit [7:0] len = 8, bit [15:0] clk_div = 16'h10);
        write_reg(8'h04, clk_div);   // CLK_DIV
        write_reg(8'h08, tx_data);   // TX_DATA
        write_reg(8'h00, {16'h0, len, 3'b0, cpha, cpol, 1'b0, 1'b1});  // CTRL: start=0, enable=1
        write_reg(8'h00, {16'h0, len, 3'b0, cpha, cpol, 1'b1, 1'b1});  // CTRL: start=1
        // Poll STATUS.done (simplified: just wait fixed cycles)
        repeat (200) read_reg(8'h10);
        read_reg(8'h0C);  // RX_DATA
    endtask

endclass
