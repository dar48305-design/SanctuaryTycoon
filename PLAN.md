# Sanctuary Tycoon — Plan Tổng

## 1. Tổng quan
- **Thể loại:** Tycoon quản lý nhà thờ 2D, chơi đơn offline trên Android (cơ chế tương tự *Evil Hunter Tycoon*).
- **Engine:** Godot 4 (GDScript), xuất APK trực tiếp để cài trên Android.
- **Định hướng nội dung:** Game 18+ cá nhân; phần code và repo chỉ quản lý hệ thống gameplay, khung UI và placeholder. Toàn bộ art/asset nhạy cảm được lưu cục bộ trong `local_assets/`.

## 2. Lớp nhân vật (4 nhóm chính)
- **Nun (Nữ tu):** Cân bằng, thanh tẩy ổn định, tốc độ di chuyển nhanh.
- **Saint (Thánh nữ):** Sức mạnh thanh tẩy cao, diện rộng/hỗ trợ, hồi phục tốt.
- **Priest (Linh mục):** Buff chỉ số, quản lý/tăng hiệu suất trong nhà thờ hoặc hỗ trợ phòng tuyến.
- **Believer (Con chiên):** Đối tượng bị quái xâm lấn tại các bãi; sau khi được thanh tẩy sẽ mang lại tài nguyên/tín ngưỡng/vật phẩm.

## 3. Khu vực & Vòng lặp cốt lõi (Core Loop)
- **4 khu vực UI:**
  1. **Nhà thờ (Church):** Hồi thể lực, nâng cấp công trình/kỹ năng, trang bị và quản lý danh sách nhân vật.
  2. **Bãi 1 (Zone 1):** Cấp thấp — quái yếu, rơi item cơ bản.
  3. **Bãi 2 (Zone 2):** Cấp trung — mật độ cao hơn, rơi nguyên liệu nâng cấp.
  4. **Bãi 3 (Zone 3):** Cấp cao — quái mạnh, rơi item hiếm.
- **Vòng lặp gameplay:**
  - Con chiên bị quái xâm lấn xuất hiện theo wave tại 3 bãi.
  - Người chơi điều phối Nun / Thánh nữ / Linh mục đến từng bãi cụ thể.
  - Nhân vật chạy State Machine: `IDLE` → `MOVE_TO_ZONE` → `CHASE_ATTACK` → `COLLECT_LOOT` → `RETURN_TO_CHURCH` → `REST`.
  - Nhận item rơi ra → nâng cấp nhân vật và nhà thờ → mở khóa hiệu suất cao hơn ở các bãi sâu.

## 4. Kiến trúc thư mục
- `scenes/main/`: Scene gốc và camera/chuyển khu vực.
- `scenes/church/`: Khu nhà thờ và các điểm hồi phục/nâng cấp.
- `scenes/zones/`: Scene dùng chung cho 3 bãi (truyền ID bãi 1, 2, 3).
- `scenes/characters/`: Prefab nhân vật (dùng placeholder hình khối + thanh HP/Stamina).
- `scenes/ui/`: HUD, popup điều phối, túi đồ, bảng nâng cấp.
- `scripts/core/`: `game_manager.gd`, `save_manager.gd`, `data_loader.gd`.
- `scripts/characters/`: `character_base.gd`, `state_machine.gd` và các state rời.
- `scripts/managers/`: `zone_manager.gd`, `wave_spawner.gd`, `inventory_manager.gd`.
- `data/`: `classes.json`, `zones.json`, `items.json`.

## 5. Định dạng Save Local (JSON)
Lưu tại `user://save_data.json`:
- `resources`: vàng/tín ngưỡng, vật liệu cơ bản.
- `church_level`: cấp độ nhà thờ và các công trình phụ.
- `characters`: danh sách id, class, level, stats, current_zone, stamina, equipped_items.
- `inventory`: danh sách `{ item_id: quantity }`.
- `unlocked_zones`: `[1, 2, 3]`.

## 6. Lộ trình MVP
- **Phase 1 — Core Loop (Tuần 1):** Khung scene 4 khu vực, 1 bãi hoạt động, spawn con chiên bị xâm lấn, điều phối 1 nhân vật đi thanh tẩy, rơi đồ, tự quay về nhà thờ hồi stamina.
- **Phase 2 — Đủ 3 bãi & 4 class (Tuần 2):** Nhân bản 3 bãi qua config JSON, thêm chỉ số riêng cho Nun/Saint/Priest, bảng nâng cấp cơ bản.
- **Phase 3 — UI Mobile & Save/Load (Tuần 3):** Hoàn thiện chuyển khu vực mượt trên điện thoại, popup điều phối nhanh, túi đồ, lưu/tải JSON tự động.
- **Phase 4 — Tích hợp Art & Build APK (Tuần 4):** Đọc asset từ `local_assets/`, thêm hiệu ứng đơn giản (tween/particle), SFX cơ bản và xuất APK test trên máy Android thật.
