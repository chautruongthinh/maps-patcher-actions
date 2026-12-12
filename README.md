# Maps Patcher Actions

Build Google Maps **26.44.06.1006895251** trên GitHub Actions. Workflow chạy trên Windows runner và tải bộ công cụ cần thiết. Máy tính cá nhân chỉ cần trình duyệt để chạy workflow và lấy kết quả.

| Đầu ra | Dùng trên điện thoại | Artifact |
| --- | --- | --- |
| `microg` | APK đã ký, cài song song với Maps gốc. Cần MicroG-RE. | `Maps-APK-MicroG-RE` |
| `kernelsu` | Module dùng gói Maps gốc và Google Play Services. Cần KernelSU. | `Maps-KernelSU-GMS` |
| `both` | Build cả hai đầu ra. | Hai artifact trên |

## Thiết lập repo

1. Trong **Settings → Secrets and variables → Actions**, tạo secret `STOCK_APK_URL` chứa URL HTTPS tải trực tiếp APK Google Maps gốc dạng standalone. Giữ APK ngoài Git. Runner cần truy cập được URL mà không qua màn hình đăng nhập.
2. Tạo repository variable `STOCK_APK_SHA256` từ kết quả `(Get-FileHash .\maps-stock.apk -Algorithm SHA256).Hash`. Pipeline còn kiểm tra package, phiên bản và chứng thư Google trước khi patch.
3. Để nâng cấp APK qua nhiều lần build, thêm secret `APK_KEYSTORE_BASE64` và `APK_KEYSTORE_PASSWORD`, cùng variable `APK_KEY_ALIAS`. Nếu mật khẩu khóa khác mật khẩu keystore, thêm `APK_KEY_PASSWORD`. Có thể lấy Base64 bằng `[Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path .\maps.jks).Path))`. Giữ một bản sao keystore. Khi chưa có bộ secret ký, mỗi lần build dùng một khóa tạm với chữ ký riêng.

## Build

Vào **Actions → Build Google Maps → Run workflow**. Chọn `microg`, `kernelsu` hoặc `both`.

- `patch_repository` mặc định là `ShindouAris/morphe-patches`. Có thể đổi sang repo GitHub công khai cung cấp source, `patches-list.json` và một asset `.mpp` trong cùng release. Giữ trống `patch_tag` để lấy bản ổn định mới nhất.
- `root_patches` và `apk_patches` nhận tên patch cách nhau bằng dấu phẩy. Để trống dùng cấu hình mặc định từ catalog. Ví dụ cho root, nhập `Customization screen,Blue pin,Phone speed overlay`. APK MicroG-RE luôn có các patch MicroG-RE và đổi tên gói.
- `apk_package` và `apk_name` là tên gói và tên hiển thị tùy chọn. Để trống để dùng mặc định của nguồn.
- Khi chạy xong, tải artifact ở trang kết quả. Giải nén lớp ZIP do GitHub bọc bên ngoài để lấy tệp `.apk` hoặc ZIP KernelSU bên trong.

Module cần APK trên điện thoại khớp SHA-256 với APK đầu vào. Module dùng manifest gốc nên Android Auto tùy chỉnh, theo dõi media và Timeline nền vẫn cần các dịch vụ mà manifest gốc chưa đăng ký. `Phone speed overlay` hỗ trợ VIETMAP LIVE và Waze Mod với bundle ShindouAris v1.13.0 và v1.14.1 đã kiểm tra. Tên patch và thay đổi theo phiên bản xem trong catalog của nguồn. [ShindouAris patches](https://github.com/ShindouAris/morphe-patches)

## Cập nhật trong KernelSU Manager

Cài ZIP từ [repo phát hành công khai](https://github.com/chautruongthinh/maps-kernelsu-updates/releases/latest) một lần, rồi khởi động lại. Các bản kế tiếp sẽ xuất hiện trong KernelSU Manager dưới cùng ID module `gmaps_stock_gms`. Nút cập nhật cài ZIP và module mới có hiệu lực sau khi khởi động lại.

Workflow **Publish KernelSU update** kiểm tra bản ổn định mới của nguồn mỗi hai giờ. Khi có release mới, workflow build ZIP, tăng `versionCode` và phát hành ZIP cùng `update.json`. Với nguồn ShindouAris, workflow mặc định build cả Phone speed overlay. Nếu build thất bại, nguồn cập nhật tiếp tục trỏ tới bản phát hành thành công gần nhất. Repo private cần secret `MODULE_RELEASE_TOKEN` có quyền **Contents: Read and write** giới hạn ở repo phát hành. `AUTO_PATCH_REPO` và `AUTO_ROOT_PATCHES` là biến tùy chọn cho nguồn và tên patch. Khi cần build lại cùng tag, chạy workflow thủ công và bật `force`.
