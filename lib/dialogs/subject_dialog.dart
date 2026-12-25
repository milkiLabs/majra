import 'package:majra/data/database.dart';
import 'package:majra/dialogs/form_dialog.dart';
import 'package:majra/forms/validators.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showSubjectDialog(BuildContext context, {Subject? subject}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _SubjectDialog(subject: subject),
  );
}

class _SubjectDialog extends StatefulWidget {
  const _SubjectDialog({this.subject});

  final Subject? subject;

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.subject?.name ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.subject != null;

    return FormDialog(
      title: isEditing ? 'Edit subject' : 'New subject',
      onSave: () {
        final name = _name.text.trim();

        if (isEditing) {
          return db.updateSubject(widget.subject!.id, name);
        }

        return db.addSubject(name);
      },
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
