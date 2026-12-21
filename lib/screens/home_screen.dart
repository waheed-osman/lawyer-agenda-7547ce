import 'package:flutter/material.dart';

import '../core/backup_reminder.dart';
import '../core/utils.dart';
import '../features/attention/no_session_screen.dart';
import '../features/day_sheet/day_sheet_screen.dart';
import '../features/doc_prep/doc_prep_screen.dart';
import '../features/ppo_guide/ppo_guide_screen.dart';
import '../features/search/global_search_screen.dart';
import '../core/widgets.dart';
import '../data/db.dart';
import '../data/models.dart';
import '../services/export.dart';
import 'ai_screen.dart';
import 'appointment_form_screen.dart';
import 'case_detail_screen.dart';
import 'case_form_screen.dart';
import 'cases_screen.dart';
import 'session_form_screen.dart';
import 'settings_screen.dart';

class _HomeData {
  final Map<String, int> counts;
  final Map<String, double> money;
  final List<CaseSession> today, upcoming, overdue;
  final List<Appointment> appts; // اليوم + 7 أيام
  _HomeData(this.counts, this.money, this.today, this.upcoming, this.overdue, this.appts);
}

/// لوحة التحكم: ملخص اليوم، المواعيد الهامة، القضايا النشطة، والموقف المالي.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<_HomeData> _load() async {
    final t = dayStart(DateTime.now());
    return _HomeData(
      await Db.i.counts(),
      await Db.i.overallTotals(),
      await Db.i.sessions(from: t, to: addDays(t, 1)),
      await Db.i.sessions(from: addDays(t, 1), to: addDays(t, 8)),
      await Db.i.sessions(to: t, overdueNoDecision: true, desc: true, limit: 20),
      await Db.i.appointments(from: t, to: addDays(t, 8)),
    );
  }

  void _openSession(BuildContext c, CaseSession s) => Navigator.push(
      c, MaterialPageRoute(builder: (_) => SessionFormScreen(caseId: s.caseId, sessionId: s.id)));

  void _openCase(BuildContext c, CaseSession s) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => CaseDetailScreen(caseId: s.caseId)));

  Widget _sessions(BuildContext c, List<CaseSession> l, {bool showDate = true}) => Column(
        children: l
            .map((s) => SessionTile(
                  s: s,
                  showDate: showDate,
                  onTap: () => _openSession(c, s),
                  onOpenCase: () => _openCase(c, s),
                ))
            .toList(),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('أجندة المحامي'),
        actions: [
          IconButton(
            tooltip: 'المساعد القانوني الذكي',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiScreen())),
          ),
          IconButton(
            tooltip: 'بحث شامل',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GlobalSearchScreen())),
          ),
          PopupMenuButton<String>(
            tooltip: 'خيارات أخرى',
            onSelected: (v) {
              if (v == 'day_sheet') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const DaySheetScreen()));
              } else if (v == 'export') {
                final t = dayStart(DateTime.now());
                Export.menu(context, () => Export.agenda(t, addDays(t, 8), 'أجندة الأيام الثمانية القادمة'));
              } else if (v == 'settings') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'day_sheet',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.today),
                  title: Text('ورقة جلسات اليوم'),
                ),
              ),
              PopupMenuItem(
                value: 'export',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.ios_share),
                  title: Text('تصدير أجندة الأسبوع'),
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.settings_outlined),
                  title: Text('الإعدادات'),
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => const CaseFormScreen())),
        icon: const Icon(Icons.add),
        label: const Text('قضية جديدة'),
      ),
      body: Live<_HomeData>(
        load: _load,
        builder: (c, d) {
          final t = dayStart(DateTime.now());
          final tomorrow = addDays(t, 1);
          final todayAppts = d.appts.where((a) => dayStart(a.date) == t).toList();
          final nextAppts = d.appts.where((a) => dayStart(a.date) != t).toList();
          final tomorrowCount = d.upcoming.where((s) => dayStart(s.date) == tomorrow).length +
              nextAppts.where((a) => dayStart(a.date) == tomorrow).length;
          final todayCount = d.today.length + todayAppts.length;
          final remaining = (d.money['fee'] ?? 0) - (d.money['payment'] ?? 0);
          final active = (d.counts['active'] ?? 0) + (d.counts['postponed'] ?? 0);

          // الشاشة تتمركز بعرض أقصى مناسب للأجهزة اللوحية / الوضع الأفقي.
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      [
                        fmtDate(DateTime.now()),
                        if (todayCount > 0) 'اليوم: $todayCount',
                        if (tomorrowCount > 0) 'غدًا: $tomorrowCount',
                      ].join('  •  '),
                      style: Theme.of(c).textTheme.titleSmall,
                    ),
                  ),
                  const BackupReminder(),
                  FutureBuilder<List<LegalCase>>(
                    future: Db.i.casesWithoutNextSession(),
                    builder: (c2, snap) {
                      final n = snap.data?.length ?? 0;
                      if (n == 0) return const SizedBox.shrink();
                      return Card(
                        color: Theme.of(c2).colorScheme.secondaryContainer,
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.event_busy),
                          title: Text('$n قضية جارية بدون جلسة قادمة',
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () => Navigator.push(c2, MaterialPageRoute(builder: (_) => const NoSessionScreen())),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Row(children: [
                    for (final e in caseStatuses.entries)
                      Expanded(
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.push(
                                c, MaterialPageRoute(builder: (_) => CasesScreen(initialStatus: e.key))),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(children: [
                                Text('${d.counts[e.key] ?? 0}',
                                    style: TextStyle(
                                        fontSize: 20, fontWeight: FontWeight.bold, color: statusColor(e.key))),
                                const SizedBox(height: 0),
                                Text(e.value, style: const TextStyle(fontSize: 12)),
                              ]),
                            ),
                          ),
                        ),
                      ),
                  ]),
                  Card(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.account_balance_wallet_outlined),
                      title: Text('المتبقي من الأتعاب: ${fmtMoney(remaining)}  •  نشطة ومؤجلة: $active'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => Navigator.push(
                            c, MaterialPageRoute(builder: (_) => const DocPrepScreen())),
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 19),
                        label: const Text('تجهيز مستندات PDF', overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => Navigator.push(
                            c, MaterialPageRoute(builder: (_) => const PpoGuideScreen())),
                        icon: const Icon(Icons.public, size: 19),
                        label: const Text('دليل النيابة العامة', overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ]),
                  SectionTitle('جلسات اليوم (${d.today.length})'),
                  if (d.today.isEmpty)
                    const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد جلسات اليوم'))
                  else
                    _sessions(c, d.today, showDate: false),
                  if (todayAppts.isNotEmpty) ...[
                    const SectionTitle('مواعيد اليوم'),
                    for (final a in todayAppts)
                      AppointmentTile(
                        a: a,
                        showDate: false,
                        onTap: () => Navigator.push(
                            c, MaterialPageRoute(builder: (_) => AppointmentFormScreen(appointmentId: a.id))),
                      ),
                  ],
                  if (d.overdue.isNotEmpty)
                    ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text('جلسات سابقة بدون قرار مسجّل (${d.overdue.length})',
                          style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      children: [_sessions(c, d.overdue)],
                    ),
                  SectionTitle('جلسات عاجلة - الأيام السبعة القادمة (${d.upcoming.length})'),
                  if (d.upcoming.isEmpty)
                    const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد جلسات قادمة خلال أسبوع'))
                  else
                    _sessions(c, d.upcoming),
                  SectionTitle('مواعيد هامة قادمة (${nextAppts.length})',
                      trailing: TextButton.icon(
                        onPressed: () => Navigator.push(
                            c, MaterialPageRoute(builder: (_) => const AppointmentFormScreen())),
                        icon: const Icon(Icons.add),
                        label: const Text('موعد / ميعاد'),
                      )),
                  if (nextAppts.isEmpty)
                    const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد مواعيد قادمة'))
                  else
                    for (final a in nextAppts)
                      AppointmentTile(
                        a: a,
                        onTap: () => Navigator.push(
                            c, MaterialPageRoute(builder: (_) => AppointmentFormScreen(appointmentId: a.id))),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
