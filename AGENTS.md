# Quy tắc làm việc cho AI Agent

1. **Trước khi code:** Luôn đọc `PLAN.md` và `PROGRESS.md` để nắm đúng kiến trúc và tiến độ.
2. **Giữ kiến trúc gọn:** Tách rõ logic State Machine của nhân vật, dữ liệu JSON và giao diện UI. Không nhồi toàn bộ logic vào 1 script dài.
3. **Không tự ý đổi hướng:** Không thay đổi cấu trúc thư mục, định dạng Save JSON hoặc quy ước tên nếu không có yêu cầu mới từ người dùng.
4. **Placeholder trước, Art sau:** Trong giai đoạn MVP, chỉ dùng hình khối/ColorRect/Label để test vòng lặp gameplay. Không tải hoặc nhúng ảnh nặng vào repo.
5. **Tài nguyên riêng:** Tuyệt đối không đưa nội dung trong `local_assets/` vào Git commit.
6. **Bàn giao cuối phiên:** Sau khi hoàn thành mỗi task (hoặc trước khi dừng), cập nhật ngay `PROGRESS.md` (chuyển task sang `[x]`, ghi rõ bug/file đang dở và 1 bước tiếp theo duy nhất).
7. **Chỉ tập trung Android:** Game chơi cá nhân trên Android (ưu tiên màn hình dọc, cảm ứng, hiệu năng mobile); không cần tối ưu cho PC.
8. **Đồng bộ repo sau mỗi task:** Hoàn thành task nào thì cập nhật `PROGRESS.md`, commit và push lên `origin/main` ngay để agent khác follow liền mạch.
9. **Bàn giao khi quota thấp (~10%):** Tạm dừng task hiện tại ngay khi được báo (hoặc nhận thấy) quota sắp còn ~10%, ghi rõ trạng thái dở dang vào `PROGRESS.md`, commit và push lên repo.
10. **Báo cáo ngắn gọn:** Mỗi lần phản hồi chỉ nêu ý chính (việc đã xong, link/commit chính, bước tiếp theo).
