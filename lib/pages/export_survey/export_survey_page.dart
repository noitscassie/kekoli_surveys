import 'package:flutter/material.dart';
import 'package:kekoldi_surveys/utils/email_sender_helper.dart';
import 'package:kekoldi_surveys/widgets/page_scaffold.dart';

class ExportSurveyPage extends StatefulWidget {
  final String title;
  final Function(String email) onSendEmail;
  final VoidCallback onShare;

  /// Shown as a menu option when set (Android only, where the share sheet has
  /// no built-in "save to device" target).
  final VoidCallback? onSaveToDevice;

  const ExportSurveyPage({
    super.key,
    required this.title,
    required this.onSendEmail,
    required this.onShare,
    this.onSaveToDevice,
  });

  @override
  State<ExportSurveyPage> createState() => _ExportSurveyPageState();
}

class _ExportSurveyPageState extends State<ExportSurveyPage> {
  String emailAddress = '';

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: widget.title,
      fabLabel: const Row(
        children: [
          Text('Send Email'),
          Icon(Icons.email),
        ],
      ),
      isFabValid: EmailSenderHelper.isEmailValid(emailAddress),
      actions: [
        PopupMenuButton<String>(
          onSelected: (String option) {
            switch (option) {
              case 'share':
                widget.onShare();
              case 'save':
                widget.onSaveToDevice?.call();
            }
          },
          itemBuilder: (BuildContext otherContext) => [
            const PopupMenuItem(
              value: 'share',
              child: Text('Share CSV File'),
            ),
            if (widget.onSaveToDevice != null)
              const PopupMenuItem(
                value: 'save',
                child: Text('Save CSV to Device'),
              ),
          ],
        ),
      ],
      onFabPress: () => widget.onSendEmail(emailAddress),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: TextFormField(
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  border: const UnderlineInputBorder(),
                  labelText: 'Email Address',
                  labelStyle: Theme.of(context).textTheme.bodySmall,
                ),
                onChanged: (String value) {
                  setState(() {
                    emailAddress = value;
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
