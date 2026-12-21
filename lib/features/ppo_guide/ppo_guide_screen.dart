import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../doc_prep/doc_prep_screen.dart';

class _PpoService {
  final String title;
  final String category;
  final String summary;
  final IconData icon;
  final Color color;
  final String? url;
  final String? urlLabel;
  final List<String> steps;
  final String tip;

  const _PpoService({
    required this.title,
    required this.category,
    required this.summary,
    required this.icon,
    required this.color,
    required this.steps,
    this.url,
    this.urlLabel,
    this.tip = '',
  });
}

/// دليل عملي لخدمات بوابة النيابة العامة المصرية (ppo.gov.eg) ومنصة مصر الرقمية.
class PpoGuideScreen extends StatefulWidget {
  const PpoGuideScreen({super.key});

  @override
  State<PpoGuideScreen> createState() => _PpoGuideScreenState();
}

class _PpoGuideScreenState extends State<PpoGuideScreen> {
  String _selectedCategory = 'الكل';

  static final List<_PpoService> _services = [
    _PpoService(
      title: 'تسجيل الدخول على بوابة النيابة العامة',
      category: 'البداية',
      summary: 'الدخول الآمن إلى البوابة الرسمية بحساب المحامي أو الهوية الرقمية',
      icon: Icons.login_rounded,
      color: AppColors.navy,
      url: 'https://ppo.gov.eg',
      urlLabel: 'فتح ppo.gov.eg',
      steps: const [
        'افتح الموقع الرسمي للنيابة العامة المصرية مباشرة: ppo.gov.eg وتجنّب أي روابط وسيطة.',
        'تأكد من وجود عنوان النطاق الرسمي (ppo.gov.eg) في شريط المتصفح قبل إدخال أي بيانات.',
        'اضغط على «تسجيل الدخول بالهوية الرقمية» للخدمات التي تتطلب حسابًا.',
        'سجّل الدخول برقم الهاتف المحمول أو تطبيق الهوية الرقمية (أو اختر «افتح حساب جديد» إن لم يكن لديك حساب).',
        'بعد الدخول ستعود تلقائيًا إلى البوابة لاستخدام خدمات المحامين أو المواطنين.',
      ],
      tip: 'لا تشارك بيانات الدخول أو رموز التحقق مع أي شخص، وتأكد من خروجك بعد الاستخدام من جهاز مشترك.',
    ),
    _PpoService(
      title: 'خدمات النيابات الجنائية — «طلباتي»',
      category: 'الجنائي',
      summary: 'متابعة جميع الطلبات الجنائية المقدمة وسداد الرسوم من حساب المحامي',
      icon: Icons.folder_shared_outlined,
      color: AppColors.crimson,
      url: 'https://ppo.gov.eg',
      urlLabel: 'الدخول للنيابات الجنائية',
      steps: const [
        'سجّل الدخول إلى بوابة النيابة العامة (ppo.gov.eg) بحساب المحامي.',
        'انتقل إلى قسم «خدمات النيابات الجنائية».',
        'اختر خدمة «طلباتي».',
        'ستظهر لك جميع الطلبات المقدمة من حسابك وحالة كل طلب والرسوم المستحقة.',
        'يمكنك استكمال السداد أو متابعة الاستخراج دون الحاجة لإعادة إدخال أرقام الطلبات.',
      ],
      tip: 'تساعدك الخدمة على متابعة كل الطلبات من مكان واحد دون الاحتفاظ بأرقامها يدويًا.',
    ),
    _PpoService(
      title: 'خدمات النيابات الجنائية — «النسخة الرقمية»',
      category: 'الجنائي',
      summary: 'الاطلاع على المستندات المتاحة إلكترونيًا وتحميلها',
      icon: Icons.description_outlined,
      color: AppColors.blue,
      url: 'https://ppo.gov.eg',
      urlLabel: 'فتح البوابة',
      steps: const [
        'ادخل إلى حسابك على بوابة النيابة العامة (ppo.gov.eg).',
        'افتح قسم «خدمات النيابات الجنائية».',
        'اختر خدمة «النسخة الرقمية».',
        'حدّد الطلب أو المستند المتاح للاطلاع والتحميل وفق الخيارات الظاهرة على البوابة.',
      ],
    ),
    _PpoService(
      title: 'الاستعلام عن الأحكام الجنائية',
      category: 'الجنائي',
      summary: 'معرفة وجود حكم ومتابعته عبر خدمات المواطنين',
      icon: Icons.gavel_rounded,
      color: AppColors.amber,
      url: 'https://ppo.gov.eg',
      urlLabel: 'الذهاب للبوابة',
      steps: const [
        'افتح ppo.gov.eg واختر «خدمات المواطنين» من القائمة أو الصفحة الرئيسية.',
        'اضغط على بطاقة «الاستعلام عن الأحكام الجنائية».',
        'سجّل الدخول عبر صفحة الهوية الرقمية الرسمية عند التحويل إليها.',
        'بعد العودة إلى البوابة أدخل البيانات المطلوبة لمتابعة حالة الحكم.',
      ],
      tip: 'تظهر الرسوم والبيانات الدقيقة المطلوبة داخل الخدمة نفسها بعد تسجيل الدخول.',
    ),
    _PpoService(
      title: 'نيابات الأسرة — استيفاء طلبات القيد والاستخراج',
      category: 'الأسرة',
      summary: 'استكمال المستندات الناقصة إلكترونيًا لتقليل الرفض وإعادة التقديم',
      icon: Icons.family_restroom_rounded,
      color: AppColors.emerald,
      url: 'https://ppo.gov.eg',
      urlLabel: 'فتح بوابة النيابة',
      steps: const [
        'جهّز المستندات المطلوبة بصيغة PDF واضحة قبل البدء (استخدم أداة تجهيز المستندات داخل التطبيق).',
        'ادخل إلى بوابة النيابة العامة ثم إلى خدمات نيابات الأسرة.',
        'اختر خدمة «استيفاء طلبات القيد والاستخراج».',
        'أرفق المستندات الناقصة وعدّل أو استوفِ البيانات المطلوبة ضمن نفس الطلب.',
        'احفظ رقم الطلب وتابع حالته من البوابة لتجنّب تكرار تقديم طلب جديد.',
      ],
    ),
    _PpoService(
      title: 'نيابات المرور والوثائق الشخصية',
      category: 'المرور والوثائق',
      summary: 'الاستعلامات والتصالح وطلبات وثائق الأحوال الشخصية أونلاين',
      icon: Icons.directions_car_outlined,
      color: AppColors.teal,
      url: 'https://ppo.gov.eg',
      urlLabel: 'فتح خدمات المرور',
      steps: const [
        'افتح البوابة الرسمية للنيابة العامة ppo.gov.eg.',
        'اختر «خدمات نيابات المرور» أو «الوثائق الشخصية».',
        'أدخل بيانات المركبة أو صاحب الطلب حسب نوع الخدمة.',
        'راجع تفاصيل الخدمة والرسوم الظاهرة على الشاشة قبل التأكيد.',
      ],
    ),
    _PpoService(
      title: 'استعلام عن بيانات الدعوى (منصة مصر الرقمية)',
      category: 'مصر الرقمية',
      summary: 'الاستعلام الإلكتروني عن بيانات الدعوى عبر digital.gov.eg',
      icon: Icons.account_balance_outlined,
      color: AppColors.purple,
      url: 'https://digital.gov.eg',
      urlLabel: 'فتح مصر الرقمية',
      steps: const [
        'افتح منصة مصر الرقمية digital.gov.eg وسجّل الدخول.',
        'ابحث عن خدمة «استعلام عن بيانات الدعوى».',
        'اقرأ الشروط والأحكام ووافق عليها وتأكد من صحة بيانات المحامي.',
        'أكمل البيانات المطلوبة للوصول إلى حالة الدعوى.',
      ],
    ),
  ];

  static const _categories = ['الكل', 'البداية', 'الجنائي', 'الأسرة', 'المرور والوثائق', 'مصر الرقمية'];

  Future<void> _openUrl(String raw) async {
    final uri = Uri.parse(raw);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        toast(context, 'تعذّر فتح الرابط: $raw');
      }
    } catch (_) {
      if (mounted) toast(context, 'تعذّر فتح الرابط');
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedCategory == 'الكل'
        ? _services
        : _services.where((s) => s.category == _selectedCategory).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('دليل النيابة العامة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, Color(0xFF2D5382)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.public, color: Colors.white),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'البوابة الرسمية للنيابة العامة المصرية',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'دليل عملي لخطوات تنفيذ الخدمات الإلكترونية للمحامين والمواطنين.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _openUrl('https://ppo.gov.eg'),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('فتح ppo.gov.eg'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.65)),
                      ),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const DocPrepScreen()),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('تجهيز مستندات PDF'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (c, i) {
                final cat = _categories[i];
                final selected = cat == _selectedCategory;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          for (final s in filtered)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: CircleAvatar(
                  backgroundColor: s.color.withValues(alpha: 0.14),
                  child: Icon(s.icon, color: s.color, size: 22),
                ),
                title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                subtitle: Text(s.summary, style: const TextStyle(fontSize: 12)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(),
                  for (var idx = 0; idx < s.steps.length; idx++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 11,
                            backgroundColor: s.color.withValues(alpha: 0.16),
                            child: Text(
                              '${idx + 1}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: s.color),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(s.steps[idx], style: const TextStyle(height: 1.45))),
                        ],
                      ),
                    ),
                  if (s.tip.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4, bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, size: 18, color: AppColors.gold),
                          const SizedBox(width: 8),
                          Expanded(child: Text(s.tip, style: const TextStyle(fontSize: 12.5))),
                        ],
                      ),
                    ),
                  if (s.url != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _openUrl(s.url!),
                        icon: const Icon(Icons.open_in_new, size: 17),
                        label: Text(s.urlLabel ?? 'فتح الخدمة'),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'ملاحظة: تفاصيل كل طلب والرسوم المقررة تظهر رسميًا داخل بوابة النيابة العامة بعد تسجيل الدخول، وقد تتغير الإجراءات من وقت لآخر. هذا الدليل إرشادي مستقل وغير تابع لجهة حكومية.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
