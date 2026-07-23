import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:rxdart/rxdart.dart';
import 'package:whizpad_controller_test/features/bluetooth/data/posture_sample.dart';
import 'package:whizpad_controller_test/features/bluetooth/data/xlsx_exporter.dart';
import 'package:whizpad_controller_test/features/bluetooth/presentation/widgets/ble_data_widget.dart';
import 'package:whizpad_controller_test/features/bluetooth/utils/bluetooth_utils.dart';

const Map<String, String> _postureLabels = {
  'sit': 'Sit',
  'sleep': 'Sleep',
  'left_edge_sit': 'Left edge sit',
  'left_edge_sleep': 'Left edge sleep',
  'right_edge_sit': 'Right edge sit',
  'right_edge_sleep': 'Right edge sleep',
};

const Duration _recordingWindow = Duration(seconds: 10);
const Duration _progressTick = Duration(milliseconds: 100);


List<int> _toSubjectPerspective(List<int> grid) {
  // Return the grid directly without horizontal flipping to keep left/right alignment correct.
  return List<int>.from(grid);
}

class BluetoothPage extends StatefulWidget {
  const BluetoothPage({super.key});

  @override
  BluetoothPageState createState() => BluetoothPageState();
}

class BluetoothPageState extends State<BluetoothPage> {
  String? _selectedDevice;
  String deviceID = ' ';
  List<ScanResult> devicesList = [];
  final BehaviorSubject<ScanResult?> _behaviorSubject =
      BehaviorSubject<ScanResult?>();
  final TextEditingController _macController = TextEditingController();
  final FlutterBluePlus flutterBlue = FlutterBluePlus();
  bool _showDeviceList = false;
  bool _isScanning = false;
  String _searchQuery = '';
  bool _isDisposed = false;

  StreamSubscription<ScanResult?>? _dataSub;
  List<int> _currentSensorData = List<int>.filled(30, 0);
  int _batteryLevel = 0;
  bool _hasFreshData = false;

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _heightCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController();

  final List<PostureSample> _samples = <PostureSample>[];
  final Map<String, int> _trialCounts = <String, int>{};
  bool _isExporting = false;

  String? _recordingPosture;
  int _recordingTrial = 0;
  double _recordingProgress = 0;
  Timer? _recordingTimer;
  Timer? _progressTimer;

  @override
  void initState() {
    super.initState();
    initBleListener();
    _dataSub = _behaviorSubject.stream.listen(_onScanResult);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _recordingTimer?.cancel();
    _progressTimer?.cancel();
    FlutterBluePlus.stopScan();
    _dataSub?.cancel();
    _behaviorSubject.close();
    _macController.dispose();
    _nameCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> requestPermissions() async {
    final status = await Permission.bluetoothScan.status;
    if (!status.isGranted) {
      await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();
    }
  }

  Future<void> discoverDeviceAd() async {
    await requestPermissions();
    devicesList.clear();
    await FlutterBluePlus.startScan();
  }

  void initBleListener() {
    FlutterBluePlus.scanResults.listen((event) {
      if (mounted) {
        setState(() {
          devicesList = event;
        });
      }
    });
  }

  void selectDevice(ScanResult result) {
    setState(() {
      _macController.text = formatMacAddress(result.device.id.toString());
      deviceID = formatMacAddress(result.device.id.toString());
      _selectedDevice =
          result.device.name.isEmpty ? 'Unnamed Device' : result.device.name;
      _showDeviceList = false;
    });
  }

  void startScanningForData() {
    setState(() {
      _isScanning = true;
    });
    discoverDeviceAd();
    FlutterBluePlus.scanResults.listen((results) {
      if (!_isDisposed && !_behaviorSubject.isClosed) {
        for (final result in results) {
          if (formatMacAddress(result.device.id.toString()) == deviceID) {
            _behaviorSubject.add(result);
          }
        }
      }
    });
  }

  void stopScanning() {
    setState(() {
      _isScanning = false;
      _hasFreshData = false;
    });
    FlutterBluePlus.stopScan();
    if (!_behaviorSubject.isClosed) {
      _behaviorSubject.add(null);
    }
  }

  void _onScanResult(ScanResult? result) {
    if (!mounted) return;
    if (result == null) {
      setState(() {
        _currentSensorData = List<int>.filled(30, 0);
        _batteryLevel = _isScanning ? -1 : 0;
        _hasFreshData = false;
      });
      return;
    }
    final serviceData = result.advertisementData.serviceData;
    if (serviceData.isEmpty) return;
    final key = serviceData.keys.first;
    final raw = serviceData[key];
    if (raw == null) return;
    final newData = _toSubjectPerspective(parseAdDataToList(raw));
    final newBattery = getBattery(serviceData);
    setState(() {
      _currentSensorData = newData;
      _batteryLevel = newBattery;
      _hasFreshData = true;
    });
  }


  bool _isRegularFrame(String frame) => !frame.startsWith('summary_');

  List<int> _binarize(List<int> raw) =>
      raw.map((v) => v == 1 ? 1 : 0).toList(growable: false);


  bool get _hasUserInfo =>
      _nameCtrl.text.trim().isNotEmpty &&
      _heightCtrl.text.trim().isNotEmpty &&
      _weightCtrl.text.trim().isNotEmpty;

  bool get _isRecording => _recordingPosture != null;

  bool get _canStartRecording =>
      _hasUserInfo && _isScanning && _hasFreshData && !_isRecording;

  int _countFor(String posture) => _samples
      .where((s) => s.posture == posture && _isRegularFrame(s.frame))
      .length;

  int _remainingSeconds() {
    final remaining =
        _recordingWindow.inMilliseconds * (1 - _recordingProgress);
    return (remaining / 1000).ceil();
  }

  void _recordPosture(String posture) {
    if (!_canStartRecording) return;

    final nextTrial = (_trialCounts[posture] ?? 0) + 1;
    final startedAt = DateTime.now();

    setState(() {
      _trialCounts[posture] = nextTrial;
      _recordingPosture = posture;
      _recordingTrial = nextTrial;
      _recordingProgress = 0;
    });

    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(_progressTick, (_) {
      if (!mounted) return;
      final elapsed = DateTime.now().difference(startedAt).inMilliseconds;
      final progress =
          (elapsed / _recordingWindow.inMilliseconds).clamp(0.0, 1.0);
      setState(() => _recordingProgress = progress);
    });

    _recordingTimer?.cancel();
    _recordingTimer = Timer(_recordingWindow, _finishRecording);
  }

  /// Shows a remark dialog after a recording finishes and attaches the
  /// researcher's note to that specific [PostureSample].
  Future<void> _finishRecording() async {
    if (!mounted) return;
    _progressTimer?.cancel();
    _recordingTimer?.cancel();
    final posture = _recordingPosture;
    final trial = _recordingTrial;

    // Capture the sensor snapshot immediately.
    final binarized = posture != null ? _binarize(_currentSensorData) : null;

    // Reset UI state so buttons re-enable while the dialog is open.
    setState(() {
      _recordingPosture = null;
      _recordingTrial = 0;
      _recordingProgress = 0;
    });

    if (posture == null || binarized == null) return;

    // Ask for an optional per-iteration remark.
    // Use a plain local variable updated via onChanged to avoid
    // TextEditingController disposal race conditions.
    final label = _postureLabels[posture] ?? posture;
    String dialogRemark = '';
    final remark = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('$label · Iteration $trial'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Frame captured. Add a remark for this iteration (optional):',
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (v) => dialogRemark = v,
              decoration: const InputDecoration(
                hintText: 'e.g. subject shifted mid-trial…',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: const Text('Skip'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(dialogRemark.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    _samples.add(
      PostureSample(
        posture: posture,
        trial: trial,
        frame: '1',
        timestamp: DateTime.now(),
        sensors: binarized,
        remarks: remark ?? '',
      ),
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label #$trial — saved${(remark?.isNotEmpty == true) ? ' with remark' : ''}.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _onExportPressed() async {
    if (_isRecording) return;
    if (!_hasUserInfo) {
      _showInfoDialog(
        'Missing user info',
        'Fill in name, height, and weight before exporting.',
      );
      return;
    }
    final missing = _postureLabels.entries
        .where((e) => _countFor(e.key) == 0)
        .map((e) => e.value)
        .toList();
    if (missing.isNotEmpty) {
      _showInfoDialog(
        'Missing samples',
        'Record at least one sample for: ${missing.join(', ')}.',
      );
      return;
    }

    final nonTenPostures = _postureLabels.entries
        .where((e) => (_trialCounts[e.key] ?? 0) != 10)
        .map((e) => '${e.value} (${_trialCounts[e.key] ?? 0}/10)')
        .toList();

    if (nonTenPostures.isNotEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Incomplete Iterations'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'The following posture(s) do not have exactly 10 iterations recorded:',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 12),
                ...nonTenPostures.map((p) => Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 4),
                      child: Text('• $p', style: const TextStyle(fontSize: 14)),
                    )),
                const SizedBox(height: 12),
                const Text('Are you sure you want to export anyway?'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Export Anyway'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    setState(() => _isExporting = true);
    try {
      final result = await exportSamplesToXlsx(
        name: _nameCtrl.text.trim(),
        height: _heightCtrl.text.trim(),
        weight: _weightCtrl.text.trim(),
        samples: List<PostureSample>.unmodifiable(_samples),
      );
      if (!mounted) return;
      _resetRecordingState();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Exported to ${result.path}. State cleared.'),
          duration: const Duration(seconds: 4),
        ),
      );
    } on XlsxExportException catch (e) {
      if (!mounted) return;
      _showInfoDialog('Export failed', e.message);
    } catch (e) {
      if (!mounted) return;
      _showInfoDialog('Export failed', e.toString());
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _resetRecordingState() {
    setState(() {
      _samples.clear();
      _trialCounts.clear();
      _nameCtrl.clear();
      _heightCtrl.clear();
      _weightCtrl.clear();
    });
  }

  void _showInfoDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _showDeviceList = false;
        });
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            deviceID.isNotEmpty && deviceID != ' '
                ? 'Device: $deviceID'
                : 'WhizPad Scan',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.cyan,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
                setState(() {
                  _selectedDevice = null;
                  deviceID = ' ';
                });
              },
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            SizedBox(
              height: 80.0,
              child: Center(
                child: Text(
                  deviceID,
                  style: const TextStyle(fontSize: 26),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                FloatingActionButton(
                  onPressed: () {
                    final newMacId = changeMac(deviceID, -1);
                    setState(() {
                      deviceID = newMacId;
                    });
                  },
                  backgroundColor: Colors.cyan,
                  child: const Icon(Icons.arrow_left),
                ),
                if (_isScanning)
                  TextButton(
                    onPressed: stopScanning,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.red,
                    ),
                    child: const Text(
                      'Stop scan',
                      style: TextStyle(fontSize: 26),
                    ),
                  )
                else
                  TextButton(
                    onPressed: startScanningForData,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.cyan,
                    ),
                    child: const Text(
                      'Start scan',
                      style: TextStyle(fontSize: 26),
                    ),
                  ),
                FloatingActionButton(
                  onPressed: () {
                    final newMacId = changeMac(deviceID, 1);
                    setState(() {
                      deviceID = newMacId;
                    });
                  },
                  backgroundColor: Colors.cyan,
                  child: const Icon(Icons.arrow_right),
                ),
              ],
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: TextField(
                controller: _macController,
                decoration: InputDecoration(
                  hintText: 'Search MAC or Device Name',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: Colors.cyan, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.cyan, width: 2),
                  ),
                  prefixIcon: const Icon(Icons.search, color: Colors.cyan),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.toLowerCase();
                  });
                },
                onTap: () {
                  setState(() {
                    _showDeviceList = true;
                    discoverDeviceAd();
                  });
                },
              ),
            ),
            Expanded(
              child: _showDeviceList
                  ? _buildDeviceList()
                  : SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            color: const Color(0xffE8E8E8),
                            child: Center(
                              child: BleDataWidget(
                                sensorData: _currentSensorData,
                                batteryLevel: _batteryLevel,
                                isScanning: _isScanning,
                                hasDevice:
                                    deviceID.isNotEmpty && deviceID != ' ',
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildRecordingForm(),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceList() {
    return ListView.builder(
      itemCount: devicesList.length,
      itemBuilder: (context, index) {
        final device = devicesList[index];
        final deviceName = device.device.name.isNotEmpty
            ? device.device.name
            : 'Unnamed Device';
        final deviceMac = formatMacAddress(device.device.id.toString());

        if (!deviceName.toUpperCase().contains('WP')) {
          return const SizedBox.shrink();
        }
        if (_searchQuery.isNotEmpty &&
            !deviceName.toLowerCase().contains(_searchQuery) &&
            !deviceMac.toLowerCase().contains(_searchQuery)) {
          return const SizedBox.shrink();
        }

        return ListTile(
          title: Text(deviceName),
          subtitle: Text(deviceMac),
          onTap: () => selectDevice(device),
        );
      },
    );
  }

  Widget _buildRecordingForm() {
    final canStart = _canStartRecording;
    String? helperText;
    if (_isRecording) {
      final label = _postureLabels[_recordingPosture!] ?? _recordingPosture!;
      helperText =
          'Recording $label — ${_remainingSeconds()}s left. 1 frame will be captured at end.';
    } else if (!_hasUserInfo) {
      helperText = 'Fill name, height and weight to enable posture buttons.';
    } else if (!_isScanning) {
      helperText = 'Start scan to capture sensor data.';
    } else if (!_hasFreshData) {
      helperText = 'Waiting for a sensor reading…';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Record posture data',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _heightCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Height (cm)',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _weightCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Weight (kg)',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (helperText != null) ...[
                Text(
                  helperText,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 8),
              ],
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.4,
                children: _postureLabels.entries.map((entry) {
                  return _buildPostureButton(
                    posture: entry.key,
                    label: entry.value,
                    canStart: canStart,
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: (_isExporting || _isRecording)
                      ? null
                      : _onExportPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyan,
                    foregroundColor: Colors.white,
                  ),
                  icon: _isExporting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download),
                  label: Text(
                    _isExporting ? 'Exporting…' : 'Export to Excel',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Excel file is saved to the device Downloads folder.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostureButton({
    required String posture,
    required String label,
    required bool canStart,
  }) {
    final count = _countFor(posture);
    final trials = _trialCounts[posture] ?? 0;
    final isThisRecording = _recordingPosture == posture;
    final disabledBecauseOther = _isRecording && !isThisRecording;
    final enabled = canStart && !disabledBecauseOther;
    return ElevatedButton(
      onPressed: enabled ? () => _recordPosture(posture) : null,
      style: ElevatedButton.styleFrom(
        backgroundColor:
            isThisRecording ? Colors.cyan : Colors.cyan.shade50,
        foregroundColor: isThisRecording ? Colors.white : Colors.black87,
        disabledBackgroundColor: Colors.grey.shade200,
        disabledForegroundColor: Colors.grey,
      ),
      child: isThisRecording
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$label · ${_remainingSeconds()}s',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 80,
                  child: LinearProgressIndicator(
                    value: _recordingProgress,
                    backgroundColor: Colors.white24,
                    color: Colors.white,
                    minHeight: 4,
                  ),
                ),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                Text(
                  'Iteration: $trials/10',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
    );
  }
}
