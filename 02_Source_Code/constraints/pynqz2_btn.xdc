# pynqz2_btn.xdc - nut BTN0..BTN3 PYNQ-Z2
# Chan: board file tul pynq-z2 1.0 (part0_pins.xml, btns_4bits_tri_i_0..3) = so do TUL_PYNQ_Schematic_R12 (bank 35)
# Muc tich cuc: CAO (nut noi VCC3V3, dien tro 10K keo xuong: R35/R36/R38/R40, trang "PMODs, Buttons, LEDs")
set_property -dict {PACKAGE_PIN D19 IOSTANDARD LVCMOS33} [get_ports {btn[0]}]
set_property -dict {PACKAGE_PIN D20 IOSTANDARD LVCMOS33} [get_ports {btn[1]}]
set_property -dict {PACKAGE_PIN L20 IOSTANDARD LVCMOS33} [get_ports {btn[2]}]
set_property -dict {PACKAGE_PIN L19 IOSTANDARD LVCMOS33} [get_ports {btn[3]}]
# nut bam: tin hieu khong dong bo, AXI GPIO co 2 tang dong bo ben trong
set_false_path -from [get_ports {btn[*]}]
