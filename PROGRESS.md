# Tiến độ dự án — Sanctuary Tycoon

## Đã hoàn thành
- [x] Chốt kế hoạch tổng thể và kiến trúc Godot 4 (`PLAN.md`)
- [x] Khởi tạo project Godot 4, cấu trúc thư mục và push repo lần đầu
- [x] Bổ sung quy tắc Android-only, đồng bộ repo sau mỗi task, bàn giao quota thấp và báo cáo ngắn gọn (`AGENTS.md`)
- [x] Tạo `data/classes.json`, `data/zones.json`, `data/items.json`, `scripts/core/data_loader.gd` và đăng ký autoload `DataLoader` trong `project.godot`
- [x] Rà soát `scripts/core/save_manager.gd`, hoàn thiện `scripts/core/game_manager.gd` và đăng ký autoload `SaveManager`, `GameManager` trong `project.godot`
- [x] Xây dựng State Machine nhân vật rời (`character_state.gd`, `state_machine.gd`, 6 state), `character_base.gd`, `believer.gd` và prefab `scenes/characters/character.tscn`, `believer.tscn`
- [x] Tạo 3 manager trong `scripts/managers/`: `inventory_manager.gd`, `wave_spawner.gd`, `zone_manager.gd`
- [x] Hoàn thiện UI mobile & ghép scene: `church_view.tscn/gd`, `zone_view.tscn/gd`, `dispatch_popup.tscn/gd`, `inventory_popup.tscn/gd`, `main_controller.gd`, `scenes/main/main.tscn`
- [x] Bổ sung khu "Đang trang bị" + nút **Tháo (Unequip)**, hiển thị hiệu ứng vật phẩm và dòng chỉ số hiệu dụng nhân vật
- [x] Tạo autoload `LocalAssetLoader` (`scripts/core/local_asset_loader.gd`), thêm `CPUParticles2D`, sóng AoE, floating loot text và node `Sprite2D` tùy chọn cho `local_assets/`
- [x] Thêm QoL mobile trên HUD (nút tốc độ `1x/2x`, nút `SFX` mute, badge đếm nhân vật trên 4 tab `BottomNavBar`) và hướng dẫn export APK `ANDROID_BUILD.md`
- [x] Chạy audit tĩnh cuối: **3 JSON, 7 `.tscn`, 22 `.gd`, 4 autoloads (`DataLoader`, `SaveManager`, `GameManager`, `LocalAssetLoader`)** — **0 lỗi thực tế**, `git ls-files` sạch (không dính `local_assets/`)

## Đang làm dở
- Chưa có (đã sẵn sàng hoàn toàn cho bước test trong Godot 4.3 và xuất APK Android).

## Bước tiếp theo duy nhất
- Mở project bằng **Godot 4.3+**, chạy checklist smoke-test trong `ANDROID_BUILD.md` (trên emulator hoặc máy Android thật), sau đó tinh chỉnh cân bằng chỉ số/UI nếu cần và chép bộ art/SFX riêng vào `local_assets/`.

## Lỗi / Ghi chú cần lưu ý
- Môi trường VM không có `godot`/`godot4`, chưa chạy kiểm thử runtime GDScript trực tiếp.
- Audit tĩnh báo 1 cảnh báo chủ đích là `res://local_assets/` không tồn tại trên Git (tài nguyên riêng không commit, được `LocalAssetLoader` kiểm tra bằng `FileAccess.file_exists()` trước khi tải).
