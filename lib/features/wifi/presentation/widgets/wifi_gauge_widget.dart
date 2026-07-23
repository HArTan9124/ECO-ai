import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

Widget buildWifiGauge(int? signalStrength) {
  // Must be a top-level function
  int displayStrength = signalStrength ?? -100;
  return SfRadialGauge(
    axes: <RadialAxis>[
      RadialAxis(
        minimum: -100,
        maximum: 0,
        radiusFactor: 0.9,
        ranges: <GaugeRange>[
          GaugeRange(startValue: -100, endValue: -80, color: Colors.red),
          GaugeRange(startValue: -80, endValue: -60, color: Colors.orange),
          GaugeRange(startValue: -60, endValue: -40, color: Colors.green),
        ],
        pointers: <GaugePointer>[
          NeedlePointer(value: displayStrength.toDouble()),
        ],
        annotations: <GaugeAnnotation>[
          GaugeAnnotation(
            widget: Text(
              '${displayStrength} dBm',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            positionFactor: 0.8,
            angle: 90,
          ),
        ],
      ),
    ],
  );
}
