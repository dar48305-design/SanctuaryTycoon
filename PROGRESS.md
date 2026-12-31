# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`
- [x] Rà soát `scripts/core/save_manager.gd` (atomic rename an toàn trên Android + backup fallback), hoàn thiện `scripts/core/game_manager.gd` (autosave dirty-flag + focus-out, tuyển/nâng cấp nhân vật, buff Linh mục, tính stats hiệu dụng) và đăng ký autoload `SaveManager`, `GameManager` trong `project.godot`

## Đang làm dở
- Chưa có.

## Bước tiếp theo duy nhất
- Xây dựng State Machine nhân vật (`IDLE` → `MOVE_TO_ZONE` → `PURIFY` → `COLLECT_LOOT` → `RETURN_TO_CHURCH` → `REST`), `character_base.gd`, `believer.gd` và prefab placeholder trong `scenes/characters/`.

## Lỗi / Ghi chú cần lưu ý
- Môi trường VM không có `godot`/`godot4`, chưa chạy kiểm thử runtime GDScript trực tiếp (sẽ chạy kiểm tra tĩnh JSON / `.tscn` / GDScript sau khi ghép UI).
