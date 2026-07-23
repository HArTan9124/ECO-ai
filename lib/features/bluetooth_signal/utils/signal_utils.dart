import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:whizpad_controller_test/features/bluetooth_signal/presentation/bluetooth_signal_page.dart';

Color getSignalColor(String quality) {
  switch (quality) {
    case 'Excellent':
      return Colors.green;
    case 'Good':
      return Colors.yellow;
    case 'Fair':
      return Colors.orange;
    default:
      return Colors.red;
  }
}

String getSignalQuality(int rssi) {
  if (rssi >= -50) return 'Excellent';
  if (rssi >= -70) return 'Good';
  if (rssi >= -80) return 'Fair';
  return 'Poor';
}

double calculateDistance(int rssi) {
  const txPower = -59;
  if (rssi == 0) return -1.0;
  return pow(10, (txPower - rssi) / (10.0 * 2.0)).toDouble();
}

void applySortInPlace(List<ScanResult> list, SortOption sortOption) {
  if (sortOption == SortOption.rssi) {
    list.sort((a, b) => b.rssi.compareTo(a.rssi));
  } else {
    list.sort((a, b) => a.device.name.compareTo(b.device.name));
  }
}

String formatManufacturerData(
  Map<int, List<int>> data,
  Map<int, String> companyIdMap,
) {
  if (data.isEmpty) return 'None';
  return data.entries.map((e) {
    final cid = e.key;
    final hexData = formatBytes(e.value);
    final name = companyIdMap[cid] ??
        "Unknown (0x${cid.toRadixString(16).padLeft(4, '0')})";
    return '$name | Data: $hexData';
  }).join('\n');
}

String formatServiceData(Map<Guid, List<int>> data) {
  if (data.isEmpty) return 'None';
  return data.entries.map((e) {
    final sUuid = e.key.toString();
    final hexData = formatBytes(e.value);
    return '$sUuid : $hexData';
  }).join('\n');
}

String formatBytes(List<int> bytes) {
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
}

String decodeAdvertisementFlags(int flags) {
  List<String> parts = [];
  if ((flags & 0x01) != 0) parts.add('LE Limited Discoverable');
  if ((flags & 0x02) != 0) parts.add('LE General Discoverable');
  if ((flags & 0x04) != 0) parts.add('BR/EDR Not Supported');
  if ((flags & 0x08) != 0) parts.add('Simultaneous LE & BR/EDR (Controller)');
  if ((flags & 0x10) != 0) parts.add('Simultaneous LE & BR/EDR (Host)');
  return parts.isEmpty
      ? "0x${flags.toRadixString(16).padLeft(2, '0')}"
      : parts.join(', ');
}

List<int> buildFallbackRawData(AdvertisementData advData) {
  final bytes = <int>[];
  final name = advData.localName ?? '';
  if (name.isNotEmpty) {
    final nameBytes = name.codeUnits;
    final length = 1 + nameBytes.length;
    bytes.add(length);
    bytes.add(0x09);
    bytes.addAll(nameBytes);
  }
  if (advData.manufacturerData.isNotEmpty) {
    advData.manufacturerData.forEach((companyId, raw) {
      final dataBytes = <int>[
        companyId & 0xFF,
        (companyId >> 8) & 0xFF,
        ...raw,
      ];
      final length = 1 + dataBytes.length;
      bytes.add(length);
      bytes.add(0xFF);
      bytes.addAll(dataBytes);
    });
  }
  if (advData.serviceData.isNotEmpty) {
    advData.serviceData.forEach((guid, raw) {
      final str = guid.toString();
      final isShort = str.length <= 8;
      final type = isShort ? 0x16 : 0x21;
      final uuidBytes = stringUuidToBytes(str);
      final dataBytes = [...uuidBytes, ...raw];
      final length = 1 + dataBytes.length;
      bytes.add(length);
      bytes.add(type);
      bytes.addAll(dataBytes);
    });
  }
  return bytes;
}

List<AdRecord> parseAdRecords(List<int> data) {
  List<AdRecord> results = [];
  int i = 0;
  while (i < data.length) {
    final length = data[i];
    if (length == 0) break;
    i++;
    if (i + length > data.length) break;
    final type = data[i];
    i++;
    final end = i + (length - 1);
    if (end > data.length) break;
    final value = data.sublist(i, end);
    results.add(AdRecord(length, type, value));
    i = end;
  }
  return results;
}

List<int> stringUuidToBytes(String uuidStr) {
  uuidStr = uuidStr.replaceAll('-', '');
  if (uuidStr.length == 4) {
    final low = int.parse(uuidStr.substring(0, 2), radix: 16);
    final high = int.parse(uuidStr.substring(2, 4), radix: 16);
    return [low, high];
  }
  final res = <int>[];
  for (int i = 0; i < uuidStr.length; i += 2) {
    final hex = uuidStr.substring(i, i + 2);
    final val = int.parse(hex, radix: 16);
    res.add(val);
  }
  return res;
}
