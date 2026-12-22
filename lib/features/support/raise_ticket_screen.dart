import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/ticket_models.dart';
import '../../data/models/vehicle.dart';
import '../../providers/fleet_provider.dart';
import 'providers/ticket_provider.dart';

class RaiseTicketScreen extends ConsumerStatefulWidget {
  const RaiseTicketScreen({super.key});

  @override
  ConsumerState<RaiseTicketScreen> createState() => _RaiseTicketScreenState();
}

class _RaiseTicketScreenState extends ConsumerState<RaiseTicketScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _subjectCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  String _category = 'gps_offline';
  String _priority = 'medium';
  String? _vehicleId;
  final List<File> _files = <File>[];
  bool _submitting = false;
  double _uploadProgress = 0;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: <String>[
        'jpg',
        'jpeg',
        'png',
        'webp',
        'mp4',
        'mov',
        'webm',
        '3gp',
      ],
    );
    if (result == null) return;

    int skipped = 0;
    final List<File> valid = <File>[];
    for (final PlatformFile pf in result.files) {
      if (pf.path == null) continue;
      if (pf.size > 50 * 1024 * 1024) {
        skipped++;
        continue;
      }
      valid.add(File(pf.path!));
    }

    setState(() {
      _files.addAll(valid);
      if (_files.length > 5) {
        _files.removeRange(5, _files.length);
      }
    });

    if (skipped > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Some files were skipped (max 50 MB per file).'),
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _uploadProgress = 0;
    });

    try {
      await ref.read(ticketRepositoryProvider).createTicket(
            category: _category,
            priority: _priority,
            subject: _subjectCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            vehicleId: _vehicleId,
            files: _files,
            onProgress: (int sent, int total) {
              if (total > 0 && mounted) {
                setState(() => _uploadProgress = sent / total);
              }
            },
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support ticket submitted successfully.')),
      );
      context.pop(true);
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit ticket: $err')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  bool _isVideoPath(String path) {
    final String lower = path.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.3gp');
  }

  InputDecoration _fieldDecoration({
    required bool isDark,
    required String hint,
    IconData? icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: icon != null ? Icon(icon, size: 19) : null,
      filled: true,
      fillColor: isDark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 1.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color bgColor =
        isDark ? const Color(0xFF0B1020) : const Color(0xFFEDF1F7);
    final Color cardColor =
        isDark ? scheme.surfaceContainerHigh : Colors.white;
    final List<Vehicle> vehicles = ref.watch(fleetProvider).vehicles;

    const List<Map<String, dynamic>> priorities = <Map<String, dynamic>>[
      <String, dynamic>{'key': 'low', 'label': 'Low', 'color': Color(0xFF64748B)},
      <String, dynamic>{'key': 'medium', 'label': 'Medium', 'color': Color(0xFF0284C7)},
      <String, dynamic>{'key': 'high', 'label': 'High', 'color': Color(0xFFEA580C)},
      <String, dynamic>{'key': 'critical', 'label': 'Critical', 'color': Color(0xFFDC2626)},
    ];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Raise Support Ticket',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: bgColor,
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                children: <Widget>[
                  // ── Card 1: Classification & Vehicle ────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color:
                            isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const _SectionLabel('ISSUE DETAILS'),
                        const SizedBox(height: 12),
                        const Text(
                          'Category',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _category,
                          isExpanded: true,
                          decoration: _fieldDecoration(
                            isDark: isDark,
                            hint: 'Select category',
                            icon: Icons.category_outlined,
                          ),
                          items: ticketCategoryLabels.entries
                              .map((MapEntry<String, String> e) =>
                                  DropdownMenuItem<String>(
                                    value: e.key,
                                    child: Text(e.value),
                                  ))
                              .toList(),
                          onChanged: (String? v) {
                            if (v != null) setState(() => _category = v);
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Priority',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: priorities.map((Map<String, dynamic> p) {
                            final String key = p['key'] as String;
                            final String label = p['label'] as String;
                            final Color color = p['color'] as Color;
                            final bool selected = _priority == key;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: key == 'critical' ? 0 : 6,
                                ),
                                child: GestureDetector(
                                  onTap: () => setState(() => _priority = key),
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 150),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? color.withValues(alpha: 0.14)
                                          : (isDark
                                              ? const Color(0xFF111827)
                                              : const Color(0xFFF8FAFC)),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: selected
                                            ? color
                                            : (isDark
                                                ? Colors.white12
                                                : const Color(0xFFE2E8F0)),
                                        width: selected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: selected
                                            ? color
                                            : (isDark
                                                ? Colors.white70
                                                : const Color(0xFF475569)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Related Vehicle (Optional)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String?>(
                          initialValue: _vehicleId,
                          isExpanded: true,
                          decoration: _fieldDecoration(
                            isDark: isDark,
                            hint: 'Select vehicle',
                            icon: Icons.local_shipping_outlined,
                          ),
                          items: <DropdownMenuItem<String?>>[
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Not specific to a vehicle'),
                            ),
                            ...vehicles.map((Vehicle v) {
                              final String label =
                                  v.registrationNumber.isNotEmpty
                                      ? v.registrationNumber
                                      : v.name;
                              return DropdownMenuItem<String?>(
                                value: v.id,
                                child: Text(
                                  '$label (${v.imei})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }),
                          ],
                          onChanged: (String? v) =>
                              setState(() => _vehicleId = v),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Card 2: Subject & Description ──────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color:
                            isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const _SectionLabel('DESCRIPTION'),
                        const SizedBox(height: 12),
                        const Text(
                          'Subject',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _subjectCtrl,
                          maxLength: 255,
                          decoration: _fieldDecoration(
                            isDark: isDark,
                            hint: 'Brief summary of the issue',
                          ).copyWith(counterText: ''),
                          validator: (String? v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Subject is required'
                                  : null,
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Details',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _descCtrl,
                          maxLines: 4,
                          decoration: _fieldDecoration(
                            isDark: isDark,
                            hint:
                                'Describe what happened, when it started, and any visible error...',
                          ),
                          validator: (String? v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Description is required'
                                  : null,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Card 3: Attachments ─────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color:
                            isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const _SectionLabel('PHOTOS & VIDEOS (OPTIONAL)'),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: _submitting ? null : _pickMedia,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 18,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: scheme.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Column(
                              children: <Widget>[
                                Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 28,
                                  color: scheme.primary,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Tap to attach photos or videos',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Up to 5 files • JPG, PNG, MP4, MOV (max 50 MB each)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: isDark
                                        ? Colors.white60
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_files.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 10),
                          ..._files.asMap().entries.map(
                            (MapEntry<int, File> entry) {
                              final File f = entry.value;
                              final String name =
                                  f.path.split(Platform.pathSeparator).last;
                              final bool isVideo = _isVideoPath(f.path);
                              return Container(
                                margin: const EdgeInsets.only(top: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF111827)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white12
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Icon(
                                      isVideo
                                          ? Icons.videocam_rounded
                                          : Icons.image_rounded,
                                      size: 18,
                                      color: isVideo
                                          ? Colors.indigo
                                          : scheme.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () => setState(
                                          () => _files.removeAt(entry.key)),
                                      child: const Padding(
                                        padding: EdgeInsets.all(4),
                                        child: Icon(Icons.close_rounded,
                                            size: 16, color: Colors.grey),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Sticky Bottom Submit Bar ────────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: cardColor,
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (_submitting && _uploadProgress > 0) ...<Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(value: _uploadProgress),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Uploading... ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _submitting ? null : _submit,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _submitting ? 'Submitting...' : 'Submit Ticket',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: Color(0xFF64748B),
        letterSpacing: 0.7,
      ),
    );
  }
}
