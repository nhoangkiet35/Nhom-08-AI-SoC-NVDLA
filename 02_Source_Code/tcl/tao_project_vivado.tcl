# ============================================================================
# tao_project_vivado.tcl - FINAL_PROJECT_JETKING: dung lai project Vivado cuoi (= XSA v3 cuoi)
#  Nguon: goc_v3/tao_bd_nvdla_hdmi_v3.tcl (+ sua_timing_v3.tcl). Duong dan TUONG DOI theo vi tri file nay.
#  File nguon ADD dang tham chieu (khong copy) tu ../rtl, ../constraints; project o ../../03_vivado/project
# tao_bd_nvdla_hdmi_v3.tcl - vong 3: nhu v2 + nut BTN0..BTN3 (AXI GPIO co ngat); HDMI OUT 1080p60 (tuy chon 50 Hz qua tham so FPS)
#  VDMA 5 frame store (NVDLA 5 tu xoay bo dem theo ngat FrmCnt), bo dem 0x0800_0000-0x0A7F_FFFF (8 MB/bo)
#  (v2 giu nguyen; v3 sinh tu v2)
#
#  Dieu khien (clock NVDLA = FCLK0): GP0 -> PC#1 (AXI3->Lite) -> AXI Crossbar (Lite, SASD, 5 MI)
#     M00 -> AXI APB Bridge -> NVDLA CSB   0x4000_0000 / 256K
#     M01 -> VDMA S_AXI_LITE               0x4300_0000 / 64K
#     M02 -> VTC detector (HDMI IN)        0x43C1_0000 / 64K   (do do phan giai that)
#     M03 -> AXI GPIO (trang thai video)   0x4120_0000 / 64K   (input 8 bit, xem duoi)
#     M04 -> AXI GPIO (nut BTN3..0)        0x4121_0000 / 64K   (input 4 bit, ngat, muc cao = nhan)
#  NVDLA DMA : nvdla_axi_wrap.M_AXI -> PC#2 (AXI4->AXI3) -> HP0         (clock NVDLA)
#  Video IN  : dvi2rgb -> v_vid_in_axi4s -> VDMA S2MM (fsync = tuser) -> PC#3 -> HP2   (clock video FCLK1)
#  Video OUT : VDMA MM2S -> PC#4 -> HP1 ; AXIS -> v_axi4s_vid_out + VTC gen (khong Lite) -> rgb2dvi
#              pixel clock out tu clk_wiz (74.25 / 148.5 MHz). 1080p: VTC gen phat 1080p60 (mac dinh, FPS=60)
#              FPS=50 -> 1080p50 (CEA VIC 31, H total 2640); HDMI IN luon 60 Hz (EDID dgl_1080p_cea chi co mode 60 Hz)
#  GPIO bit: [0] dvi2rgb aPixelClkLckd [1] dvi2rgb pLocked [2] vid_in overflow [3] vid_in underflow
#            [4] vid_out locked [5] vid_out overflow [6] vid_out underflow [7] clk_wiz locked
#  Ngat IRQ_F2P: [0] NVDLA [1] VDMA MM2S [2] VDMA S2MM [3] VTC detector [4] GPIO nut
#
# Chay (tu bat ky dau):  vivado -mode batch -source <FINAL>/02_source/tcl/tao_project_vivado.tcl [-tclargs RUN_IMPL]
#   RUN_IMPL 1 (mac dinh) = synth + impl (Performance_Explore + post-route phys_opt AggressiveExplore) + bit + XSA + report
#   RUN_IMPL 0 = chi tao project + BD (mo GUI: 03_vivado/project/nvdla_hdmi_v3.xpr -> Open Block Design)
# Cau hinh co dinh = v3 cuoi: 1080p60, NVDLA FCLK0 71.43 MHz, VDMA 5 frame store, BTN0..3
# ============================================================================
set RES       1080
set NV_MHZ    71.4
set FPS       60
set STRAT     Performance_Explore
set RUN_IMPL  [expr {[llength $argv] > 0 ? [lindex $argv 0] : 1}]

set TCLD    [file normalize [file dirname [info script]]]
set SRC2    [file normalize $TCLD/..]
set FINAL   [file normalize $SRC2/..]
set NV_DIR  $SRC2/rtl/nvdla_rtl_all_2
set WRAP    $SRC2/rtl/nvdla_axi_wrap/nvdla_axi_wrap.v
set XDCD    $SRC2/constraints
set IPREPO  $SRC2/rtl/ip_repo_digilent
set PRJ_DIR $FINAL/03_vivado/project
set OUT     $FINAL/03_vivado/ket_qua
set PRJ     nvdla_hdmi_v3
set BD      nvdla_hdmi_bd
# board file PYNQ-Z2 kem theo (khoi can cai vao Vivado)
set_param board.repoPaths [list $TCLD/board_files]

set PIX_MHZ 148.5; set EDID dgl_1080p_cea.data; set CLKR 1; set VMODE 1080p; set VID_MHZ 150

if {[llength [get_projects -quiet]] > 0} { error "Dong project dang mo truoc." }
create_project $PRJ $PRJ_DIR -part xc7z020clg400-1 -force
set_property board_part tul.com.tw:pynq-z2:part0:1.0 [current_project]
set_property target_language Verilog [current_project]
set_property ip_repo_paths [list $IPREPO] [current_project]
update_ip_catalog
add_files -norecurse -fileset sources_1 [lsort [glob $NV_DIR/*.v]]
add_files -norecurse -fileset sources_1 $WRAP
set vh [glob -nocomplain $NV_DIR/*.vh]
if {[llength $vh]} { add_files -norecurse -fileset sources_1 $vh; set_property file_type {Verilog Header} [get_files $vh] }
set_property include_dirs [list $NV_DIR] [get_filesets sources_1]
set_property verilog_define {NV_FPGA_FIFOGEN} [get_filesets sources_1]
add_files -fileset constrs_1 -norecurse $XDCD/pynqz2_hdmi.xdc
add_files -fileset constrs_1 -norecurse $XDCD/pynqz2_btn.xdc
# pynqz2_hdmi.xdc co create_clock 720p; clk_1080p.xdc ghi de (xu ly sau cung)
add_files -fileset constrs_1 -norecurse $XDCD/clk_1080p.xdc
set_property PROCESSING_ORDER LATE [get_files $XDCD/clk_1080p.xdc]
update_compile_order -fileset sources_1

create_bd_design $BD
proc ip {vlnv name} { create_bd_cell -type ip -vlnv $vlnv $name }
proc pin {p} { get_bd_pins $p }
proc ipin {p} { get_bd_intf_pins $p }
# IP nho: dung ban inline_hdl (ban xl* bi "Discontinued"), lui ve xl* neu khong co
proc ip_const {name} {
  if {[catch {set c [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant $name]}]} { set c [ip xilinx.com:ip:xlconstant $name] }
  return $c
}
proc ip_not {name} {
  if {[catch {set c [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilvector_logic $name]}]} { set c [ip xilinx.com:ip:util_vector_logic $name] }
  set_property -dict [list CONFIG.C_OPERATION {not} CONFIG.C_SIZE {1}] $c
  return $c
}
proc ip_concat {name n} {
  if {[catch {set c [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconcat $name]}]} { set c [ip xilinx.com:ip:xlconcat $name] }
  set_property CONFIG.NUM_PORTS $n $c
  return $c
}

# ---------------------------------------------------------------- PS7
set ps7 [ip xilinx.com:ip:processing_system7 processing_system7_0]
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
  -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} $ps7
set_property -dict [list CONFIG.PCW_USE_M_AXI_GP0 {1} \
  CONFIG.PCW_USE_S_AXI_HP0 {1} CONFIG.PCW_S_AXI_HP0_DATA_WIDTH {64} \
  CONFIG.PCW_USE_S_AXI_HP1 {1} CONFIG.PCW_S_AXI_HP1_DATA_WIDTH {64} \
  CONFIG.PCW_USE_S_AXI_HP2 {1} CONFIG.PCW_S_AXI_HP2_DATA_WIDTH {64} \
  CONFIG.PCW_USE_FABRIC_INTERRUPT {1} CONFIG.PCW_IRQ_F2P_INTR {1} \
  CONFIG.PCW_EN_CLK0_PORT {1} CONFIG.PCW_EN_CLK1_PORT {1} CONFIG.PCW_EN_CLK2_PORT {1} \
  CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ $NV_MHZ CONFIG.PCW_FPGA1_PERIPHERAL_FREQMHZ $VID_MHZ \
  CONFIG.PCW_FPGA2_PERIPHERAL_FREQMHZ {200} CONFIG.PCW_EN_RST0_PORT {1}] $ps7
set CNV  [pin $ps7/FCLK_CLK0]
set CVID [pin $ps7/FCLK_CLK1]
set C200 [pin $ps7/FCLK_CLK2]

# ---------------------------------------------------------------- reset
set rst  [ip xilinx.com:ip:proc_sys_reset proc_sys_reset_nvdla]
set rstv [ip xilinx.com:ip:proc_sys_reset proc_sys_reset_video]
set one  [ip_const const_1]
connect_bd_net $CNV  [pin $rst/slowest_sync_clk]
connect_bd_net $CVID [pin $rstv/slowest_sync_clk]
connect_bd_net [pin $ps7/FCLK_RESET0_N] [pin $rst/ext_reset_in] [pin $rstv/ext_reset_in]
connect_bd_net [pin $one/dout] [pin $rst/dcm_locked] [pin $rstv/dcm_locked]

# ---------------------------------------------------------------- dieu khien
set pc1 [ip xilinx.com:ip:axi_protocol_converter axi_protocol_converter_1]
set_property -dict [list CONFIG.SI_PROTOCOL {AXI3} CONFIG.MI_PROTOCOL {AXI4LITE} \
  CONFIG.ID_WIDTH {12} CONFIG.DATA_WIDTH {32} CONFIG.ADDR_WIDTH {32}] $pc1
set xb [ip xilinx.com:ip:axi_crossbar axi_crossbar_0]
set_property -dict [list CONFIG.PROTOCOL {AXI4LITE} CONFIG.NUM_SI {1} CONFIG.NUM_MI {5} \
  CONFIG.CONNECTIVITY_MODE {SASD} CONFIG.DATA_WIDTH {32} CONFIG.ADDR_WIDTH {32} CONFIG.R_REGISTER {0}] $xb
set apb [ip xilinx.com:ip:axi_apb_bridge axi_apb_bridge_0]
set_property -dict [list CONFIG.C_APB_NUM_SLAVES {1} CONFIG.C_M_APB_PROTOCOL {apb3}] $apb
connect_bd_intf_net [ipin $ps7/M_AXI_GP0] [ipin $pc1/S_AXI]
connect_bd_intf_net [ipin $pc1/M_AXI] [ipin $xb/S00_AXI]
connect_bd_intf_net [ipin $xb/M00_AXI] [ipin $apb/AXI4_LITE]

# ---------------------------------------------------------------- NVDLA
set nv  [create_bd_cell -type module -reference nvdla_axi_wrap nvdla_0]
set pc2 [ip xilinx.com:ip:axi_protocol_converter axi_protocol_converter_2]
set_property -dict [list CONFIG.SI_PROTOCOL {AXI4} CONFIG.MI_PROTOCOL {AXI3} \
  CONFIG.ID_WIDTH {6} CONFIG.DATA_WIDTH {64} CONFIG.ADDR_WIDTH {32}] $pc2
connect_bd_intf_net [ipin $apb/APB_M] [ipin $nv/APB]
connect_bd_intf_net [ipin $nv/M_AXI] [ipin $pc2/S_AXI]
connect_bd_intf_net [ipin $pc2/M_AXI] [ipin $ps7/S_AXI_HP0]
connect_bd_net $CNV [pin $ps7/M_AXI_GP0_ACLK] [pin $ps7/S_AXI_HP0_ACLK] [pin $pc1/aclk] [pin $xb/aclk] \
  [pin $apb/s_axi_aclk] [pin $pc2/aclk] [pin $nv/core_clk] [pin $nv/csb_clk]
connect_bd_net [pin $rst/interconnect_aresetn] [pin $pc1/aresetn] [pin $pc2/aresetn] [pin $xb/aresetn]
connect_bd_net [pin $rst/peripheral_aresetn] [pin $apb/s_axi_aresetn] [pin $nv/rstn] [pin $nv/csb_rstn]

# ---------------------------------------------------------------- VDMA
set vdma [ip xilinx.com:ip:axi_vdma axi_vdma_0]
set_property -dict [list CONFIG.c_include_sg {0} CONFIG.c_num_fstores {5} \
  CONFIG.c_m_axi_mm2s_data_width {64} CONFIG.c_m_axi_s2mm_data_width {64} \
  CONFIG.c_m_axis_mm2s_tdata_width {24} \
  CONFIG.c_mm2s_max_burst_length {16} CONFIG.c_s2mm_max_burst_length {16} \
  CONFIG.c_mm2s_linebuffer_depth {1024} CONFIG.c_s2mm_linebuffer_depth {1024} \
  CONFIG.c_include_mm2s_dre {0} CONFIG.c_include_s2mm_dre {0} \
  CONFIG.c_mm2s_genlock_mode {0} CONFIG.c_s2mm_genlock_mode {0} \
  CONFIG.c_use_mm2s_fsync {0} CONFIG.c_use_s2mm_fsync {2}] $vdma
connect_bd_intf_net [ipin $xb/M01_AXI] [ipin $vdma/S_AXI_LITE]
set pc3 [ip xilinx.com:ip:axi_protocol_converter axi_protocol_converter_3]
set pc4 [ip xilinx.com:ip:axi_protocol_converter axi_protocol_converter_4]
foreach p [list $pc3 $pc4] {
  set_property -dict [list CONFIG.SI_PROTOCOL {AXI4} CONFIG.MI_PROTOCOL {AXI3} \
    CONFIG.DATA_WIDTH {64} CONFIG.ADDR_WIDTH {32}] $p
}
set_property CONFIG.READ_WRITE_MODE {READ_ONLY}  $pc4
set_property CONFIG.READ_WRITE_MODE {WRITE_ONLY} $pc3
connect_bd_intf_net [ipin $vdma/M_AXI_MM2S] [ipin $pc4/S_AXI]
connect_bd_intf_net [ipin $pc4/M_AXI] [ipin $ps7/S_AXI_HP1]
connect_bd_intf_net [ipin $vdma/M_AXI_S2MM] [ipin $pc3/S_AXI]
connect_bd_intf_net [ipin $pc3/M_AXI] [ipin $ps7/S_AXI_HP2]
connect_bd_net $CNV [pin $vdma/s_axi_lite_aclk]
connect_bd_net $CVID [pin $vdma/m_axi_mm2s_aclk] [pin $vdma/m_axi_s2mm_aclk] [pin $vdma/m_axis_mm2s_aclk] \
  [pin $vdma/s_axis_s2mm_aclk] [pin $pc3/aclk] [pin $pc4/aclk] [pin $ps7/S_AXI_HP1_ACLK] [pin $ps7/S_AXI_HP2_ACLK]
connect_bd_net [pin $rst/peripheral_aresetn] [pin $vdma/axi_resetn]
connect_bd_net [pin $rstv/interconnect_aresetn] [pin $pc3/aresetn] [pin $pc4/aresetn]

# ---------------------------------------------------------------- HDMI IN
set dvi [ip digilentinc.com:ip:dvi2rgb dvi2rgb_0]
set_property -dict [list CONFIG.kEdidFileName $EDID CONFIG.kClkRange $CLKR \
  CONFIG.kRstActiveHigh {false} CONFIG.kDebug {false} CONFIG.kEmulateDDC {true} CONFIG.kAddBUFG {true}] $dvi
set vin [ip xilinx.com:ip:v_vid_in_axi4s v_vid_in_axi4s_0]
set_property -dict [list CONFIG.C_HAS_ASYNC_CLK {1} CONFIG.C_ADDR_WIDTH {11} \
  CONFIG.C_M_AXIS_VIDEO_FORMAT {2} CONFIG.C_M_AXIS_VIDEO_DATA_WIDTH {8}] $vin
make_bd_intf_pins_external [ipin $dvi/TMDS]
set_property name hdmi_in [get_bd_intf_ports -of_objects [get_bd_intf_nets -of_objects [ipin $dvi/TMDS]]]
make_bd_intf_pins_external [ipin $dvi/DDC]
set_property name hdmi_in_ddc [get_bd_intf_ports -of_objects [get_bd_intf_nets -of_objects [ipin $dvi/DDC]]]
set hpd [create_bd_port -dir O -from 0 -to 0 hdmi_in_hpd]
connect_bd_net [pin $one/dout] $hpd
connect_bd_net $C200 [pin $dvi/RefClk]
connect_bd_net [pin $rstv/peripheral_aresetn] [pin $dvi/aRst_n]
catch { connect_bd_net [pin $one/dout] [pin $dvi/pRst_n] }
connect_bd_intf_net [ipin $dvi/RGB] [ipin $vin/vid_io_in]
connect_bd_net [pin $dvi/PixelClk] [pin $vin/vid_io_in_clk]
set nlk [ip_not not_locked_in]
connect_bd_net [pin $dvi/pLocked] [pin $nlk/Op1]
connect_bd_net [pin $nlk/Res] [pin $vin/vid_io_in_reset]
connect_bd_net [pin $one/dout] [pin $vin/vid_io_in_ce] [pin $vin/aclken] [pin $vin/axis_enable]
connect_bd_net $CVID [pin $vin/aclk]
connect_bd_net [pin $rstv/peripheral_aresetn] [pin $vin/aresetn]
connect_bd_intf_net [ipin $vin/video_out] [ipin $vdma/S_AXIS_S2MM]

# VTC detector (do do phan giai HDMI IN), AXI-Lite
set vtd [ip xilinx.com:ip:v_tc v_tc_det]
set_property -dict [list CONFIG.HAS_AXI4_LITE {true} CONFIG.enable_detection {true} \
  CONFIG.enable_generation {false} CONFIG.HAS_INTC_IF {false}] $vtd
connect_bd_intf_net [ipin $xb/M02_AXI] [ipin $vtd/ctrl]
connect_bd_intf_net [ipin $vin/vtiming_out] [ipin $vtd/vtiming_in]
connect_bd_net [pin $dvi/PixelClk] [pin $vtd/clk]
connect_bd_net [pin $dvi/pLocked] [pin $vtd/resetn]
connect_bd_net [pin $one/dout] [pin $vtd/clken] [pin $vtd/det_clken] [pin $vtd/s_axi_aclken]
connect_bd_net $CNV [pin $vtd/s_axi_aclk]
connect_bd_net [pin $rst/peripheral_aresetn] [pin $vtd/s_axi_aresetn]

# ---------------------------------------------------------------- HDMI OUT
set cw [ip xilinx.com:ip:clk_wiz clk_wiz_pix]
# vao tu FCLK2 = 200 MHz chinh xac (IO PLL 1000/5); FCLK1 1080p co the khong dung 150 MHz
set_property -dict [list CONFIG.PRIM_IN_FREQ {200.000} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ $PIX_MHZ \
  CONFIG.USE_RESET {false} CONFIG.USE_LOCKED {true}] $cw
connect_bd_net $C200 [pin $cw/clk_in1]
set PIX [pin $cw/clk_out1]
set vtc [ip xilinx.com:ip:v_tc v_tc_gen]
set_property -dict [list CONFIG.HAS_AXI4_LITE {false} CONFIG.enable_detection {false} \
  CONFIG.VIDEO_MODE $VMODE CONFIG.HAS_INTC_IF {false}] $vtc
if {$RES == 1080 && $FPS == 50} {
  # CEA 1080p50: H 1920 + FP 528 + sync 44 + BP 148 = 2640; V giong 1080p60 (1080+4+5+36 = 1125); pixel 148.5 MHz
  set_property -dict [list CONFIG.VIDEO_MODE {Custom} \
    CONFIG.GEN_HACTIVE_SIZE {1920} CONFIG.GEN_HFRAME_SIZE {2640} \
    CONFIG.GEN_HSYNC_START {2448} CONFIG.GEN_HSYNC_END {2492} \
    CONFIG.GEN_VACTIVE_SIZE {1080} CONFIG.GEN_F0_VFRAME_SIZE {1125} \
    CONFIG.GEN_F0_VSYNC_VSTART {1083} CONFIG.GEN_F0_VSYNC_VEND {1088} \
    CONFIG.GEN_F0_VSYNC_HSTART {2448} CONFIG.GEN_F0_VSYNC_HEND {2448} \
    CONFIG.GEN_F0_VBLANK_HSTART {2448} CONFIG.GEN_F0_VBLANK_HEND {2448}] $vtc
}
set vout [ip xilinx.com:ip:v_axi4s_vid_out v_axi4s_vid_out_0]
set_property -dict [list CONFIG.C_HAS_ASYNC_CLK {1} CONFIG.C_VTG_MASTER_SLAVE {0} CONFIG.C_ADDR_WIDTH {11} \
  CONFIG.C_S_AXIS_VIDEO_FORMAT {2} CONFIG.C_S_AXIS_VIDEO_DATA_WIDTH {8}] $vout
set dvo [ip digilentinc.com:ip:rgb2dvi rgb2dvi_0]
set_property -dict [list CONFIG.kGenerateSerialClk {true} CONFIG.kClkPrimitive {PLL} CONFIG.kClkRange $CLKR \
  CONFIG.kRstActiveHigh {false}] $dvo
connect_bd_intf_net [ipin $vdma/M_AXIS_MM2S] [ipin $vout/video_in]
connect_bd_intf_net [ipin $vtc/vtiming_out] [ipin $vout/vtiming_in]
connect_bd_net [pin $vout/vtg_ce] [pin $vtc/gen_clken]
connect_bd_intf_net [ipin $vout/vid_io_out] [ipin $dvo/RGB]
make_bd_intf_pins_external [ipin $dvo/TMDS]
set_property name hdmi_out [get_bd_intf_ports -of_objects [get_bd_intf_nets -of_objects [ipin $dvo/TMDS]]]
connect_bd_net $PIX [pin $vtc/clk] [pin $vout/vid_io_out_clk] [pin $dvo/PixelClk]
connect_bd_net $CVID [pin $vout/aclk]
connect_bd_net [pin $rstv/peripheral_aresetn] [pin $vout/aresetn]
connect_bd_net [pin $cw/locked] [pin $vtc/resetn] [pin $dvo/aRst_n]
set nlk2 [ip_not not_locked_out]
connect_bd_net [pin $cw/locked] [pin $nlk2/Op1]
connect_bd_net [pin $nlk2/Res] [pin $vout/vid_io_out_reset]
connect_bd_net [pin $one/dout] [pin $vout/vid_io_out_ce] [pin $vout/aclken] [pin $vtc/clken]

# ---------------------------------------------------------------- GPIO trang thai
set gpio [ip xilinx.com:ip:axi_gpio axi_gpio_stat]
set_property -dict [list CONFIG.C_GPIO_WIDTH {8} CONFIG.C_ALL_INPUTS {1} CONFIG.C_IS_DUAL {0}] $gpio
connect_bd_intf_net [ipin $xb/M03_AXI] [ipin $gpio/S_AXI]
connect_bd_net $CNV [pin $gpio/s_axi_aclk]
connect_bd_net [pin $rst/peripheral_aresetn] [pin $gpio/s_axi_aresetn]
set st [ip_concat stat_concat 8]
connect_bd_net [pin $dvi/aPixelClkLckd] [pin $st/In0]
connect_bd_net [pin $dvi/pLocked]       [pin $st/In1]
connect_bd_net [pin $vin/overflow]      [pin $st/In2]
connect_bd_net [pin $vin/underflow]     [pin $st/In3]
connect_bd_net [pin $vout/locked]       [pin $st/In4]
connect_bd_net [pin $vout/overflow]     [pin $st/In5]
connect_bd_net [pin $vout/underflow]    [pin $st/In6]
connect_bd_net [pin $cw/locked]         [pin $st/In7]
connect_bd_net [pin $st/dout] [pin $gpio/gpio_io_i]

# ---------------------------------------------------------------- GPIO nut BTN3..0
# Muc tich cuc CAO (nhan = 1). Chong doi phim trong phan mem (ngat moi lan doi muc -> doc lai sau ~20 ms).
set gbtn [ip xilinx.com:ip:axi_gpio axi_gpio_btn]
set_property -dict [list CONFIG.C_GPIO_WIDTH {4} CONFIG.C_ALL_INPUTS {1} CONFIG.C_IS_DUAL {0} \
  CONFIG.C_INTERRUPT_PRESENT {1}] $gbtn
connect_bd_intf_net [ipin $xb/M04_AXI] [ipin $gbtn/S_AXI]
connect_bd_net $CNV [pin $gbtn/s_axi_aclk]
connect_bd_net [pin $rst/peripheral_aresetn] [pin $gbtn/s_axi_aresetn]
set pbtn [create_bd_port -dir I -from 3 -to 0 btn]
connect_bd_net $pbtn [pin $gbtn/gpio_io_i]

# ---------------------------------------------------------------- ngat
set cc [ip_concat irq_concat 5]
connect_bd_net [pin $nv/dla_intr] [pin $cc/In0]
connect_bd_net [pin $vdma/mm2s_introut] [pin $cc/In1]
connect_bd_net [pin $vdma/s2mm_introut] [pin $cc/In2]
connect_bd_net [pin $vtd/irq] [pin $cc/In3]
connect_bd_net [pin $gbtn/ip2intc_irpt] [pin $cc/In4]
connect_bd_net [pin $cc/dout] [pin $ps7/IRQ_F2P]

# ---------------------------------------------------------------- dia chi
set CPU [get_bd_addr_spaces $ps7/Data]
assign_bd_address -target_address_space $CPU -offset 0x40000000 -range 256K \
  [lindex [get_bd_addr_segs -of_objects [ipin $nv/APB]] 0]
assign_bd_address -target_address_space $CPU -offset 0x43000000 -range 64K [get_bd_addr_segs $vdma/S_AXI_LITE/Reg]
assign_bd_address -target_address_space $CPU -offset 0x43C10000 -range 64K [get_bd_addr_segs $vtd/ctrl/Reg]
assign_bd_address -target_address_space $CPU -offset 0x41200000 -range 64K [get_bd_addr_segs $gpio/S_AXI/Reg]
assign_bd_address -target_address_space $CPU -offset 0x41210000 -range 64K [get_bd_addr_segs $gbtn/S_AXI/Reg]
assign_bd_address -target_address_space [get_bd_addr_spaces $nv/M_AXI] -offset 0 -range 512M \
  [get_bd_addr_segs $ps7/S_AXI_HP0/HP0_DDR_LOWOCM]
assign_bd_address -target_address_space [get_bd_addr_spaces $vdma/Data_MM2S] -offset 0 -range 512M \
  [get_bd_addr_segs $ps7/S_AXI_HP1/HP1_DDR_LOWOCM]
assign_bd_address -target_address_space [get_bd_addr_spaces $vdma/Data_S2MM] -offset 0 -range 512M \
  [get_bd_addr_segs $ps7/S_AXI_HP2/HP2_DDR_LOWOCM]
catch { assign_bd_address }

validate_bd_design
regenerate_bd_layout
save_bd_design
set bd_file [get_files $BD.bd]
generate_target all $bd_file
add_files -norecurse [make_wrapper -files $bd_file -top]
set_property top ${BD}_wrapper [get_filesets sources_1]
update_compile_order -fileset sources_1

puts "=================== THONG SO ==================="
puts "VTC gen: [get_property CONFIG.VIDEO_MODE $vtc] HFRAME [get_property CONFIG.GEN_HFRAME_SIZE $vtc] HSYNC [get_property CONFIG.GEN_HSYNC_START $vtc]-[get_property CONFIG.GEN_HSYNC_END $vtc] VFRAME [get_property CONFIG.GEN_F0_VFRAME_SIZE $vtc]"
puts "RES $RES  NV_MHZ $NV_MHZ  FCLK0 [get_property CONFIG.PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ $ps7]  FCLK1 [get_property CONFIG.PCW_ACT_FPGA1_PERIPHERAL_FREQMHZ $ps7]  FCLK2 [get_property CONFIG.PCW_ACT_FPGA2_PERIPHERAL_FREQMHZ $ps7]"
foreach s [get_bd_addr_segs -quiet -of_objects $CPU] {
  puts [format "CPU %-40s offset %s range %s" [get_property NAME $s] [get_property OFFSET $s] [get_property RANGE $s]]
}

if {$RUN_IMPL} {
  set_property strategy $STRAT [get_runs impl_1]
  # = sua_timing_v3.tcl cua ban v3 cuoi (phys_opt AggressiveExplore sau route)
  set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.IS_ENABLED true [get_runs impl_1]
  set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.ARGS.DIRECTIVE AggressiveExplore [get_runs impl_1]
  launch_runs synth_1 -jobs 2
  wait_on_run synth_1
  if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { error "SYNTH FAIL" }
  launch_runs impl_1 -to_step write_bitstream -jobs 2
  wait_on_run impl_1
  if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "IMPL FAIL" }
  open_run impl_1
  file mkdir $OUT
  report_utilization -file $OUT/util_impl.txt
  report_utilization -hierarchical -hierarchical_depth 2 -file $OUT/util_impl_hier.txt
  report_timing_summary -max_paths 20 -file $OUT/timing_impl.txt
  report_clock_interaction -file $OUT/clock_interaction.txt
  report_pulse_width -file $OUT/pulse_width.txt
  write_hw_platform -fixed -include_bit -force $OUT/nvdla_hdmi_v3.xsa
  file copy -force [get_property DIRECTORY [get_runs impl_1]]/${BD}_wrapper.bit $OUT/
  file copy -force [lindex [get_files -all ${BD}.hwh] 0] $OUT/
  puts "XONG: WNS [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]] WHS [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -hold]]"
}
