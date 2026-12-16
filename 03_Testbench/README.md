# Testbench APB–CSB

Testbench SystemVerilog/UVM 1.2 kiểm tra cầu `NV_NVDLA_apb2csb`, từ giao dịch APB đến yêu cầu CSB và dữ liệu đọc trả về. Người phụ trách là Thiều Thành Trung.

| Thành phần | Tệp |
| --- | --- |
| Testbench top và kết nối DUT | [testbench.sv](testbench.sv) |
| Môi trường, agent APB và agent CSB | [apb2csb_env.sv](apb2csb_env.sv), [apb_agent.sv](apb_agent.sv), [csb_agent.sv](csb_agent.sv) |
| Test case và sequence | [apb2csb_tests.sv](apb2csb_tests.sv), [apb2csb_seqs.sv](apb2csb_seqs.sv) |
| Scoreboard, functional coverage và assertion | [apb2csb_scoreboard.sv](apb2csb_scoreboard.sv), [apb2csb_coverage.sv](apb2csb_coverage.sv), [apb2csb_if.sv](apb2csb_if.sv) |
| Script hồi quy Xcelium | [run.bash](run.bash) |

Các test bao gồm giao dịch cơ bản, lưu lượng ngẫu nhiên, địa chỉ biên, reset, giao dịch liên tiếp và phản hồi CSB chậm. Script hiện tại dành cho EDA Playground, biên dịch `design.sv` cùng `testbench.sv`. Mã DUT để đưa vào `design.sv` nằm trong [hồ sơ RTL APB–CSB](../02_Source_Code/tb/apb2csb/code/DUT/NV_NVDLA_apb2csb.v). Chạy script trong thư mục mô phỏng riêng vì script dọn các tệp log và coverage cũ khi bắt đầu.

[Kế hoạch kiểm chứng](Documentation/Verification_Plan_apb2csb_vi.docx) · [Kết quả kiểm thử](../04_Test_Results/README.md)
