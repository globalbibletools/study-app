import 'package:flutter/foundation.dart';
import 'package:gbt/services/download/cancel_token.dart';
import 'package:gbt/services/resources/resource.dart';

class ResourceAcquisitionException implements Exception {
  final ResourceType type;
  final String id;
  final String message;

  const ResourceAcquisitionException(this.type, this.id, this.message);

  @override
  String toString() =>
      'ResourceAcquisitionException(${type.name}:$id): $message';
}

class ResourceAcquisitionDeclinedException
    extends ResourceAcquisitionException {
  const ResourceAcquisitionDeclinedException(ResourceType type, String id)
    : super(type, id, 'Resource acquisition declined');
}

class ResourceAcquisitionFailedException extends ResourceAcquisitionException {
  final Object? cause;

  const ResourceAcquisitionFailedException(
    ResourceType type,
    String id, {
    this.cause,
    String message = 'Resource acquisition failed',
  }) : super(type, id, message);
}

typedef ResourceDownloadCallback =
    Future<void> Function(
      ValueNotifier<double> progress,
      CancelToken cancelToken,
    );

class ResourceAcquisitionRequest {
  final ResourceType type;
  final String id;
  final String? displayName;
  final int? sizeBytes;
  final ResourceDownloadCallback download;

  const ResourceAcquisitionRequest({
    required this.type,
    required this.id,
    required this.download,
    this.displayName,
    this.sizeBytes,
  });
}

enum ResourceAcquisitionOutcome { acquired, declined, failed }

typedef ResourceAcquisitionUi =
    Future<ResourceAcquisitionOutcome> Function(
      ResourceAcquisitionRequest request,
    );
