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
- [x] Thêm QoL mobile trên HUD (nút tốc độ `1x/2x`, nút `SFX` mute, badge đếm nhân vật trên 4 tab `BottomNavBar`) và hướng dẫn export APK `ANDROID_BUILD.md`
- [x] Hiển thị rõ % bonus 3 công trình Nhà thờ (`Chính điện`, `Bệnh xá`, `Bàn thờ`) + buff Linh mục trên `ChurchView`; chuẩn hóa explicit typing tại `local_asset_loader.gd`, `inventory_popup.gd`, `game_manager.gd`
- [x] Thêm `README.md` tổng quan & điều hướng tài liệu cho người/agent tiếp theo
- [x] Audit tĩnh sau chỉnh sửa: **3 JSON, 7 `.tscn`, 22 `.gd`, 4 autoloads** — **0 lỗi thực tế, 0 cảnh báo** (`git ls-files` sạch, không dính `local_assets/`)

## Đang làm dở
- Chưa có (mã nguồn sạch, nhánh `main` đã đồng bộ đầy đủ với `origin/main`).

## Bước tiếp theo duy nhất
- Mở project bằng **Godot 4.3+** và chạy checklist smoke-test runtime trong `ANDROID_BUILD.md` trên emulator hoặc máy Android thật (ưu tiên kiểm tra vòng lặp 6 state, layout dọc `1080×1920`, lưu/tải `user://save_data.json` khi đưa app xuống nền).

## Bàn giao nhanh cho Agent kế tiếp
- **Thứ tự autoload (`project.godot`):** `DataLoader` → `SaveManager` → `GameManager` → `LocalAssetLoader`.
- **Save JSON (`user://save_data.json`):** giữ nguyên 5 key theo `PLAN.md` (`resources`, `church_level`, `characters`, `inventory`, `unlocked_zones`). Không tự ý thêm/đổi schema khi chưa có yêu cầu mới.
- **Lưu ý môi trường:** VM trước đó không có `godot`/`godot4`, vì vậy toàn bộ code mới mới chỉ qua audit tĩnh Python (chưa chạy engine thật). Khi test trên Godot 4.3, kiểm tra thêm kích thước chữ/khoảng cách trên `StatusLabel` của `ChurchView` và `QuickActionBar` trên màn hình hẹp.
- **Backlog tùy chọn (sau khi smoke-test ổn):**
  - Thêm hộp thoại xác nhận Reset Save (`SaveManager.delete_save()` + `GameManager.new_game()`) nếu người dùng cần.
  - Tinh chỉnh cân bằng tốc độ rơi đồ/tài nguyên & chi phí nâng cấp qua `data/*.json`.
  - Chép sprite/SFX riêng vào `local_assets/` (không commit lên Git) và xuất APK thử nghiệm.
