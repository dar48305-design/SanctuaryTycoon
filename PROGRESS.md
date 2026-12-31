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
- [x] Chạy audit tĩnh lần 1 (3 JSON, 7 `.tscn`, 21 `.gd`) — 0 lỗi thực tế
- [x] Bổ sung khu "Đang trang bị" + nút **Tháo (Unequip)**, hiển thị hiệu ứng vật phẩm và dòng chỉ số hiệu dụng nhân vật
- [x] Tạo autoload `LocalAssetLoader` (`scripts/core/local_asset_loader.gd`) đọc tùy chọn sprite PNG & SFX OGG/MP3 từ `local_assets/` với fallback placeholder; thêm `CPUParticles2D` khi tịnh hóa, hiệu ứng sóng AoE, floating loot text và node `Sprite2D` tùy chọn

## Đang làm dở
- Chưa có.

## Bước tiếp theo duy nhất
- Thêm QoL mobile trên HUD (nút tốc độ `1x/2x`, nút bật/tắt âm thanh `SFX`, badge đếm nhân vật trên 4 tab `BottomNavBar`), viết hướng dẫn build APK `ANDROID_BUILD.md` và chạy audit tĩnh lần cuối.

## Lỗi / Ghi chú cần lưu ý
- Môi trường VM không có `godot`/`godot4`, chưa chạy kiểm thử runtime GDScript trực tiếp (sẽ chạy audit tĩnh cuối sau khi hoàn tất QoL).
