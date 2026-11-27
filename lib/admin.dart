import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'more.dart' show fmtLog;
import 'state.dart';
import 'ui.dart';

/// ===== پنل مدیریت (کاملاً جدا از برنامه‌ی کاربر) =====
class AdminShell extends StatelessWidget {
  const AdminShell({super.key});
  @override
  Widget build(BuildContext c) {
    final a = Scope.of(c);
    const titles = ['نمای کلی', 'کاربران', 'سوابق تغییرات', 'پشتیبان'];
    final pages = [const AdminOverview(), const AdminUsers(), const AdminLog(), const AdminSettings()];
    return Bg(
      child: Scaffold(
        appBar: AppBar(title: Text('مدیریت - ${titles[a.tab]}'), actions: [IconButton(icon: const Icon(Icons.logout), tooltip: 'خروج', onPressed: () async { await a.logout(); if (c.mounted && a.saveFailed) toast(c, 'ذخیره‌ی اطلاعات ناموفق بود؛ فضای ذخیره‌سازی دستگاه را بررسی و دوباره تلاش کنید.'); })]),
        body: KeyedSubtree(key: ValueKey(a.tab), child: pages[a.tab.clamp(0, 3).toInt()]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: a.tab.clamp(0, 3).toInt(),
          onDestinationSelected: (i) => a.update(() => a.tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'نمای کلی'),
            NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'کاربران'),
            NavigationDestination(icon: Icon(Icons.history), label: 'سوابق'),
            NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'تنظیمات'),
          ],
        ),
      ),
    );
  }
}

class AdminOverview extends StatefulWidget {
  const AdminOverview({super.key});
  @override
  State<AdminOverview> createState() => _OverviewState();
}

class _OverviewState extends State<AdminOverview> {
  final ann = TextEditingController();
  @override
  Widget build(BuildContext c) {
    final a = Scope.of(c);
    final pending = <(String, Map)>[];
    final support = <(String, Map)>[];
    var readings = 0;
    a.users.forEach((n, u) {
      final d = (u['data'] ?? {}) as Map;
      for (final b in ((d['bills'] ?? []) as List).cast<Map>()) {
        if (b['status'] == 'در انتظار تأیید') pending.add((n, b));
      }
      for (final s in ((d['support'] ?? []) as List).cast<Map>()) {
        support.add((n, s));
      }
      readings += ((d['readings'] ?? []) as List).length;
    });
    Widget stat(String t, int v, Color col) => Expanded(child: Glass(child: Column(children: [Text(fa(v), style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: col)), Text(t, style: const TextStyle(fontSize: 11), textAlign: TextAlign.center)])));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      Row(children: [stat('کاربران', a.users.length, kBlue), const SizedBox(width: 8), stat('رسید در انتظار', pending.length, kYellow), const SizedBox(width: 8), stat('قرائت‌های ثبت‌شده', readings, kRed)]),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('انتشار اطلاعیه برای کاربران', style: TextStyle(fontWeight: FontWeight.bold)),
          TextField(controller: ann, decoration: const InputDecoration(labelText: 'متن اطلاعیه')),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () {
              if (ann.text.trim().isEmpty) return toast(c, 'متن اطلاعیه را بنویسید.');
              a.anns.insert(0, {'id': DateTime.now().millisecondsSinceEpoch, 't': ann.text.trim()});
              a.log('انتشار اطلاعیه');
              a.persist();
              ann.clear();
              toast(c, 'اطلاعیه منتشر شد.');
            },
            child: const Text('انتشار'),
          ),
          for (final x in a.anns.cast<Map>())
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${x['t']}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: kRed),
                onPressed: () async {
                  if (await confirmDelete(c, 'این اطلاعیه')) {
                    a.anns.remove(x);
                    a.log('حذف اطلاعیه');
                    a.persist();
                  }
                },
              ),
            ),
        ]),
      ),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('بررسی رسیدها', style: TextStyle(fontWeight: FontWeight.bold)),
          if (pending.isEmpty) const EmptyBox('رسیدی در انتظار تأیید نیست.', icon: Icons.verified_outlined),
          for (final p in pending)
            Column(children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${p.$2['title']} (${p.$1})'),
                subtitle: Text('${fa(p.$2['amount'] as num)} تومان'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.check_circle, color: kBlue), onPressed: () { p.$2['status'] = 'پرداخت‌شده'; a.log('تأیید رسید «${p.$2['title']}» کاربر ${p.$1}'); a.persist(); }),
                  IconButton(icon: const Icon(Icons.cancel, color: kRed), onPressed: () { p.$2['status'] = 'پرداخت‌نشده'; p.$2['receipt'] = null; a.log('رد رسید «${p.$2['title']}» کاربر ${p.$1}'); a.persist(); }),
                ]),
              ),
              if (p.$2['receipt'] != null && File(p.$2['receipt']).existsSync())
                ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(p.$2['receipt']), height: 140, fit: BoxFit.cover)),
            ]),
        ]),
      ),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('درخواست‌های پشتیبانی', style: TextStyle(fontWeight: FontWeight.bold)),
          if (support.isEmpty) const EmptyBox('درخواستی ثبت نشده است.'),
          for (final s in support.take(30)) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${s.$2['type']} - ${s.$1}'), subtitle: Text('${s.$2['t']}')),
        ]),
      ),
    ]);
  }
}

class AdminUsers extends StatelessWidget {
  const AdminUsers({super.key});
  @override
  Widget build(BuildContext c) {
    final a = Scope.of(c);
    final names = a.users.keys.toList()..sort();
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('برای حفظ حریم خصوصی، فقط نام کاربری و وضعیت حساب نمایش داده می‌شود؛ داده‌ی مصرف و رمز کاربران برای مدیر قابل مشاهده نیست.', style: TextStyle(fontSize: 12)),
      const SizedBox(height: 8),
      if (names.isEmpty) const EmptyBox('کاربری ثبت‌نام نکرده است.', icon: Icons.people_outline),
      for (final n in names)
        Glass(
          child: Row(children: [
            const Icon(Icons.person_outline),
            const SizedBox(width: 10),
            Expanded(child: Text(n + (a.users[n]['disabled'] == true ? '  (غیرفعال)' : ''))),
            Switch(
              value: a.users[n]['disabled'] != true,
              onChanged: (v) async {
                if (!await reauth(c, 'تغییر وضعیت حساب «$n»')) return;
                a.users[n]['disabled'] = !v;
                a.log('${v ? 'فعال' : 'غیرفعال'}‌سازی کاربر $n');
                a.persist();
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: kRed),
              onPressed: () async {
                if (!await reauth(c, 'حذف کاربر «$n» و تمام اطلاعات او')) return;
                if (!c.mounted || !await confirmDelete(c, 'کاربر $n و تمام اطلاعاتش')) return;
                Map<String, dynamic>? oldRecord;
                String? oldApiKey;
                var apiKeyWasRemoved = false;
                try {
                  oldRecord = Map<String, dynamic>.from(a.users[n] as Map);
                  oldApiKey = await a.store.readApiKey(n);
                  apiKeyWasRemoved = true;
                  await a.store.writeApiKey(n, null);
                  a.users.remove(n);
                  a.log('حذف کاربر $n');
                  await a.persist();
                  if (a.saveFailed) {
                    // اگر ثبت حذف در حافظه ناموفق بود، حساب و کلیدش را برمی‌گردانیم.
                    a.users[n] = oldRecord;
                    if (oldApiKey != null) await a.store.writeApiKey(n, oldApiKey);
                    await a.persist();
                    if (c.mounted) toast(c, 'ذخیره‌ی حذف ناموفق بود؛ حساب و اطلاعاتش بازیابی شد.');
                  }
                } catch (_) {
                  if (oldRecord != null) a.users[n] = oldRecord;
                  if (apiKeyWasRemoved && oldApiKey != null) {
                    try { await a.store.writeApiKey(n, oldApiKey); } catch (_) {}
                  }
                  await a.persist();
                  if (c.mounted) toast(c, 'حذف کامل نشد؛ اطلاعات حساب تا حد ممکن بازیابی شد.');
                }
              },
            ),
          ]),
        ),
    ]);
  }
}

class AdminLog extends StatelessWidget {
  const AdminLog({super.key});
  @override
  Widget build(BuildContext c) {
    final a = Scope.of(c);
    final l = a.logs.cast<Map>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (l.isEmpty) const EmptyBox('سابقه‌ای ثبت نشده است.', icon: Icons.history),
      for (final e in l.take(200)) ListTile(dense: true, leading: Icon(e['who'] == 'مدیر' ? Icons.admin_panel_settings : Icons.person_outline, size: 18), title: Text('${e['w']}'), subtitle: Text('${e['who']} • ${fmtLog(e)}')),
    ]);
  }
}

class AdminSettings extends StatefulWidget {
  const AdminSettings({super.key});
  @override
  State<AdminSettings> createState() => _SettingsState();
}

class _SettingsState extends State<AdminSettings> {
  Future<void> backup() async {
    final a = Scope.of(context);
    final pw = await reauthPw(context, 'ساخت پشتیبان (با رمز مدیریت رمزنگاری می‌شود)');
    if (pw == null || !mounted) return;
    try {
      final text = a.store.exportBackup(a.db, pw);
      await Clipboard.setData(ClipboardData(text: text));
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/kashan_backup_${DateTime.now().millisecondsSinceEpoch}.kbk');
      await file.writeAsString(text, flush: true);
      a.log('ساخت پشتیبان');
      await a.persist();
      if (!mounted) return;
      if (a.saveFailed) return toast(context, 'ذخیره‌ی سابقه ناموفق بود؛ پشتیبان ساخته شد.');
      toast(context, 'پشتیبان رمزنگاری‌شده ساخته و در کلیپ‌بورد کپی شد.');
      await Share.shareXFiles([XFile(file.path)]);
    } catch (_) {
      if (mounted) toast(context, 'ساخت پشتیبان ناموفق بود.');
    }
  }

  Future<void> restore() async {
    final a = Scope.of(context);
    final pw = await reauthPw(context, 'بازیابی اطلاعات از پشتیبان');
    if (pw == null || !mounted) return;
    final controller = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('بازیابی پشتیبان'),
        content: TextField(controller: controller, maxLines: 4, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'متن پشتیبان را اینجا جای‌گذاری کنید')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('بررسی پشتیبان')),
        ],
      ),
    );
    if (go != true || !mounted) {
      controller.dispose();
      return;
    }
    final data = a.store.importBackup(controller.text, pw);
    final backupUsers = data?['users'];
    final backupLog = data?['log'];
    final backupAnnouncements = data?['ann'];
    final backupLocks = data?['lock'];
    if (data == null || backupUsers is! Map ||
        (backupLog != null && backupLog is! List) ||
        (backupAnnouncements != null && backupAnnouncements is! List) ||
        (backupLocks != null && backupLocks is! Map)) {
      controller.dispose();
      return toast(context, 'پشتیبان نامعتبر است یا با رمز مدیریت رمزنگاری نشده.');
    }
    for (final record in backupUsers.values) {
      if (record is! Map || (record['data'] != null && record['data'] is! Map)) {
        controller.dispose();
        return toast(context, 'ساختار اطلاعات کاربران در پشتیبان معتبر نیست.');
      }
    }
    controller.dispose();
    if (!await confirmDelete(context, 'اطلاعات فعلی (با محتوای پشتیبان جایگزین می‌شود)')) return;
    final oldDatabase = a.db;
    a.db = data;
    a.db.putIfAbsent('log', () => <dynamic>[]);
    a.db.putIfAbsent('ann', () => <dynamic>[]);
    a.db.putIfAbsent('lock', () => <String, dynamic>{});
    a.log('بازیابی از پشتیبان');
    await a.persist();
    if (a.saveFailed) {
      a.db = oldDatabase;
      await a.persist();
      if (mounted) toast(context, 'ذخیره‌ی پشتیبان بازیابی‌شده ناموفق بود؛ اطلاعات قبلی حفظ شد.');
      return;
    }
    if (mounted) toast(context, 'اطلاعات بازیابی شد.');
  }

  @override
  Widget build(BuildContext c) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.admin_panel_settings_outlined, size: 34, color: kBlue),
              const SizedBox(height: 8),
              const Text('پشتیبان‌گیری و بازیابی', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 8),
              const Text('از اطلاعات کاربران یک نسخه‌ی رمزنگاری‌شده بسازید یا آن را بازیابی کنید. کلیدهای API شخصی کاربران به‌دلیل امنیتی در فایل پشتیبان قرار نمی‌گیرند.', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(onPressed: backup, icon: const Icon(Icons.backup_outlined), label: const Text('ساخت پشتیبان')),
                OutlinedButton.icon(onPressed: restore, icon: const Icon(Icons.restore), label: const Text('بازیابی')),
              ]),
            ]),
          ),
        ],
      );
}
