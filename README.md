# Camera OV7670 → DDR3 → VGA trên Arty A7-35T

Dự án thu ảnh màu **640 × 480** từ camera OV7670, lưu khung hình RGB565 vào DDR3 rồi xuất hình qua Pmod VGA. Mỗi khung hình chiếm 614.400 byte.

## Báo cáo

[Đọc báo cáo đề tài 67 của Nguyễn Văn Hùng (PDF, 16 MB)](docs/67_Nguyen_Van_Hung.pdf)

## Video demo

![Demo thu hình từ OV7670 và hiển thị qua VGA trên Arty A7-35T](docs/demo.webp)

[Tải video gốc (MP4, 720p, 28 giây)](https://github.com/hunggaaa225/ov7670_vga_arty-a7/raw/refs/heads/main/docs/hung.mp4)

## Luồng dữ liệu

- [top.sv](local/ddr3_640/top.sv) kết nối các khối. Bộ điều khiển cấu hình camera qua SCCB và đọc lại thanh ghi để kiểm tra.
- [capture_rgb565.sv](local/ddr3_640/capture_rgb565.sv) ghép dữ liệu camera thành điểm ảnh RGB565 và chuyển dữ liệu qua FIFO bất đồng bộ.
- [ddr_video.sv](local/ddr3_640/ddr_video.sv) quản lý ghi và đọc khung hình qua AXI. [video_lines.sv](local/ddr3_640/video_lines.sv) chuẩn bị từng dòng cho VGA.
- [vga_sync.sv](local/ddr3_640/vga_sync.sv) tạo tín hiệu đồng bộ. [rgb565_dither.sv](local/ddr3_640/rgb565_dither.sv) hỗ trợ làm mịn chuyển sắc.

## Dựng dự án với Vivado 2022.2

Cần hỗ trợ FPGA Artix-7 và IP MIG 7 Series 4.2. Kho mã nguồn sử dụng script Tcl để tạo project và bitstream trên máy của bạn.

Tải mã nguồn về đường dẫn ngắn, ví dụ `D:/FPGA/DT67`. Kiểm tra thư mục này chứa `local`. Đóng project đang mở rồi chạy lần lượt trong Tcl Console của Vivado, thay đường dẫn cho phù hợp.

```tcl
cd D:/FPGA/DT67
source local/ddr3_640/create_ip.tcl
source local/ddr3_640/build.tcl
```

Script đầu tạo project và IP DDR3 từ [mig.prj](local/ddr3_640/mig.prj). Script sau tổng hợp, triển khai và tạo bitstream. Khi thấy `DDR3_640_BITSTREAM_READY`, lấy tệp tại `vivado_ddr3/ov7670_ddr3.runs/impl_1/top.bit`.

Để biên dịch lại, mở `vivado_ddr3/ov7670_ddr3.xpr` và chọn **Generate Bitstream**. Nếu cần dựng từ đầu, chạy hai script trong bản sao mới chưa có thư mục `vivado_ddr3`.

## Nạp và kiểm tra phần cứng

Đối chiếu dây OV7670 và Pmod VGA với [pins.xdc](local/ddr3_640/pins.xdc) trước khi cấp nguồn. Kết nối màn hình VGA và cáp USB-JTAG. Trong Vivado, chọn **Hardware Manager → Open Target → Auto Connect → Program Device**, chọn `top.bit` vừa tạo và để trống **Debug probes file**.

Bật SW0, tắt SW2 và SW3, thả BTN1 rồi nhấn và thả BTN0. Khi có hình bình thường, LED0–LED2 sáng và LED3 tắt.

| Điều khiển | Chức năng |
| --- | --- |
| BTN0 | Đặt lại hệ thống |
| BTN1 | Giữ để hiện tám sọc màu do FPGA tạo |
| SW0 | Bật hoặc tắt làm mịn chuyển sắc |
| SW2 | Bật rồi nhấn BTN0 để thử sọc màu của camera |
| SW3 | Hiện dải chuyển sắc do FPGA tạo |

Nếu màn hình trống, giữ BTN1 để kiểm tra đầu ra VGA. Nếu thấy tám sọc màu, thả BTN1 và thử SW2 để kiểm tra dữ liệu từ camera. Tắt SW2 rồi nhấn BTN0 để trở lại ảnh trực tiếp.

## Mô phỏng

Script build chỉ thêm nguồn tổng hợp. Trong project, chọn **Add Sources → Add or Create Simulation Sources**, thêm các tệp dưới đây, chọn từng testbench làm **Simulation Top** và chạy **Run Behavioral Simulation** đến khi có kết quả.

| Testbench | Nội dung kiểm tra |
| --- | --- |
| [tb_capture.sv](local/ddr3_640/tb_capture.sv) | Thu điểm ảnh, phục hồi khi tràn FIFO và loại dòng sai độ dài |
| [tb_color.sv](local/ddr3_640/tb_color.sv) | 65.536 màu RGB565 tại 16 vị trí dither, chế độ bỏ qua và khoảng trống hiển thị |
| [tb_ddr.sv](local/ddr3_640/tb_ddr.sv) | Khung hình hoàn chỉnh, AXI bị chậm và lỗi đọc ghi |

Cả ba testbench đều có kết quả PASS trong nhật ký mô phỏng của bản gốc.

**Đề tài 67 · Nguyễn Văn Hùng · DT070121**
