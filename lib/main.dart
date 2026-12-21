import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/theme.dart';
import 'data/db.dart';
import 'data/db_factory.dart';
import 'features/lawyer/lawyer_profile.dart';
import 'features/license/license_screen.dart';
import 'features/license/license_service.dart';
import 'features/quick/quick_actions.dart';
import 'features/sync/sync_service.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'services/notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  try {
    await initDbFactory();
    await AppSettings.load();
    await LawyerProfile.load();
    await QuickFab.load();
    await AppFiles.init();
    await Db.i.db;
  } catch (e, st) {
    // بدل أن يُغلق التطبيق بصمت (خصوصًا على ويندوز) نعرض سبب الخطأ ليمكن تصويره.
    runApp(_FatalApp('$e\n\n$st'));
    return;
  }
  try {
    await Notifier.init();
  } catch (_) {}

  Timer? debounce;
  Db.i.addListener(() {
    debounce?.cancel();
    debounce = Timer(const Duration(seconds: 1), Notifier.rescheduleAll);
  });
  unawaited(Notifier.rescheduleAll());
  await AppLicense.i.init();
  await SyncService.i.init();

  runApp(const AgendaApp());
}

class AgendaApp extends StatelessWidget {
  const AgendaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppSettings.themeMode,
      builder: (_, mode, __) => MaterialApp(
        title: 'أجندة المحامي القانونية',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        builder: (context, child) => LockGate(child: AppLicenseGate(child: child ?? const SizedBox.shrink())),
        home: const HomeShell(),
      ),
    );
  }
}

/// شاشة خطأ بدء التشغيل (قاعدة البيانات لم تُفتح مثلًا).
class _FatalApp extends StatelessWidget {
  final String message;
  const _FatalApp(this.message);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        appBar: AppBar(title: const Text('تعذّر تشغيل التطبيق')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: SelectableText(
              'حدث خطأ أثناء فتح قاعدة البيانات. صوّر هذه الشاشة وأرسلها للمطوّر.\n\n$message',
              textDirection: TextDirection.ltr,
            ),
          ),
        ),
      ),
    );
  }
}
