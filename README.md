# Đề tài: Đọc file ảnh BMP và Hiển thị ra Bitmap Display (RISC-V Assembly)

Dự án này là chương trình viết bằng hợp ngữ **RISC-V (RV32I)** chạy trên trình giả lập **RARS**, thực hiện nhiệm vụ bóc tách cấu trúc dữ liệu của tệp ảnh đồ họa dạng điểm ảnh không nén (**BMP 24-bit**) và kết xuất (render) trực tiếp lên thiết bị ngoại vi giả lập **Bitmap Display**.

---

## 📌 Các tính năng nổi bật

* **Chống tràn và đè bộ nhớ (Anti-memory overlap):** Sử dụng kỹ thuật "cấp phát giả" (Dummy Allocation) 1MB bằng `Syscall 9 (sbrk)` để khóa phân vùng Heap dành riêng cho màn hình, sau đó mới cấp phát tiếp 800KB vùng nhớ an toàn cho bộ đệm của file ảnh.
* **Khắc phục lỗi căn lề phần cứng (Alignment Fix):** Do các trường thông số trong Header của BMP nằm ở các địa chỉ lẻ, chương trình sử dụng giải pháp bóc tách từng nửa từ (`lhu` - 2 bytes) kết hợp với các toán tử dịch bit (`slli`) và phép hợp (`or`) để tái tổ hợp cấu trúc dữ liệu 32-bit gốc mà không làm treo hệ thống phần cứng.
* **Hệ thống kiểm duyệt an toàn (Input & Format Validation):** * Chuẩn hóa chuỗi nhập liệu (loại bỏ ký tự xuống dòng `\n`).
  * Chủ động kiểm tra điều kiện độ sâu màu (Bit depth bắt buộc phải là 24-bit).
  * Giới hạn kích thước hiển thị vật lý không vượt quá độ phân giải tối đa $512 \times 512$ pixels.
* **Tối ưu hóa tài nguyên I/O (Early Close):** Áp dụng nguyên tắc đóng tệp sớm. Sau khi toàn bộ file ảnh được nạp trọn vẹn từ ổ cứng vào bộ đệm RAM, tệp được giải phóng ngay lập tức để tránh rò rỉ tài nguyên hệ thống (Resource Leak).
* **Thuật toán xử lý hàng bù (Padding Calculation):** Sử dụng toán tử chia lấy dư (`rem`) để tính toán chính xác lượng byte rác độn ở cuối mỗi dòng dữ liệu theo đặc tả của Microsoft, giúp hình ảnh không bị xô lệch (Image Shearing).

---

## 🛠 Yêu cầu hệ thống & Cấu hình môi trường

### 1. Trình giả lập yêu cầu
* Sử dụng phần mềm **RARS (RISC-V Assembler and Runtime Simulator)** bản mới nhất.

### 2. Cấu hình công cụ Bitmap Display
Trước khi chạy code, bạn cần mở công cụ **Bitmap Display** trong tab `Tools` và thiết lập chính xác các thông số phần cứng giả lập như sau:

| Thông số (Property) | Giá trị cài đặt (Value) |
| :--- | :--- |
| **Unit Width in Pixels** | 1 |
| **Unit Height in Pixels** | 1 |
| **Display Width in Pixels** | 512 |
| **Display Height in Pixels** | 512 |
| **Base Address for Display** | `0x10040000 (heap)` |

*Sau khi cấu hình xong, hãy nhấn nút **Connect to Program** để kết nối màn hình với mã nguồn.*

---

## 🏗 Cấu trúc kiến trúc mã nguồn

Chương trình được thiết kế theo dạng Module hóa (Clean Code) thông qua các khối chương trình con chuyên biệt:
main (Khởi tạo RAM, Heap và điều hướng trung tâm)
└── menu_loop (Vòng lặp sự kiện giao tiếp và kiểm tra lựa chọn nhập vào)
├── strip_newline (Chương trình con tiền xử lý chuỗi đường dẫn tệp)
└── draw_bmp (Chương trình con xử lý đồ họa lõi)
├── Bước 1: Mở tệp (Syscall 1024) và lưu File Descriptor (fd) vào s0
├── Bước 2: Đọc tệp vào RAM (Syscall 63)
├── Bước 3: Đóng tệp sớm (Syscall 57)
├── Bước 4: Giải mã cấu trúc Header (Data Offset, Width, Height, Bit depth)
├── Bước 5: Kiểm tra tính hợp lệ của tệp ảnh đồ họa
└── Bước 6: Vòng lặp giải mã màu (B-G-R 24-bit ➔ 0x00RRGGBB 32-bit) và vẽ ảnh
---

## 🚀 Hướng dẫn khởi chạy chi tiết

1. Sao chép mã nguồn lưu vào một file có đuôi mở rộng `.asm` (ví dụ: `read_bmp.asm`).
2. Mở file bằng trình giả lập RARS.
3. Nhấn phím `F3` (hoặc vào `Run` -> `Assemble`) để biên dịch mã nguồn sang mã máy.
4. Mở công cụ `Tools` -> `Bitmap Display`, thiết lập thông số như bảng cấu hình và chọn **Connect to Program**.
5. Nhấn phím `F5` (hoặc `Run` -> `Go`) để kích hoạt chương trình.
6. Tại màn hình điều khiển `Run I/O`:
   * Nhập `1` để chọn chức năng đọc file.
   * Nhập chính xác đường dẫn tuyệt đối hoặc tương đối của file ảnh BMP 24-bit (Ví dụ: `D:/images/test.bmp`).
   * Quan sát hình ảnh xuất hiện theo thời gian thực trên màn hình Bitmap Display.

---

## ⚠️ Lưu ý quan trọng về tệp ảnh đầu vào

Để chương trình không kích hoạt hệ thống báo lỗi bảo vệ, tệp ảnh kiểm thử của bạn bắt buộc phải thỏa mãn các tiêu chí kỹ thuật:
1. **Định dạng:** Phải là định dạng **BMP không nén**.
2. **Độ sâu màu (Bit depth):** Phải là **24-bit** (True Color). Các file BMP 4-bit (16 màu) hoặc 8-bit (256 màu) sẽ bị chương trình từ chối thực thi do cấu trúc dữ liệu sử dụng bảng màu (Color Palette) khác biệt.
3. **Kích thước:** Chiều rộng và chiều cao phải nhỏ hơn hoặc bằng **512x512 pixels**.

*Mẹo: Bạn có thể sử dụng công cụ **MS Paint** mặc định trên Windows, mở ảnh lên và chọn `Save As` -> `24-bit Bitmap (*.bmp)` để tạo ra file test chuẩn xác nhất.*
