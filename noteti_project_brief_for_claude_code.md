# Noteti — Project Brief & Architecture Guide

> **Mục tiêu tài liệu:** Cung cấp bối cảnh sản phẩm, định hướng kỹ thuật và các quy tắc tối ưu/giảm nhẹ (lean tricks) để AI coding agent (Claude Code) hiểu đúng triết lý của **noteti** và triển khai code sạch, gọn, không phình to ngay từ ngày đầu.

---

## 1. Tổng quan sản phẩm
* **Tên ứng dụng:** `noteti`
* **Loại ứng dụng:** Whiteboard / Ghi chú vẽ tay tối giản, ưu tiên phục vụ giảng dạy, giải bài tập và minh họa thuật toán/lập trình.
* **Đối tượng:** Tất cả mọi người, làm việc độc lập (solo / offline-first).
* **Định vị cốt lõi (USP):**
  * **Mở lên là viết (Zero friction):** Không đăng nhập, không popup quảng cáo, không nhồi tính năng AI.
  * **Gọn nhẹ & Đẹp:** Giao diện tối giản, nền bảng rộng tối đa, phản hồi nhanh, độ trễ bút thấp.
  * **Vẽ tay thông minh bằng toán học thuần (No AI):** Tự làm mượt nét vẽ và nhận diện/nắn hình khối bằng thuật toán hình học thuần (ví dụ: vẽ tay khung chữ nhật kèm các vạch dọc cắt ngang → tự gộp và nắn thành đối tượng `Array` đều đẹp).

---

## 2. Lộ trình nền tảng (Cross-platform Strategy)
* **Framework:** **Flutter** (Dart) — giữ 1 codebase duy nhất cho tất cả nền tảng.
* **Giai đoạn 1 (Hiện tại):** Tập trung **Windows** (`flutter create --platforms=windows noteti`) để phát triển nhanh và nhẹ máy.
* **Giai đoạn 2 (Tương lai):** Mở rộng sang **Android** (`flutter create --platforms=android .`) và sau đó là **iOS/iPadOS** mà không phải viết lại phần lõi.
* **Mục tiêu phân phối:** Microsoft Store (Windows), CH Play (Android), App Store (iOS/iPadOS).

---

## 3. Phạm vi tính năng MVP
1. **Công cụ vẽ cốt lõi:**
   * **Bút vẽ tay:** Hỗ trợ chuột và bút cảm ứng (stylus), chọn nhanh vài màu cơ bản + độ dày nét, tự làm mượt đường cong.
   * **Tẩy:** Ưu tiên tẩy theo nét (*stroke eraser*).
   * **Văn bản (Text):** Nhấn bất kỳ vị trí nào trên canvas để gõ chữ rõ nét.
   * **Hình khối cơ bản:** Đường thẳng, hình chữ nhật/vuông, hình tròn/elip, mũi tên.
2. **Hỗ trợ bút cảm ứng (Stylus-ready):**
   * Đọc `PointerDeviceKind` (`stylus`, `invertedStylus`, `touch`, `mouse`) và `pressure` ngay từ đầu.
   * Chừa sẵn cơ chế *palm rejection* (khi phát hiện stylus thì chỉ nhận nét từ bút, ngón tay dùng để cuộn/zoom).
3. **Nền bảng & Tiện ích:**
   * Nền trơn / lưới chấm (dot grid) / ô vuông (square grid).
   * Chế độ Sáng / Tối (Light / Dark mode).
   * Undo / Redo.
4. **Tính năng điểm nhấn — Nắn nét thông minh (Smart Shape, No AI):**
   * Thao tác **vẽ rồi giữ yên bút cuối nét** (Draw & Hold ~0.3–0.5s) để nắn nét thành hình thẳng/chữ nhật/tròn chuẩn.
   * **Array Recognition:** Khi kẻ các vạch dọc cắt qua khung chữ nhật nằm ngang, tự động gộp thành đối tượng `Array` (căn thẳng vạch, chia đều ô, có thể kéo giãn hoặc thêm ô).
5. **Lưu trữ & Xuất file:**
   * Offline-first: lưu dữ liệu cục bộ dạng **vector JSON**.
   * Xuất ảnh PNG (sau này mở rộng SVG/PDF).

---

## 4. Kiến trúc thư mục đề xuất
Thiết kế tách biệt hoàn toàn logic toán học, dữ liệu và giao diện để dễ bảo trì và giữ lại 80–90% code khi chuyển sang Android/iOS:

```text
lib/
├── main.dart
├── models/          # Cấu trúc dữ liệu vector thuần (Stroke, Shape, TextNode, ArrayNode, Document)
├── geometry/        # Thuật toán thuần Dart (không phụ thuộc Flutter UI):
│                    # làm mượt nét (Chaikin/Bézier), RDP simplification, nắn hình, nhận diện Array
├── canvas/          # CustomPainter, Gesture/Pointer listener, camera pan/zoom, hit-testing
├── storage/         # Lưu/mở file JSON cục bộ (dùng path_provider) & xuất ảnh PNG
└── ui/              # Thanh công cụ nổi tối giản, bảng chọn màu/nét, theme Sáng/Tối
```

---

## 5. Các "trick" để giữ app nhẹ & dễ mở rộng

### A. Trick tối ưu hiệu năng vẽ (Runtime Lean)
1. **Dữ liệu Vector JSON siêu nhẹ:** Lưu tọa độ điểm và thuộc tính thay vì lưu bitmap/ảnh nền. File ghi chú chỉ vài KB và zoom vô cực không vỡ nét.
2. **Tách lớp vẽ (`RepaintBoundary` & 2 layer):**
   * Layer 1 (đã hoàn tất): cache các nét/hình đã vẽ xong.
   * Layer 2 (đang vẽ - active stroke): chỉ vẽ lại nét hiện tại mà người dùng đang kéo bút → tránh render lại toàn bộ canvas ở mỗi khung hình.
3. **Lọc điểm đầu vào (Distance Threshold):** Bỏ qua các điểm pointer quá sát nhau (ví dụ `< 1.5–2.0 px`) trước khi đưa vào thuật toán làm mượt để giảm mạnh số lượng điểm phải lưu và vẽ.
4. **Dùng thuật toán hình học thuần thay vì AI/ML:**
   * Làm mượt: Chaikin hoặc Catmull-Rom / Quadratic Bézier.
   * Rút gọn nét: Ramer–Douglas–Peucker (RDP).
   * Tốc độ chạy gần như tức thì, 0 MB dung lượng model, hoạt động 100% offline.
5. **Hit-testing bằng Bounding Box trước:** Khi tẩy hoặc chọn đối tượng, luôn kiểm tra giao nhau với `Rect` bao quanh trước khi tính khoảng cách tới từng đoạn nét.

### B. Trick giữ codebase & dung lượng cài nhẹ
1. **Hạn chế tối đa package bên thứ ba:** Ưu tiên dùng Flutter SDK gốc (`CustomPainter`, `Listener`, `InteractiveViewer`, `dart:convert`, `dart:ui`). Mỗi package thêm vào phải kiểm tra hỗ trợ cả **Windows + Android + iOS**.
2. **Tránh state management nặng:** Bản MVP không cần Bloc/Riverpod phức tạp; chỉ cần `ChangeNotifier` / `ValueNotifier` gốc là đủ nhanh và gọn.
3. **Không hardcode đường dẫn Windows:** Luôn dùng `path_provider` để lấy thư mục lưu trữ, không viết cứng kiểu `C:\...`.
4. **Giao diện co giãn từ đầu:** Dùng `LayoutBuilder` / `MediaQuery` để thanh công cụ tự thích ứng từ màn hình desktop rộng sang màn hình tablet/điện thoại dọc.

### C. Trick giảm nhẹ môi trường phát triển (cho máy dev Windows)
* Chỉ bật đúng nền tảng Windows lúc đang dev: `flutter create --platforms=windows noteti`.
* Dùng **VS Code** (kèm extension Flutter/Dart) thay vì mở Android Studio liên tục để tiết kiệm RAM.
* Khi nào sẵn sàng build Android, chỉ cần cài Android SDK và chạy `flutter create --platforms=android .` (không ghi đè thư mục `lib/`).

---

## 6. Nguyên tắc dành cho Claude Code khi viết code
* **Không tự ý thêm** màn hình đăng nhập, database server, quảng cáo, analytics hoặc tính năng AI.
* **Ưu tiên độ mượt của canvas** hơn hiệu ứng UI cầu kỳ.
* **Giữ `geometry/` thuần Dart** để dễ viết unit test cho các thuật toán làm mượt nét và nhận diện `Array`.
* Khi bổ sung tính năng mới, luôn giữ kiến trúc **undo/redo** hoạt động theo danh sách đối tượng/command gọn nhẹ.
* Phản hồi ngắn gọn, đi thẳng vào code sạch và có thể chạy ngay trên Windows (`flutter run -d windows`).