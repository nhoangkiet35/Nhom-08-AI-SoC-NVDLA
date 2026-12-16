# Phát hành

Hồ sơ thiết kế mô tả bản demo HDMI v3 ngày 19/11/2026 cho PYNQ-Z2, với video 1080p60, NVDLA 71,43 MHz, hai mô hình VOC/COCO và OSD. Dự án có RTL, constraints, mã Vitis bare-metal và script build. [Cấu hình demo](../01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m2) · [Mã nguồn dự án](../02_Source_Code/README.md)

| Tệp | Trạng thái trong thư mục dự án |
| --- | --- |
| Bitstream và XSA | Chưa có `nvdla_hdmi_bd_wrapper.bit` và `nvdla_hdmi_v3.xsa` của bản demo. [Script Vivado](../02_Source_Code/tcl/tao_project_vivado.tcl) đặt đầu ra dự kiến trong `03_vivado/ket_qua/`. |
| Binary chạy trên board | Chưa có `BOOT.BIN`, `nvdla_hdmi.elf` và `fsbl.elf` của bản demo. [Script Vitis](../02_Source_Code/vitis_app/vitis/tao_vitis.py) đặt đầu ra mặc định trong `04_vitis/ws/ket_qua/`. [Hướng dẫn build và nạp](../02_Source_Code/vitis_app/HUONG_DAN_VITIS.md) |
| Dữ liệu mô hình nhúng | Có trong [thư mục nguồn Vitis](../02_Source_Code/vitis_app/src/). VOC dùng `nvdla_dram.bin` và `nvdla_prog.h`. COCO dùng `nvdla2_dram.bin` và `nvdla2_regprog.bin`. |
| Ghi chú build và checksum | [README ứng dụng](../02_Source_Code/vitis_app/README.md) ghi vòng 4b ngày 19/11/2026 và tiền tố SHA-256 `62205672…` cho `BOOT.BIN`. Cần binary của bản demo và SHA-256 đầy đủ để đối chiếu. |
| Báo cáo và log gốc | Chưa có `timing_impl.txt`, `pulse_width.txt`, `util_impl_hier.txt` của bản demo, log xsim hoặc log UART gốc. Dải FPS khi bật NVDLA và 23 vi phạm HDMI Min Period vẫn cần đối chiếu. [Rà soát bằng chứng](../04_Test_Results/README.md) |

[Mã nguồn và script build](../02_Source_Code/README.md) · [Kết quả của cấu hình đã thử](../04_Test_Results/README.md)
