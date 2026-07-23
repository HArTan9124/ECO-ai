import 'package:flutter/material.dart';

class BleDataWidget extends StatelessWidget {
  const BleDataWidget({
    required this.sensorData,
    required this.batteryLevel,
    required this.isScanning,
    required this.hasDevice,
    super.key,
  });

  final List<int> sensorData;
  final int batteryLevel;
  final bool isScanning;
  final bool hasDevice;

  @override
  Widget build(BuildContext context) {
    if (!hasDevice) {
      return const SizedBox();
    }

    return Column(
      children: [
        Container(
          height: 360,
          width: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2.0),
          ),
          child: GridView.count(
            padding: const EdgeInsets.all(2.0),
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 5,
            children: sensorData.map((e) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2.0),
                  color: e == 1
                      ? const Color(0xffB3E0EF)
                      : const Color(0xffa9a9a9),
                ),
                margin: const EdgeInsets.all(1.0),
              );
            }).toList(),
          ),
        ),
        Container(
          child: Text(
            '${batteryLevel == -1 ? "- -" : batteryLevel} %',
            style: const TextStyle(fontSize: 50),
          ),
        ),
      ],
    );
  }
}
