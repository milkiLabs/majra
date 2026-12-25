import 'package:majra/data/database.dart';
import 'package:material_ui/material_ui.dart';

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
      child: _StatusPill(status: status),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final ResourceStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      ResourceStatus.inProgress => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      ResourceStatus.later => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      ResourceStatus.completed => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              status.label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: foreground),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, color: foreground, size: 18),
          ],
        ),
      ),
    );
  }
}
