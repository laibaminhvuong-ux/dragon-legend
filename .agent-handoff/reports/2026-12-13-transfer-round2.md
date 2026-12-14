## Báo cáo: Instant Transfer đợt 2 + chỉnh giao diện (2026-12-13)

**Đã làm**
- Ghim Dấu ấn khí trên bản đồ (N): mỗi dấu là một ghim nhỏ theo màu giao diện, rê chuột thấy tên. Bấm vào thì hỏi "Transfer to …?", chọn Go là dịch chuyển (vẫn cùng luật chặn và thời gian hồi như bảng I). Dấu ở bản đồ khác chỉ hiện khi bạn đang ở bản đồ đó.
- Camera lướt 0,3 s: dịch chuyển trong cùng bản đồ thì camera lướt từ chỗ đi tới chỗ đến, luôn bay cao hơn mái nhà và đá, nên thấy được bóng mờ và lúc đáp. Sang bản đồ khác thì vẫn cắt cảnh như cũ. Trong nhà và lúc có cutscene thì không lướt.
- Gọi đồng đội (co-op): trong bảng I có thêm dòng "Call teammates to you". Mỗi đồng đội đã học Instant Transfer nhận một thẻ "<tên> is calling you", bấm Go hoặc phím I để tới, Esc hoặc Not now để bỏ qua. Thẻ tự tắt sau 20 s. Không gọi được khi đang ở trong nhà hay đang làm nhiệm vụ Rift, và mỗi lần gọi phải cách nhau 10 s.
- Thông báo Time Nexus: lúc Rift Patrol mở (xong cốt truyện chính) thì hiện một lần thẻ "The Time Nexus is open". Bấm "Go now" là đi thẳng vào Time Nexus như nút trên Event Map, còn "Later" thì để sau.
- Chỉnh giao diện: chỗ báo đổi pha của boss không còn đè lên thẻ hướng dẫn nữa (đợt đổi giao diện trước đã chuyển nó xuống dưới thẻ nhân vật, mình chụp ảnh kiểm tra lại). Lúc báo lỗi trong menu giờ chỉ kêu một tiếng. Số máu 5 chữ số tự thu nhỏ cho vừa thanh.

**Đã kiểm tra**
- Toàn bộ test: 526/526 đạt, thêm 7 test mới (gồm 2 test mạng co-op cho việc gọi đồng đội).
- Ảnh ở C:/Users/Public/transfer3/ (đủ 3 kiểu giao diện), mình đã xem hết từng ảnh.
- Chưa kiểm tra: việc gọi đồng đội qua mạng thật với 2 máy (mới chạy trong test mạng nội bộ); chưa đo fps.

**Chưa làm / cần biết**
- Chưa commit, chưa cài lên máy.
- Ở kiểu Neon Ki, số máu vẫn nằm trên các ô sáng. Mình đã làm viền chữ dày hơn nên vẫn đọc được.
- Khi đồng đội bấm "Not now", người gọi không được báo lại.

**Ý tưởng có thể thêm**
1. Báo cho người gọi biết ai đã tới và ai từ chối (nhỏ).
2. Kéo thả ghim trên bản đồ để dời Dấu ấn khí, không cần tới tận nơi (vừa).
3. Thêm một ô trong Cài đặt để tắt camera lướt cho ai dễ say xe (nhỏ).
4. Ghim vị trí đồng đội trên bản đồ, bấm vào là tới chỗ họ (vừa).
