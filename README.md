# Xây dựng kiến trúc AI SoC sử dụng IP NVDLA Accelerator

**Đồ án cuối kỳ 4 · Nhóm 8**  
**Giảng viên hướng dẫn** Huỳnh Nhựt Hải  
**Nền tảng** PYNQ-Z2 (Zynq-7000, xc7z020), Vivado và Vitis bare-metal

Bản chạy trên board ngày **19/11/2026** nhận video **HDMI IN → HDMI OUT 1920 × 1080 @ 60 Hz** và hiển thị hộp phát hiện, nhãn, điểm tin cậy và thông tin trạng thái (OSD). Cortex-A9 chạy ứng dụng Vitis bare-metal để xử lý ảnh và điều khiển NVDLA. Lõi `nv_small` thu nhỏ (`rtl_all_2`) trong PL chạy suy luận Tiny-YOLOv2 INT8 ở **71,43 MHz**. [Báo cáo thiết kế, mục 1–2](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m1)

## Mô hình và điều khiển demo

| Chế độ | Mô hình | Hoạt động |
| --- | --- | --- |
| MODEL1 | Tiny-YOLOv2 VOC, 20 lớp đối tượng | Mặc định khi khởi động |
| MODEL2 | Tiny-YOLOv2 COCO, 80 lớp đối tượng | Chuyển sang mô hình COCO trong lúc demo |
| TẮT | Dừng suy luận NVDLA | Tiếp tục phát video HDMI |

Cả hai mô hình dùng đầu vào **320 × 160 INT8** và được nạp sẵn trong DDR. Phím UART `m` đổi chế độ, `l` chọn bộ lọc nhãn (`person`, `car`, `dog` hoặc cả ba) và `r` đặt lại hệ thống. Với AXI GPIO nút của XSA v3, mã ứng dụng ánh xạ BTN1 sang `m`, BTN2 sang `l` và BTN0 sang `r`. Bảng 8.2 ghi nhận phép thử `m`/`l`/`r` và BTN0 khi chạy từ thẻ SD. OSD hiển thị mô hình, bộ lọc nhãn, FPS video, thời gian suy luận và số đối tượng. [Điều khiển và OSD, Bảng 2.1](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m2) · [Mã ứng dụng](02_Source_Code/vitis_app/src/main.c) · [Kiểm tra trên board, Bảng 8.2](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m8)

## Kiến trúc và luồng xử lý

```mermaid
flowchart LR
    IN["HDMI IN · dvi2rgb"] --> CAP["Video In to AXIS · VDMA S2MM"]
    CAP -->|HP2| DDR["DDR3 512 MB · 5 bộ đệm video và dữ liệu mô hình"]
    DDR -->|HP1| OUT["VDMA MM2S · AXIS to Video Out + VTC · rgb2dvi"]
    OUT --> HDMI["HDMI OUT · 1080p60"]
    CPU["Cortex-A9 · Vitis bare-metal"] <-->|"Khung, tensor và kết quả"| DDR
    CPU -->|GP0| CTRL["AXI Protocol Converter #1 · Crossbar · APB Bridge"]
    CTRL -->|APB3 / CSB| DLA["NVDLA nv_small · INT8"]
    DLA <-->|"Protocol Converter #2 · HP0"| DDR
    DLA -->|"dla_intr · IRQ_F2P[0] · GIC 61"| CPU
```

VDMA ghi và đọc video qua HP2 và HP1. Ứng dụng dựa vào ngắt VDMA để chọn khung trong vòng **5 bộ đệm**, tránh đọc hoặc vẽ lên khung mà VDMA đang sử dụng. Cortex-A9 thu nhỏ khung và lượng tử hóa đầu vào. NVDLA dùng DMA nội bộ để đọc tensor và trọng số, rồi ghi kết quả về DDR qua HP0. CPU giải mã YOLO, lọc nhãn, áp dụng NMS và vẽ kết quả mới nhất lên các khung video trong khi luồng HDMI tiếp tục chạy. [Báo cáo, mục 2.2–2.4](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m2) · [Sơ đồ khối, mục 3](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m3) · [Đấu nối, mục 5](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m5)

Trên PC, `fw_sim` tạo `regprog.bin` (chương trình thanh ghi) và `dram.bin` (ảnh DDR chứa trọng số và descriptor) cho từng mô hình. Trên board, ứng dụng cập nhật tensor đầu vào rồi phát lại chương trình thanh ghi qua GP0, tại vùng CSB bắt đầu ở `0x4000_0000`. Ứng dụng đồng bộ với NVDLA qua ngắt hoàn tất. [Báo cáo, mục 2.3](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m2) · [Bản đồ địa chỉ và ngắt, Bảng 5.2](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m5)

## Kết quả đo trên PYNQ-Z2

Ở cấu hình HDMI XSA v3 ngày 19/11/2026, nhóm ghi nhận các số đo sau qua JTAG và thẻ SD. FPS video do ứng dụng tính theo số khung cập nhật trong khoảng đo, còn chu kỳ nhận diện đo khoảng thời gian giữa các lượt nhận diện. [Báo cáo, Bảng 2.2](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m2) · [Mã tính FPS](02_Source_Code/vitis_app/src/main.c)

| Đại lượng | Kết quả |
| --- | --- |
| Video khi tắt NVDLA | **60,0 fps** |
| Video khi chạy NVDLA | **53,8 fps trung bình** theo Bảng 2.2. Dải FPS còn chờ đối chiếu log. |
| NVDLA mỗi lượt suy luận VOC | **308–337 ms** |
| NVDLA mỗi lượt suy luận COCO | **240–270 ms** |
| Chu kỳ nhận diện VOC | 311–337 ms (khoảng 3 lượt/giây) |
| Chu kỳ nhận diện COCO | Khoảng 250 ms (khoảng 4 lượt/giây) |

Phần “Kết quả chính” của bản HTML ghi **49–55 fps** khi bật NVDLA. Bảng 2.2 và bản DOCX chia sẻ ngày 03/12 ghi **49–58 fps**. Cần log UART gốc và cách chọn khoảng đo để xác định dải FPS. [Báo cáo HTML](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html) · [Báo cáo DOCX](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.docx)

Sau triển khai, toàn PL sử dụng **45.866 LUT (86,2%)**, trong đó NVDLA dùng **39.918 LUT**. Kết quả **39.522 LUT (74,3%)** thuộc lần tổng hợp riêng lõi `rtl_all_2`. Báo cáo ghi setup WNS **+0,161 ns**, hold WHS **+0,050 ns** và **23 vi phạm Min Period** trên đường HDMI ở miền SERDES 742,5 MHz. Các vi phạm còn mở trong hồ sơ rà soát. [Báo cáo, Bảng 4.1 và 4.3](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m4) · [Clock và timing, mục 5.4](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m5) · [Rà soát bằng chứng](04_Test_Results/README.md)

## Kiểm chứng đã thực hiện

| Phép kiểm | Kết quả ghi trong báo cáo |
| --- | --- |
| UVM cầu APB–CSB (`NV_NVDLA_apb2csb`) | **T01–T06 PASS** trên Cadence Xcelium 25.03 (UVM 1.2), **0 lỗi SVA**. Hai covergroup `cg_xfer` và `cg_reset` đều đạt **100%** trong phạm vi kế hoạch ở các lượt `ALL` và `all_big`. Testbench phát hiện **11/11 lỗi được chèn**. [Báo cáo APB–CSB, mục 1–4](04_Test_Results/APB_CSB/Verification_Report_NV_NVDLA_apb2csb_vi.docx) · [Kết quả kiểm thử](04_Test_Results/README.md) |
| Trace NVIDIA trên `rtl_all` | **81/85 PASS**. Bốn ca lỗi thuộc đường SDP EW đã cắt khỏi bản FPGA. |
| Trace trên `rtl_all_2` | **13/13** trace DC và **6/6** trace PDP max PASS. |
| Chuỗi IP Vivado, dùng AXI VIP thay PS7 | **6/6 PASS**. |
| Mô phỏng mạng 320 × 160 | VOC và COCO đều khớp bit với tensor tham chiếu ở **15/15 lớp**. |
| Tự kiểm bare-metal trên board | **PASS** với CRC đầu ra VOC `866C8557` và COCO `2786E0AA`. |
| Video HDMI trên board | VTC đo 1920 × 1080, GPIO trạng thái `0x93` báo khóa và không tràn. Nhóm kiểm tra dump bộ đệm MM2S chứa hộp, nhãn và OSD, đồng thời quan sát màn hình. |
| Chạy bền và đổi mô hình/nhãn | Hai lượt chạy 5 và 9 phút, không ghi nhận lỗi hoặc treo. |

Các kết quả mô phỏng và trên board được ghi tại [Báo cáo, Bảng 8.2 và Hình 8.1–8.3](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m8).

Mô phỏng UVM APB–CSB chỉ kiểm chứng `NV_NVDLA_apb2csb` với bộ đáp ứng CSB mô phỏng. Cầu AXI–APB của Vivado và kiểm chứng toàn hệ thống HDMI/NVDLA nằm ngoài phạm vi phép kiểm này. Độ trễ đọc với `csb_master` thật chưa được đo. [Báo cáo APB–CSB, mục 1 và 5](04_Test_Results/APB_CSB/Verification_Report_NV_NVDLA_apb2csb_vi.docx)

## Công việc còn lại

- **UVM cấp module cho `CMAC_CORE_mac` và `GLB`.** Bản thiết kế liệt kê các ca dự kiến cho cả hai khối. Tài liệu CMAC ghi kết quả PASS trên Xcelium cho hai nhánh ASIC và FPGA. Cần bộ testbench và log chạy tương ứng để đối chiếu. Với GLB, hồ sơ chưa có kết quả chạy riêng. [Báo cáo thiết kế, mục 8.1](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m8) · [Tóm tắt UVM CMAC, mục 7](02_Source_Code/tb/apb2csb/README.md#7-results)
- **Đo đầu cuối.** Cần đo tín hiệu TMDS, độ trễ HDMI vào–ra và chất lượng nhận diện trên tập ảnh hoặc video có nhãn. [Báo cáo, mục 8.2](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m8)
- **Hoàn thiện demo và thử tần số cao hơn.** Báo cáo còn ghi kế hoạch hoàn thiện giao diện ứng dụng, đo hiệu năng cuối và thử nâng NVDLA lên 100 MHz sau khi bổ sung pipeline cho CSC và PDP. [Báo cáo, mục 5.4](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m5) · [Kế hoạch, Bảng 9.2](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m9)
- **Tái lập kết quả.** Dự án có RTL, script build, mã Vitis và dữ liệu mô hình nhúng. Cần bổ sung XSA v3, bitstream, binary chạy trên board của bản demo và bằng chứng nối các tệp đó với mã nguồn, cùng báo cáo Vivado và log xsim, UART gốc. [Hồ sơ phát hành](05_Release/README.md) · [Kết quả kiểm thử](04_Test_Results/README.md)

## Phân công nhóm

| Thành viên | Phụ trách |
| --- | --- |
| Nguyễn Hữu Phương | Kiến trúc PS–PL, RTL, Vivado và tích hợp NVDLA với hai mô hình |
| Nguyễn Hữu Hoàng Kiệt | Ứng dụng Vitis bare-metal (mã C), OSD, điều khiển và đo trên board |
| Thiều Thành Trung | Kiểm thử RTL, hồi quy trace và kế hoạch UVM |

[Báo cáo, Bảng 9.1](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html#m9)

## Tài liệu dự án

- [PowerPoint bảo vệ Nhóm 8](06_Defense/Nhom_8_Bao_ve_NVDLA.pptx) và [lời thoại, vấn đáp](06_Defense/Nhom_8_Loi_thoai_va_Van_dap_NVDLA.docx). Các bản tham khảo nằm trong [06_Defense/Reference](06_Defense/Reference/).
- [Báo cáo thiết kế HTML](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.html), [PDF](01_Design/Reports/BAO_CAO_THIET_KE_nhom8.pdf) và [DOCX chia sẻ ngày 03/12](01_Design/Reports/BAO_CAO_THIET_KE_NHOM_8.docx).
- [Hướng dẫn môn học](00_Project_Information/Guidelines/) và [phân công nhiệm vụ](00_Project_Information/Member_Assignment.md).
- [Hướng dẫn training NVDLA](01_Design/Training/HUONG_DAN_TRAINING_NVDLA_NHOM_8.html) và [hướng dẫn ứng dụng Vitis bare-metal](02_Source_Code/vitis_app/README.md).
- [Testbench và kế hoạch kiểm chứng](03_Testbench/README.md), [kết quả kiểm thử](04_Test_Results/README.md) và [hồ sơ phát hành](05_Release/README.md).
