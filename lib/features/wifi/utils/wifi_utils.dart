import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

Future<bool> checkLocationServices(BuildContext context) async {
  if (await Permission.location.isGranted) {
    bool isLocationServiceEnabled = await Geolocator.isLocationServiceEnabled();
    if (isLocationServiceEnabled) {
      return true;
    } else {
      showAlertDialog(
        context: context,
        title: 'Location Services Disabled',
        message: 'Location services must be enabled to monitor Wi-Fi.',
        actionLabel: 'Enable Location Services',
        onAction: () async {
          await Geolocator.openLocationSettings();
        },
      );
      return false;
    }
  } else {
    final status = await Permission.location.request();
    if (status.isGranted) {
      return true;
    } else {
      showAlertDialog(
        context: context,
        title: 'Location Permission Denied',
        message: 'Location permission is required to monitor Wi-Fi.',
        actionLabel: 'Grant Permission',
        onAction: () async {
          await openAppSettings();
        },
      );
      return false;
    }
  }
}

Future<bool> checkWifiEnabled(BuildContext context) async {
  try {
    final wifiName = await NetworkInfo().getWifiName();
    if (wifiName == null || wifiName.isEmpty) {
      showAlertDialog(
        context: context,
        title: 'Wi-Fi Not Enabled',
        message:
            'Please enable and connect to a Wi-Fi network to monitor signal strength.',
        actionLabel: 'Connect to Wi-Fi',
        onAction: () => Navigator.of(context).pop(),
      );
      return false;
    }
    return true;
  } catch (e) {
    showAlertDialog(
      context: context,
      title: 'Wi-Fi Error',
      message: 'Unable to check Wi-Fi status. Ensure Wi-Fi is enabled.',
      actionLabel: 'Enable Wi-Fi',
      onAction: () => Navigator.of(context).pop(),
    );
    return false;
  }
}

Future<int?> getWifiSignalStrength(MethodChannel platform) async {
  try {
    final int? signalStrength =
        await platform.invokeMethod('getSignalStrength');
    return signalStrength;
  } catch (e) {
    print('Failed to get Wi-Fi signal strength: $e');
    return null;
  }
}

Future<int?> getWifiChannel(MethodChannel platform) async {
  try {
    final int? channel = await platform.invokeMethod('getWifiChannel');
    return channel;
  } catch (e) {
    print('Failed to get Wi-Fi channel: $e');
    return null;
  }
}

Future<String?> getWifiFrequency(MethodChannel platform) async {
  try {
    final int? frequency = await platform.invokeMethod('getWifiFrequency');
    if (frequency != null) {
      return frequency > 5000 ? '5 GHz' : '2.4 GHz';
    }
    return null;
  } catch (e) {
    print('Failed to get Wi-Fi frequency: $e');
    return null;
  }
}

double? calculateDistance(
  int? signalStrength, {
  int txPower = -40,
  double pathLossExponent = 2.7,
}) {
  if (signalStrength == null || signalStrength > 0) return null;
  double exponent = (txPower - signalStrength) / (10 * pathLossExponent);
  return pow(10, exponent).toDouble();
}

String getProximityMessage(double? distance) {
  if (distance == null || distance.isNaN) {
    return 'Signal not detected. Move around to reconnect.';
  } else if (distance < 1) {
    return "You're very close to the router.";
  } else if (distance < 5) {
    return "You're within a moderate distance from the router.";
  } else if (distance < 15) {
    return "You're far from the router.";
  } else {
    return 'Weak signal. Move closer to the router.';
  }
}

void showAlertDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String actionLabel,
  required VoidCallback onAction,
}) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel'),
        ),
        TextButton(
          onPressed: onAction,
          child: Text(actionLabel),
        ),
      ],
    ),
  );
}

String getSignalQuality(int? strength) {
  if (strength == null) return 'No Signal';
  if (strength >= -50) return 'Excellent';
  if (strength >= -70) return 'Good';
  if (strength >= -80) return 'Fair';
  return 'Weak';
}
