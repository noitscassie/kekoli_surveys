import 'dart:io';

import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

class FileUtil {
  Future<String> writeFileToDocuments(
      {required String csv, required String filename}) async {
    final directory = Platform.isAndroid
        ? Directory("/storage/emulated/0/Download")
        : await getApplicationDocumentsDirectory();

    final filepath = '${directory.path}/$filename.csv';

    final file = File(filepath);

    file.createSync(recursive: true);
    await file.writeAsString(csv);

    return file.path;
  }

  /// Opens [filepath] with the platform's default app.
  ///
  /// open_file 3.4.0 has an assert that fails with its own default arguments,
  /// crashing debug builds. `linuxByProcess` only affects Linux, so setting it
  /// sidesteps the assert without changing behaviour on Android/iOS.
  Future<void> openFile(String filepath) =>
      OpenFile.open(filepath, linuxByProcess: true);
}
