import 'package:flutter/material.dart';

import '../../core/utils.dart';
import 'inheritance_engine.dart';

class _Row {
  final String key, label;
  final int max;
  const _Row(this.key, this.label, this.max);
}

const _common = <_Row>[
  _Row('father', 'الأب', 1),
  _Row('mother', 'الأم', 1),
  _Row('grandfather', 'الجد (أبو الأب)', 1),
  _Row('gm_mother', 'الجدة لأم (أم الأم)', 1),
  _Row('gm_father', 'الجدة لأب (أم الأب)', 1),
  _Row('sons', 'الأبناء', 20),
  _Row('daughters', 'البنات', 20),
  _Row('sons_son', 'أبناء الابن', 20),
  _Row('sons_daughters', 'بنات الابن', 20),
  _Row('full_bro', 'الإخوة الأشقاء', 20),
  _Row('full_sis', 'الأخوات الشقيقات', 20),
  _Row('pat_bro', 'الإخوة لأب', 20),
  _Row('pat_sis', 'الأخوات لأب', 20),
  _Row('mat_sibs', 'الإخوة والأخوات لأم', 20),
];

const _labels = <String, String>{
  'husband': 'الزوج',
  'wives': 'الزوجات',
  'father': 'الأب',
  'mother': 'الأم',
  'grandfather': 'الجد',
  'grandmothers': 'الجدة/الجدات',
  'sons': 'الأبناء',
  'daughters': 'البنات',
  'sons_son': 'أبناء الابن',
  'sons_daughters': 'بنات الابن',
  'full_bro': 'الإخوة الأشقاء',
  'full_sis': 'الأخوات الشقيقات',
  'pat_bro': 'الإخوة لأب',
  'pat_sis': 'الأخوات لأب',
  'mat_sibs': 'الإخوة والأخوات لأم',
};

class InheritanceScreen extends StatefulWidget {
  const InheritanceScreen({super.key});
  @override
  State<InheritanceScreen> createState() => _InheritanceScreenState();
}

class _InheritanceScreenState extends State<InheritanceScreen> {
  bool deceasedMale = true;
  final Map<String, int> counts = {};
  final estate = TextEditingController();
  final debts = TextEditingController();
  final will = TextEditingController();
  InheritResult? result;
  double net = 0;
  double willAmount = 0;
  bool willCut = false;

  @override
  void dispose() {
    estate.dispose();
    debts.dispose();
    will.dispose();
    super.dispose();
  }

  void _set(String k, int v, int max) {
    setState(() {
      counts[k] = v < 0 ? 0 : (v > max ? max : v);
      result = null;
    });
  }

  void _calc() {
    final h = Map<String, int>.from(counts);
    if (deceasedMale) {
      h.remove('husband');
    } else {
      h.remove('wives');
    }
    final r = computeInheritance(h);
    final e = parseAmount(estate.text) ?? 0;
    final d = parseAmount(debts.text) ?? 0;
    final w = parseAmount(will.text) ?? 0;
    var n = e - d;
    if (n < 0) n = 0;
    var wa = w;
    final third = n / 3;
    var cut = false;
    if (wa > third) {
      wa = third;
      cut = true;
    }
    setState(() {
      result = r;
      net = n - wa;
      willAmount = wa;
      willCut = cut;
    });
  }

  Widget _stepper(String k, String label, int max) {
    final v = counts[k] ?? 0;
    return ListTile(
      dense: true,
      title: Text(label),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: v > 0 ? () => _set(k, v - 1, max) : null,
        ),
        SizedBox(width: 28, child: Text('$v', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          onPressed: v < max ? () => _set(k, v + 1, max) : null,
        ),
      ]),
    );
  }

  String _note(String n) {
    switch (n) {
      case 'awl':
        return 'المسألة عائلة: زادت الفروض على التركة، فخُفّضت الأنصبة بنسبة فروضها (العول).';
      case 'radd':
        return 'بقي من التركة فضلة ولا عصبة، فرُدّت على أصحاب الفروض من غير الزوجين بنسبة فروضهم (م 30).';
      case 'radd_spouse':
        return 'لا وارث غير الزوج/الزوجة، فيُرد عليه الباقي.';
      case 'umariya':
        return 'مسألة عمرية: للأم ثلث الباقي بعد فرض الزوج/الزوجة.';
      case 'bayt_mal':
        return 'بقي جزء من التركة لا وارث له بالفرض أو التعصيب (ذوو الأرحام أو بيت المال).';
    }
    return n;
  }

  Widget _results() {
    final r = result!;
    if (r.error != null) {
      return Card(
        color: Colors.orange.withValues(alpha: 0.15),
        child: Padding(padding: const EdgeInsets.all(14), child: Text(r.error!)),
      );
    }
    final keys = r.shares.keys.toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Column(children: [
          for (final k in keys)
            ListTile(
              title: Text(_labels[k] ?? k, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${r.shares[k]}  •  ${(r.shares[k]!.value * 100).toStringAsFixed(2)}%'
                '${(r.counts[k] ?? 0) > 1 ? '\nللفرد الواحد: ${fmtMoney(net * r.shares[k]!.value / r.counts[k]!)}' : ''}',
              ),
              trailing: Text(net > 0 ? fmtMoney(net * r.shares[k]!.value) : '', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
        ]),
      ),
      if (net > 0)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'صافي التركة للتوزيع: ${fmtMoney(net)}'
            '${willAmount > 0 ? '\nالوصية المنفّذة: ${fmtMoney(willAmount)}' : ''}'
            '${willCut ? '\n(الوصية زادت على الثلث فخُفّضت للثلث، وما زاد يتوقف على إجازة الورثة)' : ''}',
            style: const TextStyle(fontSize: 13),
          ),
        ),
      for (final n in r.notes)
        Padding(padding: const EdgeInsets.only(top: 4), child: Text('• ${_note(n)}', style: const TextStyle(fontSize: 12))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حاسبة المواريث')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Text('المتوفى', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          ChoiceChip(
            label: const Text('ذكر'),
            selected: deceasedMale,
            onSelected: (_) => setState(() {
              deceasedMale = true;
              result = null;
            }),
          ),
          ChoiceChip(
            label: const Text('أنثى'),
            selected: !deceasedMale,
            onSelected: (_) => setState(() {
              deceasedMale = false;
              result = null;
            }),
          ),
        ]),
        const SizedBox(height: 8),
        Card(
          child: Column(children: [
            if (deceasedMale) _stepper('wives', 'الزوجات (حتى 4)', 4) else _stepper('husband', 'الزوج', 1),
            for (final r in _common) _stepper(r.key, r.label, r.max),
          ]),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: estate,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'إجمالي التركة (اختياري)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: debts,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'الديون ومصاريف التجهيز (اختياري)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: will,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'الوصية لغير وارث (اختياري، بحد أقصى الثلث)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _calc, icon: const Icon(Icons.calculate), label: const Text('احسب الأنصبة')),
        const SizedBox(height: 12),
        if (result != null) _results(),
        const SizedBox(height: 16),
        const Text(
          'تنبيه: الحاسبة تدعم الحالات الشائعة (الفروض والتعصيب والحجب والعول والرد والعمرية) وفق القانون 77 لسنة 1943. '
          'لا تشمل مقاسمة الجد مع الإخوة، ولا ذوي الأرحام، ولا الوصية الواجبة (القانون 71 لسنة 1946)، ولا موانع الإرث. '
          'راجع الحسابات والنصوص الرسمية قبل الاعتماد عليها في أي مذكرة أو دعوى.',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      ]),
    );
  }
}
