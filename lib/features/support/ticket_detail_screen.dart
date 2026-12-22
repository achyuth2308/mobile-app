import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models/ticket_models.dart';
import '../../providers/core_providers.dart';
import 'providers/ticket_provider.dart';

class TicketDetailScreen extends ConsumerStatefulWidget {
  const TicketDetailScreen({super.key, required this.ticketId});
  final int ticketId;

  @override
  ConsumerState<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends ConsumerState<TicketDetailScreen> {
  final TextEditingController _replyCtrl = TextEditingController();
  final List<File> _replyFiles = <File>[];
  bool _sending = false;
  String? _token;

  @override
  void initState() {
    super.initState();
    ref.read(secureStoreProvider).readToken().then((String? t) {
      if (mounted) setState(() => _token = t);
    });
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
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
    setState(() {
      for (final PlatformFile pf in result.files) {
        if (pf.path != null && pf.size <= 50 * 1024 * 1024 && _replyFiles.length < 5) {
          _replyFiles.add(File(pf.path!));
        }
      }
    });
  }

  Future<void> _sendReply() async {
    if (_replyCtrl.text.trim().isEmpty && _replyFiles.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(ticketRepositoryProvider).addReply(
            ticketId: widget.ticketId,
            message: _replyCtrl.text.trim(),
            files: _replyFiles,
          );
      _replyCtrl.clear();
      _replyFiles.clear();
      ref.invalidate(ticketDetailProvider(widget.ticketId));
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send reply: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openAttachment(TicketAttachment att) async {
    try {
      final Directory dir = await getTemporaryDirectory();
      final String savePath = '${dir.path}/${att.fileName}';
      await ref.read(apiClientProvider).raw.download(
            '/tickets/${att.ticketId}/attachments/${att.id}',
            savePath,
            options: Options(receiveTimeout: const Duration(minutes: 2)),
          );
      await Share.shareXFiles(<XFile>[XFile(savePath)], text: att.fileName);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open attachment: $err')),
        );
      }
    }
  }

  Widget _buildAttachments(List<TicketAttachment> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    final Map<String, String> authHeaders = _token != null
        ? <String, String>{'Authorization': 'Bearer $_token'}
        : const <String, String>{};
    return Column(
      children: items.map((TicketAttachment att) {
        return Container(
          margin: const EdgeInsets.only(top: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
          ),
          child: att.isVideo
              ? ListTile(
                  leading: const Icon(Icons.play_circle_fill_rounded,
                      color: Colors.indigo, size: 32),
                  title: Text(att.fileName,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: const Text('Tap to open / play video'),
                  onTap: () => _openAttachment(att),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    onTap: () => _openAttachment(att),
                    child: Image.network(
                      att.fullUrl,
                      headers: authHeaders,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(att.fileName),
                      ),
                    ),
                  ),
                ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<TicketDetailData> detailAsync =
        ref.watch(ticketDetailProvider(widget.ticketId));

    return Scaffold(
      appBar: AppBar(
        title: detailAsync.maybeWhen(
          data: (TicketDetailData d) => Text(
            d.ticket.ticketNumber,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          orElse: () => const Text('Ticket Details'),
        ),
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object err, _) =>
            Center(child: Text('Failed to load ticket: $err')),
        data: (TicketDetailData data) {
          final SupportTicket t = data.ticket;
          final List<TicketAttachment> rootAtt = data.attachments
              .where((TicketAttachment a) => a.messageId == null)
              .toList();

          return Column(
            children: <Widget>[
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    Text(
                      t.subject,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        Chip(
                          label: Text(ticketStatusLabels[t.status] ?? t.status),
                          visualDensity: VisualDensity.compact,
                        ),
                        Chip(
                          label: Text(
                              ticketCategoryLabels[t.category] ?? t.category),
                          visualDensity: VisualDensity.compact,
                        ),
                        if (t.vehicleNumber != null &&
                            t.vehicleNumber!.isNotEmpty)
                          Chip(
                            label: Text(t.vehicleNumber!),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            DateFormat('dd MMM yyyy, HH:mm')
                                .format(t.createdAt.toLocal()),
                            style: const TextStyle(
                                fontSize: 11.5, color: Colors.grey),
                          ),
                          const SizedBox(height: 6),
                          Text(t.description,
                              style: const TextStyle(fontSize: 14)),
                          _buildAttachments(rootAtt),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'UPDATES & REPLIES',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.grey,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (data.messages.isEmpty)
                      const Text(
                        'No replies yet. Our support team will respond shortly.',
                        style: TextStyle(fontSize: 13, color: Colors.grey),
                      )
                    else
                      ...data.messages.map((TicketMessage m) {
                        final List<TicketAttachment> msgAtt = data.attachments
                            .where(
                                (TicketAttachment a) => a.messageId == m.id)
                            .toList();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: m.isSupport
                                ? const Color(0xFF2563EB).withValues(alpha: 0.08)
                                : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest
                                    .withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: m.isSupport
                                  ? const Color(0xFF2563EB)
                                      .withValues(alpha: 0.25)
                                  : Colors.grey.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Text(
                                    m.isSupport
                                        ? '${m.senderName} (Support)'
                                        : m.senderName,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    DateFormat('dd MMM, HH:mm')
                                        .format(m.createdAt.toLocal()),
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(m.message,
                                  style: const TextStyle(fontSize: 13.5)),
                              _buildAttachments(msgAtt),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
              if (t.status != 'closed')
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      border: Border(
                        top: BorderSide(
                            color: Colors.grey.withValues(alpha: 0.2)),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (_replyFiles.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${_replyFiles.length} file(s) attached',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.blue),
                              ),
                            ),
                          ),
                        Row(
                          children: <Widget>[
                            IconButton(
                              onPressed: _sending ? null : _pickFiles,
                              icon: const Icon(Icons.attach_file_rounded),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _replyCtrl,
                                minLines: 1,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  hintText: 'Write a reply...',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: _sending ? null : _sendReply,
                              icon: _sending
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
