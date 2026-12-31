# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`

## Đang làm dở
- Đã tạo xong nội dung nháp 2 file:
  - `scripts/core/save_manager.gd` (lưu/tải JSON nguyên tử tại `user://save_data.json` qua file `.tmp` + rename)
  - `scripts/core/game_manager.gd` (quản lý runtime state khớp format `PLAN.md`, tự lưu khi Android pause/close)
- **Chưa làm:** chưa đăng ký autoload `SaveManager` và `GameManager` trong `project.godot`, chưa rà soát kỹ / kiểm thử runtime.

## Bước tiếp theo duy nhất
- Rà soát `scripts/core/save_manager.gd` và `scripts/core/game_manager.gd`, sau đó đăng ký autoload `SaveManager` và `GameManager` (sau `DataLoader`) trong `project.godot`.

## Lỗi / Ghi chú cần lưu ý
- Phiên trước tạm ngưng và bàn giao sớm theo yêu cầu khi đang làm dở bước đăng ký autoload.
- Môi trường VM không có `godot`/`godot4`, chưa chạy kiểm thử runtime GDScript trực tiếp.
- Lưu ý trong `save_manager.gd`: kiểm tra lại `dir.rename(abs_tmp, abs_target)` / `dir.remove(abs_target)` (đảm bảo dùng đường dẫn tương đối `user://` hoặc static `DirAccess.rename_absolute`/`remove_absolute` cho chắc trên Android).
