// apb2csb_defs.svh - shared macros
`ifndef APB2CSB_DEFS_SVH
`define APB2CSB_DEFS_SVH

// Data the fake CSB slave returns for a location that was never written.
// A = 16-bit CSB word address.
`define APB2CSB_DEFAULT_DATA(A) {16'hD0D0, A}

`endif
