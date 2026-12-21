import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'theme.dart';

const caseTypes = [
  'مدني', 'جنائي', 'أسرة', 'تجاري', 'إداري', 'عمالي', 'جنح', 'جنح توريد', 'جنايات',
  'إيجارات', 'ضرائب', 'أحوال شخصية', 'أخرى'
];

/// تصنيفات المذكرات والمستندات النصية داخل القضية.
const docCategories = ['مذكرة دفاع', 'طعن', 'صحيفة / عريضة', 'مستند', 'ملاحظات عمل', 'أخرى'];

/// أنواع الحركات المالية.
/// fee = أتعاب متفق عليها • payment = دفعة أتعاب مستلمة
/// deposit = أمانة مستلمة من الموكل • expense = مصروفات قضائية (تُخصم من الأمانة)
const moneyKinds = <String, String>{
  'fee': 'أتعاب متفق عليها',
  'payment': 'دفعة أتعاب',
  'deposit': 'أمانة مستلمة',
  'expense': 'مصروفات قضائية',
};

/// أنواع الالتزامات الشخصية والعائلية.
/// incoming = مبلغ مستحق لي (أقبضه) • وإلا فهو التزام عليّ (أدفعه).
class ObligationKind {
  final String label;
  final String partyLabel;
  final IconData icon;
  final Color color;
  final bool incoming;
  const ObligationKind(this.label, this.partyLabel, this.icon, this.color, {this.incoming = false});
}

const obligationKinds = <String, ObligationKind>{
  'owed_to_me': ObligationKind('دَين لي', 'اسم المدين', Icons.south_west, AppColors.emerald, incoming: true),
  'owed_by_me': ObligationKind('دَين عليّ', 'اسم الدائن', Icons.north_east, AppColors.crimson),
  'rent_in': ObligationKind('إيجار لي', 'اسم المستأجر', Icons.home_work_outlined, AppColors.teal, incoming: true),
  'rent_out': ObligationKind('إيجار عليّ', 'اسم المؤجّر', Icons.house_outlined, AppColors.amber),
  'installment': ObligationKind('قسط', 'الجهة', Icons.credit_score_outlined, AppColors.purple),
  'bill': ObligationKind('فاتورة', 'الجهة (كهرباء/مياه/غاز/إنترنت...)', Icons.receipt_long_outlined, AppColors.blue),
  'expense': ObligationKind('مصروف', 'الجهة', Icons.shopping_bag_outlined, AppColors.brown),
  'other': ObligationKind('أخرى', 'الجهة', Icons.more_horiz, AppColors.slate),
};

ObligationKind obligationKind(String k) => obligationKinds[k] ?? obligationKinds['other']!;

const repeatLabels = <String, String>{'none': 'مرة واحدة', 'monthly': 'شهريًا', 'yearly': 'سنويًا'};

/// إضافة أشهر مع الحفاظ على اليوم (31 يناير + شهر = 28/29 فبراير).
DateTime addMonths(DateTime d, int n) {
  final total = d.year * 12 + (d.month - 1) + n;
  final y = total ~/ 12;
  final m = total % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > last ? last : d.day);
}

const appointmentColor = AppColors.teal;

/// أنواع المواعيد والمواعيد القانونية (لا ترتبط بقضية بالضرورة).
/// legal = ميعاد قانوني/إجرائي يُنبَّه له قبلها بأيام.
class ApptKind {
  final String label;
  final Color color;
  final bool legal;
  const ApptKind(this.label, this.color, {this.legal = false});
}

const appointmentKinds = <String, ApptKind>{
  'certificate': ApptKind('تقديم على شهادة', AppColors.brown, legal: true),
  'opposition': ApptKind('معارضة', AppColors.amber, legal: true),
  'appeal': ApptKind('استئناف', AppColors.crimson, legal: true),
  'cassation': ApptKind('نقض', AppColors.purple, legal: true),
  'fees': ApptKind('سداد رسوم', AppColors.amber),
  'copy': ApptKind('استلام صورة', AppColors.emerald),
  'meeting': ApptKind('اجتماع', AppColors.teal),
  'other': ApptKind('أخرى', AppColors.slate),
};

ApptKind apptKind(String k) => appointmentKinds[k] ?? appointmentKinds['other']!;

String fmtTime(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// يقبل الأرقام العربية (٠-٩) والإنجليزية، ويتجاهل فواصل الآلاف.
double? parseAmount(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.trim().runes.map(String.fromCharCode)) {
    final i = ar.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (ch == ',' || ch == '،') {
      continue;
    } else if (ch == '٫') {
      b.write('.');
    } else {
      b.write(ch);
    }
  }
  return double.tryParse(b.toString());
}

const caseStatuses = <String, String>{
  'active': 'جارية',
  'postponed': 'مؤجلة',
  'won': 'مكتسبة',
  'lost': 'خاسرة',
};

const sessionTypes = <String, String>{
  'pleading': 'مرافعة',
  'verdict': 'حكم',
  'announce': 'تأجيل لإعلان',
  'experts': 'خبراء',
  'investigation': 'تحقيق',
  'other': 'أخرى',
};

/// أنواع التوكيل.
const poaKinds = ['عام', 'خاص', 'قضايا', 'إنهاء', 'أخرى'];

const clientRoles = ['مدعي', 'مدعى عليه', 'متهم', 'مجني عليه', 'طالب', 'مطلوب ضده'];

const templateCategories = [
  'أحكام نقض', 'صحف دعاوى', 'مذكرات', 'طعون', 'إنذارات', 'عقود', 'طلبات', 'أخرى'
];

Color statusColor(String s) {
  switch (s) {
    case 'active':
      return AppColors.blue;
    case 'postponed':
      return AppColors.amber;
    case 'won':
      return AppColors.emerald;
    case 'lost':
      return AppColors.crimson;
  }
  return Colors.grey;
}

Color sessionColor(String t) {
  switch (t) {
    case 'pleading':
      return AppColors.blue;
    case 'verdict':
      return AppColors.crimson;
    case 'announce':
      return AppColors.amber;
    case 'experts':
      return AppColors.purple;
    case 'investigation':
      return AppColors.teal;
  }
  return AppColors.slate;
}

DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

String fmtDate(DateTime d) => DateFormat('EEEE d MMMM y', 'ar').format(d);
String fmtShort(DateTime d) => DateFormat('y/MM/dd', 'en').format(d);
String fmtMoney(num v) => NumberFormat('#,##0.##', 'en').format(v);

String caseLabel(String number, String year) =>
    year.trim().isEmpty ? 'قضية رقم $number' : 'قضية رقم $number لسنة $year';

String relText(DateTime d) {
  final n = dayStart(d).difference(dayStart(DateTime.now())).inDays;
  if (n == 0) return 'اليوم';
  if (n == 1) return 'غدًا';
  if (n == 2) return 'بعد يومين';
  if (n > 2 && n <= 10) return 'بعد $n أيام';
  if (n > 10) return 'بعد $n يومًا';
  if (n == -1) return 'أمس';
  if (n == -2) return 'منذ يومين';
  if (n < -2 && n >= -10) return 'منذ ${-n} أيام';
  return 'منذ ${-n} يومًا';
}

void toast(BuildContext c, String m) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));
}

Future<bool> confirm(BuildContext c, String msg, {String ok = 'تأكيد'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

String fmtBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
}
