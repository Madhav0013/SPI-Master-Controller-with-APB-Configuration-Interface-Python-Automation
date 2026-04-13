class apb_seq_item extends uvm_sequence_item;

    rand bit [7:0]  addr;
    rand bit [31:0] data;
    rand bit        write;   // 1=write, 0=read

    bit [31:0] rdata;
    bit        error;

    constraint c_addr_aligned { addr[1:0] == 2'b00; }

    `uvm_object_utils_begin(apb_seq_item)
        `uvm_field_int(addr,  UVM_ALL_ON)
        `uvm_field_int(data,  UVM_ALL_ON)
        `uvm_field_int(write, UVM_ALL_ON)
        `uvm_field_int(rdata, UVM_ALL_ON)
        `uvm_field_int(error, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "apb_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("%s addr=0x%02h data=0x%08h rdata=0x%08h err=%0b",
                          write ? "WR" : "RD", addr, data, rdata, error);
    endfunction

endclass
