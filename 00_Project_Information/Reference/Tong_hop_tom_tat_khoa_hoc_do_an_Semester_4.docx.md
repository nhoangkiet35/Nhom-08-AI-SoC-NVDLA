# **TÓM TẮT KHOA HỌC ĐỒ ÁN THIẾT KẾ VI MẠCH**

## *Semester 4   Lớp C1.2503.E1*

Viện Đào tạo Quốc tế FPT  
Giảng viên hướng dẫn: Huỳnh Nhựt Hải

Tài liệu tổng hợp 10 đề tài thuộc các hướng thiết kế IP số, tích hợp SoC, kiểm chứng RTL, xử lý tín hiệu và tăng tốc AI trên FPGA. Mỗi đề tài trình bày mục tiêu, phương pháp, kiến trúc và kết quả đã được ghi nhận trong hồ sơ kỹ thuật.

# **Nhóm 01  Thiết kế hệ thống giám sát chuyển động và cảnh báo tư thế drone trên FPGA**

*FPGA-Based Motion Monitoring and Attitude Warning System for Drones*

**Tóm tắt:** Đề tài nghiên cứu hệ thống thu nhận và phân tích trạng thái chuyển động dựa trên cảm biến quán tính MPU6050, hiện thực hoàn toàn trong vùng logic lập trình (PL) của PYNQ-Z2. Kiến trúc sử dụng xung nhịp 125 MHz, bus I2C 100 kHz và tần số lấy mẫu 100 Hz để thu nhận dữ liệu gia tốc và vận tốc góc. Các khối RTL thực hiện phân loại hướng quay, phát hiện nghiêng vượt ngưỡng và rơi tự do. Phương pháp sử dụng ngưỡng có hysteresis và bộ đếm mẫu liên tiếp để giảm dao động trạng thái. Kết quả được thiết kế để truyền qua UART 115200 baud, hiển thị bằng LED và mô hình drone 3D, đồng thời điều khiển module âm thanh JQ8900 qua UART 9600 baud. Môi trường kiểm chứng SystemVerilog sử dụng mô hình thiết bị I2C, monitor và scoreboard để kiểm tra giao tiếp, xử lý dữ liệu và phản ứng cảnh báo.

**Từ khóa:** FPGA, MPU6050, I2C, UART, RTL, motion detection, SystemVerilog.

**Kết quả và giới hạn:** Có báo cáo thiết kế và testbench mức module; chưa có báo cáo kiểm thử hoàn chỉnh để xác nhận toàn bộ hệ thống.

# **Nhóm 02  Thiết kế hệ thống thu nhận và xử lý ảnh thời gian thực trên FPGA**

*FPGA-Based Real-Time Image Acquisition and Processing System*

**Tóm tắt:** Đề tài xây dựng hệ thống thu nhận, xử lý và hiển thị hình ảnh từ camera OV7670 trên nền tảng FPGA SoC. Cảm biến được cấu hình bằng giao tiếp SCCB; dữ liệu ảnh RGB565 thu qua DVP được chuyển đổi thành RGB888 và đóng gói theo chuẩn AXI4-Stream. Khối xử lý ảnh bằng RTL hỗ trợ ba chế độ: ảnh nguyên bản, ảnh mức xám và phát hiện biên bằng toán tử Sobel. Rotary encoder cho phép lựa chọn chế độ, LCD1602 hiển thị trạng thái và HDMI đảm nhiệm việc xuất hình ảnh. Kiến trúc phân rã theo module nhằm hỗ trợ xử lý luồng pixel và tái sử dụng IP. Kế hoạch kiểm chứng theo hướng SystemVerilog/UVM tập trung vào quá trình cấu hình camera, tính đúng đắn của phép biến đổi pixel, giao tiếp AXI4-Stream, chuyển chế độ và điều khiển LCD.

**Từ khóa:** FPGA, OV7670, AXI4-Stream, Sobel, grayscale, HDMI, image processing.

**Kết quả và giới hạn:** Có mã nguồn RTL, tài liệu thiết kế và các thư mục testbench. Chưa xác nhận kết quả kiểm thử toàn tuyến và tốc độ khung hình thực tế.

# **Nhóm 03  Thiết kế bộ thu thập dữ liệu đa cảm biến I2C và UART bằng RTL**

*Pure RTL Multi-Sensor I2C-to-UART Telemetry System*

**Tóm tắt:** Đề tài xây dựng bộ thu thập dữ liệu môi trường với kiến trúc phần cứng thuần RTL, không sử dụng CPU hoặc hệ điều hành trong quá trình xử lý. Hệ thống tích hợp cảm biến cường độ ánh sáng BH1750 và cảm biến nhiệt độ, độ ẩm AHT20 trên bus I2C 100 kHz. Các máy trạng thái hữu hạn quản lý lệnh cấu hình, thời gian chuyển đổi và thu nhận dữ liệu. Giá trị cảm biến được quy đổi bằng số học fixed-point, chuyển sang dạng thập phân và mã ASCII trước khi truyền đến máy tính qua UART 115200 baud. Giao tiếp UART hai chiều hỗ trợ các chế độ truyền liên tục, dừng truyền, lấy một mẫu và hiển thị hướng dẫn. Thiết kế minh họa cách tổ chức một sensor hub độc lập, kết hợp các IP giao tiếp nối tiếp và khối xử lý dữ liệu có thể tổng hợp trên FPGA. Kế hoạch kiểm chứng gồm mô phỏng từng IP, kiểm tra tích hợp lệnh điều khiển và thử nghiệm độ ổn định với cảm biến thực.

**Từ khóa:** Pure RTL, sensor hub, BH1750, AHT20, I2C master, UART, FSM, fixed-point.

**Kết quả và giới hạn:** Slide báo cáo có dữ liệu minh họa demo phần cứng. Thử nghiệm liên tục 24 giờ là nội dung kế hoạch, chưa có kết quả xác nhận.

# **Nhóm 04  Thiết kế và kiểm chứng IP ALU 16 bit tích hợp AXI4 Lite trên SoC Zynq**

*Design and Verification of a 16-bit AXI4-Lite ALU IP for Zynq SoC*

**Tóm tắt:** Đề tài tập trung vào quy trình thiết kế, đóng gói, tích hợp và kiểm chứng IP số học trên kiến trúc Zynq-7000 SoC. Lõi ALU sử dụng hai toán hạng có dấu 16 bit và kết quả có dấu 32 bit, hỗ trợ cộng, trừ, nhân và chia lấy dư. Bộ điều khiển FSM quản lý START, BUSY, DONE và ERROR, bao gồm ngoại lệ chia lấy dư cho 0\. ALU được đóng gói thành custom IP với giao tiếp AXI4-Lite, tích hợp cùng IP I2C Master điều khiển LCD1602 qua PCF8574. Bộ xử lý ARM chạy ứng dụng C để tiếp nhận lệnh từ UART qua EMIO, truy cập thanh ghi memory-mapped và trả kết quả. Phương pháp kiểm chứng sử dụng SystemVerilog/UVM, scoreboard và assertions nhằm đánh giá phép toán, trạng thái bộ điều khiển, giao thức và tích hợp hệ thống. Kiến trúc minh họa quá trình phối hợp thiết kế RTL với phần mềm điều khiển trên SoC.

**Từ khóa:** ALU, AXI4-Lite, custom IP, SoC integration, SystemVerilog, UVM, SVA.

**Kết quả và giới hạn:** Có tài liệu thiết kế, cấu trúc testbench UVM và ảnh kết quả Vivado/Vitis. Chưa có tổng hợp định lượng đầy đủ về coverage.

# **Nhóm 05  Thiết kế hệ thống giám sát nhiệt độ và độ ẩm trên FPGA SoC**

*FPGA SoC-Based Temperature and Humidity Monitoring System*

**Tóm tắt:** Đề tài nghiên cứu hệ thống giám sát môi trường theo phương pháp đồng thiết kế phần cứng và phần mềm trên Zynq-7000. Khối PL thực hiện giao tiếp một dây với cảm biến DHT11, giải mã gói dữ liệu 40 bit, kiểm tra checksum, chốt dữ liệu hợp lệ và điều khiển LCD1602 qua I2C. Dữ liệu nhiệt độ và độ ẩm được thu nhận theo chu kỳ hai giây; khi checksum sai, hệ thống giữ giá trị hợp lệ trước đó. Custom IP AXI4-Lite cung cấp thanh ghi dữ liệu, trạng thái và điều khiển cho ARM Cortex-A9. Ứng dụng trên PS so sánh các thông số với ngưỡng cấu hình, phát thông báo qua console và điều khiển LED cảnh báo. Thiết kế được phân rã thành các module thu nhận, xử lý, hiển thị và giao tiếp. Môi trường kiểm chứng sử dụng SystemVerilog/UVM, các agent giao thức, assertions và kế hoạch đo functional coverage.

**Từ khóa:** DHT11, FPGA, Zynq-7000, AXI4-Lite, I2C, hardware–software co-design, UVM.

**Kết quả và giới hạn:** Có RTL, testbench SystemVerilog/UVM và SVA; chưa xác nhận tỷ lệ functional coverage thực tế.

# **Nhóm 06  Thiết kế hệ thống phát hiện chuyển động và lưu trữ hình ảnh trên FPGA SoC**

*FPGA SoC-Based Motion Detection and Event-Triggered Image Storage System*

**Tóm tắt:** Đề tài xây dựng hệ thống giám sát hình ảnh có khả năng phát hiện chuyển động và lưu ảnh theo sự kiện trên nền tảng Zynq-7000. Dữ liệu từ camera OV7670 ở độ phân giải 640 × 480 pixel được thu qua DVP, chuyển đổi RGB565 thành RGB888 và truyền theo AXI4-Stream. AXI VDMA đảm nhiệm việc ghi khung hình vào DDR, giảm sự tham gia của CPU trong khâu truyền dữ liệu ảnh. Bộ xử lý ARM Cortex-A9 thực hiện thuật toán so sánh các khung hình liên tiếp để phát hiện thay đổi vượt ngưỡng; khi có sự kiện, chương trình lưu khung hình dưới định dạng Bitmap vào thẻ nhớ SD. Các khối RTL xử lý cấu hình SCCB, thu nhận pixel, đồng bộ khung và giao tiếp luồng dữ liệu. Kế hoạch kiểm chứng dùng testbench tự kiểm tra, mô hình camera và các kịch bản kiểm tra reset, cấu hình và back-pressure. Thiết kế là nền tảng cho các ứng dụng camera giám sát theo sự kiện.

**Từ khóa:** Motion detection, OV7670, AXI VDMA, DDR, AXI4-Stream, computer vision.

**Kết quả và giới hạn:** Có mã RTL và testbench của khối camera; chưa xác nhận báo cáo kiểm thử đầy đủ chuỗi phát hiện chuyển động và lưu ảnh.

# **Nhóm 07  Thiết kế bộ tăng tốc CNN bằng RTL để nhận dạng bệnh lá cây trên FPGA**

*RTL-Based CNN Accelerator for Real-Time Plant Leaf Disease Classification on Kria KV260*

**Tóm tắt:** Đề tài nghiên cứu kiến trúc tăng tốc mạng nơ-ron tích chập (CNN) phục vụ nhận dạng bệnh lá cây tại thiết bị biên trên Kria KV260. Camera IMX519 cung cấp luồng video qua MIPI CSI-2; kiến trúc hướng đến xử lý hình ảnh 1920 × 1080 pixel trong PL. Các IP RTL do nhóm phát triển thực hiện điều khiển camera, trích xuất vùng quan tâm, đưa ảnh về kích thước 96 × 96 pixel, thực thi CNN INT8 và hiển thị nhãn phân loại trên luồng video. Mô hình leafres96 hỗ trợ 15 lớp trạng thái bệnh và khỏe trên lá ớt, khoai tây và cà chua. Khối tính toán sử dụng phép nhân song song và bộ nhớ BRAM/URAM; CPU đảm nhiệm cấu hình IP, nạp trọng số và điều phối bộ đệm. Phương pháp kiểm chứng hướng đến so sánh dữ liệu từng tầng với mô hình golden, kiểm tra giao tiếp AXI, quy trình khởi tạo camera và tính toàn vẹn của luồng video.

**Từ khóa:** CNN accelerator, edge AI, Kria KV260, MIPI CSI-2, INT8, RTL, hardware acceleration.

**Kết quả và giới hạn:** Báo cáo có đặc tả thiết kế và kế hoạch kiểm chứng chi tiết. Chưa có đủ minh chứng bản cuối về độ chính xác phân loại, độ trễ suy luận và vận hành toàn tuyến.

# **Nhóm 08  Tối ưu hóa và tích hợp bộ tăng tốc NVDLA trên SoC Zynq 7000**

*Resource Optimization and Integration of an NVDLA Accelerator for FPGA-Based SoC Object Detection*

**Tóm tắt:** Đề tài nghiên cứu tối ưu bộ tăng tốc học sâu mã nguồn mở NVIDIA Deep Learning Accelerator (NVDLA) để triển khai trên FPGA có tài nguyên hạn chế. Nhóm tái cấu trúc nv\_small bằng cách loại bỏ chức năng không cần cho Tiny-YOLOv2, ánh xạ phép nhân sang DSP48 và chuyển FIFO từ flip-flop sang LUTRAM. IP được tích hợp trên PYNQ-Z2 thông qua AXI, APB, DDR và ngắt; AXI VDMA phục vụ luồng video HDMI 1080p. Hai mô hình VOC và COCO sử dụng số học INT8. Báo cáo cho thấy lõi giảm từ 76.986 xuống 39.522 LUT trong tổng hợp out-of-context, tương đương 48,7%. NVDLA chạy ở 71,43 MHz; thời gian suy luận VOC là 308–337 ms và COCO là 240–270 ms, tương ứng khoảng 3–4 lần/giây. Tốc độ video trung bình đạt 53,8 FPS, tách biệt với tốc độ nhận dạng. Mô phỏng cho kết quả khớp bit ở 15/15 lớp của từng mạng.

**Từ khóa:** NVDLA, Tiny-YOLOv2, SoC integration, RTL optimization, AXI, APB, FPGA prototyping.

**Kết quả và giới hạn:** Có kết quả mô phỏng, implementation và đo trên board. Setup WNS \+0,161 ns, hold WHS \+0,050 ns; còn 23 vi phạm Min Period tại SERDES HDMI. Chín test UVM cho APB2CSB, CMAC và GLB chưa có kết quả chạy trong báo cáo.

# **Nhóm 09  Thiết kế hệ thống xử lý dữ liệu LiDAR và phát hiện vật cản trên FPGA**

*FPGA-Based LiDAR Signal Processing for 2D Mapping and Real-Time Obstacle Detection*

**Tóm tắt:** Đề tài nghiên cứu kiến trúc xử lý dữ liệu LiDAR trên FPGA nhằm hỗ trợ xây dựng bản đồ hai chiều và phát hiện vật cản. Hệ thống trên PYNQ-Z2 bao gồm các khối UART RX/TX, phân tích gói tin, kiểm tra tính toàn vẹn dữ liệu, bộ lọc Kalman bằng RTL và khối đóng gói dữ liệu gửi đến máy tính. LED WS2812 biểu diễn thông tin vật cản theo vùng. Môi trường kiểm chứng sử dụng testbench mức module và tích hợp, kết hợp mutation testing để đánh giá khả năng phát hiện sai lệch RTL. Báo cáo mô phỏng ngày 03/12 ghi nhận 59/59 test case PASS và 1.764 lượt kiểm tra; cả bảy lỗi được chèn có chủ đích đều bị phát hiện. Hai test case PASS xác nhận tái hiện đúng các giới hạn mất dữ liệu đã biết, không đồng nghĩa các lỗi đó đã được sửa. Bộ lọc cần 7–41 chu kỳ cho mỗi điểm trong mô phỏng. Kết quả cung cấp cơ sở để tiếp tục tối ưu đường dữ liệu, bộ đệm và timing.

**Từ khóa:** LiDAR, FPGA, Kalman filter, robotics, UART, mutation testing, DSP.

**Kết quả và giới hạn:** Build ngày 30/11 chưa đạt timing 100 MHz (WNS −1,298 ns) và cũ hơn RTL hiện tại. Kiểm thử phần cứng của Rev\_01 chưa thực hiện.

# **Nhóm 10  Thiết kế bộ phân tích phổ âm thanh thời gian thực trên FPGA sử dụng FFT**

*FPGA-Based Real-Time Audio Spectrum Analyzer Using a 1024-Point FFT*

**Tóm tắt:** Đề tài nghiên cứu kiến trúc bộ phân tích phổ tín hiệu số trên PYNQ-Z2. Codec ADAU1761 số hóa âm thanh với tần số lấy mẫu 48 kHz, độ phân giải 24 bit và truyền đến PL qua I2S. Chuỗi xử lý gồm chuyển stereo sang mono, cửa sổ Hann, FFT 1024 điểm với độ chồng lấp 50%, tính biên độ phổ và tổng hợp thành 64 dải hiển thị theo thang logarithm. Độ phân giải tần số FFT lý thuyết là 48.000/1.024 \= 46,875 Hz. Đường dữ liệu âm thanh được thực hiện trong PL; CPU ARM khởi tạo codec và thanh ghi điều khiển. Hệ thống hướng đến hiển thị phổ qua HDMI ở độ phân giải 640 × 480 pixel, 60 Hz. Báo cáo kiểm thử ngày 07/12 ghi nhận 14 testbench PASS, với 161 lượt kiểm tra đạt và không có lỗi, bao gồm mô phỏng chuỗi FFT sử dụng IP Xilinx. Hoạt động codec và định dạng I2S cũng được kiểm tra trên board bằng ILA.

**Từ khóa:** FFT, DSP, I2S, ADAU1761, FPGA, spectrum analyzer, AXI4-Stream.

**Kết quả và giới hạn:** Có kết quả mô phỏng mức module và chuỗi FFT, kiểm thử codec/I2S. Chưa chạy synthesis, timing, UVM/SVA/coverage và kiểm thử toàn tuyến HDMI.

# **Định hướng nghiên cứu tiếp theo**

Các nhóm 01, 03, 04 và 05 tập trung thiết kế IP số và hệ thống nhúng; nhóm 02 và 06 phát triển xử lý hình ảnh; nhóm 07 và 08 nghiên cứu tăng tốc AI; nhóm 09 và 10 tập trung DSP và xử lý cảm biến. Đề tài NVDLA có số liệu tài nguyên và hiệu năng định lượng, phù hợp để phát triển thành báo cáo kỹ thuật hoặc nghiên cứu tiếp về tối ưu kiến trúc và kiểm chứng SoC. Các đề tài còn lại cần bổ sung kết quả thực nghiệm, timing và coverage theo phạm vi đã đề xuất.