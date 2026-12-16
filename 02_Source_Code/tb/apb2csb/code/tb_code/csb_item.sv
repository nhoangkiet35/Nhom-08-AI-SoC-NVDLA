// csb_item.sv - one CSB request (accepted) or one read response
class csb_item extends uvm_sequence_item;
  `uvm_object_utils(csb_item)

  bit              is_rsp;      // 0: request, 1: read response
  bit              write;
  bit [15:0]       addr;
  bit [31:0]       wdat;
  bit              nposted;
  bit [31:0]       rdata;       // response data
  longint unsigned cycle;       // cycle number when accepted / returned

  function new(string name = "csb_item");
    super.new(name);
  endfunction

  function string convert2string();
    if (is_rsp)
      return $sformatf("RSP rdata=0x%08h cycle=%0d", rdata, cycle);
    return $sformatf("REQ %s addr=0x%04h wdat=0x%08h nposted=%0b cycle=%0d",
                     write ? "WR" : "RD", addr, wdat, nposted, cycle);
  endfunction
endclass
