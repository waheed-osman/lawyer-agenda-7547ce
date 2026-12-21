/// محرك المواريث: أصحاب الفروض والعصبات والحجب والعول والرد
/// وفق قانون المواريث المصري رقم 77 لسنة 1943 والفقه الإسلامي.
/// الحالات المعقدة غير المدعومة تُرجع رسالة تحذير بدل نتيجة قد تكون خاطئة.

int _gcd(int a, int b) {
  while (b != 0) {
    final t = a % b;
    a = b;
    b = t;
  }
  return a;
}

class Frac {
  final int n;
  final int d;
  const Frac._(this.n, this.d);
  factory Frac(int n, [int d = 1]) {
    var g = _gcd(n.abs(), d);
    if (g == 0) g = 1;
    return Frac._(n ~/ g, d ~/ g);
  }
  static final Frac zero = Frac(0);
  static final Frac one = Frac(1);
  Frac plus(Frac o) => Frac(n * o.d + o.n * d, d * o.d);
  Frac minus(Frac o) => Frac(n * o.d - o.n * d, d * o.d);
  Frac times(Frac o) => Frac(n * o.n, d * o.d);
  Frac dividedBy(Frac o) => Frac(n * o.d, d * o.n);
  int compareTo(Frac o) => n * o.d - o.n * d;
  double get value => n / d;
  bool get isZero => n == 0;
  @override
  String toString() => d == 1 ? '$n' : '$n/$d';
}

class InheritResult {
  /// مفتاح الوارث ← نصيبه من صافي التركة.
  final Map<String, Frac> shares;
  /// عدد الأفراد في كل مفتاح (لحساب نصيب الفرد).
  final Map<String, int> counts;
  final List<String> notes; // awl, radd, radd_spouse, umariya, bayt_mal
  final String? error;
  InheritResult(this.shares, this.counts, this.notes, [this.error]);
  factory InheritResult.fail(String m) => InheritResult({}, {}, [], m);
}

InheritResult computeInheritance(Map<String, int> h) {
  int g(String k) => h[k] ?? 0;
  final husband = g('husband');
  final wives = g('wives');
  var father = g('father');
  final mother = g('mother');
  var gf = g('grandfather');
  var gmm = g('gm_mother');
  var gmp = g('gm_father');
  final sons = g('sons');
  final dau = g('daughters');
  var ss = g('sons_son');
  var sd = g('sons_daughters');
  var fb = g('full_bro');
  var fs = g('full_sis');
  var pb = g('pat_bro');
  var ps = g('pat_sis');
  var ms = g('mat_sibs');

  if (husband + wives + father + mother + gf + gmm + gmp + sons + dau + ss + sd + fb + fs + pb + ps + ms == 0) {
    return InheritResult.fail('اختر وارثًا واحدًا على الأقل.');
  }
  if (husband > 0 && wives > 0) return InheritResult.fail('لا يجتمع زوج وزوجة في مسألة واحدة.');
  if (wives > 4) return InheritResult.fail('الزوجات لا يزدن عن أربع.');
  if (gf > 0 && father == 0 && (fb + fs + pb + ps) > 0) {
    return InheritResult.fail(
        'اجتماع الجد مع الإخوة والأخوات (مقاسمة الجد وما يتفرع عنها كالأكدرية) حالة تحتاج حسابًا يدويًا ومراجعة المحكمة أو دار الإفتاء، ولم تُحسب هنا تفاديًا للخطأ.');
  }

  final male = sons > 0 || ss > 0;
  final desc = male || dau > 0 || sd > 0;
  final sibsCount = fb + fs + pb + ps + ms;

  // الحجب
  if (male || father > 0) {
    fb = 0;
    fs = 0;
    pb = 0;
    ps = 0;
  }
  var msEff = ms;
  if (desc || father > 0 || gf > 0) msEff = 0;
  if (gf > 0 && father > 0) gf = 0;
  if (mother > 0) {
    gmm = 0;
    gmp = 0;
  }
  if (father > 0) gmp = 0;
  if (sons > 0) {
    ss = 0;
    sd = 0;
  }

  final fards = <String, Frac>{};
  final notes = <String>[];

  if (husband > 0) fards['husband'] = desc ? Frac(1, 4) : Frac(1, 2);
  if (wives > 0) fards['wives'] = desc ? Frac(1, 8) : Frac(1, 4);

  var umariya = false;
  if (mother > 0) {
    if (desc || sibsCount >= 2) {
      fards['mother'] = Frac(1, 6);
    } else if ((husband > 0 || wives > 0) && father > 0) {
      umariya = true;
    } else {
      fards['mother'] = Frac(1, 3);
    }
  }

  final grandmothers = (gmm > 0 ? 1 : 0) + (gmp > 0 ? 1 : 0);
  if (grandmothers > 0) fards['grandmothers'] = Frac(1, 6);

  String? topKey;
  if (father > 0) {
    topKey = 'father';
  } else if (gf > 0) {
    topKey = 'grandfather';
  }
  var topAsaba = false;
  if (topKey != null) {
    if (male) {
      fards[topKey] = Frac(1, 6);
    } else if (desc) {
      fards[topKey] = Frac(1, 6);
      topAsaba = true;
    } else {
      topAsaba = true;
    }
  }

  if (msEff > 0) fards['mat_sibs'] = msEff == 1 ? Frac(1, 6) : Frac(1, 3);

  if (dau > 0 && sons == 0) {
    fards['daughters'] = dau == 1 ? Frac(1, 2) : Frac(2, 3);
  }

  if (sons == 0) {
    if (ss > 0) {
      // أبناء الابن يعصّبون بنات الابن
    } else if (sd > 0) {
      if (dau == 0) {
        fards['sons_daughters'] = sd == 1 ? Frac(1, 2) : Frac(2, 3);
      } else if (dau == 1) {
        fards['sons_daughters'] = Frac(1, 6);
      }
      // ابنتان فأكثر: تُحجب بنت الابن ما لم يعصّبها ابن ابن
    }
  }

  final femaleDescOnly = (dau > 0 || sd > 0) && !male;
  var fsGhayr = false;
  if (fb == 0 && fs > 0 && !male) {
    if (femaleDescOnly) {
      fsGhayr = true;
    } else {
      fards['full_sis'] = fs == 1 ? Frac(1, 2) : Frac(2, 3);
    }
  }

  var psGhayr = false;
  if (pb == 0 && ps > 0) {
    if (fb > 0 || fsGhayr || fs >= 2) {
      ps = 0;
    } else if (fs == 1 && fards.containsKey('full_sis')) {
      fards['pat_sis'] = Frac(1, 6);
    } else if (femaleDescOnly) {
      psGhayr = true;
    } else {
      fards['pat_sis'] = ps == 1 ? Frac(1, 2) : Frac(2, 3);
    }
  }
  if (pb > 0 && (fb > 0 || fsGhayr)) {
    pb = 0;
    ps = 0;
  }

  var total = Frac.zero;
  fards.forEach((k, v) {
    total = total.plus(v);
  });

  if (umariya) {
    final sp = fards.containsKey('husband') ? fards['husband']! : fards['wives']!;
    fards['mother'] = Frac.one.minus(sp).times(Frac(1, 3));
    notes.add('umariya');
    total = Frac.zero;
    fards.forEach((k, v) {
      total = total.plus(v);
    });
  }

  Map<String, int> countsOf() => {
        'husband': husband,
        'wives': wives,
        'father': father,
        'mother': mother,
        'grandfather': gf,
        'grandmothers': grandmothers,
        'sons': sons,
        'daughters': dau,
        'sons_son': ss,
        'sons_daughters': sd,
        'full_bro': fb,
        'full_sis': fs,
        'pat_bro': pb,
        'pat_sis': ps,
        'mat_sibs': msEff,
      };

  if (total.compareTo(Frac.one) > 0) {
    final out = <String, Frac>{};
    fards.forEach((k, v) {
      out[k] = v.dividedBy(total);
    });
    notes.add('awl');
    return InheritResult(out, countsOf(), notes);
  }

  var rem = Frac.one.minus(total);
  final out = Map<String, Frac>.from(fards);

  // العصبات حسب الترتيب
  var heirs = <MapEntry<String, int>>[];
  if (sons > 0) {
    heirs = [MapEntry('sons', sons * 2), MapEntry('daughters', dau)];
  } else if (ss > 0) {
    heirs = [MapEntry('sons_son', ss * 2), MapEntry('sons_daughters', sd)];
  } else if (topAsaba && topKey != null) {
    heirs = [MapEntry(topKey, 1)];
  } else if (fb > 0) {
    heirs = [MapEntry('full_bro', fb * 2), MapEntry('full_sis', fs)];
  } else if (fsGhayr) {
    heirs = [MapEntry('full_sis', fs)];
  } else if (pb > 0) {
    heirs = [MapEntry('pat_bro', pb * 2), MapEntry('pat_sis', ps)];
  } else if (psGhayr) {
    heirs = [MapEntry('pat_sis', ps)];
  }
  heirs = heirs.where((e) => e.value > 0).toList();

  if (!rem.isZero && heirs.isNotEmpty) {
    var w = 0;
    for (final e in heirs) {
      w += e.value;
    }
    for (final e in heirs) {
      final add = rem.times(Frac(e.value, w));
      out[e.key] = out.containsKey(e.key) ? out[e.key]!.plus(add) : add;
    }
    rem = Frac.zero;
  }

  if (!rem.isZero && heirs.isEmpty) {
    final keys = out.keys.where((k) => k != 'husband' && k != 'wives').toList();
    if (keys.isNotEmpty) {
      var t = Frac.zero;
      for (final k in keys) {
        t = t.plus(out[k]!);
      }
      final before = Map<String, Frac>.from(out);
      for (final k in keys) {
        out[k] = before[k]!.plus(rem.times(before[k]!.dividedBy(t)));
      }
      rem = Frac.zero;
      notes.add('radd');
    } else if (out.isNotEmpty) {
      final before = Map<String, Frac>.from(out);
      for (final k in before.keys) {
        out[k] = before[k]!.plus(rem);
      }
      rem = Frac.zero;
      notes.add('radd_spouse');
    }
  }
  if (!rem.isZero) notes.add('bayt_mal');
  if (out.isEmpty) {
    return InheritResult.fail(
        'لا يوجد وارث بالفرض أو التعصيب في المدخلات. التركة تؤول لذوي الأرحام أو بيت المال، وهذه الحالة لم تُحسب هنا.');
  }
  return InheritResult(out, countsOf(), notes);
}
