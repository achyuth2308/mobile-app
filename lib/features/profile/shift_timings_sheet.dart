import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../providers/core_providers.dart';

/// Modal bottom sheet for configuring the consolidated shift timing and
/// automated daily report delivery.
class ShiftTimingsSheet extends ConsumerStatefulWidget {
  const ShiftTimingsSheet({super.key});

  @override
  ConsumerState<ShiftTimingsSheet> createState() => _ShiftTimingsSheetState();
}

class _ShiftTimingsSheetState extends ConsumerState<ShiftTimingsSheet> {
  static const String _prefsKey = 'consolidated_shift_report_config_v1';

  bool _loading = true;
  bool _saving = false;
  bool _autoSendEnabled = true;
  TimeOfDay _shiftStart = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _shiftEnd = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _reportSendTime = const TimeOfDay(hour: 8, minute: 0);
  String _reportFormat = 'PDF';
  bool _sendViaWhatsApp = true;
  bool _sendViaEmail = true;
  final TextEditingController _whatsappController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  @override
  void dispose() {
    _whatsappController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  String _toHHMM(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay _fromHHMM(String? s, TimeOfDay fallback) {
    if (s == null || !s.contains(':')) return fallback;
    final List<String> parts = s.split(':');
    final int? h = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    if (h == null || m == null) return fallback;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  Future<void> _loadPrefs() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        _autoSendEnabled = decoded['autoSendEnabled'] as bool? ?? true;
        _shiftStart = TimeOfDay(
          hour: decoded['shiftStartHour'] as int? ?? 8,
          minute: decoded['shiftStartMinute'] as int? ?? 0,
        );
        _shiftEnd = TimeOfDay(
          hour: decoded['shiftEndHour'] as int? ?? 8,
          minute: decoded['shiftEndMinute'] as int? ?? 0,
        );
        _reportSendTime = TimeOfDay(
          hour: decoded['reportSendHour'] as int? ?? 8,
          minute: decoded['reportSendMinute'] as int? ?? 0,
        );
        _reportFormat = decoded['reportFormat'] as String? ?? 'PDF';
        _sendViaWhatsApp = decoded['sendViaWhatsApp'] as bool? ?? true;
        _sendViaEmail = decoded['sendViaEmail'] as bool? ?? true;
        _whatsappController.text = decoded['whatsappNumber'] as String? ?? '';
        _emailController.text = decoded['emailAddress'] as String? ?? '';
      }
      final dynamic res = await ref
          .read(apiClientProvider)
          .get<Map<String, dynamic>>('/api/auth/shift-report-config');
      final Map<String, dynamic>? data = res.data as Map<String, dynamic>?;
      if (data != null) {
        _shiftStart = _fromHHMM(data['shift_start'] as String?, _shiftStart);
        _shiftEnd = _fromHHMM(data['shift_end'] as String?, _shiftEnd);
        if (_whatsappController.text.isEmpty && data['phone'] != null) {
          _whatsappController.text = data['phone'] as String;
        }
        if (_emailController.text.isEmpty && data['email'] != null) {
          _emailController.text = data['email'] as String;
        }
      }
    } catch (_) {
      // Fall back to local preferences if offline or API unavailable.
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _savePrefs() async {
    setState(() => _saving = true);
    try {
      final String channels = (_sendViaWhatsApp && _sendViaEmail)
          ? 'both'
          : (_sendViaWhatsApp ? 'whatsapp' : (_sendViaEmail ? 'email' : 'none'));
      await ref.read(apiClientProvider).put<Map<String, dynamic>>(
        '/api/auth/shift-report-config',
        body: <String, dynamic>{
          'shift_start': _toHHMM(_shiftStart),
          'shift_end': _toHHMM(_shiftEnd),
          'daily_report_time': _toHHMM(_reportSendTime),
          'daily_report_channels': channels,
        },
      );
    } catch (_) {
      // Continue saving locally even if offline.
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> payload = <String, dynamic>{
        'autoSendEnabled': _autoSendEnabled,
        'shiftStartHour': _shiftStart.hour,
        'shiftStartMinute': _shiftStart.minute,
        'shiftEndHour': _shiftEnd.hour,
        'shiftEndMinute': _shiftEnd.minute,
        'reportSendHour': _reportSendTime.hour,
        'reportSendMinute': _reportSendTime.minute,
        'reportFormat': _reportFormat,
        'sendViaWhatsApp': _sendViaWhatsApp,
        'sendViaEmail': _sendViaEmail,
        'whatsappNumber': _whatsappController.text.trim(),
        'emailAddress': _emailController.text.trim(),
      };
      await prefs.setString(_prefsKey, jsonEncode(payload));
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Consolidated report schedule saved'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _pickTime({
    required TimeOfDay initial,
    required ValueChanged<TimeOfDay> onPicked,
  }) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      setState(() => onPicked(picked));
    }
  }

  String _formatTime(BuildContext context, TimeOfDay time) {
    return MaterialLocalizations.of(context).formatTimeOfDay(time);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 12,
        ),
        child: _loading
            ? const SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Shift Timings & Reports',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Configure the consolidated shift window and daily report send time.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Auto-send Consolidated Report',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Send daily consolidated fuel & trip summary',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _autoSendEnabled,
                      onChanged: (bool val) =>
                          setState(() => _autoSendEnabled = val),
                    ),
                    const Divider(height: 14),
                    const Text(
                      'Shift Window',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _autoSendEnabled
                                ? () => _pickTime(
                                      initial: _shiftStart,
                                      onPicked: (TimeOfDay t) => _shiftStart = t,
                                    )
                                : null,
                            icon: const Icon(Icons.schedule_rounded, size: 16),
                            label: Text(
                              'Start: ${_formatTime(context, _shiftStart)}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _autoSendEnabled
                                ? () => _pickTime(
                                      initial: _shiftEnd,
                                      onPicked: (TimeOfDay t) => _shiftEnd = t,
                                    )
                                : null,
                            icon: const Icon(Icons.schedule_rounded, size: 16),
                            label: Text(
                              'End: ${_formatTime(context, _shiftEnd)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        const Text(
                          'Report Send Time',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: _autoSendEnabled
                              ? () => _pickTime(
                                    initial: _reportSendTime,
                                    onPicked: (TimeOfDay t) =>
                                        _reportSendTime = t,
                                  )
                              : null,
                          icon: const Icon(Icons.schedule_rounded, size: 16),
                          label: Text(_formatTime(context, _reportSendTime)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        const Text(
                          'Report Format',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        const Spacer(),
                        SegmentedButton<String>(
                          segments: const <ButtonSegment<String>>[
                            ButtonSegment<String>(
                              value: 'PDF',
                              label: Text('PDF'),
                            ),
                            ButtonSegment<String>(
                              value: 'Excel',
                              label: Text('Excel'),
                            ),
                          ],
                          selected: <String>{_reportFormat},
                          onSelectionChanged: (Set<String> selection) {
                            setState(() => _reportFormat = selection.first);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Delivery Channels',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('WhatsApp', style: TextStyle(fontSize: 14)),
                      value: _sendViaWhatsApp,
                      onChanged: _autoSendEnabled
                          ? (bool? val) =>
                              setState(() => _sendViaWhatsApp = val ?? false)
                          : null,
                    ),
                    if (_autoSendEnabled && _sendViaWhatsApp)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: TextField(
                          controller: _whatsappController,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'WhatsApp Number',
                            hintText: 'e.g. +91 9876543210',
                            border: OutlineInputBorder(),
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                    CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Email', style: TextStyle(fontSize: 14)),
                      value: _sendViaEmail,
                      onChanged: _autoSendEnabled
                          ? (bool? val) =>
                              setState(() => _sendViaEmail = val ?? false)
                          : null,
                    ),
                    if (_autoSendEnabled && _sendViaEmail)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Email Address',
                            hintText: 'e.g. fleet@company.com',
                            border: OutlineInputBorder(),
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saving ? null : _savePrefs,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Save Schedule'),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
