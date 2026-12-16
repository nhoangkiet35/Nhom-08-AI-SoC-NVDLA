# App bare-metal HDMI → NVDLA → HDMI (Vitis 2026.1, Cortex-A9 standalone)

> **Bản FINAL (2026-11-26):** `<FINAL>` = thư mục `FINAL_PROJECT_JETKING`. Bản nộp dựng lại bằng
> `vitis.bat -s <FINAL>\02_source\vitis_app\vitis\tao_vitis.py` (không tham số), BOOT.BIN nộp ở `<FINAL>\04_vitis\boot_sd\`.
> Các mục "Vòng 1–4" bên dưới là nhật ký; đường dẫn ra ngoài FINAL đã được thay bằng "(bản cũ ngoài FINAL, đã dọn)".


Theo yêu cầu mới (CLAUDE.md mục 0): không dùng Linux, NVDLA chạy bằng **phát lại trace firmware**.
Luồng: HDMI IN → VDMA S2MM → DDR → A9 (thu nhỏ 320×160, lượng tử hoá) → NVDLA → A9 (giải mã YOLO + NMS, vẽ khung) → VDMA MM2S → HDMI OUT.

## 1. Cách chạy NVDLA không có Linux
- `tools/tao_chuong_trinh.py` chạy firmware KMD thật trên x86 (`fw_sim`) với loadable 320×160, rồi ghi lại:
  **chương trình thanh ghi** (1921 lệnh ghi, 13 poll, 32 chờ ngắt) + **ảnh DDR** (weights, descriptor; 29 MB, đặt tại `0x1000_0000`).
- `src/nvdla_play.c` phát lại bằng `Xil_Out32/Xil_In32`, poll `GLB_S_INTR_STATUS` (không cần GIC), có mặt nạ bit ngắt và tự đảo nhóm ping-pong.
- Mỗi khung chỉ ghi input mới vào địa chỉ input. Vùng `0x1000_0000–0x11FF_FFFF` là **noncache**.

### Mô hình nằm trên thẻ SD (mặc định)
App đọc thư mục `nvdla/` ở gốc thẻ SD (FAT32) bằng **xilffs**:

| File | Nội dung |
|---|---|
| `nvdla/regprog.bin` | Chương trình thanh ghi + địa chỉ input/output + tham số YOLO (anchor, scale, lưới, lớp cần vẽ). Có CRC |
| `nvdla/dram.bin` | Ảnh DDR 29 MB, nạp vào `0x1000_0000`. CRC ghi trong `regprog.bin` |
| `nvdla/test_input.bin` | Input mẫu (ảnh person) để tự kiểm |
| `nvdla/golden_crc.txt` | CRC output đúng của input mẫu (`866c8557`) |

**Đổi mô hình = chép bộ 4 file mới vào thẻ, không build lại app.** Sinh bộ file:
```bash
python -I -X utf8 <FINAL>/02_source/vitis_app/tools/tao_chuong_trinh.py --chi-the-sd
```
Kết quả ở `<FINAL>/02_source/vitis_app/mo_hinh_ra/the_sd/nvdla/` (bản nộp có sẵn ở `<FINAL>/05_mo_hinh/voc/baremetal/the_sd/nvdla/`) (bỏ `--chi-the-sd` thì chạy lại cả fw_sim).
File hỏng hoặc thiếu thì app in `LOI ...` rõ ràng qua UART rồi dừng.

Hai chế độ dự phòng (chọn bằng `--nguon` khi build):
- `--nguon 1` (nhúng): ảnh DDR nằm luôn trong ELF (ELF ~30 MB), không cần thẻ.
- `--nguon 2` (JTAG): xsdb nạp `dram.bin` → `0x1000_0000` và `regprog.bin` → `0x11F0_0000`.

## 2. Build bằng dòng lệnh (không cần mở GUI)
```bash
D:/AMD/2026.1/Vitis/bin/vitis.bat -s '<FINAL>\02_source\vitis_app\vitis\tao_vitis.py' --xsa '(bản cũ ngoài FINAL, đã dọn)'
```
- Script **xoá rồi tạo lại** workspace `<FINAL>\04_vitis\ws`. Các bước: platform standalone `ps7_cortexa9_0` có FSBL và xilffs (tên dài bật) → app `nvdla_hdmi` từ `src/` → sửa `lscript.ld` (ELF chỉ nằm trong `0x0010_0000–0x07FF_FFFF`, stack 64 KB, heap 1 MB) → build → `BOOT.BIN`.
- Kết quả ở `<FINAL>\04_vitis\ws\ket_qua\`: `BOOT.BIN`, `nvdla_hdmi.elf`, `fsbl.elf`, `*.bit`, `ps7_init.tcl`, `boot.bif`.
- Đường dẫn XSA phải dùng dấu `\`. Nếu dùng `/`, Vitis 2026.1 báo `Error in generating Processor List`.
- Lỗi "không xoá được `.lock`": một `vitis-server` (java.exe) cũ còn chạy. Tắt nó hoặc đổi `--ws`.
- Đã thử với XSA cũ (chỉ NVDLA, 2026-11-18): build sạch, app 0 cảnh báo (-Wall -Wextra, -O2), file ELF 0,6 MB (trong RAM 8,7 MB vì .bss 7 MB là bộ đệm resize), BOOT.BIN 4,3 MB.
  Chế độ `--nguon 1` cũng build được: ELF 29,6 MB, `.nvdla_img` nằm đúng `0x1000_0000`.
- **Đã chạy trên board thật (2026-11-18)** với XSA cũ, qua JTAG, build `--nguon 1 --define NVDLA_CHI_TU_KIEM` (chỉ chạy tự kiểm, không dùng VDMA):
  HW_VERSION `0x00303031`, tự kiểm PASS 3/3, CRC `866c8557`, **NVDLA mất 425 ms/lần** (724 ms khi tính kèm CRC từng lớp). Nạp ELF 30 MB qua JTAG mất khoảng 1 phút.

Bản đồ DDR (512 MB; chốt 2026-11-17):

| Vùng | Dùng cho |
|---|---|
| `0x0010_0000`–`0x07FF_FFFF` | ELF |
| `0x0800_0000`/`0840`/`0880_0000` | VDMA S2MM, 3 bộ đệm vào (4 MB/bộ) |
| `0x08C0_0000`/`0900`/`0940_0000` | VDMA MM2S, 3 bộ đệm ra |
| `0x1000_0000`–`0x11FF_FFFF` | NVDLA, noncache (`0x11F0_0000` = regprog ở chế độ JTAG) |

## 3. Cắm board và chạy
**Dây nối:**
1. Jumper nguồn đặt **REG**, cắm adapter 12 V. Nếu chỉ cấp nguồn bằng USB thì có thể sụt áp khi NVDLA chạy.
2. Cắm USB **PROG/UART** vào PC. Mở terminal 115200 8N1 trên cổng COM của board.
3. HDMI **IN** (cổng gần nút nguồn) nối với laptop, đặt laptop xuất **1280×720 60 Hz**, chế độ duplicate.
4. HDMI **OUT** nối ra màn hình.

**Cách A – thẻ SD (không cần PC sau khi chép):**
1. Thẻ FAT32: chép `BOOT.BIN` vào gốc thẻ, chép cả thư mục `nvdla\` (từ `the_sd\`) vào gốc thẻ.
2. Jumper boot đặt **SD**, bật nguồn.

**Cách B – JTAG (khi đang thử):** jumper boot đặt **JTAG**, thẻ SD có `nvdla/` vẫn cắm:
```bash
D:/AMD/2026.1/Vitis/bin/xsdb.bat <FINAL>/02_source/vitis_app/vitis/jtag_chay.tcl <FINAL>/04_vitis/ws/ket_qua 0
```
Tham số cuối là `0` = thẻ SD, `2` = nạp dram/regprog qua JTAG (khoảng 30 s, không cần thẻ; app phải build bằng `--nguon 2`).

**UART phải in ra:**
```
Mo hinh (the SD, thu muc nvdla/): 1981 lenh, dram 0x10000000 28983296 byte, ... golden 866c8557
NVDLA HW_VERSION = 0x00303031 (mong doi 0x00303031)
Tu kiem NVDLA (input mau): PASS, ~435 ms, CRC output 866c8557 (golden 866c8557)   <- 2 lan
VDMA 1280x720, ...
khung 0: chep .. ms, tien xu ly .. ms, NVDLA ~435 ms, ...      <- moi khung 1 dong, kem toa do person
```
Màn hình hiện hình từ laptop có khung đỏ quanh người. Tốc độ khoảng 2 khung/s.

**Phím UART:** `s` = lưu khung đang hiện vào `nvdla/ketqua/kNNNN.bmp`, đồng thời ghi tọa độ vào `nvdla/ketqua/log.txt` (khoảng 1–2 s). `t` = tự kiểm lại.
**BTN0:** chỉ dùng được khi XSA có AXI GPIO nối nút (hiện chưa có). Nút trên PYNQ-Z2 nằm ở chân PL, không phải MIO.

## 4. File
| File | Việc |
|---|---|
| `src/config.h` | Địa chỉ NVDLA/VDMA, 720p, thứ tự byte màu, bản đồ DDR |
| `src/nvdla_model.c/.h` | Nạp mô hình (thẻ SD / nhúng / DDR), định dạng `regprog.bin`, kiểm CRC |
| `src/sd_io.c/.h` | xilffs: đọc file, lưu BMP, ghi log |
| `src/nvdla_play.c/.h` | Bộ phát lại + kiểm CRC 15 lớp |
| `src/yolo.c/.h` | Resize kiểu PIL + lượng tử hoá; giải mã + NMS; vẽ. Tham số lấy từ `regprog.bin` |
| `src/vdma.c/.h` | VDMA bằng thanh ghi (giống lab 7.1) |
| `src/main.c` | Nạp mô hình → tự kiểm 2 lần → vòng lặp HDMI, phím `s`/`t` |
| `src/nvdla_prog.h`, `src/nvdla_dram.bin`, `src/nvdla_img.S` | Chỉ dùng cho `--nguon 1` |
| `vitis/tao_vitis.py`, `vitis/jtag_chay.tcl` | Build dòng lệnh + BOOT.BIN; nạp qua JTAG |
| `tools/tao_chuong_trinh.py`, `tools/kiem_pc.c` | Sinh bộ file thẻ SD; kiểm `yolo.c` trên PC (vẫn khớp bit, person 0.6018) |

## 5. Gỡ lỗi
| Hiện tượng | Xử lý |
|---|---|
| `LOI the SD: f_mount` / `khong mo duoc nvdla/...` | Thẻ phải FAT32, thư mục `nvdla` nằm ở gốc thẻ |
| `LOI dram.bin: CRC` | `dram.bin` và `regprog.bin` không cùng một lần sinh → chép lại cả bộ |
| HW_VERSION = 0 / treo | Kiểm bitstream, địa chỉ NVDLA `0x4000_0000`, clock NVDLA |
| Tự kiểm `het gio cho ngat` | Kiểm reset/clock NVDLA, HP0 |
| Lần 1 PASS, lần 2 FAIL | Lỗi đảo nhóm ping-pong → kiểm `nvdla_play.c` (phần đảo nhóm) |
| Màu ảnh ra sai | Đổi `PIX_R/G/B` trong `config.h` (đang để byte0=G, byte1=B, byte2=R theo dvi2rgb) |
| Không lên hình / VDMA SR có bit lỗi | Kiểm VTC/clock video, HSIZE/VSIZE, laptop có xuất đúng 720p không |

## Vòng 3 (2026-11-19): nhãn lớp, mode, OSD, BOOT.BIN 1080p
- **Build 1080p:** thêm `--define FRAME_W:1920u --define FRAME_H:1080u` vào lệnh `tao_vitis.py` (XSA v2 `(bản cũ ngoài FINAL, đã dọn)`).
- **Màn hình:** mỗi đối tượng có khung + nhãn `lớp điểm` (màu theo lớp, person = đỏ). Góc trên-trái có 3 dòng: tên mô hình | mode | `video fps | NVDLA ms | chu ky ms (lần/s) | số đối tượng`.
- **Mode** (bảng `src/mode.c`, đổi vòng tròn): M1 PERSON → M2 VOC OBJECTS (19 lớp trừ person) → M3 VIDEO ONLY (NVDLA nghỉ).
  Đổi bằng **BTN1** hoặc phím UART `m`. Thêm mode: thêm 1 dòng `{tên, mô hình, lọc lớp}`.
- **Reset hệ thống:** **BTN0** hoặc phím `r` → board khởi động lại theo jumper (SD: FSBL nạp lại bitstream + app).
  BTN0/BTN1 chỉ chạy khi XSA có AXI GPIO nút: đặt `BTN_GPIO_BASE` (và `BTN_ACTIVE_LOW 1` nếu nút tích cực mức thấp) trong `src/config.h`.
- **Chạy độc lập từ thẻ SD** (jumper boot = SD), chọn 1 trong 2:
  - `(bản cũ ngoài FINAL, đã dọn)` (33 MB, mô hình nhúng): chỉ chép file này vào gốc thẻ.
  - `(bản cũ ngoài FINAL, đã dọn)` (4,3 MB): chép vào gốc thẻ **và** chép thư mục `(bản cũ ngoài FINAL, đã dọn)` vào gốc thẻ (đổi mô hình = thay file trong `nvdla/`).
- **Kiểm tra trên màn hình:** mở ảnh có người toàn màn hình laptop → M1 thấy khung đỏ + `person 0.xx`; bấm BTN1 → dòng 2 đổi tên mode, M2 hiện đồ vật khác (xe, chó, ghế, TV...), M3 không còn khung, dòng 3 hiện `NVDLA nghi`.
- JTAG khi board vừa mất nguồn/boot lại: tham số 4 = 1 (DDR cần ps7_init); nếu đang chạy ổn thì dùng 0.

## Vòng 4 (2026-11-19): hết chớp, 2 mô hình, phím m/l/r
- **Nguyên nhân chớp (đo trên board):** VDMA chốt bộ đệm cho khung k+1 ngay lúc khung k vừa xong, trước khi CPU kịp đổi.
  Bản cũ đổi chậm một khung → khung mới bị ghi đè lên bộ đệm đang vẽ/phát (OSD còn, khung đối tượng mất).
  Sửa ở `src/video.c`: ngắt FrmCnt của VDMA, chọn bộ đệm trước **2 khung**; không bộ đệm nào vừa bị S2MM ghi vừa được CPU vẽ/MM2S phát.
  Đã kiểm: 4/4 khung dump đủ khung + nhãn + OSD.
- **fps:** XSA v2 có 3 bộ đệm → tối đa 30 fps (bỏ khung chứ không chớp). XSA vòng 3 (VDMA 5 bộ đệm) → ~60 fps, app tự đọc `XPAR_AXI_VDMA_0_NUM_FSTORES`.
- **Hai mô hình nằm sẵn trong DDR, đổi tức thì:**
  - MODEL1 Tiny-YOLOv2 VOC ở 0x1000_0000.
  - MODEL2 Tiny-YOLOv2 COCO (80 lớp) ở 0x0C00_0000.
  - Bản nhúng: `tao_vitis.py --nguon 1` tự nhúng MODEL2 khi có `src/nvdla2_dram.bin` + `src/nvdla2_regprog.bin`. Bản thẻ SD: thư mục `nvdla2/`.
- **Phím** (BTN khi XSA có GPIO nút):
  - `m`/BTN1: MODEL1 → MODEL2 → TẮT.
  - `l`/BTN2: person → car → dog → cả 3.
  - `r`/BTN0: reset hệ thống, board boot lại từ thẻ.
  - `s`: lưu khung; `t`: tự kiểm.
- Không có kết quả mới thì giữ khung cũ 0,5 s. NVDLA lỗi/hết giờ → tự reset hệ thống (bản chạy thật).
- **JTAG khi jumper đang ở SD:** `jtag_chay.tcl` dừng CPU ngay sau `rst -system`, vì nếu không FSBL trên thẻ sẽ chạy chen vào.
  Đổi app khi NVDLA đang chạy thì phải nạp lại bitstream (tham số 4 = 1), vì NVDLA không có reset mềm.
- **Kiểm không cần màn HDMI OUT:** dừng CPU0, đọc bộ đệm MM2S đang phát (PARK_PTR[4:0]) bằng `mrd`, đổi sang PNG.
- **BTN0 / `r` có 2 cách** (nhóm chốt 2026-11-19):
  - **Boot từ thẻ SD (BOOT.BIN):** reset toàn hệ thống bằng `PSS_RST_CTRL`, BootROM nạp lại FSBL + bitstream + app từ thẻ.
  - **App nạp qua JTAG (dev):**
    - `jtag_chay.tcl` ghi dấu `0x4A544147` ("JTAG") vào DDR `0x0BFF_FFF0`; app đọc rồi xoá dấu này khi khởi động.
    - Nếu thấy dấu (hoặc chân BOOT_MODE ≠ SD), BTN0 chỉ reset PL: dừng VDMA, `FPGA_RST_CTRL` (0xF800_0240) bit0 = 1 rồi = 0, rồi khởi tạo lại NVDLA + VDMA/ngắt + mô hình đang chọn.
    - Lý do: `PSS_RST_CTRL` khi chạy JTAG làm BootROM vào chế độ JTAG/SD và mất app. Nếu thẻ không ở board, BootROM còn khoá JTAG; khi đó dùng `xsdb`: `targets -set -filter {name =~ "DAP*"}; rst -system` để gỡ.
- **XSA vòng 3:** `<FINAL>/04_vitis/xsa/nvdla_hdmi_v3.xsa` (1080p60, VDMA 5 bộ đệm, `axi_gpio_btn` 0x4121_0000, nút tích cực mức cao).
  BOOT.BIN cuối: `<FINAL>\04_vitis\boot_sd\BOOT.BIN`.
