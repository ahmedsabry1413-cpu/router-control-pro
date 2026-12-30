import 'dart:convert';
import 'package:http/http.dart' as http;

class RealtekController {
  final String ip;
  final String username;
  final String password;

  RealtekController({
    required this.ip,
    required this.username,
    required this.password,
  });

  Map<String, String> get _headers {
    final auth = base64Encode(utf8.encode('$username:$password'));
    return {
      'Authorization': 'Basic $auth',
      'Content-Type': 'application/x-www-form-urlencoded',
    };
  }

  Future<List<String>> getConnectedDevices() async {
    final urls = [
      'http://$ip/wlstatbl.htm',
      'http://$ip/wlclient.htm',
    ];
    for (final u in urls) {
      try {
        final res = await http
            .get(Uri.parse(u), headers: _headers)
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final regex = RegExp(r'([0-9A-Fa-f]{2}[:-]){5}([0-9A-Fa-f]{2})');
          final matches = regex.allMatches(res.body);
          final list =
              matches.map((m) => m.group(0)!.toUpperCase()).toSet().toList();
          if (list.isNotEmpty) return list;
        }
      } catch (_) {}
    }
    return [];
  }

  Future<bool> blockDeviceMac(String mac) async {
    final cleanMac = mac.replaceAll(RegExp(r'[:\-]'), '');
    try {
      final res = await http
          .post(
            Uri.parse('http://$ip/boafrm/formWlAc'),
            headers: _headers,
            body: {
              'wlanAcEnabled': '1',
              'wlanAcMode': '2',
              'mac': cleanMac,
              'addFilterMac': 'Apply Changes',
            },
          )
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200 || res.statusCode == 302;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateWifi(String ssid, String password) async {
    try {
      final res = await http
          .post(
            Uri.parse('http://$ip/boafrm/formWlanSetup'),
            headers: _headers,
            body: {
              'ssid': ssid,
              'pskValue': password,
              'save': 'Apply Changes',
            },
          )
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200 || res.statusCode == 302;
    } catch (_) {
      return false;
    }
  }

  Future<String> fetchStatsPreview() async {
    try {
      final res = await http
          .get(Uri.parse('http://$ip/stats.htm'), headers: _headers)
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final text = res.body.replaceAll(RegExp(r'<[^>]*>'), ' ');
        return text.replaceAll(RegExp(r'\s+'), ' ').trim();
      }
      return 'تعذر قراءة stats.htm (كود ${res.statusCode})';
    } catch (e) {
      return 'خطأ: $e';
    }
  }
}
