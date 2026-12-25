import 'package:majra/data/database.dart';
import 'package:majra/widgets/resource/resource_menu_pill.dart';
import 'package:material_ui/material_ui.dart';

class ResourceStatusField extends StatelessWidget {
  const ResourceStatusField({
    super.key,
    required this.selectedStatus,
    required this.onChanged,
  });

  final ResourceStatus selectedStatus;
  final ValueChanged<ResourceStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<ResourceStatus>(
      key: ValueKey(selectedStatus),
      initialValue: selectedStatus,
      decoration: const InputDecoration(labelText: 'Status'),
      items: [
        for (final status in ResourceStatus.values)
          DropdownMenuItem(value: status, child: Text(status.label)),
      ],
      onChanged: onChanged,
    );
  }
}

class ResourceStatusMenu extends StatelessWidget {
  const ResourceStatusMenu({
    super.key,
    required this.status,
    required this.onChanged,
  });

  final ResourceStatus status;
  final ValueChanged<ResourceStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ResourceStatus>(
      tooltip: 'Change status',
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final option in ResourceStatus.values)
          CheckedPopupMenuItem<ResourceStatus>(
            value: option,
            checked: option == status,
            child: Text(option.label),
          ),
      ],
      child: ResourceMenuPill(
        label: status.label,
        background: _statusBackground(context, status),
        foreground: _statusForeground(context, status),
      ),
    );
  }

  Color _statusBackground(BuildContext context, ResourceStatus status) {
    final colors = Theme.of(context).colorScheme;
    return switch (status) {
      ResourceStatus.inProgress => colors.primaryContainer,
      ResourceStatus.later => colors.tertiaryContainer,
      ResourceStatus.completed => colors.secondaryContainer,
    };
  }

  Color _statusForeground(BuildContext context, ResourceStatus status) {
    final colors = Theme.of(context).colorScheme;
    return switch (status) {
      ResourceStatus.inProgress => colors.onPrimaryContainer,
      ResourceStatus.later => colors.onTertiaryContainer,
      ResourceStatus.completed => colors.onSecondaryContainer,
    };
  }
}
