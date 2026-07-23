import 'dart:io';

import 'package:excel/excel.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:whizpad_controller_test/features/bluetooth/data/posture_sample.dart';

const String _androidDownloadsPath = '/storage/emulated/0/Download';
const String _blueHex = 'FFB3E0EF';
const String _grayHex = 'FFA9A9A9';
const String _headerHex = 'FF1976D2';
const int _gridRows = 6;
const int _gridCols = 5;

class XlsxExportResult {
  XlsxExportResult({required this.path});
  final String path;
}

class XlsxExportException implements Exception {
  XlsxExportException(this.message);
  final String message;
  @override
  String toString() => message;
}

Future<bool> ensureDownloadsPermission() async {
  if (!Platform.isAndroid) return true;
  if (await Permission.manageExternalStorage.isGranted) return true;
  final manage = await Permission.manageExternalStorage.request();
  if (manage.isGranted) return true;
  final storage = await Permission.storage.request();
  return storage.isGranted;
}

Future<XlsxExportResult> exportSamplesToXlsx({
  required String name,
  required String height,
  required String weight,
  required List<PostureSample> samples,
}) async {
  final granted = await ensureDownloadsPermission();
  if (!granted) {
    throw XlsxExportException(
      'Storage permission denied. Enable "All files access" for this app in '
      'system settings, then try again.',
    );
  }

  final excel = Excel.createExcel();
  _populateVisualSheet(
    excel: excel,
    name: name,
    height: height,
    weight: weight,
    samples: samples,
  );
  _populateDataSheet(
    excel: excel,
    name: name,
    height: height,
    weight: weight,
    samples: samples,
  );

  final defaultSheet = excel.getDefaultSheet();
  if (defaultSheet != null &&
      defaultSheet != 'Recordings' &&
      defaultSheet != 'Data') {
    excel.delete(defaultSheet);
  }
  excel.setDefaultSheet('Recordings');

  final bytes = excel.save();
  if (bytes == null) {
    throw XlsxExportException('Failed to encode the Excel file.');
  }

  final dir = Directory(_androidDownloadsPath);
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }

  final safeName = _sanitizeFilename(name);
  var filename = '$safeName.xlsx';
  var index = 1;
  while (File('${dir.path}/$filename').existsSync()) {
    filename = '${safeName}_$index.xlsx';
    index++;
  }
  final path = '${dir.path}/$filename';
  await File(path).writeAsBytes(bytes);
  return XlsxExportResult(path: path);
}

void _populateVisualSheet({
  required Excel excel,
  required String name,
  required String height,
  required String weight,
  required List<PostureSample> samples,
}) {
  final sheet = excel['Recordings'];
  var row = 0;

  _writeLabelValue(sheet, row++, 'Name', name);
  _writeLabelValue(sheet, row++, 'Height (cm)', height);
  _writeLabelValue(sheet, row++, 'Weight (kg)', weight);
  row++;

  for (final sample in samples) {
    _writeHeaderRow(sheet, row, sample);
    row++;
    _writeGrid(sheet, row, sample.sensors);
    row += _gridRows;
    // Leave 5 blank rows of separation between the sensor grid and the remark.
    row += 5;
    _writeLabelValue(sheet, row, 'Remarks', sample.remarks);
    row++;
    // One extra blank row before the next sample block.
    row++;
  }

  for (var c = 0; c < _gridCols; c++) {
    sheet.setColumnWidth(c, 6);
  }
}

void _populateDataSheet({
  required Excel excel,
  required String name,
  required String height,
  required String weight,
  required List<PostureSample> samples,
}) {
  final sheet = excel['Data'];

  final header = <String>[
    'timestamp',
    'name',
    'height_cm',
    'weight_kg',
    'posture',
    'trial',
    'frame',
    'remarks',
    for (var i = 1; i <= _gridRows * _gridCols; i++) 's$i',
  ];
  for (var c = 0; c < header.length; c++) {
    final cell = sheet
        .cell(CellIndex.indexByColumnRow(rowIndex: 0, columnIndex: c));
    cell.value = TextCellValue(header[c]);
    cell.cellStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('FFFFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString(_headerHex),
      horizontalAlign: HorizontalAlign.Center,
    );
  }

  for (var r = 0; r < samples.length; r++) {
    final sample = samples[r];
    final rowIndex = r + 1;
    final row = <CellValue>[
      TextCellValue(sample.timestamp.toIso8601String()),
      TextCellValue(name),
      TextCellValue(height),
      TextCellValue(weight),
      TextCellValue(sample.posture),
      IntCellValue(sample.trial),
      TextCellValue(sample.frame),
      TextCellValue(sample.remarks),
      for (final v in sample.sensors) IntCellValue(v),
    ];
    for (var c = 0; c < row.length; c++) {
      sheet
          .cell(
            CellIndex.indexByColumnRow(rowIndex: rowIndex, columnIndex: c),
          )
          .value = row[c];
    }
  }
}

void _writeLabelValue(Sheet sheet, int row, String label, String value) {
  final labelCell =
      sheet.cell(CellIndex.indexByColumnRow(rowIndex: row, columnIndex: 0));
  labelCell.value = TextCellValue(label);
  labelCell.cellStyle = CellStyle(bold: true);

  sheet
      .cell(CellIndex.indexByColumnRow(rowIndex: row, columnIndex: 1))
      .value = TextCellValue(value);
}

void _writeHeaderRow(Sheet sheet, int row, PostureSample sample) {
  final entries = <MapEntry<String, CellValue>>[
    MapEntry('Posture', TextCellValue(sample.posture)),
    MapEntry('Trial', IntCellValue(sample.trial)),
    MapEntry('Frame', TextCellValue(sample.frame)),
    MapEntry('Timestamp', TextCellValue(sample.timestamp.toIso8601String())),
    // Remarks are written separately, 5 rows below the sensor grid.
  ];
  var col = 0;
  for (final entry in entries) {
    final labelCell = sheet
        .cell(CellIndex.indexByColumnRow(rowIndex: row, columnIndex: col));
    labelCell.value = TextCellValue(entry.key);
    labelCell.cellStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('FFFFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString(_headerHex),
    );
    col++;
    sheet
        .cell(CellIndex.indexByColumnRow(rowIndex: row, columnIndex: col))
        .value = entry.value;
    col++;
  }
}

void _writeGrid(Sheet sheet, int startRow, List<int> sensors) {
  for (var r = 0; r < _gridRows; r++) {
    for (var c = 0; c < _gridCols; c++) {
      final idx = r * _gridCols + c;
      final value = sensors[idx];
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(rowIndex: startRow + r, columnIndex: c),
      );
      cell.value = IntCellValue(value);
      cell.cellStyle = CellStyle(
        backgroundColorHex: ExcelColor.fromHexString(
          value > 0 ? _blueHex : _grayHex,
        ),
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );
    }
  }
}

String _sanitizeFilename(String value) {
  final trimmed = value.trim();
  final cleaned = trimmed.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '_');
  final collapsed = cleaned.replaceAll(RegExp(r'\s+'), '_');
  return collapsed.isEmpty ? 'recording' : collapsed;
}
