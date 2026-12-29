import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const String appVersion = 'v1.0.0';
const List<String> prayerKeys = ['imsak', 'gunes', 'ogle', 'ikindi', 'aksam', 'yatsi'];
const Map<String, String> prayerNames = {
  'imsak': 'İmsak',
  'gunes': 'Güneş',
  'ogle': 'Öğle',
  'ikindi': 'İkindi',
  'aksam': 'Akşam',
  'yatsi': 'Yatsı',
};

const Map<String, String> cityMap = {
  'Adana': 'Adana','Adıyaman': 'Adiyaman','Afyonkarahisar': 'Afyonkarahisar','Ağrı': 'Agri','Amasya': 'Amasya','Ankara': 'Ankara','Antalya': 'Antalya','Artvin': 'Artvin','Aydın': 'Aydin','Balıkesir': 'Balikesir','Bilecik': 'Bilecik','Bingöl': 'Bingol','Bitlis': 'Bitlis','Bolu': 'Bolu','Burdur': 'Burdur','Bursa': 'Bursa','Çanakkale': 'Canakkale','Çankırı': 'Cankiri','Çorum': 'Corum','Denizli': 'Denizli','Diyarbakır': 'Diyarbakir','Edirne': 'Edirne','Elazığ': 'Elazig','Erzincan': 'Erzincan','Erzurum': 'Erzurum','Eskişehir': 'Eskisehir','Gaziantep': 'Gaziantep','Giresun': 'Giresun','Gümüşhane': 'Gumushane','Hakkâri': 'Hakkari','Hatay': 'Hatay','Isparta': 'Isparta','Mersin': 'Mersin','İstanbul': 'Istanbul','İzmir': 'Izmir','Kars': 'Kars','Kastamonu': 'Kastamonu','Kayseri': 'Kayseri','Kırklareli': 'Kirklareli','Kırşehir': 'Kirsehir','Kocaeli': 'Kocaeli','Konya': 'Konya','Kütahya': 'Kutahya','Malatya': 'Malatya','Manisa': 'Manisa','Kahramanmaraş': 'Kahramanmaras','Mardin': 'Mardin','Muğla': 'Mugla','Muş': 'Mus','Nevşehir': 'Nevsehir','Niğde': 'Nigde','Ordu': 'Ordu','Rize': 'Rize','Sakarya': 'Sakarya','Samsun': 'Samsun','Siirt': 'Siirt','Sinop': 'Sinop','Sivas': 'Sivas','Tekirdağ': 'Tekirdag','Tokat': 'Tokat','Trabzon': 'Trabzon','Tunceli': 'Tunceli','Şanlıurfa': 'Sanliurfa','Uşak': 'Usak','Van': 'Van','Yozgat': 'Yozgat','Zonguldak': 'Zonguldak','Aksaray': 'Aksaray','Bayburt': 'Bayburt','Karaman': 'Karaman','Kırıkkale': 'Kirikkale','Batman': 'Batman','Şırnak': 'Sirnak','Bartın': 'Bartin','Ardahan': 'Ardahan','Iğdır': 'Igdir','Yalova': 'Yalova','Karabük': 'Karabuk','Kilis': 'Kilis','Osmaniye': 'Osmaniye','Düzce': 'Duzce',
};
final List<String> cityList = cityMap.keys.toList();
const List<String> trMonths = ['', 'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
const List<String> trWeekdays = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

class PrayerDayData {
  final Map<String, String> times;
  final String hijri;
  PrayerDayData({required this.times, required this.hijri});
}

class PrayerNotifSetting {
  bool enabled;
  int minutesBefore;
  bool onTime;
  PrayerNotifSetting({this.enabled = true, this.minutesBefore = 10, this.onTime = true});
}

class ApiService {
  static String _hijriTr(String en) {
    final l = en.toLowerCase();
    if (l.contains('muharram')) return 'Muharrem';
    if (l.contains('safar')) return 'Safer';
    if (l.contains('rabi') && l.contains('awwal')) return 'Rebiülevvel';
    if (l.contains('rabi')) return 'Rebiülâhir';
    if (l.contains('jumada') && l.contains('awwal')) return 'Cemaziyelevvel';
    if (l.contains('jumada')) return 'Cemaziyelâhir';
    if (l.contains('rajab')) return 'Recep';
    if (l.contains('sha') && l.contains('ban')) return 'Şaban';
    if (l.contains('ramadan')) return 'Ramazan';
    if (l.contains('shawwal')) return 'Şevval';
    if (l.contains('hijjah')) return 'Zilhicce';
    if (l.contains('dhu') || l.contains('dhul') || l.contains('qa')) return 'Zilkade';
    return en;
  }

  static Future<PrayerDayData> fetch(String cityTr) async {
    final cityEn = cityMap[cityTr] ?? 'Istanbul';
    final uri = Uri.parse('https://api.aladhan.com/v1/timingsByCity?city=$cityEn&country=Turkey&method=13&school=1');
    final res = await http.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('Sunucu hatasi ${res.statusCode}');
    final body = jsonDecode(res.body);
    final t = body['data']['timings'] as Map;
    String c(dynamic v) {
      if (v == null) return '--:--';
      final s = v.toString();
      return s.length >= 5 ? s.substring(0, 5) : s;
    }
    final times = <String, String>{
      'imsak': c(t['Fajr']),
      'gunes': c(t['Sunrise']),
      'ogle': c(t['Dhuhr']),
      'ikindi': c(t['Asr']),
      'aksam': c(t['Maghrib']),
      'yatsi': c(t['Isha']),
    };
    String hijriStr = '';
    try {
      final h = body['data']['date']['hijri'];
      final d = h['day'].toString();
      final mEn = h['month']['en'].toString();
      final y = h['year'].toString();
      hijriStr = '$d ${_hijriTr(mEn)} $y';
    } catch (_) {}
    return PrayerDayData(times: times, hijri: hijriStr);
  }
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin plugin = FlutterLocalNotificationsPlugin();
  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
    } catch (_) {}
    const a = AndroidInitializationSettings('@mipmap/ic_launcher');
    const s = InitializationSettings(android: a);
    await plugin.initialize(s);
    final channel = AndroidNotificationChannel('namaz_vakti_channel', 'Namaz Vakti', description: 'Namaz vakitleri', importance: Importance.max);
    await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(channel);
  }

  static Future<void> requestPermissions() async {
    final a = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestNotificationsPermission();
    try {
      await a?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  static Future<void> cancelAll() async {
    await plugin.cancelAll();
  }

  static tz.TZDateTime _next(int h, int m) {
    final now = tz.TZDateTime.now(tz.local);
    var s = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    if (!s.isAfter(now)) s = s.add(const Duration(days: 1));
    return s;
  }

  static Future<void> scheduleAll({required Map<String, String> times, required Map<String, PrayerNotifSetting> settings, required bool master}) async {
    await cancelAll();
    if (!master) return;
    const det = NotificationDetails(
      android: AndroidNotificationDetails('namaz_vakti_channel', 'Namaz Vakti', channelDescription: 'Namaz hatirlatmalari', importance: Importance.max, priority: Priority.high),
    );
    for (int i = 0; i < prayerKeys.length; i++) {
      final k = prayerKeys[i];
      final set = settings[k];
      if (set == null || !set.enabled) continue;
      final t = times[k];
      if (t == null || !t.contains(':')) continue;
      try {
        final parts = t.split(':');
        final h = int.parse(parts[0]);
        final mi = int.parse(parts[1]);
        final name = prayerNames[k] ?? k;
        if (set.minutesBefore > 0) {
          int total = h * 60 + mi - set.minutesBefore;
          if (total < 0) total += 1440;
          final nh = total ~/ 60;
          final nm = total % 60;
          await plugin.zonedSchedule(
            i * 10 + 1,
            '$name vaktine ${set.minutesBefore} dakika kaldi',
            '$name vakti $t - Hazirlan',
            _next(nh, nm),
            det,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.time,
          );
        }
        if (set.onTime || set.minutesBefore == 0) {
          await plugin.zonedSchedule(
            i * 10 + 2,
            '$name vakti girdi',
            'Su an $name vakti ($t)',
            _next(h, mi),
            det,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.time,
          );
        }
      } catch (_) {}
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Namaz Vakti',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF14112B),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String city = 'İstanbul';
  Map<String, String> times = {};
  String hijri = '';
  bool loading = true;
  String? error;
  Timer? timer;
  Duration remaining = Duration.zero;
  String nextKey = 'imsak';
  double progress = 0;
  bool master = true;
  Map<String, PrayerNotifSetting> settings = {for (var k in prayerKeys) k: PrayerNotifSetting()};

  @override
  void initState() {
    super.initState();
    _loadAndFetch();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _loadAndFetch() async {
    final p = await SharedPreferences.getInstance();
    city = p.getString('city') ?? 'İstanbul';
    master = p.getBool('master') ?? true;
    for (var k in prayerKeys) {
      final e = p.getBool('e_$k') ?? true;
      final m = p.getInt('m_$k') ?? (k == 'gunes' ? 0 : 10);
      final o = p.getBool('o_$k') ?? true;
      settings[k] = PrayerNotifSetting(enabled: e, minutesBefore: m, onTime: o);
    }
    final cached = p.getString('cached_times');
    if (cached != null) {
      try {
        final Map<String, dynamic> j = jsonDecode(cached);
        times = j.map((k, v) => MapEntry(k, v.toString()));
        hijri = p.getString('cached_hijri') ?? '';
        _calc();
      } catch (_) {}
    }
    if (mounted) setState(() {});
    await fetchTimes();
    final first = p.getBool('first_run') ?? true;
    if (first && mounted) {
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) _showPermDialog();
      p.setBool('first_run', false);
    }
  }

  Future<void> fetchTimes() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final data = await ApiService.fetch(city);
      final p = await SharedPreferences.getInstance();
      await p.setString('cached_times', jsonEncode(data.times));
      await p.setString('cached_hijri', data.hijri);
      if (!mounted) return;
      setState(() {
        times = data.times;
        hijri = data.hijri;
        loading = false;
      });
      _calc();
      await NotificationService.scheduleAll(times: times, settings: settings, master: master);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  void _tick() {
    if (times.isEmpty || !mounted) return;
    _calc();
  }

  void _calc() {
    if (!mounted && times.isEmpty) return;
    final now = DateTime.now();
    List<DateTime> dts = [];
    for (var k in prayerKeys) {
      final t = times[k];
      if (t == null || !t.contains(':')) {
        dts.add(now.add(const Duration(days: 1)));
        continue;
      }
      final sp = t.split(':');
      final h = int.tryParse(sp[0]) ?? 0;
      final m = int.tryParse(sp[1]) ?? 0;
      dts.add(DateTime(now.year, now.month, now.day, h, m));
    }
    int idx = dts.indexWhere((d) => d.isAfter(now));
    DateTime nextDt, prevDt;
    if (idx == -1) {
      idx = 0;
      nextDt = dts[0].add(const Duration(days: 1));
      prevDt = dts.last;
    } else {
      nextDt = dts[idx];
      prevDt = idx == 0 ? dts.last.subtract(const Duration(days: 1)) : dts[idx - 1];
    }
    final rem = nextDt.difference(now);
    final total = nextDt.difference(prevDt).inSeconds;
    final elapsed = now.difference(prevDt).inSeconds;
    if (mounted) {
      setState(() {
        nextKey = prayerKeys[idx];
        remaining = rem;
        progress = total > 0 ? (elapsed / total).clamp(0.0, 1.0) : 0;
      });
    }
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _todayTr() {
    final n = DateTime.now();
    final wd = trWeekdays[(n.weekday - 1) % 7];
    return '${n.day} ${trMonths[n.month]} ${n.year} $wd';
  }

  void _showPermDialog() {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bildirim Izni'),
        content: const Text('Ezan vakitlerinde hatirlatma alabilmen icin bildirim izni gerekli. Ayrica "kesin alarm" izni sayacin dakikasinda calismasi icin onemli.\n\nIzin veriyor musun?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Sonra')),
          FilledButton(
            onPressed: () async {
              Navigator.pop(c);
              await NotificationService.requestPermissions();
              if (times.isNotEmpty) await NotificationService.scheduleAll(times: times, settings: settings, master: master);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bildirimler ayarlandi')));
            },
            child: const Text('Izin Ver'),
          ),
        ],
      ),
    );
  }

  void _openCityPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) {
        String q = '';
        return StatefulBuilder(
          builder: (c, setM) {
            final filtered = cityList.where((x) => x.toLowerCase().contains(q.toLowerCase())).toList();
            return Container(
              padding: const EdgeInsets.all(16),
              height: MediaQuery.of(context).size.height * 0.8,
              child: Column(
                children: [
                  const Text('Il Sec', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Ara...', border: OutlineInputBorder()),
                    onChanged: (v) => setM(() {
                      q = v;
                    }),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (c, i) {
                        final ct = filtered[i];
                        return ListTile(
                          title: Text(ct),
                          trailing: ct == city ? const Icon(Icons.check, color: Colors.green) : null,
                          onTap: () async {
                            Navigator.pop(c);
                            setState(() {
                              city = ct;
                            });
                            final p = await SharedPreferences.getInstance();
                            await p.setString('city', ct);
                            await fetchTimes();
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          master: master,
          settings: settings,
          times: times,
          onChanged: (nm, ns) async {
            setState(() {
              master = nm;
              settings = ns;
            });
            final p = await SharedPreferences.getInstance();
            await p.setBool('master', nm);
            for (var k in prayerKeys) {
              await p.setBool('e_$k', ns[k]!.enabled);
              await p.setInt('m_$k', ns[k]!.minutesBefore);
              await p.setBool('o_$k', ns[k]!.onTime);
            }
            await NotificationService.scheduleAll(times: times, settings: settings, master: master);
          },
        ),
      ),
    );
  }

  IconData iconFor(String k) {
    switch (k) {
      case 'imsak':
        return Icons.nightlight_round;
      case 'gunes':
        return Icons.wb_twilight;
      case 'ogle':
        return Icons.wb_sunny;
      case 'ikindi':
        return Icons.cloud_circle;
      case 'aksam':
        return Icons.nights_stay;
      case 'yatsi':
        return Icons.bedtime;
      default:
        return Icons.access_time;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nextName = prayerNames[nextKey] ?? '';
    final nextTime = times[nextKey] ?? '--:--';
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B1140), Color(0xFF2A1A6A), Color(0xFF0F0C29)]),
        ),
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: fetchTimes,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const Text('🕌', style: TextStyle(fontSize: 28)),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Namaz Vakti', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.amber.withOpacity(0.2), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.amber)),
                      child: const Text(appVersion, style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(onPressed: fetchTimes, icon: const Icon(Icons.refresh, color: Colors.white)),
                    IconButton(onPressed: _openSettings, icon: const Icon(Icons.settings, color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _openCityPicker,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white24)),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on, color: Colors.amber),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(city, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                              Text(_todayTr(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, color: Colors.white),
                      ],
                    ),
                  ),
                ),
                if (hijri.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text('Hicri: $hijri', textAlign: TextAlign.center, style: const TextStyle(color: Colors.amber, fontSize: 13))),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFFFD76A), Color(0xFFFF9D5C)]),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 8))],
                  ),
                  child: Column(
                    children: [
                      Text('Siradaki Vakit: $nextName - $nextTime', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF4A2C00))),
                      const SizedBox(height: 8),
                      Text(loading ? '--:--:--' : _fmt(remaining), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Color(0xFF2B1A00))),
                      const Text('kalan sure', style: TextStyle(color: Color(0xFF6B4A00))),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: Colors.brown.withOpacity(0.3), valueColor: const AlwaysStoppedAnimation(Color(0xFF4A2C00))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (loading && times.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: Colors.amber))),
                if (error != null && times.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.red.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                    child: Text('Baglanti hatasi: $error\n\nInterneti kontrol edip yenile.', style: const TextStyle(color: Colors.white)),
                  ),
                ...prayerKeys.map((k) {
                  final isNext = k == nextKey;
                  final en = settings[k]?.enabled ?? true;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isNext ? Colors.amber.withOpacity(0.2) : Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isNext ? Colors.amber : Colors.white24, width: isNext ? 2 : 1),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: isNext ? Colors.amber : Colors.white12, borderRadius: BorderRadius.circular(12)),
                          child: Icon(iconFor(k), color: isNext ? Colors.black : Colors.amber),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(prayerNames[k]!, style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: isNext ? FontWeight.bold : FontWeight.normal))),
                        if (isNext)
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(8)),
                            child: const Text('SIRADAKI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        Text(times[k] ?? '--:--', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Icon(en ? Icons.notifications_active : Icons.notifications_off, size: 18, color: en ? Colors.greenAccent : Colors.white38),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),
                const Text('v1.0.0 - Diyanet Yontemi (13) - Turkiye', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 12)),
                const Text('Veri: Aladhan API (Diyanet hesaplama)', textAlign: TextAlign.center, style: TextStyle(color: Colors.white24, fontSize: 11)),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  final bool master;
  final Map<String, PrayerNotifSetting> settings;
  final Map<String, String> times;
  final Function(bool, Map<String, PrayerNotifSetting>) onChanged;
  const SettingsPage({super.key, required this.master, required this.settings, required this.times, required this.onChanged});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool master;
  late Map<String, PrayerNotifSetting> settings;
  final List<int> minuteOptions = [0, 5, 10, 15, 20, 30, 45, 60];
  @override
  void initState() {
    super.initState();
    master = widget.master;
    settings = {for (var k in prayerKeys) k: PrayerNotifSetting(enabled: widget.settings[k]!.enabled, minutesBefore: widget.settings[k]!.minutesBefore, onTime: widget.settings[k]!.onTime)};
  }

  void _save() {
    widget.onChanged(master, settings);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirim Ayarlari'), backgroundColor: const Color(0xFF1B1140), foregroundColor: Colors.white),
      backgroundColor: const Color(0xFF14112B),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tum Bildirimler', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                      Text('Kapatirsan hicbir hatirlatma gelmez', style: TextStyle(color: Colors.white60, fontSize: 13)),
                    ],
                  ),
                ),
                Switch(
                  value: master,
                  activeColor: Colors.amber,
                  onChanged: (v) {
                    setState(() {
                      master = v;
                    });
                    _save();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              await NotificationService.requestPermissions();
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Izin istendi, ayarlardan kontrol et')));
            },
            icon: const Icon(Icons.notifications),
            label: const Text('Bildirim Izinlerini Tekrar Iste'),
          ),
          const SizedBox(height: 12),
          ...prayerKeys.map((k) {
            final s = settings[k]!;
            return Opacity(
              opacity: master ? 1 : 0.5,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('${prayerNames[k]} - ${widget.times[k] ?? '--:--'}', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold))),
                        Switch(
                          value: s.enabled,
                          activeColor: Colors.amber,
                          onChanged: !master
                              ? null
                              : (v) {
                                  setState(() {
                                    s.enabled = v;
                                  });
                                  _save();
                                },
                        ),
                      ],
                    ),
                    if (s.enabled)
                      Column(
                        children: [
                          Row(
                            children: [
                              const Expanded(child: Text('Kac dk once hatirlat?', style: TextStyle(color: Colors.white70))),
                              DropdownButton<int>(
                                value: minuteOptions.contains(s.minutesBefore) ? s.minutesBefore : 10,
                                dropdownColor: const Color(0xFF2A1A6A),
                                style: const TextStyle(color: Colors.white),
                                items: minuteOptions.map((m) => DropdownMenuItem(value: m, child: Text(m == 0 ? 'Tam vaktinde' : '$m dk once'))).toList(),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setState(() {
                                    s.minutesBefore = v;
                                  });
                                  _save();
                                },
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(child: Text(s.minutesBefore == 0 ? 'Vaktinde bildir (zorunlu)' : 'Vakti girince de bildir', style: const TextStyle(color: Colors.white70))),
                              Switch(
                                value: s.minutesBefore == 0 ? true : s.onTime,
                                activeColor: Colors.amber,
                                onChanged: s.minutesBefore == 0
                                    ? null
                                    : (v) {
                                        setState(() {
                                          s.onTime = v;
                                        });
                                        _save();
                                      },
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.amber.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.amber.withOpacity(0.4))),
            child: const Text("Surum: v1.0.0\nVeri: Diyanet Yontemi (Aladhan method 13)\nSonraki: v1.1 Widget'lar - v1.2 Dini gunler - v1.3 Ramazan + Duvar kagitlari", style: TextStyle(color: Colors.amber, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
