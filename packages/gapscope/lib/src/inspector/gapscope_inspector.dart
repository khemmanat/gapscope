import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../capture/geometry_snapshot.dart';
import '../capture/render_tree_capture.dart';
import '../measurement/measurement_engine.dart';
import '../overlay/overlay_info.dart';
import '../overlay/overlay_registry.dart';
import '../painting/inspector_painter.dart';
import 'gapscope_controller.dart';

/// Enhanced inspector widget for GapScope Studio (Phase 2 + Phase 3 overlay support)
///
/// Provides runtime widget inspection with bounds detection, spacing analysis,
/// and overlay visualization.
class GapScopeInspector extends StatefulWidget {
  const GapScopeInspector({
    super.key,
    this.enabled = true,
    this.controller,
    required this.child,
  });
  final bool enabled;
  final GapScopeController? controller;
  final Widget child;

  @override
  State<GapScopeInspector> createState() => _GapScopeInspectorState();
}

class _GapScopeInspectorState extends State<GapScopeInspector> {
  late GapScopeController _controller;
  late RenderTreeCapture _capture;
  late MeasurementEngine _measurementEngine;

  GeometrySnapshot? _selectedSnapshot;
  List<GeometrySnapshot> _currentSnapshots = [];

  // Phase 3 overlay support
  OverlayInfo? _selectedOverlay;
  List<OverlayInfo> _currentOverlays = [];

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? GapScopeController();
    _capture = RenderTreeCapture();
    _measurementEngine = MeasurementEngine();

    if (!widget.enabled) {
      _controller.mode = GapScopeMode.off;
    }

    _controller.addListener(_onControllerChanged);

    // Listen to overlay registry changes
    OverlayRegistry.instance.overlays.addListener(_onOverlaysChanged);
  }

  @override
  void didUpdateWidget(GapScopeInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled != oldWidget.enabled) {
      if (!widget.enabled) {
        _controller.mode = GapScopeMode.off;
      }
    }

    if (widget.controller != oldWidget.controller) {
      _controller.removeListener(_onControllerChanged);
      _controller = widget.controller ?? GapScopeController();
      _controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    OverlayRegistry.instance.overlays.removeListener(_onOverlaysChanged);
    if (widget.controller == null) {
      _controller.dispose();
    }
    _capture.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (_controller.mode != GapScopeMode.off &&
        _controller.mode != GapScopeMode.overlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _capture.requestCapture();
        _updateSnapshots();
        setState(() {});
      });
    }

    setState(() {
      // Rebuild when controller changes
    });
  }

  void _onOverlaysChanged() {
    setState(() {
      _currentOverlays = OverlayRegistry.instance.overlays.value;
    });
  }

  void _handlePointerEvent(PointerEvent event) {
    if (_controller.mode == GapScopeMode.off) return;

    switch (event) {
      case PointerDownEvent():
        _handlePointerDown(event);
        break;
      case PointerMoveEvent():
        _handlePointerMove(event);
        break;
      case PointerHoverEvent():
        _handlePointerHover(event);
        break;
      default:
        break;
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_controller.mode == GapScopeMode.overlay) {
      _selectOverlayAtPoint(event.position);
    } else {
      _capture.requestCapture();
      _updateSnapshots();
      _selectSnapshotAtPoint(event.position);
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_controller.mode == GapScopeMode.overlay) {
      _selectOverlayAtPoint(event.position);
    } else {
      _capture.requestCapture();
      _updateSnapshots();
      _selectSnapshotAtPoint(event.position);
    }
  }

  void _handlePointerHover(PointerHoverEvent event) {
    if (_controller.mode == GapScopeMode.overlay) {
      _selectOverlayAtPoint(event.position);
    } else {
      _capture.requestCapture();
      _updateSnapshots();
      _selectSnapshotAtPoint(event.position);
    }
  }

  void _selectSnapshotAtPoint(Offset position) {
    final snapshot = _measurementEngine.findDeepestAtPoint(position);
    setState(() {
      _selectedSnapshot = snapshot;
    });
  }

  void _selectOverlayAtPoint(Offset position) {
    final overlay = OverlayRegistry.instance.getTopmostOverlayAtPoint(position);
    setState(() {
      _selectedOverlay = overlay;
    });
  }

  void _updateSnapshots() {
    try {
      final renderObject =
          _capture.captureKey.currentContext?.findRenderObject();
      if (renderObject == null) return;

      _currentSnapshots = _capture.captureSubtree(renderObject);
      _measurementEngine =
          _measurementEngine.updateSnapshots(_currentSnapshots);
    } catch (e) {
      // Handle capture errors gracefully
      _currentSnapshots = [];
    }
  }

  Offset _captureLocalOffset() {
    final renderObject = _capture.captureKey.currentContext?.findRenderObject();
    if (renderObject is RenderBox) {
      return renderObject.localToGlobal(Offset.zero);
    }
    return Offset.zero;
  }

  List<GeometrySnapshot> _localizeSnapshots(
    List<GeometrySnapshot> snapshots,
    Offset offset,
  ) {
    if (offset == Offset.zero) return snapshots;
    return snapshots
        .map((snapshot) => _localizeSnapshot(snapshot, offset))
        .toList();
  }

  GeometrySnapshot _localizeSnapshot(GeometrySnapshot snapshot, Offset offset) {
    return snapshot.copyWith(bounds: snapshot.bounds.shift(-offset));
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.mode == GapScopeMode.off) {
      return widget.child;
    }

    if (_controller.mode == GapScopeMode.overlay) {
      return widget.child;
    }

    final captureOffset = _captureLocalOffset();
    final localSnapshots = _localizeSnapshots(_currentSnapshots, captureOffset);
    final localSelectedSnapshot = _selectedSnapshot == null
        ? null
        : _localizeSnapshot(_selectedSnapshot!, captureOffset);
    final localMeasurementEngine =
        MeasurementEngine().updateSnapshots(localSnapshots);

    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Wrap child in mouse region for hover detection
              Listener(
                onPointerDown: _handlePointerEvent,
                onPointerMove: _handlePointerEvent,
                onPointerHover: _handlePointerEvent,
                behavior: HitTestBehavior.translucent,
                child: KeyedSubtree(
                  key: _capture.captureKey,
                  child: widget.child,
                ),
              ),

              // Inspector overlay
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: InspectorPainter(
                      snapshots: localSnapshots,
                      selectedSnapshot: localSelectedSnapshot,
                      mode: _controller.mode,
                      measurementEngine: localMeasurementEngine,
                      overlays: _currentOverlays,
                      selectedOverlay: _selectedOverlay,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        _InspectorBottomTray(
          mode: _controller.mode,
          snapshotCount: localSnapshots.where((snapshot) {
            return snapshot.visible;
          }).length,
          snapshots: localSnapshots,
          measurementEngine: localMeasurementEngine,
          selectedSnapshot: localSelectedSnapshot,
        ),
      ],
    );
  }
}

class _InspectorBottomTray extends StatelessWidget {
  const _InspectorBottomTray({
    required this.mode,
    required this.snapshotCount,
    required this.snapshots,
    required this.measurementEngine,
    this.selectedSnapshot,
  });

  final GapScopeMode mode;
  final int snapshotCount;
  final List<GeometrySnapshot> snapshots;
  final MeasurementEngine measurementEngine;
  final GeometrySnapshot? selectedSnapshot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final selected = selectedSnapshot;

    return Material(
      elevation: 8,
      color: colorScheme.surface,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: 220,
          maxHeight: 320,
        ),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Icon(_modeIcon, size: 18, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(_modeLabel, style: textTheme.titleSmall),
                const SizedBox(width: 12),
                Text(
                  '$snapshotCount visible nodes',
                  style: textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                if (selected != null)
                  Text(
                    '${selected.bounds.width.toStringAsFixed(0)} x ${selected.bounds.height.toStringAsFixed(0)}',
                    style: textTheme.labelMedium,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: selected == null
                  ? Align(
                      alignment: Alignment.topLeft,
                      child: Text(
                        'Hover or tap inside the preview to inspect spacing, padding, and element details.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : _TrayContent(
                      mode: mode,
                      snapshot: selected,
                      snapshots: snapshots,
                      measurementEngine: measurementEngine,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  IconData get _modeIcon {
    return switch (mode) {
      GapScopeMode.spacing => Icons.straighten,
      _ => Icons.select_all,
    };
  }

  String get _modeLabel {
    return switch (mode) {
      GapScopeMode.spacing => 'Spacing and padding inspector',
      _ => 'Element inspector',
    };
  }
}

class _TrayContent extends StatelessWidget {
  const _TrayContent({
    required this.mode,
    required this.snapshot,
    required this.snapshots,
    required this.measurementEngine,
  });

  final GapScopeMode mode;
  final GeometrySnapshot snapshot;
  final List<GeometrySnapshot> snapshots;
  final MeasurementEngine measurementEngine;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columnWidth = (constraints.maxWidth - 32) / 3;
          return Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: [
              SizedBox(
                width: columnWidth.clamp(220, 420).toDouble(),
                child: _TraySection(
                  title: 'Selection',
                  child: _SelectionDetails(snapshot: snapshot),
                ),
              ),
              SizedBox(
                width: columnWidth.clamp(220, 420).toDouble(),
                child: _TraySection(
                  title: mode == GapScopeMode.spacing
                      ? 'Gap and padding'
                      : 'Layout detail',
                  child: mode == GapScopeMode.spacing
                      ? _SpacingDetails(
                          snapshot: snapshot,
                          snapshots: snapshots,
                          measurementEngine: measurementEngine,
                        )
                      : _ElementDetails(snapshot: snapshot),
                ),
              ),
              SizedBox(
                width: columnWidth.clamp(220, 420).toDouble(),
                child: _TraySection(
                  title: mode == GapScopeMode.spacing
                      ? 'Layout detail'
                      : 'Spacing context',
                  child: mode == GapScopeMode.spacing
                      ? _ElementDetails(snapshot: snapshot)
                      : _SpacingDetails(
                          snapshot: snapshot,
                          snapshots: snapshots,
                          measurementEngine: measurementEngine,
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TraySection extends StatelessWidget {
  const _TraySection({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        child,
      ],
    );
  }
}

class _SelectionDetails extends StatelessWidget {
  const _SelectionDetails({required this.snapshot});

  final GeometrySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StatusLine(label: 'Widget', value: snapshot.widgetType),
        _StatusLine(
          label: 'Size',
          value:
              '${snapshot.bounds.width.toStringAsFixed(1)} x ${snapshot.bounds.height.toStringAsFixed(1)}',
        ),
        _StatusLine(
          label: 'Origin',
          value:
              '${snapshot.bounds.left.toStringAsFixed(1)}, ${snapshot.bounds.top.toStringAsFixed(1)}',
        ),
        _StatusLine(
          label: 'Edges',
          value:
              'L ${snapshot.bounds.left.toStringAsFixed(1)}, T ${snapshot.bounds.top.toStringAsFixed(1)}, R ${snapshot.bounds.right.toStringAsFixed(1)}, B ${snapshot.bounds.bottom.toStringAsFixed(1)}',
        ),
        _StatusLine(label: 'Depth', value: snapshot.depth.toString()),
        if (snapshot.properties['layout role'] case final role?)
          _StatusLine(label: 'Layout role', value: role),
        if (snapshot.properties['parent offset'] case final offset?)
          _StatusLine(label: 'Parent offset', value: offset),
      ],
    );
  }
}

class _SpacingDetails extends StatelessWidget {
  const _SpacingDetails({
    required this.snapshot,
    required this.snapshots,
    required this.measurementEngine,
  });

  final GeometrySnapshot snapshot;
  final List<GeometrySnapshot> snapshots;
  final MeasurementEngine measurementEngine;

  @override
  Widget build(BuildContext context) {
    final distances = measurementEngine
        .findAllDistances(snapshot)
        .where((distance) => distance.isMeaningful)
        .toList()
      ..sort((a, b) => a.pixels.compareTo(b.pixels));
    final paddingAncestors = _paddingAncestors();
    final flexAncestors = _flexAncestors();

    if (distances.isEmpty &&
        paddingAncestors.isEmpty &&
        flexAncestors.isEmpty) {
      return Text(
        'Select an element with siblings, parent padding, or flex context.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final distance in distances.take(4))
          _StatusLine(
            label: _distanceLabel(distance),
            value: distance.formatted,
          ),
        for (final ancestor in paddingAncestors.take(3))
          _StatusLine(
            label: 'Ancestor padding',
            value: '${ancestor.widgetType}: ${ancestor.properties['padding']}',
          ),
        for (final ancestor in flexAncestors.take(2))
          _StatusLine(
            label: 'Flex parent',
            value: _flexSummary(ancestor),
          ),
      ],
    );
  }

  List<GeometrySnapshot> _paddingAncestors() {
    final byId = {for (final current in snapshots) current.id: current};
    final ancestors = <GeometrySnapshot>[];
    var parentId = snapshot.parentId;
    while (parentId != null) {
      final parent = byId[parentId];
      if (parent == null) break;
      final padding = parent.properties['padding'];
      if (padding != null && padding.isNotEmpty) {
        ancestors.add(parent);
      }
      parentId = parent.parentId;
    }
    return ancestors;
  }

  List<GeometrySnapshot> _flexAncestors() {
    final byId = {for (final current in snapshots) current.id: current};
    final ancestors = <GeometrySnapshot>[];
    var parentId = snapshot.parentId;
    while (parentId != null) {
      final parent = byId[parentId];
      if (parent == null) break;
      if (parent.properties['direction'] != null &&
          parent.properties['main axis alignment'] != null) {
        ancestors.add(parent);
      }
      parentId = parent.parentId;
    }
    return ancestors;
  }

  String _flexSummary(GeometrySnapshot ancestor) {
    final direction = ancestor.properties['direction'];
    final mainAxis = ancestor.properties['main axis alignment'];
    final crossAxis = ancestor.properties['cross axis alignment'];
    return [
      ancestor.widgetType,
      if (direction != null) direction,
      if (mainAxis != null) 'main: $mainAxis',
      if (crossAxis != null) 'cross: $crossAxis',
    ].join(', ');
  }

  String _distanceLabel(SpacingDistance distance) {
    final orientation = switch (distance.orientation) {
      SpacingOrientation.horizontal => 'horizontal',
      SpacingOrientation.vertical => 'vertical',
      SpacingOrientation.none => 'gap',
    };
    return switch (distance.type) {
      SpacingType.parentChild => 'Parent inset',
      SpacingType.sibling => 'Sibling $orientation',
      SpacingType.general => 'Nearest gap',
      SpacingType.invisible => 'Hidden',
    };
  }
}

class _ElementDetails extends StatelessWidget {
  const _ElementDetails({required this.snapshot});

  final GeometrySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final properties = _displayProperties();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StatusLine(label: 'Widget', value: snapshot.widgetType),
        _StatusLine(
          label: 'Size',
          value:
              '${snapshot.bounds.width.toStringAsFixed(0)} x ${snapshot.bounds.height.toStringAsFixed(0)}',
        ),
        _StatusLine(
          label: 'Origin',
          value:
              '${snapshot.bounds.left.toStringAsFixed(0)}, ${snapshot.bounds.top.toStringAsFixed(0)}',
        ),
        _StatusLine(label: 'Depth', value: snapshot.depth.toString()),
        if (properties.isNotEmpty) ...[
          const SizedBox(height: 8),
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          const SizedBox(height: 6),
          Text(
            'Element detail',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 2),
          for (final entry in properties.entries)
            _StatusLine(label: entry.key, value: entry.value),
        ],
      ],
    );
  }

  Map<String, String> _displayProperties() {
    const priority = [
      'text',
      'widget path',
      'layout role',
      'flex',
      'fit',
      'parent offset',
      'x',
      'y',
      'left',
      'top',
      'right',
      'bottom',
      'width precise',
      'height precise',
      'center',
      'font family',
      'font size',
      'font weight',
      'font style',
      'text color',
      'background color',
      'fill color',
      'icon size',
      'icon color',
      'padding',
      'margin',
      'border radius',
      'border',
      'constraints',
      'additional constraints',
      'direction',
      'main axis alignment',
      'cross axis alignment',
      'main axis size',
      'spacing',
      'run spacing',
      'paint bounds',
      'semantic bounds',
      'parent data',
      'element',
      'widget',
      'render object',
    ];

    final result = <String, String>{};
    for (final key in priority) {
      final value = snapshot.properties[key];
      if (value != null && value.isNotEmpty) {
        result[key] = value;
      }
    }

    for (final entry in snapshot.properties.entries) {
      if (!result.containsKey(entry.key) && entry.value.isNotEmpty) {
        result[entry.key] = entry.value;
      }
    }

    return result;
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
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
              softWrap: true,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
