# Kết quả kiểm thử

| Hạng mục | Kết quả ghi trong hồ sơ | Nguồn |
| --- | --- | --- |
| UVM APB–CSB | T01–T06 PASS, `cg_xfer` và `cg_reset` đạt 100% trong phạm vi kế hoạch, 0 lỗi SVA. | [Báo cáo APB–CSB](APB_CSB/Verification_Report_NV_NVDLA_apb2csb_vi.docx) |
| Mô phỏng Tiny-YOLOv2 | VOC và COCO đều khớp từng bit với đầu ra tham chiếu ở 15/15 lớp. | [Kết quả mô phỏng và thử nghiệm](../01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m8) |
| Synthesis và implementation | Bản NVDLA `rtl_all_2` tổng hợp riêng dùng 39.522 LUT. Toàn bộ PL sau implementation dùng 45.866 LUT (86,2%). | [Báo cáo tài nguyên](../01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m4) |
| Timing sau implementation | Setup WNS +0,161 ns, hold WHS +0,050 ns. Miền HDMI SERDES 742,5 MHz có 23 vi phạm Min Period. | [Báo cáo clock và timing](../01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m5) |
| Thực nghiệm PYNQ-Z2 | Video đạt 60 fps khi tắt NVDLA, trung bình 53,8 fps khi bật nhận diện. Thời gian suy luận VOC 308–337 ms và COCO 240–270 ms. | [Bảng số liệu thực nghiệm](../01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m2) |

Waveform, log mô phỏng, báo cáo Vivado gốc và log UART của các phép đo trên board chưa được lưu trong thư mục này. Bảng trên dẫn đến các báo cáo hiện có.
