import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'l10n/app_localizations.dart';
import 'session_sync_client.dart';

String failureReason(AppLocalizations l10n, Object? error) {
  if (error is SessionSyncException) error = error.cause;
  if (error is SessionSyncConflictException) return l10n.syncConflictRetry;
  if (error is TimeoutException) return l10n.failureTimeout;
  if (error is FormatException) return l10n.failureInvalidResponse;
  if (error is SocketException) return l10n.failureNetwork(error.message);
  if (error is HandshakeException) return l10n.failureSecureConnection;
  if (error is HttpException) return error.message;
  return error?.toString() ?? l10n.failureUnknown;
}

void showBottomMessage(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 8),
      showCloseIcon: true,
    ),
  );
}
