# clk_1080p.xdc - HDMI IN 1080p60: pixel clock 148.5 MHz (ghi de create_clock 720p trong pynqz2_hdmi.xdc; PROCESSING_ORDER LATE)
create_clock -period 6.734 -name hdmi_in_clk [get_ports hdmi_in_clk_p]
