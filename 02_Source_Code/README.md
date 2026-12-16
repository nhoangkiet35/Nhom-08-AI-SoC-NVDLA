# Mã nguồn

| Thành phần | Nội dung |
| --- | --- |
| [RTL](rtl/) | NVDLA `rtl_all_2`, wrapper và IP video |
| [Firmware](vitis_app/README.md) | Ứng dụng C bare-metal cho Cortex-A9, mã điều khiển NVDLA, xử lý YOLO, VDMA, OSD và dữ liệu hai mô hình |
| [Constraints](constraints/) | Ràng buộc clock 1080p và chân HDMI, nút nhấn của PYNQ-Z2 |
| [Tcl](tcl/) | Script dựng dự án Vivado, tiếp tục implementation và cấu hình tham khảo HDMI v3 |
| [Hồ sơ APB–CSB](tb/apb2csb/code/Materials/README.md) | Đặc tả, kế hoạch và báo cáo kiểm chứng cấp module |

Luồng build phần cứng bắt đầu từ [script tạo dự án Vivado](tcl/tao_project_vivado.tcl). Ứng dụng dùng XSA của thiết kế phần cứng và được build theo [hướng dẫn Vitis](vitis_app/HUONG_DAN_VITIS.md). Xem [testbench cấp module](../03_Testbench/README.md) và [hồ sơ phát hành](../05_Release/README.md) để biết tệp kiểm thử và tệp đầu ra tương ứng.
