# Hướng dẫn Build APK Android & Tích hợp `local_assets/`

## 1. Cấu hình Godot 4.3 Export Android
1. Mở project bằng **Godot 4.3+** (renderer đã đặt sẵn `mobile`, màn hình dọc `1080×1920`).
2. Vào **Editor → Manage Export Templates** và tải template đúng phiên bản Godot.
3. Cài **Android SDK / OpenJDK 17** và khai báo đường dẫn tại **Editor → Editor Settings → Export → Android**.
4. Repo đã có sẵn `export_presets.cfg` với preset **Android**: `arm64-v8a`, `package/unique_name = com.personal.sanctuarytycoon`, `package/name = Sanctuary Tycoon`, không xin quyền Internet (game chạy offline 100%), xuất ra `build/SanctuaryTycoon.apk` (thư mục `build/` đã nằm trong `.gitignore`). Không cần tạo preset mới.
   - Hướng màn hình dọc đã đặt trong `project.godot` (`window/handheld/orientation=1`).
   - Lần đầu xuất, khai báo debug keystore tại **Editor Settings → Export → Android**.
5. Nhấn **Export Project…** (hoặc chạy `godot --headless --export-debug "Android" build/SanctuaryTycoon.apk`).
   - Bản `--export-debug` chỉ cần debug keystore ở Bước 4.
   - Lệnh `--export-release "Android"` cần **release keystore**: khai báo `keystore/release`, `keystore/release_user`, `keystore/release_password` trong `export_presets.cfg` (hoặc nhập ở Project → Export → Android → Keystore). Nếu không có, Godot báo `Could not find keystore, unable to export.`
6. Biểu tượng app chưa có trong repo (trường launcher icon để trống). Thêm ảnh 192×192 tại **Project → Export → Android → Launcher Icons** nếu muốn APK có icon riêng.

## 2. Đặt tài nguyên riêng (`local_assets/`)
> Không commit nội dung trong `local_assets/` lên Git.

Autoload `LocalAssetLoader` tự tìm asset theo thứ tự:
1. Trên máy Android: `user://local_assets/` (thường là `Android/data/<package_name>/files/local_assets/`)
2. Khi chạy trong Godot Editor: `res://local_assets/`

### Đường dẫn file hỗ trợ
- Sprite (`.png`, tự scale giữ tỉ lệ và tự thay thế ô màu placeholder):
  - `sprites/nun.png`
  - `sprites/saint.png`
  - `sprites/priest.png`
  - `sprites/believer.png`
- Âm thanh SFX (`.ogg` hoặc `.mp3`):
  - `audio/purify.ogg` (hoặc `.mp3`)
  - `audio/loot.ogg` (hoặc `.mp3`)

Nếu thiếu bất kỳ file nào, game vẫn chạy bình thường với hình khối placeholder và im lặng an toàn.

## 3. Checklist smoke-test trên máy Android thật
- [ ] Khởi động game thấy Nhà thờ, Nữ tu `nun_01`, Vàng `100`; thanh đáy có `Nhân vật` / `Túi đồ` / `Thêm ...` và tab `Nhà thờ` / `Bãi 1` / `Bãi 2 (khóa)` / `Bãi 3 (khóa)` (tab khóa không bấm được); Nhà thờ có 2 nút `Nâng cấp công trình` / `Tuyển nhân vật`.
- [ ] Bấm **Nhân vật** → cử `nun_01` ra **Bãi 1** → tab hiển thị `Bãi 1 (1)`; nút `Bãi 2`/`Bãi 3` hiện `(khóa)` và bị vô hiệu.
- [ ] Quan sát vòng lặp `MOVE_TO_ZONE → CHASE_ATTACK → COLLECT_LOOT → RETURN_TO_CHURCH → REST` và floating text `+V +TN +NL`; bệnh nhân tự đi và bỏ chạy khi bị đuổi.
- [ ] Bấm **Nâng cấp công trình** → nâng **Chính điện** lên Lv.2 → toast báo `Mở khóa Bãi 2!`, tab `Bãi 2` hết `(khóa)`; lên Lv.3 → mở `Bãi 3`.
- [ ] Bấm **Thêm ...**: đổi tốc độ `1x ↔ 2x`, bật/tắt SFX, bật/tắt `Tự động ra bãi`, bấm `Lưu tiến trình`.
- [ ] Mở **Túi đồ**: bán vật phẩm, dùng `Thảo mộc ban phước`, trang bị & **Tháo (Unequip)** trang bị; thấy dòng `Đang trang bị bởi: ...` ghi rõ nhân vật; trang bị `Nến thánh` thấy `Thanh tẩy` tăng thêm 2.
- [ ] Đưa app xuống nền rồi mở lại để xác nhận autosave JSON giữ nguyên tiến trình.
