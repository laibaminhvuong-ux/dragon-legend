## Báo cáo: đầu trang website kiểu "trang đăng ký trước" (2026-12-13)

**Đã làm**
- Đầu trang mới, phủ kín màn hình: video nền quay từ chính game (lễ hội Snowpeak lúc chạng vạng, biến hình vàng trên băng, trùm nhìn từ dưới lên, biến hình xanh trên Nameck, va chạm và đấu chưởng), lớp tối phủ lên.
- Ở giữa là một dòng chữ lớn theo ngày lễ hội: trước 15/12 hiện "WINTER FESTIVAL · DEC 15", trong lễ hội hiện "WINTER FESTIVAL · UNTIL JAN 6", từ 7/1 trở về "THE DRAGON LEGEND". Dưới là "FREE 3D ACTION RPG", một nút tải lớn tự nhận Windows / Mac / Android / Linux, nút tròn bên cạnh tiêu đề mở trailer, hàng biểu tượng 4 hệ máy (mỗi cái tải thẳng file của hệ đó).
- Thanh trên mỏng: logo bên trái, GitHub + nút Download + nút menu bên phải; các mục cũ nằm trong menu.
- Hiệu ứng nhẹ: chữ đầu trang hiện dần lần lượt, video phóng to rất chậm, nút tải phát sáng nhịp nhàng, tia lửa ki bay lên (chỉ trên máy tính, tự dừng khi cuộn đi), thẻ hiện lần lượt khi cuộn tới. Tắt hết nếu máy bật "giảm chuyển động".
- Video 12 giây, 1280x720, không tiếng: WebM 880 KB, MP4 973 KB. Điện thoại chỉ tải ảnh nền 21 KB.

**Đã kiểm tra**
- Playwright 1440 px và 390 px: CLS 0, không lỗi console, không gọi máy chủ ngoài. Đổi user agent: chọn đúng file cho từng hệ, iPhone báo chưa hỗ trợ. Đổi ngày: đúng 3 kiểu tiêu đề.
- Ảnh: C:/Users/Public/website/hero_desktop.png, hero_mobile.png, hero_desktop_menu.png, hero_*_full.jpg.
- Chưa kiểm tra: Safari/iPhone thật. Chưa commit, chưa đăng lên mạng.

**Chưa làm / cần biết**
- Trong vài cảnh ở đài thi đấu có dòng chữ nhiệm vụ 3D "Win the quarterfinal against Gyran" mờ phía sau.
- Hai lần quay (cảnh lễ hội và Nameck) bị đứng sau vài giây ở chế độ quay phim, nên chỉ dùng phần đầu.

**Ý tưởng có thể thêm**
1. Quay lại các cảnh với nhãn nhiệm vụ ẩn đi (cần thêm cờ dev trong game) (nhỏ).
2. Đếm ngược tới 15/12 dưới tiêu đề (nhỏ).
3. Một video nền riêng cho mùa lễ hội, toàn cảnh Snowpeak về đêm (vừa).
4. Bản tiếng Việt của trang (vừa).

## Cập nhật (ý tưởng 1-3 đã duyệt)
- Video nền quay lại: không còn chữ nhiệm vụ, bảng tên hay biển hiệu; thêm cảnh cận mặt hai nhân vật đối mặt, biểu cảm, gồng sức. 13 giây, WebM 807 KB + MP4 864 KB. Công cụ quay mới: godot/tools_hero_capture.gd (chỉ dùng khi làm việc, không vào bản game).
- Đếm ngược tới 15/12 dưới tiêu đề (ngày / giờ / phút); trong lễ hội hiện "Live now · until Jan 6"; sau lễ hội ẩn đi.
- Bấm Download thì hiện bảng hướng dẫn cài theo hệ máy (Windows SmartScreen, Mac mở lần đầu, Android cho phép cài, Linux chmod +x), đóng bằng ✕ hoặc Esc.
- Ảnh: C:/Users/Public/website/hero2_*.png. Đã xóa các clip thô không dùng.
