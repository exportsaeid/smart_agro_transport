# بهبودهای انجام‌شده روی Smart Agro Transport

## ۱. لایه Repository (جداسازی دسترسی به دیتابیس)
- `lib/repositories/invoice_repository.dart` — فاکتور، پیوست، شماره‌گذاری
- `lib/repositories/shipment_repository.dart` — بارگیری
- `lib/repositories/clearance_repository.dart` — ترخیص ایرانی و عراقی
- `lib/repositories/buyer_delivery_repository.dart` — تحویل به خریدار
- `lib/repositories/profit_repository.dart` — گزارش سود

`DatabaseHelper` فقط مسئول اتصال و Migration باقی مانده است.

## ۲. لایه Service (منطق کسب‌وکار)
- `lib/services/invoice_service.dart`
- `lib/services/shipment_service.dart`
- `lib/services/profit_service.dart`

اعتبارسنجی‌ها و مدیریت خطا از UI به سرویس‌ها منتقل شد.

## ۳. مدیریت یکدست خطا و Loading
- `lib/core/result.dart` — نوع `Result<T>` (Success / Failure)
- `lib/ui/widgets/loading_overlay.dart`
- `lib/ui/widgets/error_view.dart`

نمونه استفاده در `invoice_list_page.dart` پیاده‌سازی شده است.

## ۴. تست‌ها
- `test/services_test.dart` — تست محاسبات سود، محاسبات فاکتور و نوع Result

## نحوه جایگزینی
1. پروژه فعلی را بکاپ بگیرید.
2. محتویات این پوشه را جایگزین کنید (یا فقط فایل‌های جدید را کپی کنید).
3. اجرا کنید:
   ```bash
   flutter clean
   flutter pub get
   flutter test
   flutter run
   ```

## قدم‌های بعدی پیشنهادی
- اعمال الگوی Service + Result روی صفحات باقی‌مانده (`settings_page`, `main_invoice_page`, `login_page` و ...)
- شکستن ویجت‌های بزرگ به فایل‌های کوچک‌تر
- افزایش پوشش تست
