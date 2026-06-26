# ĐỀ TÀI 12: ĐỌC FILE ẢNH BMP VÀ HIỂN THỊ RA BITMAP DISPLAY

.data
    # ---- Các chuỗi văn bản cho Menu và Thông báo ----
    str_menu:       .string "\n======== MENU ========\n1. Doc va hien thi anh BMP\n2. Thoat\nNhap lua chon: "
    str_prompt:     .string "Nhap duong dan file BMP: "
    str_err_open:   .string "[LOI] Khong the mo file. Vui long kiem tra lai ten file!\n"
    str_err_size:   .string "[LOI] Kich thuoc anh vuot qua 512x512!\n"
    str_err_format: .string "[LOI] File khong phai format BMP 24-bit hoac bi loi!\n"
    str_success:    .string "	[THANH CONG] Da hien thi anh ra Bitmap Display!\n"
    
    # ---- Cấu hình cho file và hiển thị ----
    filename:       .space 256          # Buffer chứa tên file do người dùng nhập
    
    # ---- Hằng số hiển thị ----
    .eqv DISPLAY_BASE 0x10040000        # Base address của Bitmap Display (Heap)
    .eqv DISPLAY_MAX_W 512              # Chiều rộng tối đa màn hình
    .eqv DISPLAY_MAX_H 512              # Chiều cao tối đa màn hình

     # ---- Biến con trỏ lưu địa chỉ mảng động ----
    file_buffer_ptr: .word 0            # Lưu địa chỉ an toàn để chứa file ảnh

.text
.globl main

# CHƯƠNG TRÌNH CHÍNH (MAIN)
main:
    # --- CHỐNG TRÀN BỘ NHỚ (Cấp phát động) ---
    # 1. Đẩy con trỏ Heap qua vùng 1MB của màn hình để không bị đè
    # Màn hình 512x512 = 262144 pixels * 4 bytes = 1,048,576 bytes (1MB)
    li      a7, 9
    li      a0, 1048576             
    ecall
    
    # 2. Cấp phát 800,000 bytes (800KB) vùng an toàn tiếp theo để chứa file ảnh
    li      a7, 9
    li      a0, 800000              
    ecall
    
    # 3. Lưu địa chỉ ở vùng an toàn đó vào biến file_buffer_ptr
    la      t0, file_buffer_ptr
    sw      a0, 0(t0)

menu_loop:
    # In Menu
    li      a7, 4
    la      a0, str_menu
    ecall
    
    # Nhập lựa chọn (int)
    li      a7, 5
    ecall
    
    # Kiểm tra lựa chọn
    li      t0, 1
    beq     a0, t0, process_image   # Nếu chọn 1 -> Xử lý ảnh
    li      t0, 2
    beq     a0, t0, exit_program    # Nếu chọn 2 -> Thoát
    j       menu_loop               # Lựa chọn sai -> Lặp lại menu

process_image:
    # 1. Yêu cầu nhập đường dẫn file
    li      a7, 4
    la      a0, str_prompt
    ecall
    
    # 2. Đọc chuỗi tên file
    li      a7, 8
    la      a0, filename
    li      a1, 256
    ecall
    
    # 3. Chuẩn hóa tên file (Xóa ký tự \n ở cuối do nhấn Enter)
    la      a0, filename
    jal     ra, strip_newline
    
    # 4. Gọi hàm xử lý và vẽ ảnh
    la      a0, filename            
    jal     ra, draw_bmp
    
    # Quay lại menu sau khi xong
    j       menu_loop

exit_program:
    # Kết thúc chương trình
    li      a7, 10
    ecall
    
# CHƯƠNG TRÌNH CON: XÓA KÝ TỰ NEWLINE (\n) TRONG CHUỖI
# Input: a0 = Địa chỉ chuỗi
strip_newline:
    mv      t0, a0                  # t0 = con trỏ chuỗi
strip_loop:
    lb      t1, 0(t0)               # Đọc 1 byte
    beqz    t1, strip_end           # Nếu gặp Null (0) -> Kết thúc chuỗi
    li      t2, 10                  # Mã ASCII của '\n'
    beq     t1, t2, replace_null    # Nếu là '\n' -> Thay bằng Null
    addi    t0, t0, 1               # Tăng con trỏ lên 1 byte
    j       strip_loop
replace_null:
    sb      zero, 0(t0)             # Lưu 0 vào vị trí của '\n'
strip_end:
    jr      ra                      # Trở về hàm gọi

# CHƯƠNG TRÌNH CON: ĐỌC VÀ VẼ ẢNH BMP (draw_bmp)
# Input: a0 = Địa chỉ tên file
draw_bmp:
    # Lưu Return Address
    addi    sp, sp, -4
    sw      ra, 0(sp)
    
    # --- BƯỚC 1: MỞ FILE ---
    li      a7, 1024                # Syscall mở file (open)
    # a0 đã trỏ đến filename
    li      a1, 0                   # Flag s1 = 0: Read Only
    ecall
    bltz    a0, draw_err_open       # Nếu a0 < 0 -> Lỗi mở file
    mv      s0, a0                  # s0 = File Descriptor (fd)
    
    # --- BƯỚC 2: ĐỌC TOÀN BỘ FILE VÀO BUFFER ĐỘNG ---
    li      a7, 63                  # Syscall đọc file (read)
    mv      a0, s0                  # a0 = fd
    lw      a1, file_buffer_ptr     # a1 = Lấy địa chỉ buffer đã cấp phát động ở main
    li      a2, 800000              # a2 = Số byte tối đa đọc
    ecall
    
    # --- BƯỚC 3: ĐÓNG FILE NGAY SAU KHI ĐỌC XONG ---
    li      a7, 57                  # Syscall đóng file (close)
    mv      a0, s0                  # a0 = fd
    ecall
    
    # --- BƯỚC 4: PARSE HEADER BMP ---
    lw      s1, file_buffer_ptr     # s1 = Địa chỉ gốc của buffer dữ liệu ảnh
    
    # KHẮC PHỤC LỖI ALIGNMENT: Ghép số 32-bit từ 2 số 16-bit
    
    # Đọc Data Offset (Byte 10)
    lhu     t1, 10(s1)              # Đọc 2 bytes thấp
    lhu     t2, 12(s1)              # Đọc 2 bytes cao
    slli    t2, t2, 16              # Dịch 2 bytes cao sang trái 16 bit
    or      s2, t1, t2              # Ghép lại thành s2 (Data Offset)
    
    # Đọc Width (Byte 18)
    lhu     t1, 18(s1)
    lhu     t2, 20(s1)
    slli    t2, t2, 16
    or      s3, t1, t2              # Ghép lại thành s3 (Width)
    
    # Đọc Height (Byte 22)
    lhu     t1, 22(s1)
    lhu     t2, 24(s1)
    slli    t2, t2, 16
    or      s4, t1, t2              # Ghép lại thành s4 (Height)
    
    # Đọc Bit Depth (Byte 28 - Số 28 chia hết cho 2 nên dùng lh an toàn)
    lh      s5, 28(s1)              # s5 = Số bit mỗi pixel (phải là 24)
    
    # --- BƯỚC 5: KIỂM TRA TÍNH HỢP LỆ (VALIDATION) ---
    # Kiểm tra Bit Depth == 24
    li      t0, 24
    bne     s5, t0, draw_err_format	
    
    # Kiểm tra Kích thước <= 512x512
    li      t0, DISPLAY_MAX_W
    bgt     s3, t0, draw_err_size   # Nếu Width > 512 -> Lỗi
    li      t0, DISPLAY_MAX_H
    bgt     s4, t0, draw_err_size   # Nếu Height > 512 -> Lỗi
    
    # --- BƯỚC 6: CHUẨN BỊ VẼ ---
    add     s1, s1, s2              # s1 = Con trỏ trỏ tới Pixel Data (Base + Offset)
    
    # Tính Padding mỗi dòng BMP. (Mỗi dòng phải là bội số của 4 bytes)
    # Công thức: padding = (4 - ((Width * 3) % 4)) % 4
    li      t1, 3
    li      t2, 4
    mul     t0, s3, t1              # t0 = Width * 3
    rem     t1, t0, t2              # t1 = (Width * 3) % 4 
    sub     t1, t2, t1              # t1 = 4 - ((Width * 3) % 4)
    rem     s6, t1, t2              # s6 = Padding (t1 % 4)
    
    li      s7, DISPLAY_BASE        # s7 = Base address màn hình
    
    # Khởi tạo tọa độ Y (vẽ từ dưới lên trên, vì BMP lưu ngược)
    addi    t3, s4, -1              # t3 = Y = Height - 1

draw_loop_y:
    bltz    t3, draw_success        # Nếu Y < 0 -> Vẽ xong toàn bộ
    
    li      t4, 0                   # t4 = X = 0

draw_loop_x:
    bge     t4, s3, draw_next_row   # Nếu X >= Width -> Chuyển sang dòng kế tiếp
    
    # Đọc 3 bytes màu (B, G, R)
    lbu     t5, 0(s1)               # t5 = Blue
    lbu     t6, 1(s1)               # t6 = Green
    lbu     t0, 2(s1)               # t0 = Red
    
    # Ghép màu thành mã 32-bit: 0x00RRGGBB
    slli    t0, t0, 16              # Red << 16
    slli    t6, t6, 8               # Green << 8
    or      t5, t5, t6              # B = B | (G << 8)
    or      t5, t5, t0              # B = B | (G << 8) | (R << 16)
    
    # Tính địa chỉ hiển thị trên Bitmap Display
    # Tọa độ thực trên màn hình (0->512): Y_màn_hình = t3, X_màn_hình = t4
    li      t0, DISPLAY_MAX_W       # t0 = 512
    mul     t6, t3, t0              # Y * Màn_hình_Width
    add     t6, t6, t4              # (Y * 512) + X
    slli    t6, t6, 2               # Nhân 4 bytes (1 word)
    add     t6, s7, t6              # t6 = Address = Base + ((Y*512)+X)*4
    
    # Lưu màu ra màn hình
    sw      t5, 0(t6)
    
    # Tăng biến đếm và con trỏ file
    addi    s1, s1, 3               # Dữ liệu pixel kế tiếp
    addi    t4, t4, 1               # X++
    j       draw_loop_x             # Lặp lại cột X

draw_next_row:
    add     s1, s1, s6              # Cộng Padding vào con trỏ dữ liệu để nhảy sang hàng mới
    addi    t3, t3, -1              # Y--
    j       draw_loop_y             # Lặp lại hàng Y

# --- XỬ LÝ THÔNG BÁO KẾT QUẢ/ LỖI ---
draw_success:
    li      a7, 4
    la      a0, str_success
    ecall
    j       draw_end

draw_err_open:
    li      a7, 4
    la      a0, str_err_open
    ecall
    j       draw_end

draw_err_size:
    li      a7, 4
    la      a0, str_err_size
    ecall
    j       draw_end

draw_err_format:
    li      a7, 4
    la      a0, str_err_format
    ecall

draw_end:
    # Phục hồi Return Address và kết thúc hàm
    lw      ra, 0(sp)
    addi    sp, sp, 4
    jr      ra
