import 'package:lessons_tracker/data/database.dart';
import 'package:lessons_tracker/dialogs/form_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showSubjectDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _SubjectDialog(),
  );
}

class _SubjectDialog extends StatefulWidget {
  const _SubjectDialog();

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: 'New subject',
      onSave: () => db.addSubject(_name.text.trim()),
      fields: (submit) => [
        TextFormField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
          validator: requiredField,
          onFieldSubmitted: (_) => submit(),
        ),
      ],
    );
  }
}
