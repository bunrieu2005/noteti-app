---
name: noteti-promo-design
description: Làm ảnh giới thiệu / đăng bài (Facebook, Instagram, store listing) cho app Nòte Tí (noteti) theo bộ nhận diện dễ thương đã chốt — nền kem chấm bi, viền nét đứt, chữ đen đậm nghiêng, mascot Nò, ảnh chụp thật từ app. Dùng khi người dùng muốn tạo/sửa ảnh quảng bá, poster tính năng, ảnh "coming soon", ảnh cho page của app.
---

# Nòte Tí — thiết kế ảnh giới thiệu

Bộ nhận diện lấy từ ảnh đại diện page: nền kem `#fff3ee`, vòng nét đứt màu be,
chữ **NÒTE TÍ** đen đậm nghiêng, mascot **Nò** (bé tóc nâu cầm bút chì vàng,
ôm quyển vở xanh). Xem 2 ảnh mẫu đã được duyệt trong `examples/*.png` trước khi làm.

## Cấu trúc skill

| Đường dẫn | Nội dung |
|---|---|
| `style.css` | Nguồn chuẩn của token màu, font, khối dùng chung |
| `templates/post.html` | Khung trống có chú thích, chỗ cần thay là `[[...]]` |
| `examples/` | 3 ảnh đã duyệt (HTML + PNG): `01-cac-khoi` (Khối lập trình), `02-bang-trang` (bảng trắng / Coming soon), `03-nhan-vat` (Nhân vật khi đăng nhập) |
| `assets/mascot.png` | Mascot Nò, nền trong suốt (cắt từ avatar) |
| `assets/*.png` | Ảnh chụp app dùng trong ví dụ |
| `scripts/render.py` | HTML → PNG 1080×1350 bằng Chrome/Edge headless |
| `scripts/grab.py` | Chụp nội dung cửa sổ app `noteti` (kể cả khi bị che) |
| `scripts/click.py`, `hover.py` | Gửi click / rê chuột vào nút của app mà không chiếm chuột thật |
| `scripts/cut_mascot.py` | Tách mascot từ ảnh avatar (flood-fill nền kem) |
| `scripts/smart_shape_demo_test.dart` | Ảnh trước/sau "nắn nét" bằng code thật của app |

## Quy trình

1. Workspace là `promo/` ở gốc repo: `promo/posts/*.html`, `promo/assets/`,
   `promo/out/`, `promo/shots/` (ảnh chụp thô). Đầu phiên luôn chép
   `style.css` → `promo/style.css` và `assets/mascot.png` → `promo/assets/`
   để dùng bản mới nhất.
2. Lấy nội dung từ **ảnh chụp thật của app**, không vẽ minh họa giả
   (người dùng đã yêu cầu như vậy). Xem mục "Chụp app" bên dưới.
3. Copy `templates/post.html` (hoặc 1 file trong `examples/`) vào `promo/posts/`, rồi sửa nội dung.
4. Render: `python .claude/skills/noteti-promo-design/scripts/render.py promo/posts`
5. **Luôn mở PNG ra xem lại**: kiểm tra chữ có đè nhau không, có bị cắt không,
   bong bóng thoại có đè lên ảnh không. Sửa và render lại tới khi sạch.

## Token thiết kế

- **Khổ ảnh**: 1080×1350 (4:5). Lề trái/phải 64px.
- **Màu**: nền `--bg #fff3ee`, chấm lưới `#ead8c4` (cách nhau 40px), giấy `--paper #fffdfb`,
  nét đứt `--dash #e2cdb0`, mực `--ink #1d1a17`, chữ phụ `--soft #7a6553`.
  Màu nhấn pastel: vàng `--yellow-l #fbe9a0`, xanh `#dbe8fa`, hồng `#fbe0dc` / `--pink #f6c6c0`, xanh lá `#d9f0e1`.
- **Font** (có sẵn trên Windows, hỗ trợ tiếng Việt):
  - Tiêu đề: Segoe UI 900 *italic*, 84px, line-height 1.08. Dòng 2 bọc trong `.mark` để có nền highlight vàng.
  - Câu phụ, bong bóng thoại, chú thích: `.hand` = Segoe Print.
  - Thân: Segoe UI 700–800.
- **Khối dùng chung**:
  - `.brand`: chip "NÒTE TÍ" viền nét đứt, đặt ở góc trên trái.
  - `.page`: chip chủ đề ở góc phải. `.page.stamp` là con dấu hồng, nghiêng (vd "🚀 Coming soon").
  - `.shot`: thẻ giấy viền nét đứt bo 36px, chứa ảnh chụp app.
  - `.tag`: nhãn viền đen 4px, nền pastel, đè lên mép trên của thẻ.
  - `.pola`: ảnh polaroid viền đen, xoay ±6–7°, có bóng nâu. Phần tử nằm cuối trong DOM sẽ ở trên cùng.
  - `.feats`: danh sách có số tròn viền đen, mỗi số một màu pastel. Tối đa 4 ý.
  - `.chip`: chip liệt kê nhỏ, viền be.
  - Mascot Nò ở góc dưới phải, rộng khoảng 215–230px, kèm `.bubble.tail-down` (Segoe Print, 23px).
  - `.foot`: "noteti · bảng trắng vẽ tay cho học & dạy". **Bỏ đi khi danh sách dài hơn 3 ý** để không bị đè.

## Giọng văn (đã được người dùng chốt)

- Tiếng Việt, xưng **cậu/tớ**, vui, teen: "siu", "~", "✨", ":-)".
- Mascot tên là **Nò**, ví dụ "Nò giữ bài cho cậu!". Không gọi mascot là "Tí".
- Phải nói rõ app là **bảng trắng / whiteboard**. Ví dụ đã duyệt: "Bảng trắng siu xinh, viết gì cũng vui" / "Chiếc whiteboard nhỏ cho cả học lẫn dạy~ ✨".
- **Không** ghi "không cần mạng" hay "không cần tài khoản" (sai với sản phẩm).
- Gọi là "Toán học" (THPT), không viết "Hình học".
- Các ý người dùng đã viết sẵn: "Giao diện nhiều meme dễ thương", "Viết viết, xóa xóa :-)",
  "Tích hợp Toán học sẵn với chương trình THPT", "Tích hợp để mô tả Thuật toán cho lập trình".
- Chỉ nêu tính năng có thật trong code: khối code C/C++/Python có tô màu; các mô phỏng mảng, bảng 2 chiều/QHĐ,
  ngăn xếp/hàng đợi, danh sách liên kết, cây nhị phân, đồ thị; nắn nét; kẻ khung thành mảng; nhiều trang;
  chèn ảnh; 3 theme Pastel Retro / Minimal Light / Minimal Dark; tự lưu nháp; file `.noteti`; xuất PNG;
  **Nhân vật** (Nam/Nữ, 3 dáng, Mặt/Tóc/Áo/Quần-váy/Giày dép/Phụ kiện, Gợi ý set).
  Đăng nhập / mở khóa đồ premium **chưa có** (`CharacterConfig.characterUnlockEnabled = false`), nên khi nói tới đăng nhập phải gắn con dấu "Coming soon".
- **Nhân vật = đồ trang trí cho bảng thêm xinh.** Không giới thiệu là "nói chuyện" và không đưa bong bóng thoại vào ảnh.
  Gọi là "nhân vật", **không gọi là "bé"**. Ví dụ đã duyệt: tiêu đề "Giới thiệu tính năng / Nhân vật trang trí"
  (ảnh tính năng nên mở đầu bằng "Giới thiệu tính năng …"; dài thì hạ h1 xuống 76px), dòng phụ "Đăng nhập là thả lên bảng cho xinh~ ✨",
  nhãn "Thả lên bảng, trang trí cho xinh".
- **Ảnh bảng phải có chữ ghi chú** để người xem nhận ra đây là bảng note. Ví dụ: một trang ôn Toán, nhân vật đứng ở các góc.
  Ghi chú dùng `font-family: 'Segoe Print'`: trên Windows app vẽ chữ "viết tay" bằng chính font này
  (Patrick Hand chưa được đóng gói). Dùng màu bút của app: đen `#1d1a17`, xanh `#1e88e5`, đỏ `#e53935`.
  Xem `.note` trong `examples/03-nhan-vat.html`.

## Chụp app (Windows, app Flutter đang chạy, tiêu đề cửa sổ là `noteti`)

- **Bảng của người dùng là dữ liệu thật.** Trước khi thao tác, sao lưu
  `%APPDATA%/com.noteti/noteti/autosave.noteti` vào `promo/backup/`. Không mở file khác đè lên bảng,
  không xóa nội dung. Trang thêm vào để thử phải xóa đi sau khi xong.
- Nếu app đang thu nhỏ thì phải khôi phục (`ShowWindow(h, 9)`), vì cửa sổ thu nhỏ chụp ra ảnh trống.
  Phóng cửa sổ lên khoảng 1456×968 để nội dung lớn và đủ.
- `grab.py out.png` dùng PrintWindow(PW_RENDERFULLCONTENT), chụp được cả khi app bị VS Code che.
- `click.py X Y` (tọa độ client) bấm được các nút, menu, trang (Trang 1/2/+, Theme, Nắn nét, công cụ).
  Sau đó gọi `hover.py` ra chỗ trống để tắt tooltip rồi mới chụp.
- **Kéo chuột giả không vẽ được nét**: Flutter coi đó là cử chỉ chạm và dùng để cuộn.
  Cũng **đừng dùng SendInput để chiếm chuột thật**, vì người dùng có thể đang dùng máy.
  Muốn có ảnh nét vẽ hoặc nắn hình thì chạy `scripts/smart_shape_demo_test.dart`
  (dùng DrawingController và PngExporter thật). Trong `flutter test` chữ hiện thành ô vuông,
  nên để `showIndices: false` và không đưa chữ vào ảnh.
- Theme Minimal có thanh công cụ nổi; nút đổi theme là biểu tượng bảng màu ở cuối thanh.
- Hỏi người dùng trước các thao tác lớn trên app. Họ có thể chỉ muốn dùng trang có sẵn
  (trang 1: đề và lời giải, trang 2: code và mảng).
