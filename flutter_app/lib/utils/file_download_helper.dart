import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:universal_html/html.dart' as html;

/// Helper pour le téléchargement de fichiers sur toutes les plateformes
class FileDownloadHelper {
  /// Télécharge et ouvre un fichier à partir de données base64
  /// Fonctionne sur Web, Android et iOS
  static Future<bool> downloadAndOpenFile({
    required BuildContext context,
    required String base64Data,
    required String fileName,
    required String mimeType,
  }) async {
    try {
      final bytes = base64Decode(base64Data);

      if (kIsWeb) {
        // Pour le web, on utilise un téléchargement via anchor element
        return _downloadWeb(bytes, fileName, mimeType);
      } else {
        // Pour mobile (Android/iOS), on sauvegarde et ouvre le fichier
        return await _downloadMobile(context, bytes, fileName);
      }
    } catch (e) {
      debugPrint('Erreur téléchargement: $e');
      return false;
    }
  }

  /// Téléchargement pour le web
  static bool _downloadWeb(List<int> bytes, String fileName, String mimeType) {
    try {
      final blob = html.Blob([bytes], mimeType);
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', fileName)
        ..style.display = 'none';
      
      // Cliquer pour télécharger
      anchor.click();
      html.Url.revokeObjectUrl(url);
      
      return true;
    } catch (e) {
      debugPrint('Erreur téléchargement web: $e');
      return false;
    }
  }

  /// Téléchargement pour mobile (Android/iOS)
  static Future<bool> _downloadMobile(BuildContext context, List<int> bytes, String fileName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$fileName';
      final file = File(filePath);
      await file.writeAsBytes(bytes);
      
      // Ouvrir le fichier avec l'app par défaut
      final result = await OpenFile.open(filePath);
      return result.type == ResultType.done;
    } catch (e) {
      debugPrint('Erreur téléchargement mobile: $e');
      return false;
    }
  }

  /// Obtenir le type MIME à partir de l'extension
  static String getMimeType(String fileType) {
    switch (fileType.toLowerCase()) {
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'txt':
        return 'text/plain';
      case 'csv':
        return 'text/csv';
      case 'zip':
        return 'application/zip';
      default:
        return 'application/octet-stream';
    }
  }
}
