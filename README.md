# Sanctuary Tycoon

Game tycoon quản lý nhà thờ 2D chơi đơn **offline trên Android**, xây dựng bằng **Godot 4.3+ (GDScript)**, ưu tiên màn hình dọc (`1080×1920`), cảm ứng và hình khối placeholder trong repo.

## Tài liệu chính
- [`PLAN.md`](PLAN.md) — Kiến trúc tổng thể, vòng lặp cốt lõi, schema save JSON và lộ trình MVP.
- [`PROGRESS.md`](PROGRESS.md) — Tiến độ hiện tại, ghi chú kỹ thuật và bàn giao cho agent kế tiếp.
- [`AGENTS.md`](AGENTS.md) — Quy tắc làm việc, đồng bộ repo và bàn giao khi quota thấp.
- [`ANDROID_BUILD.md`](ANDROID_BUILD.md) — Hướng dẫn export APK Android, đặt `local_assets/` và checklist smoke-test.

## Kiến trúc hiện tại
- **Autoloads** (theo thứ tự trong `project.godot`): `DataLoader` → `SaveManager` → `GameManager` → `LocalAssetLoader`.
- **Dữ liệu tĩnh (`data/`):** `classes.json` (4 class), `zones.json` (3 bãi), `items.json` (9 item, gồm 1 item loại `special`), `skills.json` (3 class × 3 tầng × 3 nhánh), `relics.json` (3 bộ × 3 thánh tích), `quests.json` (3 nhiệm vụ ngày).
- **Nhiệm vụ ngày & Thánh tích (kiểu Evil Hunter Tycoon):** mở từ `Thêm ... → Nhiệm vụ & Thánh tích` (`CollectionPopup`). Nhiệm vụ ngày tự làm mới theo ngày: thanh tẩy 15 con chiên, thu 250 vàng, cử 2 lượt nhân vật ra bãi (AFK cũng tính tiến độ). Thánh tích mở bằng `Cổ vật thánh` (`ancient_relic`, rơi ở Bãi 2/3), cộng vĩnh viễn chỉ số cho mọi nhân vật; đủ 3 món mỗi bộ thì kích hoạt thưởng bộ.
- **Mở khóa bãi:** Bãi 2 cần Chính điện Lv.2, Bãi 3 cần Chính điện Lv.3 (`unlock_church_level` trong `zones.json`).
- **Lưu nhiệm vụ & thánh tích:** nằm trong `meta` của save (`meta.relics` là mảng id, `meta.quests` gồm `day`/`progress`/`claimed`), nên save vẫn giữ đúng 5 key gốc.
- **Xuất APK:** preset Android có sẵn trong `export_presets.cfg`; xem `ANDROID_BUILD.md`.
- **State Machine (`scripts/characters/`):** `IDLE` → `MOVE_TO_ZONE` → `CHASE_ATTACK` → `COLLECT_LOOT` → `RETURN_TO_CHURCH` → `REST`, thêm `FLEE` khi HP ≤ 35%. Quái cũng đuổi và đánh NPC nhưng bị giữ trong bãi.
- **Cấp & sao:** thanh tẩy quái nhận EXP → đủ 100% lên cấp → Lv.100 thăng sao (tối đa 7 sao).
- **Kỹ năng:** 3 class × 3 tầng × 3 nhánh, tốn điểm kỹ năng; mở popup từ nút `Kỹ năng` trong ô nhân vật.
- **AFK:** `scripts/core/afk_progress.gd` — mô phỏng lúc tắt app (tối đa 12 giờ) và tua thời gian trong `Thêm → AFK`.
- **Thanh thông số cố định:** dưới tiêu đề hiện `AFK hh:mm:ss • +Vàng/Tín ngưỡng mỗi giờ • Tốc độ • Tự động`.
- **Focus NPC:** bấm `Focus` trong dashboard hoặc chạm nhân vật trên bản đồ để theo dõi (viền vàng + tự chuyển khu).
- **Managers (`scripts/managers/`):** `InventoryManager`, `WaveSpawner`, `ZoneManager`.
- **UI & Scene (`scenes/` + `scripts/ui/`):** `ChurchView` (5 khối công trình + sàn nghỉ), `ZoneView` (dùng chung cho Bãi 1/2/3), `DispatchPopup` (lưới ô 2 cột), `InventoryPopup` (4 tab: Trang bị/Thuốc/Thu thập/Đặc biệt), `OptionPopup` (bottom-sheet gọn, tab Cài đặt/AFK), `SkillPopup` (tab theo tầng), `CollectionPopup` (tab Nhiệm vụ/Thánh tích), `MainController`. Nút hành động nằm ở thanh đáy: `Nhân vật` / `Túi đồ` / `Thêm ...` + tab khu. Mọi popup dùng chung `TabStrip` (`scripts/ui/tab_strip.gd`) và `DragScroll` (`scripts/ui/drag_scroll.gd`).

## Lưu ý tài nguyên riêng
- Thư mục `local_assets/` đã được đưa vào `.gitignore` và tuyệt đối **không commit** lên Git.
- Game tự fallback về placeholder `ColorRect` khi không có sprite/SFX trong `local_assets/`.
