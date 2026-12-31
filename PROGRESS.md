# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`
- [x] Rà soát `scripts/core/save_manager.gd` (atomic rename an toàn Android + backup fallback), hoàn thiện `scripts/core/game_manager.gd` (autosave dirty-flag + `FOCUS_OUT`, tuyển/nâng cấp nhân vật, buff Linh mục, tính stats hiệu dụng) và đăng ký autoload `SaveManager`, `GameManager` trong `project.godot`
- [x] Xây dựng State Machine nhân vật rời (`character_state.gd`, `state_machine.gd`, 6 state `IDLE`/`MOVE_TO_ZONE`/`PURIFY`/`COLLECT_LOOT`/`RETURN_TO_CHURCH`/`REST`), `character_base.gd`, `believer.gd` và prefab `scenes/characters/character.tscn`, `believer.tscn`
- [x] Tạo 3 manager trong `scripts/managers/`: `inventory_manager.gd`, `wave_spawner.gd`, `zone_manager.gd` (chạy đồng thời Nhà thờ + 3 bãi, hỗ trợ AoE và flush loot an toàn khi đổi khu)
- [x] Hoàn thiện UI mobile & ghép scene: `church_view.tscn/gd`, `zone_view.tscn/gd` (dùng chung cho Bãi 1/2/3), `dispatch_popup.tscn/gd`, `inventory_popup.tscn/gd`, `main_controller.gd`, `scenes/main/main.tscn`
- [x] Bổ sung khu "Đang trang bị" + nút **Tháo (Unequip)**, hiển thị hiệu ứng vật phẩm và dòng chỉ số hiệu dụng nhân vật
- [x] Tạo autoload `LocalAssetLoader` (`scripts/core/local_asset_loader.gd`), thêm `CPUParticles2D`, sóng AoE, floating loot text và slot `Sprite2D` ẩn tùy chọn cho `local_assets/`
- [x] Thêm QoL mobile trên HUD (nút tốc độ `1x/2x`, nút `SFX` mute, badge đếm nhân vật trên 4 tab `BottomNavBar`), `ANDROID_BUILD.md` và `README.md`
- [x] Hiển thị % bonus 3 công trình Nhà thờ + buff Linh mục trên `ChurchView` và chuẩn hóa explicit typing
- [x] Audit tĩnh (3 JSON, 7 `.tscn`, 22 `.gd`, 4 autoloads) — **0 lỗi thực tế, 0 cảnh báo**
- [x] Kiểm tra thực tế bằng **Godot 4.3.stable.official** (headless):
  - Import (`--editor --quit-after 20`) và chạy `main.tscn` (`--quit-after 180`): exit code `0`, không lỗi/cảnh báo.
  - Smoke-test end-to-end GDScript: `DataLoader` (4/3/8), Save JSON đúng 5 key `PLAN.md`, vòng lặp `MOVE_TO_ZONE → PURIFY → COLLECT_LOOT` cộng Vàng/Tín ngưỡng thật, tuyển `priest`/`saint` (buff Bãi 1 = `1.18`), nâng cấp 3 công trình, lên cấp `nun_01`, `equip`/`unequip`/`use_consumable`/`sell_item`, mở/đóng 2 popup, toggle tốc độ `1x/2x`, fallback `LocalAssetLoader`, save/load roundtrip — **Errors: 0**.

## Đang làm dở
- Chưa có (mã nguồn đã qua kiểm thử headless Godot 4.3 thực tế).

## Bước tiếp theo duy nhất
- Test giao diện cảm ứng thực tế (bố cục chữ, kích thước nút màn hình dọc `1080×1920`, trạng thái `RETURN_TO_CHURCH → REST` và đưa app xuống nền) khi xuất/chạy APK trên máy Android thật hoặc emulator theo `ANDROID_BUILD.md`.

## Bàn giao nhanh cho Agent kế tiếp
- **Thứ tự autoload (`project.godot`):** `DataLoader` → `SaveManager` → `GameManager` → `LocalAssetLoader`.
- **Save JSON (`user://save_data.json`):** giữ nguyên 5 key theo `PLAN.md` (`resources`, `church_level`, `characters`, `inventory`, `unlocked_zones`).
- **Đã xác nhận bằng Godot 4.3 thật (headless):** không có lỗi parse, không thiếu `@onready`, không lỗi runtime ở luồng chính. Chỉ còn phần kiểm tra trực quan/cảm ứng (VM không có màn hình GUI/Android emulator).
- **Backlog tùy chọn:** thêm hộp thoại Reset Save, tinh chỉnh cân bằng `data/*.json`, chép art/SFX riêng vào `local_assets/` (không commit lên Git) và export APK.
