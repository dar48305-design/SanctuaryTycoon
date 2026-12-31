# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`
- [x] Rà soát `scripts/core/save_manager.gd`, hoàn thiện `scripts/core/game_manager.gd` và đăng ký autoload `SaveManager`, `GameManager` trong `project.godot`
- [x] Xây dựng State Machine nhân vật rời (`character_state.gd`, `state_machine.gd`, 6 state `IDLE`/`MOVE_TO_ZONE`/`PURIFY`/`COLLECT_LOOT`/`RETURN_TO_CHURCH`/`REST`), `character_base.gd`, `believer.gd` và prefab `scenes/characters/character.tscn`, `believer.tscn`

## Đang làm dở
- Chưa có.

## Bước tiếp theo duy nhất
- Tạo 3 manager trong `scripts/managers/`: `inventory_manager.gd`, `wave_spawner.gd`, `zone_manager.gd`.

## Lỗi / Ghi chú cần lưu ý
- Môi trường VM không có `godot`/`godot4`, chưa chạy kiểm thử runtime GDScript trực tiếp (sẽ chạy kiểm tra tĩnh JSON / `.tscn` / GDScript ở cuối phiên).
