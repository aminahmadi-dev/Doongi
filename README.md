# دونگی ۱٫۳٫۰ برای آیفون

این پروژه از کد مشترک نسخهٔ اندروید استفاده می‌کند و تنظیمات ساخت آفلاین برای آیفون را دارد. نسخهٔ iOS به iOS 15 یا جدیدتر نیاز دارد. ساخت با Flutter 3.50.0 روی macOS و Xcode انجام می‌شود. نسخهٔ شخصی از ویندوز با حساب اپل خودتان امضا و نصب می‌شود.

## ساخت فایل IPA از ویندوز

1. فایل ZIP را استخراج کنید و **محتوای ریشهٔ آن** را در شاخهٔ پیش‌فرض یک مخزن خصوصی GitHub قرار دهید. مسیر فایل ساخت باید در مخزن دقیقا `.github/workflows/build-iphone.yml` باشد.
2. در مخزن، **Actions → Build Doongi for iPhone → Run workflow** را انتخاب کنید. این کار ساخت آیفون را روی macOS ابری شروع می‌کند. زمان ساخت از سهمیهٔ GitHub Actions مخزن خصوصی حساب می‌شود.
3. بعد از موفقیت، از بخش **Artifacts** فایل `doongi-iphone-unsigned` را بگیرید و فایل `doongi-1.3.0-unsigned.ipa` را از بسته بیرون بیاورید.

[اجرای دستی در GitHub Actions](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow) · [سهمیه و محیط macOS](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)

## امضا و نصب شخصی روی آیفون

1. مطابق راهنمای رسمی AltStore، **AltStore Classic** را روی آیفون با **AltServer** روی ویندوز نصب کنید.
2. IPA ساخته‌شده را به برنامهٔ Files آیفون منتقل کنید. در AltStore، تب **My Apps** را باز کنید، **+** را بزنید و IPA را انتخاب کنید تا با حساب اپل خودتان امضا و نصب شود. اگر iOS برای اجرای برنامهٔ توسعه‌ای درخواست فعال‌کردن Developer Mode نشان داد، راهنمای اپل را دنبال کنید.
3. اعتبار نصب شخصی با حساب رایگان اپل معمولاً هفت روز است. برای تمدید می‌توانید از **Refresh All** در AltStore استفاده کنید.

[راهنمای AltStore در ویندوز](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) · [مدیریت و تمدید برنامه در AltStore](https://faq.altstore.io/altstore-classic/your-altstore) · [Developer Mode در آیفون](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)

## انتقال داده از اندروید

در دونگی اندروید، از تنظیمات گزینهٔ **پشتیبان کامل JSON** را بزنید و فایل را به آیفون منتقل کنید. در دونگی آیفون، از تنظیمات **بازیابی نسخهٔ پشتیبان JSON** را بزنید. بازیابی، داده‌های فعلی همین نصب را جایگزین می‌کند.
