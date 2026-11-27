import 'dart:async';
import 'dart:io';

/// بررسی اتصال به endpoint واردشده با HTTPS و کلید مخصوص همان حساب.
/// null یعنی پاسخ موفق دریافت شده است.
String apiError(Object e) {
  if (e is TimeoutException) return 'مهلت اتصال به سرور تمام شد.';
  if (e is HandshakeException || e is TlsException) return 'گواهی امنیتی سرور معتبر نیست.';
  if (e is SocketException) return 'اتصال به سرور برقرار نشد؛ اینترنت یا نشانی را بررسی کنید.';
  if (e is HttpException) return 'پاسخ نامعتبر از سرور دریافت شد.';
  return 'خطای ناشناخته در اتصال: ${e.runtimeType}';
}

Future<String?> validateApi(String url, String key) async {
  final u = Uri.tryParse(url.trim());
  if (u == null || u.scheme != 'https' || u.host.isEmpty || u.userInfo.isNotEmpty) {
    return 'نشانی معتبر HTTPS وارد کنید؛ نمونه: https://api.example.com/v1/models';
  }
  if (key.trim().length < 8) return 'کلید API کوتاه یا نامعتبر است.';

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(u).timeout(const Duration(seconds: 10));
    // برای جلوگیری از ارسال کلید به میزبان دیگری، تغییرمسیر خودکار غیرفعال است.
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${key.trim()}');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close().timeout(const Duration(seconds: 10));
    await response.drain().timeout(const Duration(seconds: 10));

    if (response.statusCode >= 200 && response.statusCode < 300) return null;
    if (response.statusCode == 401 || response.statusCode == 403) return 'کلید API معتبر نیست یا اجازه‌ی دسترسی ندارد.';
    if (response.statusCode == 404) return 'نشانی endpoint پیدا نشد؛ مسیر API را بررسی کنید.';
    if (response.statusCode == 429) return 'محدودیت درخواست سرور فعال شده است؛ بعداً دوباره امتحان کنید.';
    if (response.statusCode >= 300 && response.statusCode < 400) return 'سرور تغییرمسیر خواسته است؛ نشانی نهایی HTTPS را وارد کنید.';
    return 'سرور پاسخ خطا داد (کد ${response.statusCode}).';
  } catch (e) {
    return apiError(e);
  } finally {
    client.close(force: true);
  }
}
