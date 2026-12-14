## Báo cáo: 4 ý tưởng Instant Transfer (2026-12-13)

**Đã làm**
- Đồng đội (co-op): mục "Teammates" trong bảng I, chọn tên là hiện ra cạnh họ (khác bản đồ thì bay sang rồi đáp cạnh họ); từ chối có lý do nếu họ ở trong nhà, đang làm Rift, hoặc ở vùng bạn chưa tới.
- Hiệu ứng mới: vệt sáng xoáy quanh người khi đi, bùng sáng + vòng sóng dưới đất khi đến, bóng mờ để lại 0,4 s, tiếng vút lên khi đi và xuống khi đến.
- Dấu ấn khí: tối đa 3 điểm mỗi save, nút "Place Ki Mark here", tự đặt tên theo vùng + công trình gần nhất, ✎ đổi tên, ✕ xoá; không đặt được trong nhà / khi làm Rift.
- Thông báo sự kiện: khi Lễ hội Mùa đông mở, hiện thẻ một lần mỗi năm mỗi save với "Go now" (dịch chuyển nếu đã học, không thì đặt điểm chỉ đường) và "Later"; không hiện đè menu, cutscene, trận boss.

**Đã kiểm tra**
- Agent chạy toàn bộ test: 515/515 đạt, thêm 10 test (gồm 3 test mạng co-op). Ảnh ở C:/Users/Public/transfer2/ đã xem.
- Chưa cài lên máy: phần này dùng chung file với việc đổi giao diện đang làm, nên sẽ commit + cài cùng lúc khi giao diện xong.

**Chưa làm / cần biết**
- Chưa có ghim Dấu ấn khí trên bản đồ thế giới.
- Bóng mờ để lại thường nằm ngoài màn hình vì camera nhảy theo bạn.
- Lúc đi, lớp vỏ sáng hiện lâu hơn (0,45 s), có thể hơi nặng; thu nhỏ được nếu bạn thấy nhiều.

**Ý tưởng có thể thêm**
1. Ghim Dấu ấn khí trên bản đồ thế giới (phím N), bấm vào là dịch chuyển (nhỏ).
2. Camera lướt nhanh từ chỗ đi tới chỗ đến (0,3 s) để thấy cả bóng mờ lẫn lúc đáp (vừa).
3. Cho đồng đội "gọi" bạn: họ bấm một nút, bạn nhận lời mời dịch chuyển tới họ (vừa).
4. Thông báo sự kiện cho cả cốt truyện Time Nexus khi vừa mở khoá (nhỏ).
