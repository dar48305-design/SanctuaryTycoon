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
- [x] Mở khóa bãi theo cấp Chính điện: Bãi 2 cần Chính điện Lv.2, Bãi 3 cần Lv.3 (`unlock_church_level` trong `data/zones.json`; `GameManager._refresh_unlocked_zones()`). Tab khóa hiện `Bãi N (khóa)` và bị vô hiệu ở `BottomNavBar` + `DispatchPopup`; nâng cấp mở khóa có báo trong toast. Save vẫn giữ đúng 5 key; khi tải lại, bãi mở lại theo cấp Chính điện đã lưu.
- [x] Sửa hiệu ứng `purify_bonus`: `Nến thánh` (`holy_candle`) chuyển sang loại `equipment`; `get_character_effective_stats()` cộng `purify_bonus` trực tiếp vào `purify_power` sau nhân hệ số.
- [x] Giá nâng cấp riêng cho từng công trình (`BUILDING_UPGRADE_CONFIG` trong `game_manager.gd`): Chính điện 80/320/720 V, Bệnh xá 60/240/540 V, Bàn thờ 100/400/900 V; nguyên liệu 2/1/3 mỗi cấp. Phần thưởng nguyên liệu của Con chiên lấy từ `classes.json` (`reward_materials`) thay vì ghi cứng.
- [x] Bỏ lời gọi trùng `on_zone_assigned` trong `ZoneManager.assign_character_zone` (đã được `sync_roster()` xử lý qua tín hiệu `characters_changed`).
- [x] Thêm `export_presets.cfg` (preset **Android**, `arm64-v8a`, offline, xuất `build/SanctuaryTycoon.apk`), bỏ `export_presets.cfg` khỏi `.gitignore`, thêm `LICENSE` (MIT).
- [x] Kiểm tra lại bằng Godot 4.3 headless sau khi sửa: import và chạy `main.tscn` 240 frame — không lỗi; smoke-test 22 mục cho mở khóa bãi, giá nâng cấp, `purify_bonus`, save/load — **22/22 đạt**. Godot nhận preset Android (chỉ thiếu export template/Android SDK/keystore trên máy kiểm tra).

- [x] Xuất APK Android (bản debug) theo `ANDROID_BUILD.md`: Godot 4.3.stable headless + JDK 17 + Android SDK 34 (build-tools 34.0.0, platform 34) + export template Android 4.3.stable + debug keystore. Kết quả `build/SanctuaryTycoon.apk` (24 MB, đã ký debug, `apksigner verify` đạt). Kiểm tra gói bằng `aapt2`: package `com.personal.sanctuarytycoon`, versionName `1.0`, nhãn `Sanctuary Tycoon`, `minSdk 21`, `targetSdk 34`, chỉ `arm64-v8a`, màn hình dọc (`screenOrientation=1`), không có quyền nào (không Internet), có PCK + `data/*.json` + scene bên trong.
- [x] Lệnh `--export-release "Android"` báo `Could not find keystore, unable to export.` khi chưa khai báo release keystore (đã ghi chú vào `ANDROID_BUILD.md`). Cảnh báo `No project icon specified` vẫn còn (thuộc backlog biểu tượng app).
- [x] Kiểm tra giao diện ở kích thước `1080×1920` (khung dọc) bằng bản chạy Godot trên nhân Linux có Xvfb + Vulkan phần mềm (lavapipe), kịch bản tự động bấm bằng sự kiện chuột thật và chụp 15 ảnh màn hình:
  - Bố cục: mọi nút/nhãn của HUD, thanh tab, ChurchView, Zone 1/2/3, popup Điều phối và Túi đồ nằm trong khung `1080×1920`, không tràn chữ (`fit=OK`), không cắt dòng. Tiêu đề Bãi 2 dài sát mép nhưng vẫn đủ chỗ.
  - Nhãn khóa: thanh tab hiện `Bãi 2 (khóa)`/`Bãi 3 (khóa)` màu mờ và bị vô hiệu; bấm thử vào tab khóa không đổi khu, không hiện toast. Popup Điều phối cũng hiện `(khóa)` và vô hiệu. Nâng cấp Chính điện Lv.2/Lv.3: toast `Mở khóa Bãi 2!/Bãi 3!`, tab hết `(khóa)` và bấm được.
  - Luồng nghỉ: điều `nun_01` ra Bãi 1 → tab hiện `Bãi 1 (1)` → chạy đủ vòng `MOVE_TO_ZONE → PURIFY → COLLECT_LOOT → RETURN_TO_CHURCH → REST`; loot `+15V +8TN +1NL (+1 đồ)`, Vàng 100 → 160; nhân vật về Nhà thờ hiện `REST`, thanh thể lực hồi dần (5.9 → 19); hết nghỉ tự quay lại bãi.
  - Lưu/nền/mở lại: bấm `Lưu` hiện `Đã lưu!`; tín hiệu xuống nền `APPLICATION_FOCUS_OUT`/`APPLICATION_PAUSED` tự ghi save (không cần bấm Lưu); tải lại giữ đúng Vàng, cấp Nhà thờ, bãi mở khóa; save JSON đúng 5 key.
- [x] Sửa 2 lỗi phát hiện khi test:
  - Ký tự `✓`, `★`, `→` không có trong font mặc định nên hiện thành ô vuông: đổi sang `•` (khu hiện tại), `>` (khu gợi ý), tiêu đề `Điều phối nhân vật — Bãi N`, toast `Đã điều X sang bãi`, nút lưu `Đã lưu!`. Quét toàn bộ chữ hiển thị ở 4 màn hình: không còn ký tự thiếu.
  - Popup Điều phối dựng lại danh sách mỗi 0,45 giây nên nút bị xóa khi ngón tay đang nhấn: giữ 0,75 giây rồi thả thì không điều phối được. Đã sửa: tạm dừng dựng lại khi đang nhấn nút; test lại giữ 0,75 giây điều phối thành công.
- [ ] Chạy APK trên **máy Android thật hoặc emulator** (CHƯA LÀM ĐƯỢC): máy kiểm tra không có `/dev/kvm`, chỉ 2 CPU/4 GB RAM, không cài được emulator Android. Vì vậy chưa xác minh: cài đặt/chạy thật trên ART, cảm ứng đa điểm, vùng an toàn tai thỏ/thanh trạng thái, âm thanh, hiệu năng và autosave khi Android thật đưa app xuống nền.

- [x] Làm lại UI theo yêu cầu (dời hết nút xuống đáy, gom chức năng phụ vào menu):
  - Bỏ thanh nút phía trên `QuickActionBar`. Thanh đáy giờ gồm: hàng hành động `Nhân vật` / `Túi đồ` / `Thêm ...` và hàng tab `Nhà thờ` / `Bãi 1..3`. Bỏ nút điều phối riêng trong `ZoneView` (dùng nút `Nhân vật` chung, tự gợi ý bãi đang mở).
  - `ChurchView` gọn còn 2 nút đáy `Nâng cấp công trình` và `Tuyển nhân vật`; bấm vào mở popup danh sách (`OptionPopup`).
  - `OptionPopup` (mới: `scenes/ui/option_popup.tscn`, `scripts/ui/option_popup.gd`) là menu phụ dùng chung. Menu `Thêm ...` gồm: Tốc độ game 1x/2x, Âm thanh SFX Bật/Tắt, Tự động ra bãi Bật/Tắt (nhân vật đủ thể lực tự ra bãi ít người nhất, kiểu Evil Hunter Tycoon), Lưu tiến trình.
- [x] Hiển thị ai đang trang bị vật phẩm:
  - Túi đồ: tiêu đề ghi rõ `Nữ tu (nun_01) đang trang bị (1/3):`; dòng trang bị có `[nun_01 đang dùng]`; thẻ vật phẩm trong túi có dòng `Đang trang bị bởi: Nữ tu (nun_01)`; toast khi mặc/tháo ghi rõ nhân vật.
  - Popup Nhân vật: mỗi thẻ hiện `Đang trang bị: ...` tên vật phẩm.
- [x] Nhiều avatar cho nữ tu và nhiều loại bệnh nhân:
  - `CharacterBase.get_avatar_palette()`: 6 bộ màu (thân + khăn che đầu) cho Nữ tu, 3 cho Thánh nữ, 3 cho Linh mục; mỗi id nhân vật nhận một bộ cố định. Popup Nhân vật có ô avatar nhỏ cùng màu.
  - `BelieverEntity`: 4 loại bệnh nhân bị xâm lấn (`Bị xâm lấn`, `Cuồng loạn`, `Bóng tối`, `Lạc lối`) với màu, huy hiệu, HP/thưởng/tốc độ khác nhau; bãi càng cao càng mở nhiều loại.
- [x] Thêm cơ chế đuổi theo tấn công cho nữ tu (tham khảo Evil Hunter Tycoon):
  - Bệnh nhân tự đi lang thang và bỏ chạy khi nhân vật lại gần (`ZoneManager._update_believer_ai`, `BelieverEntity.advance`).
  - Thay state `PURIFY` bằng `CHASE_ATTACK` (`scripts/characters/state_chase_attack.gd`): nhân vật đuổi theo mục tiêu đang di chuyển (tốc độ 1.18x) và đánh khi vào tầm; hết mục tiêu thì nhặt đồ/về bãi. Đã xóa `state_purify.gd`.
- [x] Kiểm tra sau khi sửa: Godot 4.3 headless import + chạy `main.tscn` 240 frame — không lỗi. Smoke-test mới: **25/25 đạt** (layout/nút, popup Nâng cấp/Tuyển/Thêm, nâng cấp qua menu mở khóa Bãi 2, avatar khác nhau theo id, nhiều loại bệnh nhân, dòng người trang bị trong Túi đồ, vào `CHASE_ATTACK` rồi `COLLECT_LOOT`, bệnh nhân di chuyển, save 5 key). Render lại 1080×1920 bằng Xvfb: 7 ảnh (`shots/v2/`), mọi nút/nhãn nằm trong khung (`bad=0`).
- [x] Xuất lại APK debug `build/SanctuaryTycoon.apk` sau thay đổi UI/gameplay (cùng toolchain JDK 17 + Android SDK 34) và chia sẻ link tải mới cho người dùng.

## Đang làm dở
- Chưa có.

## Bước tiếp theo duy nhất
- Cài `build/SanctuaryTycoon.apk` lên máy Android thật (bật "Cài từ nguồn không rõ") rồi chạy checklist trong `ANDROID_BUILD.md` mục 3, đặc biệt: tai thỏ/thanh trạng thái, cảm ứng thật, âm thanh, đưa app xuống nền rồi mở lại.

## Bàn giao nhanh cho Agent kế tiếp
- **Thứ tự autoload (`project.godot`):** `DataLoader` → `SaveManager` → `GameManager` → `LocalAssetLoader`.
- **Save JSON (`user://save_data.json`):** giữ nguyên 5 key theo `PLAN.md` (`resources`, `church_level`, `characters`, `inventory`, `unlocked_zones`). `unlocked_zones` được tính lại từ cấp Chính điện mỗi lần tạo game mới hoặc tải save.
- **Mở khóa bãi:** sửa `unlock_church_level` / `unlocked_by_default` trong `data/zones.json`; mọi chỗ kiểm tra qua `GameManager.is_zone_unlocked()`.
- **Hiệu ứng trang bị:** khóa nào trùng tên chỉ số (`purify_power`, `max_stamina`, `rest_rate`, `buff_multiplier`) được cộng thẳng; `purify_bonus` cộng vào `purify_power` sau nhân hệ số.
- **UI đáy:** `SafeLayout/ActionBar` (`BtnCharacters`, `BtnInventory`, `BtnMore`) và `SafeLayout/BottomNavBar`; menu phụ dùng chung qua `OptionPopup` + `MainController._open_options(title, options, callback)`.
- **Đã xác nhận bằng Godot 4.3 headless:** không có lỗi parse/runtime ở luồng chính. Chỉ còn phần kiểm tra trực quan/cảm ứng (VM không có màn hình GUI/Android emulator).
- **Backlog tùy chọn:** thêm hộp thoại Reset Save, biểu tượng app 192×192, thêm art/SFX riêng vào `local_assets/` (không commit lên Git), tinh chỉnh cân bằng `data/*.json`.
