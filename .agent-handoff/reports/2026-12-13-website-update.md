## Báo cáo: cập nhật và kiểm tra website (2026-12-13)

**Đã làm**
- Thêm mục "What's next" (menu: Next update) giới thiệu bản cập nhật sắp tới: Adventurers' Guild + Event Map, nút Events ở màn hình chính, Rift Patrol thành một câu chuyện liền mạch "The Unwound Hours", 66 cảnh phim có thể bỏ qua, Instant Transfer (phím I), Winter Festival 15/12 - 6/1. Mục nào cũng ghi rõ "Not released yet", và bản tải về vẫn là 0.0.8.
- Trang nhẹ hơn: máy tính 4,9 MB → 3,7 MB, điện thoại 4,3 MB → 2,2 MB. Ảnh nhỏ cho thẻ/thư viện, logo 266 KB → 9 KB, video nền không tải trên điện thoại.
- Không còn gọi tới máy chủ khác (font Google giờ nằm ngay trên trang).
- Dễ đọc và dễ dùng bằng bàn phím hơn: nút cam đậm hơn cho đủ tương phản, chữ xám ở chân trang sáng hơn, có viền khi chọn bằng Tab, có link "Skip to content", ảnh phóng to và trình phát video đóng bằng Esc rồi trả con trỏ về chỗ cũ.
- SEO: tiêu đề rõ hơn, ảnh chia sẻ mạng xã hội 1200x630, thẻ canonical, dữ liệu VideoGame, sitemap.xml.
- Đổi các tên gốc còn sót trong chữ trên web sang tên trong game, và bỏ tên bộ truyện ở chân trang.

**Đã kiểm tra**
- Đo bằng playwright ở 1440 px và 390 px, trước và sau. CLS 0, không có lỗi console, không có link # hỏng, 4 link tải vẫn trỏ đúng file trên GitHub.
- Ảnh chụp ở C:/Users/Public/website/ (before_* / after_*, có after_*_next.jpg cho mục mới).
- Chưa kiểm tra: Safari/iPhone thật, và trang chưa đăng lên mạng (chưa chạy publish_site.sh, chưa commit).

**Chưa làm / cần biết**
- Ảnh nền đầu trang trên điện thoại vẫn là bản 1920 px, vì bản nhỏ trông bị mờ.
- Không thêm robots.txt vì ở địa chỉ /game-for-free/ máy tìm kiếm không đọc file này.
- Khi phát hành bản mới thì sửa "0.0.8" (hero, JSON-LD) và chuyển mục What's next thành ghi chú cập nhật.

**Ý tưởng có thể thêm**
1. Khi phát hành, biến mục What's next thành ghi chú 0.0.9 và thêm video ngắn về Winter Festival (công sức: nhỏ) - phần chữ và ảnh đã có sẵn.
2. Trang riêng cho từng sự kiện, lấy chữ từ events.json để web và Event Map trong game luôn khớp nhau (vừa).
3. Một hàng "Story scenes" nhỏ có 3-4 ảnh cảnh phim để khoe phần cutscene (nhỏ).
4. Bản tiếng Việt của trang (vừa).
