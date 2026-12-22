import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/ticket_models.dart';
import '../../../providers/core_providers.dart';

class TicketRepository {
  TicketRepository(this._api);
  final ApiClient _api;

  Future<List<SupportTicket>> listTickets({String status = 'all'}) async {
    final Response<dynamic> res = await _api.raw.get<dynamic>(
      '/tickets',
      queryParameters: <String, dynamic>{
        if (status != 'all') 'status': status,
      },
    );
    final Map<String, dynamic> body =
        (res.data as Map<String, dynamic>?) ?? <String, dynamic>{};
    final List<dynamic> list =
        (body['tickets'] as List<dynamic>?) ?? <dynamic>[];
    return list
        .whereType<Map<String, dynamic>>()
        .map(SupportTicket.fromJson)
        .toList();
  }

  Future<TicketDetailData> getTicketDetail(int id) async {
    final Response<dynamic> res = await _api.raw.get<dynamic>('/tickets/$id');
    final Map<String, dynamic> body =
        (res.data as Map<String, dynamic>?) ?? <String, dynamic>{};

    final SupportTicket ticket = SupportTicket.fromJson(
      (body['ticket'] as Map<String, dynamic>?) ?? <String, dynamic>{},
    );
    final List<TicketMessage> messages =
        ((body['messages'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(TicketMessage.fromJson)
            .toList();
    final List<TicketAttachment> attachments =
        ((body['attachments'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(TicketAttachment.fromJson)
            .toList();

    return TicketDetailData(
      ticket: ticket,
      messages: messages,
      attachments: attachments,
    );
  }

  Future<SupportTicket> createTicket({
    required String category,
    required String priority,
    required String subject,
    required String description,
    String? vehicleId,
    List<File> files = const <File>[],
    void Function(int sent, int total)? onProgress,
  }) async {
    final FormData formData = FormData.fromMap(<String, dynamic>{
      'category': category,
      'priority': priority,
      'subject': subject,
      'description': description,
      'source_platform':
          !kIsWeb && Platform.isIOS ? 'ios' : (kIsWeb ? 'web' : 'android'),
      if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
    });

    for (final File file in files) {
      final String name = file.path.split(Platform.pathSeparator).last;
      formData.files.add(
        MapEntry<String, MultipartFile>(
          'attachments',
          await MultipartFile.fromFile(file.path, filename: name),
        ),
      );
    }

    final Response<dynamic> res = await _api.raw.post<dynamic>(
      '/tickets',
      data: formData,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(minutes: 3),
        receiveTimeout: const Duration(minutes: 2),
      ),
      onSendProgress: onProgress,
    );

    final Map<String, dynamic> body =
        (res.data as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SupportTicket.fromJson(
      (body['ticket'] as Map<String, dynamic>?) ?? <String, dynamic>{},
    );
  }

  Future<void> addReply({
    required int ticketId,
    required String message,
    List<File> files = const <File>[],
    void Function(int sent, int total)? onProgress,
  }) async {
    final FormData formData = FormData.fromMap(<String, dynamic>{
      'message': message,
    });

    for (final File file in files) {
      final String name = file.path.split(Platform.pathSeparator).last;
      formData.files.add(
        MapEntry<String, MultipartFile>(
          'attachments',
          await MultipartFile.fromFile(file.path, filename: name),
        ),
      );
    }

    await _api.raw.post<dynamic>(
      '/tickets/$ticketId/messages',
      data: formData,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(minutes: 3),
        receiveTimeout: const Duration(minutes: 2),
      ),
      onSendProgress: onProgress,
    );
  }
}

final Provider<TicketRepository> ticketRepositoryProvider =
    Provider<TicketRepository>(
  (Ref ref) => TicketRepository(ref.watch(apiClientProvider)),
);

final FutureProviderFamily<List<SupportTicket>, String> ticketsListProvider =
    FutureProvider.family<List<SupportTicket>, String>(
  (Ref ref, String status) =>
      ref.watch(ticketRepositoryProvider).listTickets(status: status),
);

final FutureProviderFamily<TicketDetailData, int> ticketDetailProvider =
    FutureProvider.family<TicketDetailData, int>(
  (Ref ref, int id) => ref.watch(ticketRepositoryProvider).getTicketDetail(id),
);
