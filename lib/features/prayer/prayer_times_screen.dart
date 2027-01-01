import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/adhan_notification_service.dart';
import '../../core/services/prayer_calculator.dart';

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  PrayerLocation _location = const PrayerLocation(city: 'القاهرة، مصر', latitude: 30.0444, longitude: 31.2357);
  final Map<String, bool> _adhanEnabled = {
    'fajr': true,
    'dhuhr': true,
    'asr': true,
    'maghrib': true,
    'isha': true,
  };
  String _selectedSoundId = AdhanSound.options.first.id;
  bool _loading = true;
  bool _saving = false;
  DateTime _now = DateTime.now();
  Timer? _clock;
  final AudioPlayer _preview = AudioPlayer();
  String? _previewId;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _preview.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _previewId = null);
    });
    _loadSettings();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _preview.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final city = prefs.getString('prayer_city') ?? _location.city;
    final lat = prefs.getDouble('prayer_latitude') ?? _location.latitude;
    final lon = prefs.getDouble('prayer_longitude') ?? _location.longitude;
    for (final id in _adhanEnabled.keys.toList()) {
      _adhanEnabled[id] = prefs.getBool('adhan_$id') ?? true;
    }
    final service = AdhanNotificationService.instance;
    await service.initialize();
    final soundId = await service.selectedSoundId();
    if (!mounted) return;
    setState(() {
      _location = PrayerLocation(city: city, latitude: lat, longitude: lon);
      _selectedSoundId = soundId;
      _loading = false;
    });
    await _refreshSchedule(askPermissions: !(prefs.getBool('adhan_permission_requested') ?? false));
  }

  Future<void> _refreshSchedule({bool askPermissions = false}) async {
    if (_saving) return;
    _saving = true;
    try {
      final service = AdhanNotificationService.instance;
      if (askPermissions) {
        final granted = await service.requestAndroidPermissions();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('adhan_permission_requested', true);
        if (!granted && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('لم تُمنح أذونات الإشعارات أو المنبهات الدقيقة؛ سيحاول التطبيق استخدام تنبيه غير دقيق.')),
          );
        }
      }
      await service.schedule(_location);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذرت جدولة الأذان: $error')));
      }
    } finally {
      _saving = false;
    }
  }

  Future<void> _setAdhan(String id, bool value) async {
    setState(() => _adhanEnabled[id] = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhan_$id', value);
    await _refreshSchedule(askPermissions: value && !(prefs.getBool('adhan_permission_requested') ?? false));
  }

  Future<void> _selectSound(String? id) async {
    if (id == null) return;
    setState(() => _selectedSoundId = id);
    await AdhanNotificationService.instance.setSoundId(id);
    await _refreshSchedule();
  }

  Future<void> _togglePreview(AdhanSound sound) async {
    await _preview.stop();
    final start = _previewId != sound.id;
    if (start) await _preview.play(AssetSource('audio/${sound.resource}.mp3'));
    if (mounted) setState(() => _previewId = start ? sound.id : null);
  }

  Future<void> _testNotification() async {
    try {
      await AdhanNotificationService.instance.scheduleTest();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('هيوصلك تنبيه بالأذان بعد ١٠ ثواني. ارفع صوت الإشعارات.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذرت التجربة: $error')));
    }
  }

  Future<void> _saveLocation(PrayerLocation location) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_city', location.city);
    await prefs.setDouble('prayer_latitude', location.latitude);
    await prefs.setDouble('prayer_longitude', location.longitude);
    if (!mounted) return;
    setState(() => _location = location);
    await _refreshSchedule();
  }

  Future<void> _chooseCity() async {
    final controller = TextEditingController();
    final city = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('اختيار المدينة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'مثال: مكة المكرمة، السعودية'),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('بحث وحفظ')),
        ],
      ),
    );
    controller.dispose();
    if (city == null || city.isEmpty) return;
    try {
      final results = await locationFromAddress(city);
      if (results.isEmpty) throw StateError('لم يتم العثور على المدينة');
      final places = await placemarkFromCoordinates(results.first.latitude, results.first.longitude);
      final p = places.isEmpty ? null : places.first;
      final label = [p?.locality, p?.country].whereType<String>().where((v) => v.trim().isNotEmpty).join('، ');
      await _saveLocation(PrayerLocation(
        city: label.isEmpty ? city : label,
        latitude: results.first.latitude,
        longitude: results.first.longitude,
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديد المدينة. تحقق من الاتصال أو جرّب اسماً أوضح. ($error)')));
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('فعّل خدمة الموقع من إعدادات الجهاز');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw StateError('لم يُمنح إذن الموقع');
      }
      final position = await Geolocator.getCurrentPosition();
      final places = await placemarkFromCoordinates(position.latitude, position.longitude);
      final p = places.isEmpty ? null : places.first;
      final city = [p?.locality, p?.country].whereType<String>().where((v) => v.trim().isNotEmpty).join('، ');
      await _saveLocation(PrayerLocation(
        city: city.isEmpty ? 'موقعي الحالي' : city,
        latitude: position.latitude,
        longitude: position.longitude,
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر استخدام الموقع: $error')));
    }
  }

  String _formatTime(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  String _countdown(DateTime target) {
    var remaining = target.difference(_now);
    if (remaining.isNegative) remaining = Duration.zero;
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final entries = PrayerCalculator.forDate(_location, _now);
    PrayerTimeEntry? next;
    for (final entry in entries) {
      if (entry.time.isAfter(_now)) {
        next = entry;
        break;
      }
    }
    next ??= PrayerCalculator.forDate(_location, DateTime(_now.year, _now.month, _now.day + 1)).first;
    final qibla = PrayerCalculator.qiblaBearing(_location.latitude, _location.longitude);

    return Scaffold(
      appBar: AppBar(title: const Text('مواقيت الصلاة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.location_on_outlined),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_location.city, style: Theme.of(context).textTheme.titleMedium)),
                  IconButton(tooltip: 'اختيار المدينة يدوياً', onPressed: _chooseCity, icon: const Icon(Icons.edit_location_alt_outlined)),
                  IconButton(tooltip: 'استخدام موقعي الحالي', onPressed: _useCurrentLocation, icon: const Icon(Icons.my_location)),
                ]),
                Text('الموقع: ${_location.latitude.toStringAsFixed(4)}, ${_location.longitude.toStringAsFixed(4)}'),
                const SizedBox(height: 8),
                Text('الميلادي: ${PrayerCalculator.gregorianDate(_now)}', textAlign: TextAlign.center),
                Text('الهجري: ${PrayerCalculator.hijriDate(_now)}', textAlign: TextAlign.center),
              ]),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                Text('الصلاة القادمة: ${next.name}', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(_formatTime(next.time), style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text('المتبقي ${_countdown(next.time)}'),
              ]),
            ),
          ),
          Card(
            child: Column(children: [
              for (final entry in entries)
                ListTile(
                  leading: Icon(entry.hasAdhan ? Icons.notifications_active_outlined : Icons.wb_sunny_outlined),
                  title: Text(entry.name),
                  subtitle: Text(_formatTime(entry.time)),
                  trailing: entry.hasAdhan
                      ? Switch(value: _adhanEnabled[entry.id] ?? true, onChanged: (value) => _setAdhan(entry.id, value))
                      : const Text('لا أذان'),
                ),
            ]),
          ),
          Card(
            child: Column(children: [
              const ListTile(
                leading: Icon(Icons.volume_up_outlined),
                title: Text('صوت الأذان'),
                subtitle: Text('كل صوت بعده دعاء الأذان. اضغط عليه لاختياره، وعلى ▶ لسماعه'),
              ),
              for (final sound in AdhanSound.options)
                ListTile(
                  leading: Icon(sound.id == _selectedSoundId ? Icons.radio_button_checked : Icons.radio_button_off),
                  title: Text(sound.name),
                  onTap: () => _selectSound(sound.id),
                  trailing: IconButton(
                    tooltip: 'استماع',
                    icon: Icon(_previewId == sound.id ? Icons.stop : Icons.play_arrow),
                    onPressed: () => _togglePreview(sound),
                  ),
                ),
              TextButton.icon(
                onPressed: _testNotification,
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('جرّب تنبيه الأذان بعد ١٠ ثواني'),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'التسجيلات: ${AdhanSound.options.map((s) => s.credit).where((c) => c.isNotEmpty).join('، ')}. دعاء الأذان: حمد الدريهم.',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text('تُحسب الأوقات محلياً وفق طريقة الهيئة المصرية العامة للمساحة. تُجدول التنبيهات للأيام الـ35 المقبلة، ويُعاد تحديثها عند فتح هذه الشاشة. الشروق للعرض فقط ولا يُصدر أذاناً.'),
          ),
          if (_saving) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () => _refreshSchedule(askPermissions: true),
              icon: const Icon(Icons.alarm_on_outlined),
              label: const Text('طلب أذونات الإشعارات والمنبهات الدقيقة'),
            ),
          ),
          Text('اتجاه القبلة التقريبي من الشمال: ${qibla.toStringAsFixed(1)}°', textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
