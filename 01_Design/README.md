# Thiết kế hệ thống

## Đặc tả

Hệ thống nhận và phát HDMI 1920 × 1080 ở 60 Hz trên PYNQ-Z2. NVDLA `nv_small` chạy Tiny-YOLOv2 VOC hoặc COCO với đầu vào 320 × 160 INT8. Ứng dụng Vitis bare-metal xử lý ảnh, giải mã kết quả và vẽ khung, nhãn, điểm tin cậy lên luồng video. Người dùng có thể đổi mô hình, lọc nhãn hoặc tắt nhận diện qua UART. [Đặc tả và hành vi hệ thống](Reports/BAO_CAO_THIET_KE_NHOM_8.html#m2)

## Sơ đồ khối

```mermaid
flowchart LR
    IN[HDMI IN] --> CAP[Video In và VDMA S2MM]
    CAP -->|HP2| DDR[DDR3 và 5 bộ đệm khung]
    DDR -->|HP1| OUT[VDMA MM2S và Video Out]
    OUT --> HDMI[HDMI OUT]
    CPU[Cortex-A9] <-->|Ảnh và tensor| DDR
    CPU -->|GP0 qua AXI và APB| CSB[Cầu APB–CSB]
    CSB --> DLA[NVDLA nv_small]
    DLA <-->|HP0| DDR
    DLA -->|Ngắt hoàn tất| CPU
```

[Sơ đồ khối gốc](Reports/BAO_CAO_THIET_KE_NHOM_8.html#m3) · [Đấu nối, địa chỉ và clock](Reports/BAO_CAO_THIET_KE_NHOM_8.html#m5)

## FSM và timing đọc APB–CSB

FSM dưới đây mô tả cờ chờ phản hồi đọc `rd_trans_low` suy ra từ RTL. Reset đưa cờ về 0.

```mermaid
stateDiagram-v2
    state "Chưa có yêu cầu đọc đang chờ" as Idle
    state "Chờ dữ liệu đọc từ CSB" as Wait
    [*] --> Idle
    Idle --> Wait: CSB chấp nhận yêu cầu đọc
    Wait --> Idle: CSB trả dữ liệu hoặc reset
```

```mermaid
sequenceDiagram
    participant APB as APB master
    participant BR as APB–CSB
    participant CSB as NVDLA CSB
    APB->>BR: SETUP với PSEL và địa chỉ đọc
    APB->>BR: ACCESS với PENABLE
    BR->>CSB: Yêu cầu đọc với valid
    CSB-->>BR: ready, chấp nhận yêu cầu
    Note over BR,CSB: Cầu chờ phản hồi sau ít nhất một chu kỳ
    CSB-->>BR: nvdla2csb_valid và dữ liệu
    BR-->>APB: PREADY và PRDATA
```

Timing trên mô tả giao dịch đọc thông thường với độ trễ phản hồi từ một chu kỳ trở lên theo đặc tả kiểm chứng. [Đặc tả APB–CSB](../02_Source_Code/tb/apb2csb/code/Materials/spec_apb2csb_en.md) · [RTL của cầu](../02_Source_Code/tb/apb2csb/code/DUT/NV_NVDLA_apb2csb.v)

## Giao diện và phụ trách

| Phần                                       | Phụ trách theo hồ sơ  | Nội dung                                                                                 |
| ------------------------------------------ | --------------------- | ---------------------------------------------------------------------------------------- |
| Kiến trúc, sơ đồ khối, interface phần cứng | Nguyễn Hữu Phương     | HDMI, VDMA, cổng PS–PL, APB/CSB và ngắt NVDLA                                            |
| Đặc tả điều khiển demo và OSD              | Nguyễn Hữu Hoàng Kiệt | UART, chọn mô hình, lọc nhãn và hiển thị trạng thái                                      |
| Đặc tả kiểm chứng APB–CSB                  | Thiều Thành Trung     | Yêu cầu giao dịch và timing dùng trong testbench. FSM ở trên được tổng hợp từ RTL NVDLA. |

[Phân công trong báo cáo thiết kế](Reports/BAO_CAO_THIET_KE_NHOM_8.html#m9)
