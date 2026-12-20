import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:kekoldi_surveys/constants/csv_export_types.dart';
import 'package:kekoldi_surveys/models/bird_survey.dart';
import 'package:kekoldi_surveys/pages/error_details/error_details_page.dart';
import 'package:kekoldi_surveys/pages/export_survey/export_survey_page.dart';
import 'package:kekoldi_surveys/pages/home/home_page.dart';
import 'package:kekoldi_surveys/utils/bird_csv_generator.dart';
import 'package:kekoldi_surveys/utils/email_sender_helper.dart';
import 'package:kekoldi_surveys/utils/file_util.dart';
import 'package:kekoldi_surveys/utils/time_utils.dart';

class ExportBirdSurveyPage extends StatefulWidget {
  final ExportType exportType;
  final BirdSurvey survey;

  const ExportBirdSurveyPage({
    super.key,
    required this.survey,
    required this.exportType,
  });

  @override
  State<ExportBirdSurveyPage> createState() => _ExportBirdSurveyPageState();
}

class _ExportBirdSurveyPageState extends State<ExportBirdSurveyPage> {
  late final BirdCsvGenerator _csvGenerator =
      BirdCsvGenerator(exportType: widget.exportType, survey: widget.survey);
  late final FileUtil _fileUtil = FileUtil();

  String get _subject =>
      'Bird ${widget.survey.type.title} ${widget.survey.trail} ${DateFormats.ddmmyyyy(widget.survey.startAt!)}';

  Future<String> _generateFile() async {
    final csv = _csvGenerator.generate();

    final filename =
        'bird_${widget.survey.type.snakeCaseName}_${widget.survey.trail}_${DateFormats.ddmmyyyyNoBreaks(widget.survey.startAt!)}';

    final filepath =
        await _fileUtil.writeCsv(csv: csv, filename: filename);

    return filepath;
  }

  Future<void> generateAndEmailCsv(String emailAddress) async {
    try {
      final filepath = await _generateFile();

      final Email email = Email(
        body: EmailSenderHelper.birdSurveyBody(widget.survey),
        subject: _subject,
        recipients: [emailAddress],
        attachmentPaths: [filepath],
      );

      FlutterEmailSender.send(email);

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (BuildContext context) => const HomePage(
              initialTabIndex: 1,
            ),
          ),
          (route) => false,
        );
      }
    } catch (e, s) {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (BuildContext context) => ErrorDetailsPage(
              exception: e,
              stacktrace: s,
            ),
          ),
        );
      }
    }
  }

  Future<void> _shareFile() async {
    // Anchor for the share popover on iPad; read before any awaits.
    final box = context.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;

    final filepath = await _generateFile();

    await _fileUtil.shareCsv(filepath, subject: _subject, origin: origin);
  }

  Future<void> _saveToDevice() async {
    final messenger = ScaffoldMessenger.of(context);

    try {
      final filepath = await _generateFile();
      final saved = await _fileUtil.saveToDevice(filepath);

      if (saved) {
        messenger.showSnackBar(const SnackBar(content: Text('CSV saved')));
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't save the CSV, please try again"),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ExportSurveyPage(
      title: 'Export Survey Data',
      onSendEmail: generateAndEmailCsv,
      onShare: _shareFile,
      onSaveToDevice: Platform.isAndroid ? _saveToDevice : null,
    );
  }
}
