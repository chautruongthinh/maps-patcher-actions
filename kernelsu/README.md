# Maps Speed cho KernelSU

Module dùng Google Play Services chính thức. Với **Maps 26.44.06.1006895251**, script đọc danh sách 32 patch từ ShindouAris v1.13.0 và áp dụng các mục đã chọn bằng bundle phát hành của upstream. Với **26.49.00.1032234246** và **26.50.00.1037654286**, script dùng bốn bản chuyển riêng ở phần dưới.

## Chọn patch upstream trên Maps 26.44

Chạy trong thư mục dự án trên Windows. Lệnh đầu liệt kê toàn bộ menu. Lệnh thứ hai đọc phiên bản từ APK và hỏi các mục cần build.

```powershell
.\kernelsu\Build-MapsModule.ps1 -ListPatches
.\kernelsu\Build-MapsModule.ps1 -StockApk .\build\maps-26.44.06-stock.apk -ChoosePatches
```

Các số **1–32** theo thứ tự trong catalog của ShindouAris. Trong đó **24 mục** có thể chọn. **Mục 33** là lớp hiển thị tốc độ trên điện thoại, cho phép chọn VIETMAP LIVE hoặc Waze Mod. Muốn dùng cấu hình giao diện và điều hướng kèm tốc độ, nhấn Enter. Các mục mặc định là 1 (120 Hz), 9 (ghim xanh), 13 (màn hình tùy chỉnh), 21 (đóng bảng nhạc), 29 (số lượt đánh giá trong tìm kiếm khi dẫn đường), 30 (âm báo quá tốc độ), 32 (nút thu phóng) và 33. Sau khi cài, bật 120 Hz trong **Customization** nếu cần. Để tự chọn, nhập các số cách nhau bằng dấu phẩy. Cũng có thể truyền số hoặc tên Morphe trực tiếp, ví dụ:

Để build toàn bộ patch không cần microG, dùng `-FullGms`. Tùy chọn này tự chọn các patch upstream không liên quan đến microG và mục 33 cho đồng hồ. Android Auto và Follow playing media được đưa vào APK, nhưng cần component manifest được Android đăng ký trước khi mount nên cần kiểm tra riêng trên thiết bị.

```powershell
.\kernelsu\Build-MapsModule.ps1 -StockApk .\maps-stock.apk -FullGms
```

```powershell
.\kernelsu\Build-MapsModule.ps1 -StockApk .\build\maps-26.44.06-stock.apk -Patches 13,29,32,33
```

Module mount APK sau khi Android đã đăng ký gói Maps gốc. Menu ghi lý do bên cạnh 4 mục bị khóa. Khi dùng `-ChoosePatches`, script cảnh báo và bỏ qua những mục bị khóa rồi build các mục còn lại. Với `-Patches`, mục bị khóa sẽ báo lỗi để bạn sửa cấu hình.

| Mục | Lý do |
| --- | --- |
| 3, 4 | Chuyển sang microG. Cấu hình này giữ Google Play Services gốc. |
| 11, 12 | Đổi tên ứng dụng hoặc tên gói không phù hợp với module mount gói Maps gốc. |

Một số lựa chọn chỉ có tác dụng trong phạm vi manifest gốc. Ví dụ, **Legacy icon** có thể đổi ảnh khi mở ứng dụng, còn launcher vẫn dùng khai báo biểu tượng gốc. **Android Auto Car App Library** và **Follow playing media** được patch vào APK khi dùng `-FullGms`, nhưng Android cần đăng ký service mới trước khi module mount. **Any media app** phụ thuộc quyền nhìn thấy ứng dụng nhạc. **Offline saved places** có thể dùng màn hình lưu địa điểm, còn Timeline tự động cần dịch vụ nền. **Remove telemetry** áp dụng phần sửa mã, còn các khai báo trong manifest giữ giá trị gốc.

Để build trong workspace mới, đặt bundle phát hành v1.13.0 tại `build/shindou-1.13.0.mpp`, Morphe Desktop 2.6.3 tại `build/morphe-desktop-2.6.3-all.jar`, và checkout tag v1.13.0 tại `build/shindou`. Dùng JDK 21, Android Build Tools 35, và APK Maps gốc có chữ ký Google. Mục 33 dùng thêm Kotlin compiler và Android Platform 35. Workspace hiện tại đã có đủ các tệp này. [Bundle ShindouAris](https://github.com/ShindouAris/morphe-patches/releases/tag/v1.13.0) · [Morphe Desktop](https://github.com/MorpheApp/morphe-desktop/releases/tag/v2.6.3) · [Mô tả từng patch](https://github.com/ShindouAris/morphe-patches/blob/v1.13.0/PATCHES.md)

ZIP nằm trong `dist` và có số của các mục đã chọn trong tên. ZIP build sẵn 26.44 dùng APK standalone trong `build`. KernelSU đối chiếu SHA-256 với `base.apk` trên máy trước khi mount. Nếu bản cài từ Play Store có cùng phiên bản nhưng khác SHA-256, hãy build từ `base.apk` gốc của máy theo hướng dẫn `adb pull` bên dưới. Giữ các split đi kèm nếu máy dùng bản phân tách.

## Cài đặt và chọn nguồn

1. Nếu đang dùng module Maps Navigation cũ, hãy tắt module rồi khởi động lại một lần để phục hồi APK gốc trước khi cài. Hai bản dùng cùng ID module.
2. Trong **KernelSU Manager → Modules → Install**, chọn ZIP đã build trong thư mục `dist` ứng với phiên bản Maps đang cài rồi khởi động lại.
3. Trên Maps 26.44, nhấn ảnh tài khoản → **Tùy chỉnh → Giao diện → Biển giới hạn trên điện thoại** để chỉnh vị trí, kiểu, cỡ đồng hồ, cách hiển thị cảnh báo và cỡ cảnh báo. Mục **Nguồn tốc độ** trong trang này mở bộ chọn VIETMAP LIVE/Waze Mod. Mục 33 tự chọn kèm mục 13 để có màn hình này. Trên bản 26.49 và 26.50, nhấn **Tốc độ** ở cạnh trái màn hình.

| Nguồn | Thiết lập |
| --- | --- |
| **VIETMAP LIVE** | Dùng bản 3.4.3 có widget cảnh báo. Mở VIETMAP LIVE và giữ ứng dụng chạy để widget có dữ liệu. Chọn VIETMAP trong Maps rồi xác nhận yêu cầu liên kết widget của Android. |
| **Waze Mod** | Dùng bản cung cấp Data API V14+ của Waze Mod. Chọn đúng tên gói của bản đã cài. Màn hình của Waze Mod sẽ hỏi có cho Google Maps đọc dữ liệu hay không. Cho phép và để Waze Mod cung cấp dữ liệu khi lái xe. |

Mỗi lần Maps dùng một nguồn. Khi nguồn chỉ cung cấp tốc độ hiện tại, biển giới hạn hiển thị `--`. Khi nguồn chưa gửi dữ liệu, đồng hồ có thể chưa xuất hiện. Phạm vi của ZIP này là màn hình Maps trên điện thoại. Upstream cung cấp biến thể Android Auto cho Maps 26.44 trong một bản vá riêng.

## Kiểm tra và khôi phục

- Mỗi ZIP dùng đúng `base.apk` đã chọn khi build. Trình cài đối chiếu SHA-256, vì một số biến thể có cùng số phiên bản nhưng khác APK. Sau khi Play Store cập nhật Maps, module sẽ bỏ qua bản đã đổi ở lần khởi động kế tiếp.
- Nhật ký mount nằm ở `/data/adb/modules/gmaps_stock_gms/status.log`. Để kiểm tra kết nối dữ liệu, xem `adb logcat -s UA-WAZE UA-VML` sau khi chọn nguồn.
- Trên Maps 26.44, kiểm tra tên ZIP có số **33** nếu muốn dùng đồng hồ. Trong KernelSU Manager, mở hồ sơ ứng dụng Google Maps và tắt **Umount modules** riêng cho Maps nếu tùy chọn này đang bật. Maps vẫn dùng quyền ứng dụng thông thường.
- Để trở về Maps gốc, tắt hoặc gỡ module rồi khởi động lại. Bản ZIP cũ về giọng nói và hình trong hình có tên bắt đầu bằng `Maps-KernelSU-`.

## Chọn patch cho Maps 26.49 và 26.50

Để tự chọn patch giao diện và điều hướng trước khi build, chạy từ thư mục gốc:

```powershell
.\kernelsu\Build-MapsModule.ps1 -StockApk .\build\maps-stock.apk -ChoosePatches
```

Nhập các số cách nhau bằng dấu phẩy, ví dụ `1,2,4`. Nhấn Enter để dùng lựa chọn mặc định là `speed`.

| Số | ID | Tác dụng |
| --- | --- | --- |
| 1 | `speed` | Hiện nút **Tốc độ** và dữ liệu từ VIETMAP LIVE hoặc Waze Mod. |
| 2 | `blue-pin` | Đổi màu ghim SVG ở thanh tìm kiếm và biểu tượng ghim cho giao diện ô tô sang tông xanh. |
| 3 | `refresh` | Bỏ giới hạn 60 Hz của cửa sổ Maps và nâng tốc độ vẽ bản đồ theo màn hình. Tần số thực tế phụ thuộc thiết bị và có thể tốn thêm pin. |
| 4 | `media-panel` | Giữ nút điều khiển nhạc phía trên bảng phát nhạc để có thể đóng bảng khi đang dẫn đường. |

Xem danh sách bằng `-ListPatches -MapsVersion 26.49` hoặc `-ListPatches -MapsVersion 26.50`. Để lặp lại cùng một cấu hình, truyền các ID trực tiếp:

```powershell
.\kernelsu\Build-MapsModule.ps1 -StockApk .\build\maps-stock.apk -Patches speed,blue-pin,media-panel
```

Mỗi tổ hợp tùy chọn có tên ZIP riêng trong `dist`. Mô tả của module trong KernelSU liệt kê các patch đã chọn. Để đổi cấu hình, tắt module đang dùng, khởi động lại và cài ZIP mới.

Trong workspace hiện tại, `build/maps-stock.apk` là bản 26.50. Để build với lựa chọn mặc định `speed`, chạy từ thư mục gốc:

```powershell
.\kernelsu\Build-MapsModule.ps1 -StockApk .\build\maps-stock.apk
```

Script tìm JDK 21, Kotlin compiler, Morphe Desktop, SDK và source ShindouAris trong thư mục `build`. Nếu dùng JDK hoặc SDK ở nơi khác, có thể truyền trực tiếp `-Jdk`, `-AndroidPlatform`, `-AndroidBuildTools` hoặc đặt `JAVA_HOME` và `ANDROID_HOME`.

Khi chuẩn bị workspace mới cho Maps 26.49 hoặc 26.50, cần JDK 21, Kotlin compiler 2.3.21, Morphe Desktop 1.20.0, Android SDK Platform 35 và Android Build Tools 35.0.0. Lệnh `git clone` bên dưới lấy source lần đầu. Khi đã có checkout của tag v1.13.0 trong `build/shindou`, cả menu và bước build đều đọc mã commit trực tiếp từ tệp `.git/HEAD`.

```powershell
git clone --depth 1 --branch v1.13.0 https://github.com/ShindouAris/morphe-patches.git build/shindou
$base = (adb shell pm path --user 0 com.google.android.apps.maps | Select-Object -First 1).Trim() -replace '^package:', ''
adb pull $base .\maps-from-device.apk
```

Tắt module và khởi động lại trước khi lấy APK gốc. Nếu đã có checkout đúng tag thì bỏ qua lệnh clone. Script biên dịch trình đọc widget, Data API AIDL và giao diện từ source, áp dụng bản vá, kiểm tra manifest, rồi xuất ZIP vào `dist`.

Mã trong `overlay/java` điều chỉnh `PhoneSpeedLimit`, `VietmapWidget` và `WazeModSource` từ ShindouAris, thêm `SourcePanel` để thực hiện luồng cấp quyền trong Activity gốc của Maps. Các mã và tài nguyên còn lại được đọc từ checkout upstream. Bản ZIP kèm LICENSE và NOTICE của upstream. [Source ShindouAris v1.13.0](https://github.com/ShindouAris/morphe-patches/tree/v1.13.0)
