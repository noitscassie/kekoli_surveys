import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class FileUtil {
  static const _saveFileChannel =
      MethodChannel('com.kekoldi_surveys/save_file');

  /// Writes [csv] to `<filename>.csv` in the app's own cache folder.
  ///
  /// Keeping exports out of shared storage means no storage permissions are
  /// needed and a re-export can always overwrite an earlier file (Android
  /// won't let an app overwrite files in Downloads created by a previous
  /// install). Users save the file wherever they like via the share sheet.
  Future<String> writeCsv({
    required String csv,
    required String filename,
  }) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/exports/$filename.csv');

    await file.create(recursive: true);
    await file.writeAsString(csv);

    return file.path;
  }

  /// Opens the system share sheet for the CSV at [filepath], so it can be
  /// saved to Files/Drive, sent to another app, etc.
  ///
  /// [origin] is where the share popover points on iPad (required there).
  Future<void> shareCsv(
    String filepath, {
    required String subject,
    Rect? origin,
  }) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile(filepath, mimeType: 'text/csv')],
          subject: subject,
          sharePositionOrigin: origin,
        ),
      );

  /// Android only: lets the user pick where to save the CSV at [filepath]
  /// (e.g. Downloads) using the system save dialog. Returns false if they
  /// cancel. Needs no storage permissions; see MainActivity.kt.
  Future<bool> saveToDevice(String filepath) async {
    final saved = await _saveFileChannel.invokeMethod<bool>(
      'saveFile',
      {'path': filepath, 'mimeType': 'text/csv'},
    );

    return saved ?? false;
  }
}
