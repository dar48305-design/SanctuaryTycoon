# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`
- [x] Rà soát `scripts/core/save_manager.gd`, hoàn thiện `scripts/core/game_manager.gd` và đăng ký autoload `SaveManager`, `GameManager` trong `project.godot`
- [x] Xây dựng State Machine nhân vật rời (`character_state.gd`, `state_machine.gd`, 6 state), `character_base.gd`, `believer.gd` và prefab `scenes/characters/character.tscn`, `believer.tscn`
- [x] Tạo 3 manager trong `scripts/managers/`: `inventory_manager.gd`, `wave_spawner.gd`, `zone_manager.gd` (chạy đồng thời Nhà thờ + 3 bãi, hỗ trợ AoE và flush loot an toàn khi đổi khu)

## Đang làm dở
- Chưa có.

## Bước tiếp theo duy nhất
- Tạo scene/script cho `scenes/church/church_view.tscn`, `scenes/zones/zone_view.tscn`, popup UI (`dispatch_popup.tscn`, `inventory_popup.tscn`) và gắn toàn bộ vào `scenes/main/main.tscn`.

## Lỗi / Ghi chú cần lưu ý
- Môi trường VM không có `godot`/`godot4`, chưa chạy kiểm thử runtime GDScript trực tiếp (sẽ chạy kiểm tra tĩnh JSON / `.tscn` / GDScript ở cuối phiên).
