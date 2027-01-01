# Sanctuary Tycoon

Game tycoon quản lý nhà thờ 2D chơi đơn **offline trên Android**, xây dựng bằng **Godot 4.3+ (GDScript)**, ưu tiên màn hình dọc (`1080×1920`), cảm ứng và hình khối placeholder trong repo.

## Tài liệu chính
- [`PLAN.md`](PLAN.md) — Kiến trúc tổng thể, vòng lặp cốt lõi, schema save JSON và lộ trình MVP.
- [`PROGRESS.md`](PROGRESS.md) — Tiến độ hiện tại, ghi chú kỹ thuật và bàn giao cho agent kế tiếp.
- [`AGENTS.md`](AGENTS.md) — Quy tắc làm việc, đồng bộ repo và bàn giao khi quota thấp.
- [`ANDROID_BUILD.md`](ANDROID_BUILD.md) — Hướng dẫn export APK Android, đặt `local_assets/` và checklist smoke-test.

## Kiến trúc hiện tại
- **Autoloads** (theo thứ tự trong `project.godot`): `DataLoader` → `SaveManager` → `GameManager` → `LocalAssetLoader`.
- **Dữ liệu tĩnh (`data/`):** `classes.json` (4 class), `zones.json` (3 bãi), `items.json` (8 item).
- **Mở khóa bãi:** Bãi 2 cần Chính điện Lv.2, Bãi 3 cần Chính điện Lv.3 (`unlock_church_level` trong `zones.json`).
- **Xuất APK:** preset Android có sẵn trong `export_presets.cfg`; xem `ANDROID_BUILD.md`.
- **State Machine (`scripts/characters/`):** `IDLE` → `MOVE_TO_ZONE` → `CHASE_ATTACK` → `COLLECT_LOOT` → `RETURN_TO_CHURCH` → `REST`.
- **Managers (`scripts/managers/`):** `InventoryManager`, `WaveSpawner`, `ZoneManager`.
- **UI & Scene (`scenes/` + `scripts/ui/`):** `ChurchView`, `ZoneView` (dùng chung cho Bãi 1/2/3), `DispatchPopup`, `InventoryPopup`, `OptionPopup` (menu phụ), `MainController`. Nút hành động nằm ở thanh đáy: `Nhân vật` / `Túi đồ` / `Thêm ...` + tab khu.

## Lưu ý tài nguyên riêng
- Thư mục `local_assets/` đã được đưa vào `.gitignore` và tuyệt đối **không commit** lên Git.
- Game tự fallback về placeholder `ColorRect` khi không có sprite/SFX trong `local_assets/`.
