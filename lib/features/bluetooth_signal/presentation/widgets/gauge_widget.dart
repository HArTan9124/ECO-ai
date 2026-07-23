import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

Widget buildGauge(int rssi) {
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
            gradient: SweepGradient(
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
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  SizedBox(height: 5),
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
