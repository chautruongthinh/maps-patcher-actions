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

## Chọn patch và build

1. Mở [biểu mẫu chọn patch](https://github.com/chautruongthinh/maps-patcher-actions/issues/new?template=build-maps.yml), chọn đầu ra và tick các patch cần dùng. Để trống toàn bộ nhóm patch để dùng cấu hình mặc định. APK luôn thêm MicroG-RE và đổi tên gói.
2. Bấm **Create** bằng tài khoản chủ repo. Mở [Actions](https://github.com/chautruongthinh/maps-patcher-actions/actions/workflows/build-from-form.yml) và chọn lần chạy theo số issue. Tải APK trong **Artifacts**. Bản KernelSU được đưa vào **Releases** sau khi build thành công.
3. Chọn **Stable** hoặc **DEV** trong **Kênh source**. Stable lấy release chính thức. DEV lấy prerelease mới nhất từ branch `dev`, hiện là `v1.18.0-dev.4`. Khi upstream thêm patch, chạy [Làm mới các ô chọn patch](https://github.com/chautruongthinh/maps-patcher-actions/actions/workflows/sync-patch-form.yml) rồi mở lại biểu mẫu. Nguồn cần có `patches-list.json` và một asset `.mpp` cùng release.

`Android Auto Car App Library` có trong nhóm APK MicroG-RE. Patch này đăng ký `MapsCarAppService` và các tùy chọn Android Auto riêng của ShindouAris. Module dùng manifest gốc, với dịch vụ Android Auto của Google. `Phone speed overlay` trên module đưa dữ liệu VIETMAP LIVE hoặc Waze Mod lên màn hình điện thoại. APK trên điện thoại cần khớp SHA-256 với APK đầu vào để module có thể mount. [ShindouAris patches](https://github.com/ShindouAris/morphe-patches)

## Cập nhật trong KernelSU Manager

Khi repo ở chế độ công khai, chọn **Module KernelSU** hoặc **Cả module KernelSU và APK MicroG-RE**, tick patch rồi bấm **Create**. Sau khi build thành công, [Releases của repo](https://github.com/chautruongthinh/maps-patcher-actions/releases/latest) tự nhận ZIP, `update.json` và cấu hình patch dùng cho các lần chạy tiếp theo. Nếu module đang dùng nguồn cập nhật cũ hoặc chưa có `updateJson`, cài ZIP mới một lần rồi khởi động lại.

Workflow **Publish KernelSU update** kiểm tra kênh source đã lưu mỗi hai giờ, dùng cấu hình từ lần phát hành gần nhất và tăng `versionCode` khi phát hành. Để đổi patch hoặc chuyển Stable và DEV, tick lại rồi bấm **Create**. Nếu build thất bại, KernelSU tiếp tục thấy bản phát hành thành công gần nhất. Có thể chạy workflow thủ công với **force** để build lại cấu hình hiện tại hoặc điền **issue_number** để dùng lại lựa chọn từ một issue.
