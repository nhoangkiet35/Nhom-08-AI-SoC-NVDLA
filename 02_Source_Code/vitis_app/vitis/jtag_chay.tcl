# jtag_chay.tcl - nap bitstream + ps7_init + app qua JTAG (xsdb), NVDLA 5 (tiep) 2026-11-18.
# Chay:  D:\AMD\2026.1\Vitis\bin\xsdb.bat <FINAL>\02_source\vitis_app\vitis\jtag_chay.tcl [ket_qua] [nguon] [the_sd] [nap_bit]
#   ket_qua : thu muc ra cua tao_vitis.py (mac dinh <FINAL>/04_vitis/ws/ket_qua)
#   nguon   : 0 = the SD (phai cam the co thu muc nvdla/) | 1 = ELF nhung (mac dinh, ban nop) | 2 = nap dram.bin + regprog.bin qua JTAG
#   the_sd  : (che do 2) thu muc chua dram.bin, regprog.bin - mac dinh <FINAL>/05_mo_hinh/voc/baremetal/the_sd/nvdla
#   nap_bit : 1 (mac dinh) = reset he thong + nap bitstream + ps7_init
#             0 = KHONG nap lai bitstream, chi reset CPU0 roi nap ELF. Dung khi doi app ma HDMI IN dang chay tot:
#                 nap lai bit lam laptop thay "rut/cam" HDMI va Windows co the doi do phan giai (do tren board 2026-11-18).
# Jumper boot de JTAG (hoac SD cung duoc: JTAG van chiem CPU sau khi reset).
set final  [file normalize [file join [file dirname [info script]] .. .. ..]]
set kq     [expr {$argc > 0 ? [lindex $argv 0] : "$final/04_vitis/ws/ket_qua"}]
set nguon  [expr {$argc > 1 ? [lindex $argv 1] : 1}]
set sd     [expr {$argc > 2 ? [lindex $argv 2] : "$final/05_mo_hinh/voc/baremetal/the_sd/nvdla"}]
set napbit [expr {$argc > 3 ? [lindex $argv 3] : 1}]

connect
puts "Target:"; puts [targets]
if {$napbit} {
    targets -set -nocase -filter {name =~ "APU*"}
    rst -system
    # jumper boot o SD: BootROM se tu chay FSBL tu the (bat MMU, nap app cu) -> dung CPU0 NGAY sau reset
    targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
    catch {stop}
    targets -set -nocase -filter {name =~ "APU*"}
    after 500
    set bit [lindex [glob $kq/*.bit] 0]
    puts "Nap bitstream $bit"
    fpga -file $bit
    targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
    catch {stop}
    # MMU/cache co the da bat (FSBL tu the SD) -> tat truoc khi nap: SCTLR (cp15 c1) bit M,C,I = 0
    catch {rwr cp15_sys_ctrl [expr {[rrd -nonumber cp15_sys_ctrl] & ~0x1005}]}
    source $kq/ps7_init.tcl
    ps7_init
    ps7_post_config
} else {
    targets -set -nocase -filter {name =~ "*Cortex-A9*#0"}
    rst -processor
    after 500
    puts "Khong nap lai bitstream (PL giu nguyen)"
}
puts "Nap ELF"
dow $kq/nvdla_hdmi.elf
if {$nguon == 2} {
    puts "Nap dram.bin -> 0x10000000 (29 MB, ~30 s) va regprog.bin -> 0x11F00000"
    dow -data $sd/dram.bin 0x10000000
    dow -data $sd/regprog.bin 0x11F00000
}
# dau "nap qua JTAG" -> BTN0/'r' trong app chi reset PL (PSS_RST se mat app vi BootROM vao che do JTAG/SD)
mwr 0x0BFFFFF0 0x4A544147
con
puts "Dang chay. Xem UART 115200 (COM cua PYNQ-Z2)."
