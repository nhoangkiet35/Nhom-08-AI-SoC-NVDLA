# Thông tin dự án

| Mục | Thông tin |
| --- | --- |
| Tên dự án | Xây dựng kiến trúc AI SoC sử dụng IP NVDLA Accelerator |
| Nhóm, lớp | Nhóm 8, lớp C1.2503.E1 |
| Học kỳ | Đồ án cuối kỳ 4 |
| Giảng viên hướng dẫn | Huỳnh Nhựt Hải |
| Thành viên | Nguyễn Hữu Phương, Nguyễn Hữu Hoàng Kiệt, Thiều Thành Trung |
| Nền tảng | PYNQ-Z2 (Zynq-7000 XC7Z020) |

## Mục tiêu

- Tích hợp NVDLA `nv_small` vào FPGA trên PYNQ-Z2 để chạy Tiny-YOLOv2 INT8 với hai mô hình VOC và COCO.
- Nhận và phát video HDMI 1920 × 1080 ở 60 Hz. Duy trì luồng video trong lúc NVDLA suy luận và cập nhật khung phát hiện, nhãn và điểm tin cậy khi có kết quả mới.
- Dùng Cortex-A9 chạy ứng dụng bare-metal để chuẩn bị ảnh đầu vào, điều khiển NVDLA, giải mã kết quả và vẽ thông tin lên video.
- Kiểm chứng thiết kế bằng mô phỏng RTL, hồi quy trace và demo trên board.

## Công cụ

| Công cụ | Mục đích |
| --- | --- |
| Vivado 2026.1 | Tích hợp IP, tổng hợp và triển khai FPGA, xuất bitstream và XSA |
| Vitis 2026.1 | Build ứng dụng bare-metal cho Cortex-A9 và đóng gói để chạy trên board |
| Vivado xsim | Mô phỏng RTL và chuỗi IP tích hợp |
| Cadence Xcelium 25.03 trên EDA Playground | Chạy testbench SystemVerilog/UVM 1.2, kiểm tra assertion và functional coverage |

## Yêu cầu nộp

- RTL bằng Verilog hoặc SystemVerilog.
- Một UVM testbench có agent, driver, monitor và scoreboard, kèm 5–10 test case, một báo cáo functional coverage và 2–5 SystemVerilog assertions (SVA).
- Ứng dụng Vitis hoặc Embedded Linux nếu có. Đồ án này dùng Vitis bare-metal.
- Demo trên board và báo cáo khoảng 25–30 trang.
- Hồ sơ nộp gồm video giới thiệu và quá trình thực hiện, mã nguồn, hướng dẫn, tài liệu thiết kế, slide bảo vệ và danh sách thành viên.

| Mốc theo quy định | Thời gian |
| --- | --- |
| Nộp tài liệu thiết kế | 08:00–17:30 ngày 12/11/2026 |
| Nộp đồ án hoàn thành | Trước 17:30 ngày 19/12/2026 |
| Bảo vệ | 18:00 ngày 22/12/2026 |

## Tài liệu liên quan

- [Tổng quan dự án và kết quả đo](../README.md)
- [Báo cáo thiết kế Nhóm 8](../01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html)
- [Quy định dự án](Guidelines/QUY%20%C4%90%E1%BB%8ANH%20D%E1%BB%B0%20%C3%81N.md)
- [Phân công nhiệm vụ](Member_Assignment.md)
