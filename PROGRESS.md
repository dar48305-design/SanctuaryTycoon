# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`

## Đang làm dở
- Chưa có (sẵn sàng tiếp tục Phase 1 — Core Loop).

## Bước tiếp theo duy nhất
- Tạo `scripts/core/save_manager.gd` và `scripts/core/game_manager.gd` (đăng ký autoload) theo đúng định dạng `user://save_data.json` trong `PLAN.md`.

## Lỗi / Ghi chú cần lưu ý
- Đã kiểm tra hợp lệ cú pháp JSON và tham chiếu chéo `item_id` giữa `zones.json` và `items.json` bằng Python.
- Môi trường VM không có `godot`/`godot4`, chưa chạy kiểm thử runtime GDScript trực tiếp.
- Quota còn khoảng ~20% khi bắt đầu task này; bàn giao sạch trên `origin/main` để phiên sau tiếp tục ngay.
