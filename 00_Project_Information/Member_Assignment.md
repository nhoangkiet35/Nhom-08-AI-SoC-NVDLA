# Phân công nhiệm vụ Nhóm 8

## Nguyễn Hữu Phương — Kiến trúc hệ thống, RTL và FPGA

- Thiết kế kiến trúc PS–PL, sơ đồ khối và luồng HDMI. Tích hợp các IP và dựng block design trong Vivado.
- Thu nhỏ NVDLA `nv_small` thành `rtl_all_2`, triển khai ở 71,43 MHz, kiểm tra timing và xuất bitstream, XSA.
- Chuẩn bị dữ liệu và chương trình thanh ghi cho Tiny-YOLOv2 VOC và COCO. Tích hợp mô hình với ứng dụng bare-metal và chạy trên board.
- Chuẩn bị môi trường chạy trace NVIDIA và phối hợp với Thiều Thành Trung kiểm tra các thay đổi RTL.

## Nguyễn Hữu Hoàng Kiệt — Ứng dụng Vitis bare-metal và demo

- Hoàn thiện OSD, chế độ chuyển mô hình, bộ lọc nhãn và điều khiển bằng UART hoặc nút nhấn.
- Đóng gói `BOOT.BIN` và viết hướng dẫn khởi động từ thẻ SD.
- Đo FPS video và thời gian nhận diện trên PYNQ-Z2, ghi lại số liệu để đưa vào báo cáo.

## Thiều Thành Trung — Kiểm chứng RTL và UVM

- Phụ trách kế hoạch và testbench UVM cho `apb2csb`, `CMAC_CORE_mac` và `GLB` theo phân công trong báo cáo thiết kế.
- Chạy và gỡ lỗi trên Xcelium, tổng hợp PASS/FAIL, kiểm tra SVA và functional coverage. Bổ sung ca kiểm thử khi còn thiếu coverage.
- Chạy hồi quy trace NVIDIA sau các thay đổi RTL. Báo cáo kiểm chứng riêng của `apb2csb` ghi nhận T01–T06 PASS và hai covergroup đạt 100% trong phạm vi kiểm thử đã nêu.

## Tài liệu liên quan

- [Thông tin và yêu cầu dự án](README.md)
- [Bảng 9.1 — Phân công nhiệm vụ](../01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m9)
- [Hướng dẫn ứng dụng Vitis](../02_Source_Code/vitis_app/HUONG_DAN_VITIS.md)
- [Báo cáo kiểm chứng APB2CSB](../04_Test_Results/APB_CSB/Verification_Report_NV_NVDLA_apb2csb_vi.docx)
