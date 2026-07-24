import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/utils/app_constants.dart';

enum ModelStatus {
  unknown,
  notDownloaded,
  downloading,
  verifying,
  ready,
  error,
}

/// Manages the on-device GGUF model file: download, integrity verification,
/// and re-download on corruption.  The model is never bundled in the APK;
/// it is downloaded to the app's documents directory on first launch.
///
/// VERIFICATION STRATEGY
/// ─────────────────────
/// • If [AppConstants.modelSha256] is non-empty → full SHA-256 comparison.
/// • If it is empty (not yet filled in) → minimum file-size guard only
///   (≥ [AppConstants.modelMinBytes]).  This prevents the infinite
///   "bad hash → delete → re-download" loop that a wrong placeholder causes.
///   Fill in the real hash once you have downloaded and verified the file
///   yourself with `sha256sum`.
class ModelManager extends ChangeNotifier {
  ModelStatus _status = ModelStatus.unknown;
  double _progress = 0.0;
  String? _errorMessage;

  ModelStatus get status => _status;
  double get progress => _progress;
  String? get errorMessage => _errorMessage;

  late final Dio _dio;
  CancelToken? _cancelToken;

  ModelManager() {
    _dio = Dio();
  }

  Future<File> get _modelFile async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/${AppConstants.modelFileName}');
  }

  /// Returns the local [File] when the model is ready.
  /// Throws [ModelException] only when a network error occurs during download.
  Future<File> ensureModelReady({void Function(double)? onProgress}) async {
    final file = await _modelFile;

    if (await file.exists()) {
      _setStatus(ModelStatus.verifying);
      final valid = await _verifyIntegrity(file);
      if (valid) {
        _setStatus(ModelStatus.ready);
        return file;
      }
      // File failed integrity check — delete and re-download once.
      await file.delete();
    }

    _setStatus(ModelStatus.notDownloaded);
    return _download(file, onProgress: onProgress);
  }

  // -------------------------------------------------------------------------
  // Download
  // -------------------------------------------------------------------------

  Future<File> _download(
    File dest, {
    void Function(double)? onProgress,
  }) async {
    _setStatus(ModelStatus.downloading);
    _cancelToken = CancelToken();

    try {
      await _dio.download(
        AppConstants.modelDownloadUrl,
        dest.path,
        cancelToken: _cancelToken,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            _progress = received / total;
            onProgress?.call(_progress);
            notifyListeners();
          }
        },
      );
    } on DioException catch (e) {
      _setStatus(
        ModelStatus.error,
        error: 'İndirme hatası: ${e.message ?? e.type.name}',
      );
      throw ModelException('Download failed: ${e.message}');
    }

    // Verify after download.
    _setStatus(ModelStatus.verifying);
    final valid = await _verifyIntegrity(dest);
    if (!valid) {
      // Delete only what we just downloaded so we don't loop on a stale file.
      if (await dest.exists()) await dest.delete();
      _setStatus(
        ModelStatus.error,
        error: 'Dosya bütünlüğü doğrulanamadı. Tekrar indirmeyi deneyin.',
      );
      throw ModelException('Integrity check failed for downloaded model.');
    }

    _setStatus(ModelStatus.ready);
    return dest;
  }

  // -------------------------------------------------------------------------
  // Integrity verification
  // -------------------------------------------------------------------------

  /// Returns true when the file passes the appropriate integrity check.
  ///
  /// Strategy:
  ///  • [AppConstants.modelSha256] is non-empty → SHA-256 comparison.
  ///  • [AppConstants.modelSha256] is empty     → minimum size guard only.
  Future<bool> _verifyIntegrity(File file) async {
    try {
      final hashConstant = AppConstants.modelSha256;

      if (hashConstant.isNotEmpty) {
        // Full cryptographic verification.
        final digest = await _computeSha256(file);
        return digest == hashConstant;
      } else {
        // Hash not configured yet — accept any file that is at least the
        // minimum expected size.  This avoids false-positive "corruption"
        // detection and the resulting re-download loop.
        final length = await file.length();
        return length >= AppConstants.modelMinBytes;
      }
    } catch (_) {
      // If we cannot even read the file, treat it as invalid.
      return false;
    }
  }

  Future<String> _computeSha256(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  // -------------------------------------------------------------------------
  // Misc
  // -------------------------------------------------------------------------

  void cancelDownload() {
    _cancelToken?.cancel('User cancelled download.');
    _setStatus(ModelStatus.notDownloaded);
  }

  void _setStatus(ModelStatus s, {String? error}) {
    _status = s;
    _errorMessage = error;
    notifyListeners();
  }
}

class ModelException implements Exception {
  const ModelException(this.message);
  final String message;

  @override
  String toString() => 'ModelException: $message';
}
