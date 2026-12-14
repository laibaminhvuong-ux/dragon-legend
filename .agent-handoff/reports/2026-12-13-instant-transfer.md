## Báo cáo: Instant Transfer (phím I) + nút Events (2026-12-13)

**Đã làm**
- Phím **I** mở Instant Transfer. Chỉ dùng được sau khi xong nhiệm vụ Yardrat; trước đó bấm I báo "You haven't learned Instant Transfer yet." và vẫn đi bằng phi công. **T vẫn là biến hình.**
- Danh sách chọn nơi đến: **Nhiệm vụ tiếp theo** (chọn sẵn, bấm I/Enter là đi), **Yêu thích** (bấm ☆ để ghim, lưu theo save), **Địa điểm** (vùng đã mở, cùng điều kiện cấp như phi công), **Trong khu vực này** (thị trấn, công trình có tên, NPC nhiệm vụ).
- Lúc đi: tư thế dịch chuyển + hiệu ứng + chớp sáng, 0,45 s sau hiện ra ở chỗ đứng an toàn (không kẹt trong vật cản, không xuống nước, không vào trong nhà), camera quay về phía mục tiêu.
- Không dùng được khi: chưa học, đang làm nhiệm vụ Rift, trong nhà, bị hạ gục/choáng, boss đã thấy bạn, đang dịch chuyển, hoặc trong 3 giây hồi chiêu.
- Màn hình chọn save có nút **Events** ở góc trên phải (chấm đỏ khi có sự kiện đang chạy hoặc sắp bắt đầu trong 7 ngày). Bảng Events ghi mỗi sự kiện: thời gian, ở đâu, gặp ai, mô tả, phần thưởng, cách bắt đầu, đường đi và "What's new".

**Đã kiểm tra**
- Toàn bộ test 503/503 đạt (47 bảng dữ liệu hợp lệ); 8 test mới cho khóa/mở, thứ tự danh sách, điều kiện như phi công, chỗ đáp ở Amber City, Snowpeak Village, West City, các trường hợp bị chặn, yêu thích còn sau khi lưu.
- Bản cài trên máy chạy thử OK (commit 9a96ab5), save đã sao lưu trước khi cài. Ảnh chụp đã xem.
- Chưa kiểm tra: co-op dùng Instant Transfer (chưa có test mạng), chưa chơi tay trên máy bạn.

**Chưa làm / cần biết**
- Chưa có nút tay cầm (mọi nút đã dùng hết), chỉ bàn phím.
- Bảng hướng dẫn tutorial vẫn hiện mờ phía sau danh sách.
- Hiệu ứng cột sáng lúc đi hơi nhỏ (hiệu ứng cũ).
- Chưa đẩy lên GitHub / chưa phát hành.

**Ý tưởng có thể thêm**
1. Vòng chọn nhanh trên tay cầm: giữ LB + D-pad để mở Instant Transfer (công sức: nhỏ) - lấp chỗ thiếu nút tay cầm.
2. Dịch chuyển tới đồng đội trong co-op: chọn tên bạn bè để hiện ra cạnh họ (công sức: vừa) - rất hợp với chơi chung.
3. Làm lại hiệu ứng Instant Transfer cho đẹp hơn: vệt sáng xoáy, âm thanh riêng, bóng mờ để lại (công sức: vừa).
4. "Dấu ấn khí": cho người chơi tự đặt tối đa 3 điểm ở bất cứ đâu để dịch chuyển về (công sức: vừa) - mở rộng phần Yêu thích.
5. Thông báo sự kiện ngay trong game: khi một sự kiện vừa bắt đầu, hiện thông báo kèm nút "Đi ngay" bằng Instant Transfer (công sức: nhỏ) - nối Events với Instant Transfer.
