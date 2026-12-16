# Tóm tắt báo cáo thiết kế Nhóm 8

Nhóm 8 xây dựng hệ thống phát hiện **người, xe hơi và chó** trên luồng video HDMI bằng NVDLA trên board PYNQ-Z2. Video 1080p tiếp tục được phát trong lúc bộ tăng tốc xử lý ảnh. Khi có kết quả mới, hệ thống cập nhật khung bao và nhãn trên video.

## Luồng xử lý

Video từ laptop đi vào HDMI IN. VDMA trong FPGA ghi các khung hình vào DDR và đọc các khung đã được vẽ để phát ra HDMI OUT. Hệ thống xoay vòng **5 bộ đệm** để VDMA ghi, CPU vẽ và VDMA phát trên các bộ đệm khác nhau.

Cortex-A9 lấy một khung hình, thu nhỏ xuống **320×160**, chuyển sang **INT8** rồi giao cho NVDLA. NVDLA tự đọc ảnh và trọng số từ DDR, thực hiện các phép tính CNN và ghi kết quả trở lại DDR. CPU giải mã đầu ra YOLO, lọc nhãn, loại các khung bao trùng bằng NMS và vẽ khung, nhãn, điểm tin cậy cùng dòng trạng thái. Trong lúc NVDLA xử lý ảnh hiện tại, CPU có thể chuẩn bị ảnh kế tiếp.

Video đạt **60 fps khi tắt NVDLA**. Bảng đo chi tiết ghi **49–58 fps khi chạy nhận diện**, trung bình **53,8 fps**. Kết quả nhận diện được cập nhật khoảng **3 lần/giây với VOC** và **4 lần/giây với COCO**, nên khung bao có thể xuất hiện trên nhiều khung hình liên tiếp.

## Các quyết định thiết kế chính

- **Thu nhỏ NVDLA để vừa FPGA.** Bản `nv_small` ban đầu dùng **76.986 LUT** khi tổng hợp riêng, vượt sức chứa của chip. Nhóm chuyển các phép nhân sang DSP, đưa một số FIFO sang LUTRAM và bỏ những chức năng Tiny-YOLOv2 không dùng, như chuẩn hóa LRN và average pooling. Bản thu nhỏ còn **39.522 LUT** khi tổng hợp riêng. Cả hệ thống sau implementation dùng **45.866 LUT, tương đương 86,2%**. Mô hình mới cần dùng các phép toán mà bản FPGA còn hỗ trợ.
- **Chạy NVDLA bằng bare-metal.** Giai đoạn đầu chạy ảnh tĩnh trên Linux PYNQ để lấy kết quả tham chiếu. Ở bản HDMI, nhóm chạy firmware NVDLA trên PC để ghi lại chuỗi thao tác thanh ghi, thăm dò trạng thái và chờ ngắt, rồi phát lại chuỗi đó trên Cortex-A9. Hai bộ dữ liệu Tiny-YOLOv2 VOC và COCO nằm sẵn trong DDR, nên phần mềm có thể chuyển giữa hai mô hình trên cùng bitstream.

## Kết quả và phạm vi kiểm thử

Mô phỏng cho thấy **15/15 lớp của mỗi mô hình khớp từng bit với đầu ra tham chiếu**. Trên board, cả hai mô hình qua tự kiểm CRC. Ở **71,43 MHz**, thời gian chạy NVDLA là **308–337 ms/ảnh với VOC** và **240–270 ms/ảnh với COCO**. Báo cáo ghi nhận video có khung, nhãn và OSD, đổi mô hình bằng UART và chạy liên tục **5–9 phút** mà không treo. Kết quả khớp bit xác nhận phần cứng cho ra đầu ra như bản tham chiếu. Độ chính xác phát hiện trên một tập ảnh cần được đánh giá riêng.

Theo báo cáo, **9 ca kiểm thử UVM** cho cầu `apb2csb`, ô nhân-cộng `CMAC_CORE_mac` và khối gom ngắt `GLB` đã được viết và **chưa chạy**. HDMI OUT đã được quan sát trên màn hình và kiểm qua bộ đệm cùng trạng thái video. Tín hiệu TMDS chưa được đo bằng thiết bị. Báo cáo ghi **23 vi phạm Min Period** ở phần HDMI 742,5 MHz, còn các kiểm tra setup và hold đạt.

[Báo cáo thiết kế Nhóm 8, ngày 19/11/2026](BAO_CAO_THIET_KE_NHOM_8.html)
