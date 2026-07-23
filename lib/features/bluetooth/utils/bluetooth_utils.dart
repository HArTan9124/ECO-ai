String formatMacAddress(String mac) {
  return mac.replaceAll(':', '').toUpperCase();
}

String changeMac(String deviceId, int index) {
  if (deviceId.length < 23) {
    return 'WhizPad_RC-FFFFFFFFFFFF';
  }
  int macNumber =
      int.parse(deviceId.substring(deviceId.length - 12), radix: 16);
  int newMacNumber = macNumber + index;
  if (newMacNumber < 0) {
    newMacNumber = 0;
  }
  String newMacTrail = newMacNumber.toRadixString(16);
  String newMacId = deviceId.substring(0, deviceId.length - 12);
  newMacId = newMacId + newMacTrail.toUpperCase().padLeft(12, '0');
  return newMacId;
}

List<int> parseAdDataToList(List<int> data) {
  List<int> result = [];
  for (int i = 0; i < data.length && result.length < 30; i++) {
    for (int j = 6; j >= 0; j -= 2) {
      int twoBitValue = ((data[i] >> j) & 0x03);
      result.add(twoBitValue);
      if (result.length >= 30) break;
    }
  }
  while (result.length < 30) {
    result.add(0);
  }
  return result;
}

int getBattery(Map<dynamic, List<int>> serviceData) {
  dynamic key = serviceData.keys.first;
  List<int>? data = serviceData[key];
  if (data == null || data.length <= 11) {
    print('Battery data is missing or too short: $data');
    return -1;
  }
  return data[11] & 0xFF;
}
