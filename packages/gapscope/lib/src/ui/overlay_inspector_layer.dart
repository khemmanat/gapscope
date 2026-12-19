import 'package:flutter/material.dart';

import '../overlay/overlay_info.dart';
import '../overlay/overlay_registry.dart';
import '../overlay/overlay_type.dart';
import '../painting/overlay_painter.dart';

/// Root-level overlay inspector for route and OverlayEntry content.
///
/// Story-local inspection cannot paint above dialogs, menus, and bottom sheets
/// because those widgets are owned by Navigator/Overlay. This layer is inserted
/// into the root Overlay while overlay mode is active so registered overlay
/// bounds are drawn in the same global coordinate space where they were captured.
class OverlayInspectorLayer extends StatefulWidget {
  const OverlayInspectorLayer({super.key});

  @override
  State<OverlayInspectorLayer> createState() => _OverlayInspectorLayerState();
}

class _OverlayInspectorLayerState extends State<OverlayInspectorLayer> {
  OverlayInfo? _selectedOverlay;

  void _selectOverlayAt(Offset position) {
    setState(() {
      _selectedOverlay =
          OverlayRegistry.instance.getTopmostOverlayAtPoint(position);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<OverlayInfo>>(
      valueListenable: OverlayRegistry.instance.overlays,
      builder: (context, overlays, child) {
        final visibleOverlays =
            overlays.where((overlay) => overlay.isVisible).toList();
        final hasVisibleOverlays = visibleOverlays.isNotEmpty;

        final layer = Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: OverlayPainter(
                overlays: visibleOverlays,
                selectedOverlay: _selectedOverlay,
              ),
            ),
            Positioned(
              left: 16,
              bottom: 16,
              child: _OverlayStatusCard(
                overlayCount: visibleOverlays.length,
                selectedOverlay: _selectedOverlay,
              ),
            ),
          ],
        );

        if (!hasVisibleOverlays) {
          return IgnorePointer(child: layer);
        }

        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerHover: (event) => _selectOverlayAt(event.position),
          onPointerDown: (event) => _selectOverlayAt(event.position),
          onPointerMove: (event) => _selectOverlayAt(event.position),
          child: layer,
        );
      },
    );
  }
}

class _OverlayStatusCard extends StatelessWidget {
  const _OverlayStatusCard({
    required this.overlayCount,
    this.selectedOverlay,
  });

  final int overlayCount;
  final OverlayInfo? selectedOverlay;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final selected = selectedOverlay;

    return Material(
      elevation: 8,
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.layers_outlined,
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    overlayCount == 0
                        ? 'Overlay inspector waiting'
                        : '$overlayCount overlay${overlayCount == 1 ? '' : 's'} active',
                    style: textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (selected == null)
              Text(
                overlayCount == 0
                    ? 'Open a dialog, sheet, menu, or wrapped overlay to inspect it.'
                    : 'Hover or tap an overlay to inspect its bounds.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              _StatusLine(label: 'Type', value: selected.type.displayName),
              _StatusLine(label: 'ID', value: selected.id),
              _StatusLine(
                label: 'Size',
                value:
                    '${selected.bounds.width.toStringAsFixed(0)} x ${selected.bounds.height.toStringAsFixed(0)}',
              ),
              _StatusLine(
                label: 'Origin',
                value:
                    '${selected.bounds.left.toStringAsFixed(0)}, ${selected.bounds.top.toStringAsFixed(0)}',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
