import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';
import 'package:whizpad_controller_test/features/bluetooth_signal/utils/signal_utils.dart';

class BluetoothSignalPage extends StatefulWidget {
  const BluetoothSignalPage({super.key});

  @override
  _BluetoothSignalPageState createState() => _BluetoothSignalPageState();
}

class _BluetoothSignalPageState extends State<BluetoothSignalPage> {
  Map<String, ScanResult> _devices = {};
  ScanResult? _selectedDevice;
  StreamSubscription? _scanSubscription;
  Timer? _disconnectTimer;
  bool _isConnected = true;
  final int _disconnectTimeout = 5;

  bool _showUnknownDevices = true;
  String _searchText = '';
  bool _isScanning = false;

  SortOption _sortOption = SortOption.rssi;

  final Map<int, String> _companyIdMap = {
    0x004C: 'Apple, Inc.',
    0x0006: 'Microsoft',
    0x000F: 'Broadcom Corporation',
    0x0039: 'Nordic Semiconductor ASA',
  };

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _startScanning();
  }

  @override
  void dispose() {
    _scanSubscription?.cancel();
    _disconnectTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _showUnknownDevices = prefs.getBool('showUnknownDevices') ?? true;
    });
  }

  Future<void> _savePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showUnknownDevices', _showUnknownDevices);
  }

  void _startScanning() {
    setState(() {
      _isScanning = true;
    });

    FlutterBluePlus.startScan();
    _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
      for (var r in results) {
        final deviceId = r.device.remoteId.str;
        setState(() {
          _devices[deviceId] = r;

          if (_selectedDevice != null &&
              r.device.remoteId.str == _selectedDevice!.device.remoteId.str) {
            _selectedDevice = r;
            _isConnected = true;
            _resetDisconnectTimer();
          }
        });
      }
    }, onError: (e) => print("Error: $e"));
  }

  void _resetDisconnectTimer() {
    _disconnectTimer?.cancel();
    _disconnectTimer = Timer(Duration(seconds: _disconnectTimeout), () {
      setState(() {
        _isConnected = false;
      });
    });
  }

  void _selectDevice(ScanResult device) {
    setState(() {
      _selectedDevice = device;
      _isConnected = true;
    });
    _resetDisconnectTimer();
  }

  void _goBackToListView() {
    setState(() {
      _selectedDevice = null;
      _isConnected = false;
      _searchText = '';
    });
    _disconnectTimer?.cancel();
  }

  Future<void> _onRefresh() async {
    _startScanning();
    await Future.delayed(const Duration(seconds: 1));
  }

  Widget _buildGauge(int rssi) {
    return Container(
      height: 260,
      width: 260,
      child: SfRadialGauge(
        enableLoadingAnimation: true,
        animationDuration: 1200,
        axes: <RadialAxis>[
          RadialAxis(
            startAngle: 180,
            endAngle: 360,
            minimum: -100,
            maximum: 0,
            radiusFactor: 0.9,
            showLabels: true,
            showTicks: true,
            axisLabelStyle: GaugeTextStyle(
              fontSize: 10,
              color: Colors.grey[800],
              fontWeight: FontWeight.w500,
            ),
            majorTickStyle:
                MajorTickStyle(length: 0.1, thickness: 2, color: Colors.black),
            minorTickStyle:
                MinorTickStyle(length: 0.05, thickness: 1, color: Colors.grey),
            interval: 10,
            minorTicksPerInterval: 4,
            axisLineStyle: AxisLineStyle(
              thickness: 0.15,
              thicknessUnit: GaugeSizeUnit.factor,
              gradient: const SweepGradient(
                colors: [
                  Colors.red,
                  Colors.orange,
                  Colors.yellow,
                  Colors.lightGreen,
                  Colors.green,
                ],
                stops: [0.0, 0.25, 0.5, 0.75, 1.0],
              ),
            ),
            ranges: <GaugeRange>[
              GaugeRange(
                startValue: -100,
                endValue: -80,
                color: Colors.red.withOpacity(0.9),
                startWidth: 0.15,
                endWidth: 0.15,
              ),
              GaugeRange(
                startValue: -80,
                endValue: -60,
                color: Colors.orange.withOpacity(0.9),
                startWidth: 0.15,
                endWidth: 0.15,
              ),
              GaugeRange(
                startValue: -60,
                endValue: -40,
                color: Colors.yellow.withOpacity(0.9),
                startWidth: 0.15,
                endWidth: 0.15,
              ),
              GaugeRange(
                startValue: -40,
                endValue: -20,
                color: Colors.lightGreen.withOpacity(0.9),
                startWidth: 0.15,
                endWidth: 0.15,
              ),
              GaugeRange(
                startValue: -20,
                endValue: 0,
                color: Colors.green.withOpacity(0.9),
                startWidth: 0.15,
                endWidth: 0.15,
              ),
            ],
            pointers: <GaugePointer>[
              NeedlePointer(
                value: rssi.toDouble(),
                needleLength: 0.6,
                needleStartWidth: 1,
                needleEndWidth: 3,
                needleColor: Colors.black,
                enableAnimation: true,
                animationType: AnimationType.easeOutBack,
                knobStyle: KnobStyle(
                  knobRadius: 0.08,
                  color: Colors.black,
                  borderColor: Colors.redAccent,
                  borderWidth: 0.02,
                ),
              ),
            ],
            annotations: <GaugeAnnotation>[
              GaugeAnnotation(
                widget: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$rssi dBm',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Signal Strength',
                      style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                    ),
                  ],
                ),
                angle: 90,
                positionFactor: 0.7,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showRawDataDialog(AdvertisementData advData) {
    final rawBytes = advData.rawData ?? buildFallbackRawData(advData);
    if (rawBytes.isEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Raw Data'),
          content: const Text('No raw data available.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final hexString = rawBytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
    final adRecords = parseAdRecords(rawBytes);

    showDialog(
      context: context,
      builder: (ctx) {
        final screenWidth = MediaQuery.of(ctx).size.width;
        final screenHeight = MediaQuery.of(ctx).size.height;
        return AlertDialog(
          title: const Text('Raw data:'),
          content: Container(
            constraints: BoxConstraints(
              maxWidth: screenWidth * 0.9,
              maxHeight: screenHeight * 0.7,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          '0x$hexString',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: '0x$hexString'),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied to clipboard'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Details:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('LEN.')),
                        DataColumn(label: Text('TYPE')),
                        DataColumn(label: Text('VALUE')),
                      ],
                      rows: adRecords.map((r) {
                        final lenHex =
                            '0x${r.length.toRadixString(16).toUpperCase()}';
                        final typeHex =
                            "0x${r.type.toRadixString(16).padLeft(2, '0').toUpperCase()}";
                        final valHex = r.value
                            .map((b) => b.toRadixString(16).padLeft(2, '0'))
                            .join()
                            .toUpperCase();
                        return DataRow(
                          cells: [
                            DataCell(Text('${r.length} ($lenHex)')),
                            DataCell(Text(typeHex)),
                            DataCell(Text('0x$valHex')),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'LEN = length of AD packet (Type + Data)\nTYPE = data type (Assigned Numbers).',
                    style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDeviceList() {
    final normalized = _searchText.replaceAll(':', '').toLowerCase();
    final filtered = _showUnknownDevices
        ? _devices.values.where((d) {
            final mac = d.device.remoteId.str.replaceAll(':', '').toLowerCase();
            final name = d.device.name.toLowerCase();
            return mac.contains(normalized) || name.contains(normalized);
          }).toList()
        : _devices.values.where((d) {
            if (d.device.name.isEmpty) return false;
            final mac = d.device.remoteId.str.replaceAll(':', '').toLowerCase();
            final name = d.device.name.toLowerCase();
            return mac.contains(normalized) || name.contains(normalized);
          }).toList();

    applySortInPlace(filtered, _sortOption);

    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: ListView(
        children: [
          if (_isScanning)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search by MAC or Name',
                prefixIcon: const Icon(Icons.search),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (t) => setState(() => _searchText = t),
            ),
          ),
          if (filtered.isEmpty) ...[
            const SizedBox(height: 20),
            const Icon(Icons.bluetooth_disabled, size: 80, color: Colors.grey),
            const SizedBox(height: 20),
            Center(
              child: Text(
                'No devices found. Try scanning again.',
                style: TextStyle(fontSize: 16, color: Colors.grey[700]),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: ElevatedButton(
                onPressed: _startScanning,
                child: const Text('Refresh'),
              ),
            ),
          ] else ...[
            for (var r in filtered)
              Card(
                elevation: 4,
                margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Icon(
                    Icons.bluetooth,
                    color: getSignalColor(getSignalQuality(r.rssi)),
                  ),
                  title: Text(
                    r.device.name.isNotEmpty ? r.device.name : 'Unknown Device',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'MAC: ${r.device.remoteId.str}\nRSSI: ${r.rssi} dBm\nSignal: ${getSignalQuality(r.rssi)}',
                    style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                  ),
                  onTap: () => _selectDevice(r),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeviceDetails() {
    if (_selectedDevice == null) return const SizedBox();
    final rssi = _selectedDevice!.rssi;
    final distance = _isConnected ? calculateDistance(rssi) : 0.0;
    final signalQuality =
        _isConnected ? getSignalQuality(rssi) : 'Disconnected';
    final advData = _selectedDevice!.advertisementData;

    final deviceTypeStr = _selectedDevice!.device.type.toString();
    final advTypeStr = advData.isLegacy ? 'Legacy' : 'Extended';
    final rawFlags = advData.advertisementFlags ?? 0;
    final flagsStr = decodeAdvertisementFlags(rawFlags);
    final manufStr =
        formatManufacturerData(advData.manufacturerData, _companyIdMap);
    final serviceDataStr = formatServiceData(advData.serviceData);
    final serviceUuids = advData.serviceUuids.isNotEmpty
        ? advData.serviceUuids.join(', ')
        : 'None';
    final advConnectable =
        advData.connectable ? 'Connectable' : 'Non-Connectable';
    final completeLocalName =
        advData.localName.isNotEmpty ? advData.localName : 'N/A';

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      children: [
        Center(child: _buildGauge(rssi)),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildDetailItem(
                Icons.bluetooth,
                'Device Name',
                _selectedDevice!.device.name.isEmpty
                    ? 'Unknown'
                    : _selectedDevice!.device.name,
              ),
              _buildDetailItem(
                Icons.devices,
                'MAC Address',
                _selectedDevice!.device.remoteId.str,
              ),
              _buildDetailItem(Icons.signal_cellular_alt, 'RSSI', '$rssi dBm'),
              _buildDetailItem(
                Icons.network_check,
                'Signal Strength',
                signalQuality,
              ),
              _buildDetailItem(
                Icons.location_on,
                'Approx. Distance',
                '${distance.toStringAsFixed(2)} m',
              ),
              _buildDetailItem(
                Icons.power_off,
                'Status',
                _isConnected ? 'Connected' : 'Device Out of Range',
              ),
              _buildDetailItem(Icons.info, 'Device Type', deviceTypeStr),
              _buildDetailItem(Icons.ad_units, 'Advertising Type', advTypeStr),
              _buildDetailItem(Icons.flag, 'Flags', flagsStr),
              _buildDetailItem(Icons.label, 'Local Name', completeLocalName),
              _buildDetailItem(
                Icons.precision_manufacturing,
                'Manufacturer Data',
                manufStr,
              ),
              _buildDetailItem(
                Icons.miscellaneous_services,
                'Service Data',
                serviceDataStr,
              ),
              _buildDetailItem(Icons.list, 'Service UUIDs', serviceUuids),
              _buildDetailItem(
                Icons.share,
                'Advertising Connectable',
                advConnectable,
              ),
              ElevatedButton(
                onPressed: () => _showRawDataDialog(advData),
                child: const Text('View Raw Data'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: ElevatedButton(
            onPressed: _goBackToListView,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              backgroundColor: Colors.cyan,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: const Text('Back to Device List'),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailItem(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.cyan),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(fontSize: 15, color: Colors.grey[700]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedDevice == null
              ? 'Bluetooth Signal Analyzer'
              : 'Device Details',
        ),
        backgroundColor: Colors.cyan,
        actions: [
          IconButton(
            icon: Icon(
              _showUnknownDevices ? Icons.visibility : Icons.visibility_off,
            ),
            onPressed: () {
              setState(() {
                _showUnknownDevices = !_showUnknownDevices;
                _savePreferences();
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterSortBottomSheet,
          ),
        ],
      ),
      body:
          _selectedDevice == null ? _buildDeviceList() : _buildDeviceDetails(),
      floatingActionButton: FloatingActionButton(
        onPressed: _startScanning,
        backgroundColor: Colors.blueAccent,
        child: const Icon(Icons.refresh),
      ),
    );
  }

  void _showFilterSortBottomSheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setStateSheet) => Container(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            children: [
              const Text(
                'Filter & Sort',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              SwitchListTile(
                title: const Text('Show Unknown Devices'),
                value: _showUnknownDevices,
                onChanged: (val) {
                  setStateSheet(() {
                    _showUnknownDevices = val;
                    _savePreferences();
                  });
                },
              ),
              RadioListTile<SortOption>(
                title: const Text('Sort by RSSI'),
                value: SortOption.rssi,
                groupValue: _sortOption,
                onChanged: (val) =>
                    setStateSheet(() => _sortOption = val ?? _sortOption),
              ),
              RadioListTile<SortOption>(
                title: const Text('Sort by Name'),
                value: SortOption.name,
                groupValue: _sortOption,
                onChanged: (val) =>
                    setStateSheet(() => _sortOption = val ?? _sortOption),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() {});
                  Navigator.pop(context);
                },
                child: const Text('Apply'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdRecord {
  final int length;
  final int type;
  final List<int> value;
  AdRecord(this.length, this.type, this.value);
}

extension BluetoothDeviceCompat on BluetoothDevice {
  String get type => 'N/A';
}

extension AdvertisementDataCompat on AdvertisementData {
  int? get advertisementFlags => null;
  bool get isLegacy => false;
  List<int>? get rawData => null;
}

enum SortOption { rssi, name }
