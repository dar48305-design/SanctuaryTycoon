# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`
- [x] Rà soát `scripts/core/save_manager.gd` (atomic rename an toàn Android + backup fallback), hoàn thiện `scripts/core/game_manager.gd` (autosave dirty-flag + focus-out, tuyển/nâng cấp nhân vật, buff Linh mục, tính stats hiệu dụng) và đăng ký autoload `SaveManager`, `GameManager` trong `project.godot`
- [x] Xây dựng State Machine nhân vật rời (`character_state.gd`, `state_machine.gd`, 6 state `IDLE`/`MOVE_TO_ZONE`/`PURIFY`/`COLLECT_LOOT`/`RETURN_TO_CHURCH`/`REST`), `character_base.gd`, `believer.gd` và prefab `scenes/characters/character.tscn`, `believer.tscn`
- [x] Tạo 3 manager trong `scripts/managers/`: `inventory_manager.gd`, `wave_spawner.gd`, `zone_manager.gd` (chạy đồng thời Nhà thờ + 3 bãi, hỗ trợ AoE và flush loot an toàn khi chuyển khu)
- [x] Hoàn thiện UI mobile & ghép scene: `church_view.tscn/gd`, `zone_view.tscn/gd` (dùng chung cho Bãi 1/2/3), `dispatch_popup.tscn/gd`, `inventory_popup.tscn/gd`, `main_controller.gd` và `scenes/main/main.tscn`
- [x] Chạy audit tĩnh toàn bộ dự án (3 file JSON, 7 scene `.tscn`, 21 script `.gd`, kiểm tra `@onready`, autoload calls, cú pháp Godot 4.3, `git ls-files`) — **0 lỗi thực tế**

## Đang làm dở
- Chưa có (MVP Phase 1, Phase 2 và khung chính Phase 3 đã sẵn sàng mở trên Godot 4.3).

## Bước tiếp theo duy nhất
- Mở project bằng Godot 4.3 để smoke-test runtime trên Android/emulator (kiểm tra vòng lặp `IDLE → MOVE_TO_ZONE → PURIFY → COLLECT_LOOT → RETURN_TO_CHURCH → REST`, lưu/tải JSON và bố cục màn hình dọc), sau đó bổ sung UI tháo trang bị (Unequip) và bước tích hợp `local_assets/` (Phase 4).

## Lỗi / Ghi chú cần lưu ý
- Môi trường VM không có `godot`/`godot4`, nên chưa chạy kiểm thử runtime GDScript trực tiếp (đã kiểm tra tĩnh 100% file JSON, `.tscn` và `.gd`).
- Lưu ý khi kiểm tra tĩnh: 2 cảnh báo regex duy nhất là chuỗi tài liệu `res://data/zones.json.` có dấu chấm cuối câu trong comment, không ảnh hưởng runtime.
