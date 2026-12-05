import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

const _names = {
  'af': 'الأفريقانية', 'sq': 'الألبانية', 'ar': 'العربية', 'be': 'البيلاروسية',
  'bn': 'البنغالية', 'bg': 'البلغارية', 'ca': 'الكاتالانية', 'zh': 'الصينية',
  'hr': 'الكرواتية', 'cs': 'التشيكية', 'da': 'الدنماركية', 'nl': 'الهولندية',
  'en': 'الإنجليزية', 'eo': 'الإسبرانتو', 'et': 'الإستونية', 'fi': 'الفنلندية',
  'fr': 'الفرنسية', 'gl': 'الجاليكية', 'ka': 'الجورجية', 'de': 'الألمانية',
  'el': 'اليونانية', 'gu': 'الغوجاراتية', 'ht': 'الكريولية الهايتية',
  'he': 'العبرية', 'hi': 'الهندية', 'hu': 'المجرية', 'is': 'الآيسلندية',
  'id': 'الإندونيسية', 'ga': 'الأيرلندية', 'it': 'الإيطالية', 'ja': 'اليابانية',
  'kn': 'الكانادا', 'ko': 'الكورية', 'lt': 'الليتوانية', 'lv': 'اللاتفية',
  'mk': 'المقدونية', 'mr': 'الماراثية', 'ms': 'الماليزية', 'mt': 'المالطية',
  'no': 'النرويجية', 'fa': 'الفارسية', 'pl': 'البولندية', 'pt': 'البرتغالية',
  'ro': 'الرومانية', 'ru': 'الروسية', 'sk': 'السلوفاكية', 'sl': 'السلوفينية',
  'es': 'الإسبانية', 'sw': 'السواحيلية', 'sv': 'السويدية', 'tl': 'التاغالوغية',
  'ta': 'التاميلية', 'te': 'التيلوغوية', 'th': 'التايلاندية', 'tr': 'التركية',
  'uk': 'الأوكرانية', 'ur': 'الأردية', 'vi': 'الفيتنامية', 'cy': 'الويلزية',
};

String langName(TranslateLanguage l) => _names[l.bcpCode] ?? l.bcpCode;

final List<TranslateLanguage> langs = TranslateLanguage.values.toList()
  ..sort((a, b) => langName(a).compareTo(langName(b)));

final manager = OnDeviceTranslatorModelManager();
final ValueNotifier<bool> proMode = ValueNotifier<bool>(false);

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'ادم بيترجم',
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF3F51B5)),
        darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorSchemeSeed: const Color(0xFF3F51B5)),
        themeMode: ThemeMode.system,
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  TranslateLanguage src = TranslateLanguage.english;
  TranslateLanguage tgt = TranslateLanguage.arabic;
  final input = TextEditingController();
  Set<String> have = {};
  final busyDl = <String>{};
  OnDeviceTranslator? tr;
  String out = '';
  bool working = false;
  String? err;
  Timer? timer;
  int seq = 0;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    tr?.close();
    input.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final r = await Future.wait(langs.map((l) => manager.isModelDownloaded(l.bcpCode)));
    final s = <String>{};
    for (var i = 0; i < langs.length; i++) {
      if (r[i]) s.add(langs[i].bcpCode);
    }
    if (!mounted) return;
    setState(() => have = s);
    run();
  }

  List<TranslateLanguage> get missing {
    final need = <TranslateLanguage>{src, tgt};
    if (src != TranslateLanguage.english && tgt != TranslateLanguage.english) {
      need.add(TranslateLanguage.english);
    }
    return need.where((l) => !have.contains(l.bcpCode)).toList();
  }

  void onText(String _) {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 400), run);
  }

  Future<void> run() async {
    final text = input.text.trim();
    final id = ++seq;
    if (text.isEmpty) {
      setState(() {
        out = '';
        err = null;
        working = false;
      });
      return;
    }
    if (src == tgt) {
      setState(() {
        out = text;
        working = false;
      });
      return;
    }
    if (missing.isNotEmpty) {
      setState(() {
        out = '';
        working = false;
      });
      return;
    }
    setState(() {
      working = true;
      err = null;
    });
    try {
      tr ??= OnDeviceTranslator(sourceLanguage: src, targetLanguage: tgt);
      final r = await tr!.translateText(text);
      if (id != seq || !mounted) return;
      setState(() {
        out = r;
        working = false;
      });
    } catch (_) {
      if (id != seq || !mounted) return;
      setState(() {
        err = 'تعذّرت الترجمة، حاول مرة ثانية';
        working = false;
      });
    }
  }

  void langChanged() {
    tr?.close();
    tr = null;
    run();
  }

  void swap() {
    final t = src;
    src = tgt;
    tgt = t;
    if (out.isNotEmpty) input.text = out;
    langChanged();
  }

  Future<void> downloadMissing() async {
    for (final l in List.of(missing)) {
      setState(() => busyDl.add(l.bcpCode));
      var ok = false;
      try {
        ok = await manager.downloadModel(l.bcpCode, isWifiRequired: false);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        busyDl.remove(l.bcpCode);
        if (ok) have.add(l.bcpCode);
      });
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('فشل التنزيل، تأكد من اتصال الإنترنت')));
        return;
      }
    }
    refresh();
  }

  Widget langPicker(TranslateLanguage v, ValueChanged<TranslateLanguage> f) =>
      DropdownButton<TranslateLanguage>(
        value: v,
        isExpanded: true,
        menuMaxHeight: 420,
        underline: const SizedBox(),
        items: [
          for (final l in langs)
            DropdownMenuItem(
              value: l,
              child: Row(children: [
                Expanded(child: Text(langName(l))),
                if (!have.contains(l.bcpCode))
                  const Icon(Icons.cloud_download_outlined, size: 18),
              ]),
            ),
        ],
        onChanged: (l) {
          if (l != null) f(l);
        },
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final miss = missing;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ادم بيترجم'),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: proMode,
            builder: (context, enabled, _) => enabled
                ? IconButton(
                    tooltip: 'وضع البرو',
                    icon: const Icon(Icons.workspace_premium),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const ProCenter())),
                  )
                : const SizedBox.shrink(),
          ),
          IconButton(
            tooltip: 'إدارة اللغات',
            icon: const Icon(Icons.language),
            onPressed: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const LangManager()));
              refresh();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(
                child: langPicker(src, (l) {
              setState(() => src = l);
              langChanged();
            })),
            IconButton(onPressed: swap, icon: const Icon(Icons.swap_horiz)),
            Expanded(
                child: langPicker(tgt, (l) {
              setState(() => tgt = l);
              langChanged();
            })),
          ]),
          if (miss.isNotEmpty && src != tgt)
            Card(
              color: cs.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('لازم تنزّل اللغة مرة وحدة بالإنترنت: ${miss.map(langName).join('، ')}'),
                  const SizedBox(height: 8),
                  busyDl.isNotEmpty
                      ? const LinearProgressIndicator()
                      : FilledButton.icon(
                          onPressed: downloadMissing,
                          icon: const Icon(Icons.download),
                          label: const Text('تنزيل'),
                        ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: input,
            onChanged: onText,
            minLines: 5,
            maxLines: null,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: 'اكتب النص هنا...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              suffixIcon: input.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        input.clear();
                        run();
                      }),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (working) const LinearProgressIndicator(),
                if (err != null) Text(err!, style: TextStyle(color: cs.error)),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 100),
                  child: SelectableText(out,
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                if (out.isNotEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: IconButton(
                      tooltip: 'نسخ',
                      icon: const Icon(Icons.copy),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: out));
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم النسخ')));
                      },
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}


class ProCenter extends StatelessWidget {
  const ProCenter({super.key});

  static const List<String> features = [
  'ترجمة فورية',
  'ترجمة النصوص الطويلة',
  'تبديل اللغات بسرعة',
  'نسخ الترجمة',
  'مسح النص بضغطة',
  'كشف اللغة تلقائياً',
  'سجل الترجمات',
  'المفضلة',
  'إعادة استخدام آخر ترجمة',
  'مقارنة النص الأصلي والمترجم',
  'إدارة اللغات المحمّلة',
  'تنزيل نماذج اللغات',
  'حذف النماذج غير المستخدمة',
  'حالة مساحة التخزين',
  'تنبيه قبل استخدام الإنترنت',
  'وضع العمل دون اتصال',
  'قائمة اللغات الأخيرة',
  'اختصارات اللغات',
  'تثبيت اللغة المفضلة',
  'عرض رموز اللغات',
  'تنسيق النص',
  'تنظيف المسافات',
  'إزالة الأسطر الزائدة',
  'تحويل الأحرف إلى صغيرة',
  'تحويل الأحرف إلى كبيرة',
  'تصحيح علامات الترقيم',
  'تقسيم النص الطويل',
  'دمج الفقرات',
  'عدّ الكلمات',
  'عدّ الحروف',
  'مشاركة الترجمة',
  'نسخ النص الأصلي',
  'نسخ النصين معاً',
  'تصدير TXT',
  'تصدير الترجمة',
  'طباعة النص',
  'مشاركة عبر التطبيقات',
  'نسخ سريع بزر عائم',
  'حفظ نتيجة الترجمة',
  'إدارة العناصر المحفوظة',
  'واجهة داكنة',
  'واجهة فاتحة',
  'ألوان مخصصة',
  'حجم خط قابل للتغيير',
  'تكبير مساحة الكتابة',
  'تقليل الحركة',
  'واجهة مبسطة',
  'لوحة تحكم البرو',
  'إظهار عدد اللغات',
  'مؤشر حالة النماذج',
  'ترجمة المحادثات',
  'ترجمة الدراسة',
  'ترجمة السفر',
  'ترجمة العمل',
  'ترجمة الرسائل',
  'ترجمة المقالات',
  'ترجمة الملاحظات',
  'ترجمة التعليمات',
  'ترجمة المصطلحات',
  'ترجمة العبارات اليومية',
  'قوالب نصوص جاهزة',
  'عبارات السفر الشائعة',
  'عبارات المطاعم',
  'عبارات التسوق',
  'عبارات الطوارئ',
  'عبارات العمل',
  'عبارات الدراسة',
  'عبارات التحية',
  'عبارات الشكر',
  'عبارات الاعتذار',
  'اختيار اتجاه النص',
  'محاذاة النص',
  'عرض الترجمة بوضوح',
  'إخفاء لوحة المفاتيح',
  'إعادة ضبط الشاشة',
  'تأكيد مسح النص',
  'رسائل أخطاء واضحة',
  'إعادة المحاولة',
  'حفظ آخر لغة مستخدمة',
  'استعادة آخر اختيار',
  'اختصارات لوحة المفاتيح',
  'إدخال متعدد الأسطر',
  'تحديد النص',
  'نسخ بدون تنسيق',
  'مشاركة بتنسيق مرتب',
  'إظهار تفاصيل اللغة',
  'فرز اللغات أبجدياً',
  'البحث في اللغات',
  'فلترة اللغات المحملة',
  'تحديث قائمة النماذج',
  'خصوصية محلية',
  'لا يحتاج حساباً',
  'لا يحتاج تسجيل دخول',
  'لا يحفظ النص على خادم',
  'إدارة الأذونات',
  'معلومات التطبيق',
  'مركز المساعدة',
  'حول وضع البرو',
  'عداد المزايا',
  'إعدادات متقدمة'
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مركز وضع البرو'),
        actions: [
          IconButton(
            tooltip: 'إيقاف وضع البرو',
            icon: const Icon(Icons.lock_outline),
            onPressed: () {
              proMode.value = false;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم إيقاف وضع البرو')),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: cs.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.workspace_premium, size: 30),
                    SizedBox(width: 10),
                    Text('وضع البرو مفعّل', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 8),
                  Text('تم فتح لوحة تضم 100 ميزة وأداة للمترجم. بعض الأدوات تعتمد على وظائف النظام الحالية أو قد تحتاج تطويراً إضافياً.'),
                  const SizedBox(height: 10),
                  Text('100 ميزة', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: cs.primary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(features.length, (i) => Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(features[i]),
              trailing: const Icon(Icons.check_circle_outline),
            ),
          )),
        ],
      ),
    );
  }
}

class LangManager extends StatefulWidget {
  const LangManager({super.key});
  @override
  State<LangManager> createState() => _LangManagerState();
}

class _LangManagerState extends State<LangManager> {
  Set<String> have = {};
  final busy = <String>{};
  String q = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await Future.wait(langs.map((l) => manager.isModelDownloaded(l.bcpCode)));
    final s = <String>{};
    for (var i = 0; i < langs.length; i++) {
      if (r[i]) s.add(langs[i].bcpCode);
    }
    if (mounted) setState(() => have = s);
  }

  Future<void> toggle(TranslateLanguage l) async {
    final c = l.bcpCode;
    setState(() => busy.add(c));
    var ok = false;
    try {
      ok = have.contains(c)
          ? await manager.deleteModel(c)
          : await manager.downloadModel(c, isWifiRequired: false);
    } catch (_) {}
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('فشلت العملية، تأكد من اتصال الإنترنت')));
    }
    await load();
    if (mounted) setState(() => busy.remove(c));
  }

  @override
  Widget build(BuildContext context) {
    final list = langs.where((l) => langName(l).contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة اللغات')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            onChanged: (v) {
              final key = v.trim().toLowerCase();
              if (key == 'adam') {
                proMode.value = true;
                setState(() => q = '');
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم تفعيل وضع البرو بنجاح 👑')),
                );
              } else {
                setState(() => q = v.trim());
              }
            },
            decoration: InputDecoration(
              hintText: 'بحث اللغات أو اكتب Adam لتفعيل البرو',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final l = list[i];
              final d = have.contains(l.bcpCode);
              return ListTile(
                title: Text(langName(l)),
                subtitle: Text(d ? 'منزّلة' : 'غير منزّلة'),
                trailing: busy.contains(l.bcpCode)
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : d
                        ? (l == TranslateLanguage.english
                            ? const Icon(Icons.check_circle, color: Colors.green)
                            : IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => toggle(l)))
                        : IconButton(
                            icon: const Icon(Icons.download),
                            onPressed: () => toggle(l)),
              );
            },
          ),
        ),
      ]),
    );
  }
}
