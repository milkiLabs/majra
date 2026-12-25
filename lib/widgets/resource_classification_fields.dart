import 'package:majra/data/database.dart';
import 'package:material_ui/material_ui.dart';

class ResourceSubjectField extends StatefulWidget {
  const ResourceSubjectField({
    super.key,
    required this.selectedId,
    required this.onChanged,
  });

  final int? selectedId;
  final ValueChanged<int?> onChanged;

  @override
  State<ResourceSubjectField> createState() => _ResourceSubjectFieldState();
}

class _ResourceSubjectFieldState extends State<ResourceSubjectField> {
  late final Stream<List<Subject>> _subjects = db.watchSubjects();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Subject>>(
      stream: _subjects,
      builder: (context, snapshot) {
        final subjects = snapshot.data ?? const <Subject>[];
        return DropdownButtonFormField<int>(
          key: ValueKey(widget.selectedId),
          initialValue: widget.selectedId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Subject',
            helperText: snapshot.hasData && subjects.isEmpty
                ? 'Create a subject in Library first'
                : null,
          ),
          items: [
            for (final subject in subjects)
              DropdownMenuItem(
                value: subject.id,
                child: Text(subject.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: widget.onChanged,
          validator: (value) => value == null ? 'Required' : null,
        );
      },
    );
  }
}

class ResourceTypeField extends StatelessWidget {
  const ResourceTypeField({
    super.key,
    required this.selectedType,
    required this.onChanged,
  });

  final ResourceType selectedType;
  final ValueChanged<ResourceType?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<ResourceType>(
      key: ValueKey(selectedType),
      initialValue: selectedType,
      decoration: const InputDecoration(labelText: 'Type'),
      items: [
        for (final type in ResourceType.values)
          DropdownMenuItem(value: type, child: Text(type.label)),
      ],
      onChanged: onChanged,
    );
  }
}
