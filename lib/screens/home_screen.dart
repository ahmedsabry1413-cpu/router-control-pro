import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/realtek_controller.dart';
import '../services/router_detector.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  bool _scanning = true;
  RouterInfo? _router;

  final _userCtrl = TextEditingController(text: 'admin');
  final _passCtrl = TextEditingController(text: 'admin');
  final _ssidCtrl = TextEditingController();
  final _wifiPassCtrl = TextEditingController();

  List<String> _devices = [];
  final Map<String, double> _dailyLimitsGb = {};
  double _totalQuotaGb = 200;
  double _usedQuotaGb = 0;
  double _dailyLimitGb = 10;
  String _statsNote =
      'غير متاح من الـ Access Point مباشرة؛ أدخل الاستهلاك يدوياً للمتابعة.';

  @override
  void initState() {
    super.initState();
    _loadSavedQuota();
    _scanRouter();
  }

  Future<void> _loadSavedQuota() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _totalQuotaGb = prefs.getDouble('totalQuotaGb') ?? 200;
      _usedQuotaGb = prefs.getDouble('usedQuotaGb') ?? 0;
      _dailyLimitGb = prefs.getDouble('dailyLimitGb') ?? 10;
    });
  }

  Future<void> _saveQuota() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('totalQuotaGb', _totalQuotaGb);
    await prefs.setDouble('usedQuotaGb', _usedQuotaGb);
    await prefs.setDouble('dailyLimitGb', _dailyLimitGb);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ إعدادات الباقة والحد اليومي')),
    );
  }

  RealtekController get _controller => RealtekController(
        ip: _router?.ip ?? '192.168.1.254',
        username: _userCtrl.text.trim(),
        password: _passCtrl.text,
      );

  Future<void> _scanRouter() async {
    setState(() => _scanning = true);
    final found = await RouterDetector.detectRouter();
    setState(() {
      _router = found;
      _scanning = false;
    });
    if (found != null) {
      await _refreshDevicesAndStats();
    }
  }

  Future<void> _refreshDevicesAndStats() async {
    final devs = await _controller.getConnectedDevices();
    final stats = await _controller.fetchStatsPreview();
    setState(() {
      _devices = devs;
      for (final d in devs) {
        _dailyLimitsGb.putIfAbsent(d, () => 5.0);
      }
      _statsNote = stats.isEmpty
          ? 'لا توجد بيانات إحصاءات'
          : stats.substring(0, stats.length > 260 ? 260 : stats.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    final remaining = (_totalQuotaGb - _usedQuotaGb).clamp(0, _totalQuotaGb);

    final pages = [
      _buildDashboard(remaining.toDouble()),
      _buildDevicesTab(),
      _buildWifiTab(),
      _buildDeveloperTab(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تحكم الراوتر برو'),
          actions: [
            IconButton(
              icon: const Icon(Icons.radar),
              onPressed: _scanRouter,
              tooltip: 'اكتشاف تلقائي',
            ),
          ],
        ),
        body: pages[_tabIndex],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.devices), label: 'الأجهزة'),
            NavigationDestination(icon: Icon(Icons.wifi), label: 'الواي فاي'),
            NavigationDestination(icon: Icon(Icons.person), label: 'المطور'),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboard(double remaining) {
    final progress =
        _totalQuotaGb <= 0 ? 0.0 : (_usedQuotaGb / _totalQuotaGb).clamp(0.0, 1.0);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: Icon(
              _scanning ? Icons.sync : Icons.router,
              color: Colors.cyanAccent,
            ),
            title: Text(
              _scanning
                  ? 'جاري البحث التلقائي...'
                  : (_router?.label ?? 'لم يتم اكتشاف جهاز'),
            ),
            subtitle: Text(
              'IP: ${_router?.ip ?? '192.168.1.254'} • الأجهزة: ${_devices.length}',
            ),
            trailing: FilledButton(
              onPressed: _refreshDevicesAndStats,
              child: const Text('تحديث'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'المتبقي من الباقة: ${remaining.toStringAsFixed(1)} GB',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: _totalQuotaGb.toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'حجم الباقة (GB)',
                        ),
                        onChanged: (v) =>
                            _totalQuotaGb = double.tryParse(v) ?? _totalQuotaGb,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        initialValue: _usedQuotaGb.toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'المستهلك (GB)',
                        ),
                        onChanged: (v) =>
                            _usedQuotaGb = double.tryParse(v) ?? _usedQuotaGb,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('الحد اليومي العام: ${_dailyLimitGb.toStringAsFixed(0)} GB'),
                Slider(
                  value: _dailyLimitGb,
                  min: 1,
                  max: 50,
                  onChanged: (v) => setState(() => _dailyLimitGb = v),
                ),
                FilledButton.icon(
                  onPressed: _saveQuota,
                  icon: const Icon(Icons.save),
                  label: const Text('حفظ الباقة والحد اليومي'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'إحصاءات الجهاز:\n$_statsNote',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDevicesTab() {
    if (_devices.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('لم يتم جلب أجهزة بعد (تأكد من بيانات الدخول).'),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _refreshDevicesAndStats,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _devices.length,
      itemBuilder: (context, i) {
        final mac = _devices[i];
        final limit = _dailyLimitsGb[mac] ?? 5.0;
        return Card(
          child: ListTile(
            title: Text(mac),
            subtitle: Text('حد يومي محلي: ${limit.toStringAsFixed(1)} GB'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.tune),
                  onPressed: () {
                    setState(
                      () => _dailyLimitsGb[mac] = limit >= 20 ? 2.0 : limit + 2.0,
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.block, color: Colors.redAccent),
                  onPressed: () async {
                    final ok = await _controller.blockDeviceMac(mac);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'تم إرسال أمر حظر $mac'
                              : 'فشل الحظر من هذا الفريموير',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWifiTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _userCtrl,
          decoration: const InputDecoration(labelText: 'اسم مستخدم الجهاز'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _passCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'كلمة سر الجهاز'),
        ),
        const Divider(height: 28),
        TextField(
          controller: _ssidCtrl,
          decoration: const InputDecoration(labelText: 'اسم الشبكة الجديد (SSID)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _wifiPassCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'كلمة السر الجديدة'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () async {
            final ok = await _controller.updateWifi(
              _ssidCtrl.text.trim(),
              _wifiPassCtrl.text,
            );
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  ok
                      ? 'تم إرسال إعدادات الواي فاي'
                      : 'تعذر التحديث؛ تحقق من بيانات الدخول',
                ),
              ),
            );
          },
          child: const Text('حفظ إعدادات الواي فاي'),
        ),
      ],
    );
  }

  Widget _buildDeveloperTab() {
    return Center(
      child: Card(
        margin: const EdgeInsets.all(24),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.code, size: 52, color: Colors.cyanAccent),
              SizedBox(height: 12),
              Text(
                'تحكم الراوتر برو',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 6),
              Text(
                'المطور: أحمد صبري',
                style: TextStyle(fontSize: 16, color: Colors.cyanAccent),
              ),
              SizedBox(height: 12),
              Text(
                'اكتشاف تلقائي لأجهزة الشبكة + إدارة Realtek Access Point + متابعة الباقة.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
