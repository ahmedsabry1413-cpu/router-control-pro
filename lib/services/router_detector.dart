import 'package:http/http.dart' as http;

class RouterInfo {
  final String ip;
  final String type;
  final String label;

  RouterInfo({required this.ip, required this.type, required this.label});
}

class RouterDetector {
  static const List<String> commonIps = [
    '192.168.1.254',
    '192.168.1.1',
    '192.168.0.1',
    '192.168.10.1',
  ];

  static Future<RouterInfo?> detectRouter() async {
    for (final ip in commonIps) {
      for (final path in ['/home.htm', '/']) {
        try {
          final res = await http
              .get(Uri.parse('http://$ip$path'))
              .timeout(const Duration(seconds: 2));

          if (res.statusCode == 200 || res.statusCode == 401) {
            final body = res.body.toLowerCase();
            if (body.contains('realtek') || body.contains('wlan access point')) {
              return RouterInfo(
                ip: ip,
                type: 'REALTEK_AP',
                label: 'Realtek WLAN Access Point',
              );
            }
            if (body.contains('huawei')) {
              return RouterInfo(ip: ip, type: 'HUAWEI', label: 'Huawei Router');
            }
            if (body.contains('zte')) {
              return RouterInfo(ip: ip, type: 'ZTE', label: 'ZTE Router');
            }
            return RouterInfo(
              ip: ip,
              type: 'GENERIC',
              label: 'جهاز شبكة ($ip)',
            );
          }
        } catch (_) {
          continue;
        }
      }
    }
    return null;
  }
}
