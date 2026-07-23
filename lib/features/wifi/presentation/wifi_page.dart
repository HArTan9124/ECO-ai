import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:whizpad_controller_test/features/wifi/presentation/widgets/wifi_gauge_widget.dart';
import 'package:whizpad_controller_test/features/wifi/utils/wifi_utils.dart';

class WifiPage extends StatefulWidget {
  const WifiPage({super.key});

  @override
  _WifiPageState createState() => _WifiPageState();
}

class _WifiPageState extends State<WifiPage> {
  final platform = MethodChannel('wifi.signal.strength');
  String? _wifiName;
  int? _signalStrength;
  double? _distance;
  int? _wifiChannel;
  String? _wifiFrequency;
  String? _proximityMessage;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkServicesAndStartMonitoring();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkServicesAndStartMonitoring() async {
    bool locationEnabled = await checkLocationServices(context);
    bool wifiEnabled = await checkWifiEnabled(context);
    if (locationEnabled && wifiEnabled) {
      _startMonitoring();
    }
  }

  void _startMonitoring() {
    _timer = Timer.periodic(Duration(seconds: 2), (timer) async {
      final NetworkInfo networkInfo = NetworkInfo();
      String? wifiName = await networkInfo.getWifiName();
      int? signalStrength = await getWifiSignalStrength(platform);
      int? wifiChannel = await getWifiChannel(platform);
      String? wifiFrequency = await getWifiFrequency(platform);

      setState(() {
        _wifiName = wifiName;
        _signalStrength = signalStrength;
        _wifiChannel = wifiChannel;
        _wifiFrequency = wifiFrequency;
        _distance = calculateDistance(signalStrength);
        _proximityMessage = getProximityMessage(_distance);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Wi-Fi Analyzer'),
        backgroundColor: Colors.cyan,
      ),
      body: _wifiName == null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off, size: 80, color: Colors.red),
                  SizedBox(height: 10),
                  Text(
                    'No Wi-Fi connection detected!',
                    style: TextStyle(fontSize: 18, color: Colors.red),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Card(
                elevation: 5,
                shadowColor: Colors.cyanAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      buildWifiGauge(
                        _signalStrength,
                      ), // Now accessible via import
                      Divider(height: 30, thickness: 1, color: Colors.cyan),
                      _buildInfoRow('Wi-Fi Name:', _wifiName ?? 'N/A'),
                      _buildInfoRow(
                        'Signal Quality:',
                        getSignalQuality(_signalStrength),
                      ),
                      _buildInfoRow(
                        'Distance:',
                        "${_distance?.toStringAsFixed(2) ?? 'N/A'} meters",
                      ),
                      _buildInfoRow('Channel:', "${_wifiChannel ?? 'N/A'}"),
                      _buildInfoRow('Frequency:', _wifiFrequency ?? 'N/A'),
                      SizedBox(height: 20),
                      Text(
                        _proximityMessage ?? 'Calculating...',
                        style: TextStyle(
                          fontSize: 18,
                          fontStyle: FontStyle.italic,
                          color: Colors.black54,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
    );
  }
}
