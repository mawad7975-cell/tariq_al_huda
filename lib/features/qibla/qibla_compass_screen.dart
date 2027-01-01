import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/prayer_calculator.dart';

class QiblaCompassScreen extends StatefulWidget {
  const QiblaCompassScreen({super.key});

  @override
  State<QiblaCompassScreen> createState() => _QiblaCompassScreenState();
}

class _QiblaCompassScreenState extends State<QiblaCompassScreen> {
  static const _cairo = PrayerLocation(city: 'القاهرة، مصر', latitude: 30.0444, longitude: 31.2357);
  PrayerLocation _location = _cairo;
  StreamSubscription<MagnetometerEvent>? _magnetometerSubscription;
  final List<double> _samples = [];
  double? _heading;
  bool? _sensorAvailable;
  bool _unstable = false;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  List<double> _gravity = [0, 0, 9.8];
  double _declination = 0;
  bool _interference = false;

  Future<void> _loadDeclination() async {
    try {
      final value = await const MethodChannel('tariq/compass').invokeMethod<double>(
        'declination',
        {'lat': _location.latitude, 'lng': _location.longitude},
      );
      if (mounted && value != null) setState(() => _declination = value);
    } catch (_) {
      // Keep the magnetic heading if the platform cannot provide it.
    }
  }

  @override
  void initState() {
    super.initState();
    _loadLocation();
    _startCompass();
  }

  Future<void> _loadLocation() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _location = PrayerLocation(
        city: prefs.getString('prayer_city') ?? _cairo.city,
        latitude: prefs.getDouble('prayer_latitude') ?? _cairo.latitude,
        longitude: prefs.getDouble('prayer_longitude') ?? _cairo.longitude,
      );
    });
    await _loadDeclination();
  }

  void _startCompass() {
    _accelerometerSubscription = accelerometerEventStream().listen((e) {
      // Low-pass filter, so hand shake does not move the needle.
      _gravity = [
        _gravity[0] * 0.8 + e.x * 0.2,
        _gravity[1] * 0.8 + e.y * 0.2,
        _gravity[2] * 0.8 + e.z * 0.2,
      ];
    }, onError: (_) {});
    try {
      _magnetometerSubscription = magnetometerEventStream().listen((event) {
        // Tilt-compensated heading: east = field x gravity, north = gravity x east.
        final g = _gravity;
        final ex = event.y * g[2] - event.z * g[1];
        final ey = event.z * g[0] - event.x * g[2];
        final ez = event.x * g[1] - event.y * g[0];
        final eastNorm = math.sqrt(ex * ex + ey * ey + ez * ez);
        final gNorm = math.sqrt(g[0] * g[0] + g[1] * g[1] + g[2] * g[2]);
        if (eastNorm < 0.1 || gNorm < 0.1) return;
        final northY = (g[2] * ex - g[0] * ez) / (gNorm * eastNorm);
        final raw = (math.atan2(ey / eastNorm, northY) * 180 / math.pi + 360) % 360;
        // Earth's field is about 25-65 microtesla; anything else is interference.
        final strength = math.sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
        _interference = strength < 25 || strength > 65;
        _samples.add(raw);
        if (_samples.length > 8) _samples.removeAt(0);
        final unstable = _samples.any((sample) => _angleDifference(sample, raw) > 25);
        final sumSin = _samples.map((value) => math.sin(value * math.pi / 180)).reduce((a, b) => a + b);
        final sumCos = _samples.map((value) => math.cos(value * math.pi / 180)).reduce((a, b) => a + b);
        final average = (math.atan2(sumSin, sumCos) * 180 / math.pi + 360) % 360;
        if (mounted) {
          setState(() {
            _heading = average;
            _sensorAvailable = true;
            _unstable = unstable;
          });
        }
      }, onError: (_) {
        if (mounted) {
          setState(() {
            _sensorAvailable = false;
            _heading = null;
          });
        }
      }, cancelOnError: true);
    } catch (_) {
      _sensorAvailable = false;
    }
  }

  static double _angleDifference(double a, double b) {
    final delta = (a - b).abs() % 360;
    return delta > 180 ? 360 - delta : delta;
  }

  Future<void> _useCurrentLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
      final position = await Geolocator.getCurrentPosition();
      final places = await placemarkFromCoordinates(position.latitude, position.longitude);
      final p = places.isEmpty ? null : places.first;
      final city = [p?.locality, p?.country].whereType<String>().where((s) => s.trim().isNotEmpty).join('، ');
      final label = city.isEmpty ? 'موقعي الحالي' : city;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_city', label);
      await prefs.setDouble('prayer_latitude', position.latitude);
      await prefs.setDouble('prayer_longitude', position.longitude);
      if (mounted) setState(() => _location = PrayerLocation(city: label, latitude: position.latitude, longitude: position.longitude));
      await _loadDeclination();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر تحديد الموقع الحالي. يمكنك ضبط المدينة من شاشة المواقيت.')));
    }
  }

  @override
  void dispose() {
    _magnetometerSubscription?.cancel();
    _accelerometerSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bearing = PrayerCalculator.qiblaBearing(_location.latitude, _location.longitude);
    final distance = Geolocator.distanceBetween(_location.latitude, _location.longitude, 21.422487, 39.826206) / 1000;
    final trueHeading = _heading == null ? null : (_heading! + _declination + 360) % 360;
    final relative = trueHeading == null ? bearing : (bearing - trueHeading + 360) % 360;
    final facing = trueHeading != null && !_interference && _angleDifference(bearing, trueHeading) <= 3;
    final status = _sensorAvailable == false
        ? 'لا يوجد حساس مغناطيسي؛ استخدم الدرجة الجغرافية من الشمال أدناه.'
        : _interference
            ? 'تداخل مغناطيسي: أبعد الجراب المغناطيسي والمعادن ثم حرّك الهاتف على شكل رقم 8.'
        : _unstable
            ? 'القراءة غير مستقرة؛ أبعد الهاتف عن المعادن والمغناطيس وأعد المعايرة.'
            : _heading == null
                ? 'جاري قراءة الحساس المغناطيسي…'
                : 'القراءة تقريبية. حرّك الهاتف على شكل رقم 8 للمعايرة.';

    return Scaffold(
      appBar: AppBar(title: const Text('بوصلة القبلة')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Text(_location.city, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                IconButton(onPressed: _useCurrentLocation, tooltip: 'تحديث الموقع', icon: const Icon(Icons.my_location)),
                const SizedBox(height: 12),
                SizedBox(
                  width: 230,
                  height: 230,
                  child: Stack(alignment: Alignment.center, children: [
                    Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Theme.of(context).colorScheme.secondary, width: 3)),
                      child: const Center(child: Text('شمال', style: TextStyle(fontWeight: FontWeight.bold))),
                    ),
                    Transform.rotate(
                      angle: relative * math.pi / 180,
                      child: Icon(Icons.navigation, size: 104, color: Theme.of(context).colorScheme.primary),
                    ),
                    Positioned(bottom: 4, child: Text('اتجه نحو القبلة', style: Theme.of(context).textTheme.labelLarge)),
                  ]),
                ),
                const SizedBox(height: 12),
                Text(facing ? '✓ أنت تواجه القبلة' : status, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _DirectionValue(label: 'اتجاه القبلة من الشمال', value: '${bearing.toStringAsFixed(1)}°'),
                  _DirectionValue(label: 'المسافة إلى مكة', value: '${distance.toStringAsFixed(0)} كم'),
                ]),
                if (_heading != null) ...[
                  const SizedBox(height: 10),
                  Text('اتجاه هاتفك من الشمال الحقيقي: ${trueHeading!.toStringAsFixed(1)}°'),
                ],
              ]),
            ),
          ),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('للمعايرة: ضع الهاتف أفقياً بعيداً عن الأغطية المغناطيسية والسماعات والمعادن، ثم حرّكه ببطء على شكل رقم 8. إذا تعذرت القراءة، استخدم درجة القبلة من الشمال والمسافة الظاهرتين؛ وهما محسوبتان من إحداثيات المدينة المحفوظة.'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectionValue extends StatelessWidget {
  final String label;
  final String value;
  const _DirectionValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(label, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      ]);
}
