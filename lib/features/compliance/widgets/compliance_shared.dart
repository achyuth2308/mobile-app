import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/models/vehicle.dart';

final NumberFormat _inrFmt =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String fmtInr(dynamic val) {
  final num n = num.tryParse(val?.toString() ?? '0') ?? 0;
  return _inrFmt.format(n);
}

String fmtDate(dynamic val) {
  final String s = (val ?? '').toString().trim();
  if (s.isEmpty || s == 'null') return '—';
  final String head = s.split('T').first;
  return head.length > 10 ? head.substring(0, 10) : head;
}

String vehicleLabel(Vehicle v) =>
    v.registrationNumber.isNotEmpty ? v.registrationNumber : v.name;

Future<void> launchWhatsApp(
  BuildContext context,
  String? phone,
  String message,
) async {
  final String digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  final String target = digits.length == 10
      ? '91$digits'
      : (digits.length >= 11 ? digits : '');
  final Uri uri = Uri.parse(
    'https://wa.me/$target?text=${Uri.encodeComponent(message)}',
  );
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open WhatsApp')),
      );
    }
  }
}

Widget buildKpiCard(String label, String value, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE2E8F0)),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: Color(0x080F172A),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Row(
      children: <Widget>[
        Container(
          width: 4,
          height: 34,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget buildEmptyCard(IconData icon, String title, String subtitle) {
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 22, color: const Color(0xFF64748B)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget buildSubChipRow({
  required List<String> labels,
  required int selectedIndex,
  required ValueChanged<int> onSelected,
}) {
  return Container(
    width: double.infinity,
    color: const Color(0xFFF8FAFC),
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List<Widget>.generate(labels.length, (int i) {
          final bool active = i == selectedIndex;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onSelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFF2563EB) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: active
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    ),
  );
}

InputDecoration sheetDec(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );

Widget buildSheetBody({
  required BuildContext ctx,
  required String title,
  required List<Widget> fields,
  required Widget submitButton,
}) {
  return SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(ctx).viewInsets.bottom + 16,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 16),
              for (int i = 0; i < fields.length; i++) ...<Widget>[
                fields[i],
                if (i < fields.length - 1) const SizedBox(height: 12),
              ],
              const SizedBox(height: 16),
              submitButton,
            ],
          ),
        ),
      ),
    ),
  );
}

List<String> getListOptions(
  Map<String, dynamic> lists,
  String key,
  List<String> fallback,
) {
  final dynamic raw = lists[key];
  if (raw is List && raw.isNotEmpty) {
    final List<String> out = raw
        .map((dynamic e) => e.toString().trim())
        .where((String s) => s.isNotEmpty)
        .toList();
    if (out.isNotEmpty) return out;
  }
  return fallback;
}

Future<void> exportCsvAndShare({
  required BuildContext context,
  required String filename,
  required List<String> headers,
  required List<List<dynamic>> rows,
}) async {
  String esc(dynamic v) {
    final String s = (v ?? '').toString().replaceAll('"', '""');
    return '"$s"';
  }

  final StringBuffer buf = StringBuffer();
  buf.writeln(headers.map(esc).join(','));
  for (final List<dynamic> row in rows) {
    buf.writeln(row.map(esc).join(','));
  }
  final Uint8List bytes = Uint8List.fromList(utf8.encode(buf.toString()));
  await Share.shareXFiles(
    <XFile>[XFile.fromData(bytes, name: filename, mimeType: 'text/csv')],
    subject: filename,
  );
}

Future<List<Map<String, String>>> pickAndParseCsv() async {
  final FilePickerResult? res = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: <String>['csv'],
    withData: true,
  );
  if (res == null || res.files.isEmpty) return <Map<String, String>>[];
  final Uint8List? bytes = res.files.first.bytes;
  if (bytes == null || bytes.isEmpty) return <Map<String, String>>[];
  final List<String> lines = utf8
      .decode(bytes, allowMalformed: true)
      .split(RegExp(r'\r?\n'))
      .where((String l) => l.trim().isNotEmpty)
      .toList();
  if (lines.length < 2) return <Map<String, String>>[];

  List<String> splitCsvLine(String line) {
    final List<String> cols = <String>[];
    final StringBuffer cur = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final String ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          cur.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        cols.add(cur.toString().trim());
        cur.clear();
      } else {
        cur.write(ch);
      }
    }
    cols.add(cur.toString().trim());
    return cols;
  }

  final List<String> headers =
      splitCsvLine(lines.first).map((String h) => h.toLowerCase()).toList();
  final List<Map<String, String>> out = <Map<String, String>>[];
  for (int i = 1; i < lines.length; i++) {
    final List<String> vals = splitCsvLine(lines[i]);
    final Map<String, String> row = <String, String>{};
    for (int c = 0; c < headers.length && c < vals.length; c++) {
      row[headers[c]] = vals[c];
    }
    out.add(row);
  }
  return out;
}

class ReceiptFilePickerRow extends StatelessWidget {
  const ReceiptFilePickerRow({
    required this.fileName,
    required this.onPicked,
    super.key,
  });

  final String? fileName;
  final void Function(Uint8List bytes, String name) onPicked;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () async {
        final FilePickerResult? res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: <String>['jpg', 'jpeg', 'png', 'pdf'],
          withData: true,
        );
        if (res != null &&
            res.files.isNotEmpty &&
            res.files.first.bytes != null) {
          onPicked(res.files.first.bytes!, res.files.first.name);
        }
      },
      icon: const Icon(Icons.attach_file_rounded, size: 18),
      label: Text(
        fileName != null
            ? 'Attached: $fileName'
            : 'Attach Receipt / Paper (Photo or PDF)',
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
