# 02_source/vitis_app — app Vitis bare-metal (Cortex-A9) bản nộp

Mã nguồn chốt là đúng bản build ra `BOOT.BIN` SHA256 `62205672…` (vòng 4b, 2026-11-19); đã so từng file với workspace gốc.
Luồng chạy: HDMI IN → VDMA → tiền xử lý (A9) → NVDLA (phát lại trace) → giải mã YOLO → vẽ khung, nhãn, OSD → HDMI OUT, 1080p60.

| Thư mục | Nội dung |
|---|---|
| `src/` | App C. Các file chính: `main.c` (vòng lặp, phím/nút), `video.c` + `vdma.c` (ngắt VDMA, 5 bộ đệm, chống chớp, OSD), `nvdla_play.c` (phát lại trace), `nvdla_model.c` (nạp 2 mô hình), `yolo.c` (tiền xử lý, giải mã, NMS), `mode.c` (bảng mô hình/nhãn/ngưỡng), `config.h` (địa chỉ, bản đồ DDR). |
| `src/*.bin`, `src/nvdla_prog.h` | Dữ liệu mô hình nhúng ELF: VOC `nvdla_dram.bin` + `nvdla_prog.h`; COCO `nvdla2_dram.bin` + `nvdla2_regprog.bin`. Trùng md5 với dữ liệu mô hình bản nộp ở `../../05_mo_hinh/`: VOC `voc/baremetal/the_sd/nvdla/` + `nvdla_prog.h`; COCO `coco/baremetal/the_sd/nvdla/{regprog.bin, dram.bin}`. Dựng lại bằng `05_mo_hinh/cong_cu/tao_regprog.py voc\|coco`, rồi chép vào `src/` với đúng tên ở trên. |
| `vitis/tao_vitis.py` | Dựng workspace + build + BOOT.BIN bằng dòng lệnh. Mặc định ra `../../04_vitis/ws`, app liên kết tới `src/`. |
| `vitis/jtag_chay.tcl` | Nạp qua JTAG bằng xsdb, dùng khi phát triển. |
| `tools/` | `tao_chuong_trinh.py` (loadable/trace → regprog + ảnh DDR), `tao_font.py` (font 8x16), `kiem_pc.c` (kiểm tiền xử lý/giải mã trên PC). |
| `HUONG_DAN_VITIS.md` | Hướng dẫn chi tiết và nhật ký các vòng 1–4. |
