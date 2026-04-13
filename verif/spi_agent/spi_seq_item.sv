class spi_seq_item extends uvm_sequence_item;

    bit [31:0] mosi_data;   // captured from MOSI
    bit [31:0] miso_data;   // driven on MISO
    bit [7:0]  num_bits;
    bit        cpol;
    bit        cpha;
    bit        lsb_first;

    `uvm_object_utils_begin(spi_seq_item)
        `uvm_field_int(mosi_data, UVM_ALL_ON)
        `uvm_field_int(miso_data, UVM_ALL_ON)
        `uvm_field_int(num_bits,  UVM_ALL_ON)
        `uvm_field_int(cpol,      UVM_ALL_ON)
        `uvm_field_int(cpha,      UVM_ALL_ON)
        `uvm_field_int(lsb_first, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "spi_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("SPI: mosi=0x%08h miso=0x%08h bits=%0d mode=%0d%0d",
                         mosi_data, miso_data, num_bits, cpol, cpha);
    endfunction

endclass
