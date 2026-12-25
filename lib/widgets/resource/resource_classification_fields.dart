import 'package:majra/data/database.dart';
import 'package:majra/widgets/resource/resource_menu_pill.dart';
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

class ResourceSubjectMenu extends StatefulWidget {
  const ResourceSubjectMenu({
    super.key,
    required this.subject,
    required this.onChanged,
  });

  final Subject subject;
  final ValueChanged<Subject> onChanged;

  @override
  State<ResourceSubjectMenu> createState() => _ResourceSubjectMenuState();
}

class _ResourceSubjectMenuState extends State<ResourceSubjectMenu> {
  late final Stream<List<Subject>> _subjects = db.watchSubjects();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return StreamBuilder<List<Subject>>(
      stream: _subjects,
      builder: (context, snapshot) {
        final subjects = snapshot.data ?? const <Subject>[];
        return PopupMenuButton<Subject>(
          tooltip: 'Change subject',
          onSelected: widget.onChanged,
          itemBuilder: (_) => [
            for (final subject in subjects)
              CheckedPopupMenuItem<Subject>(
                value: subject,
                checked: subject.id == widget.subject.id,
                child: Text(subject.name),
              ),
          ],
          child: ResourceMenuPill(
            label: widget.subject.name,
            background: colors.surfaceContainerHighest,
            foreground: colors.onSurface,
          ),
        );
      },
    );
  }
}

class ResourceTypeMenu extends StatelessWidget {
  const ResourceTypeMenu({
    super.key,
    required this.type,
    required this.onChanged,
  });

  final ResourceType type;
  final ValueChanged<ResourceType> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PopupMenuButton<ResourceType>(
      tooltip: 'Change type',
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final option in ResourceType.values)
          CheckedPopupMenuItem<ResourceType>(
            value: option,
            checked: option == type,
            child: Text(option.label),
          ),
      ],
      child: ResourceMenuPill(
        label: type.label,
        background: colors.surfaceContainerHighest,
        foreground: colors.onSurface,
      ),
    );
  }
}
