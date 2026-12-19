import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Immutable snapshot of widget geometry for safe runtime inspection
///
/// Copies only essential data from render objects, avoiding direct references
/// to ensure safety and performance.
class GeometrySnapshot {
  const GeometrySnapshot({
    required this.id,
    required this.bounds,
    required this.widgetType,
    required this.depth,
    this.visible = true,
    this.parentId,
    this.childIds = const [],
    this.properties = const {},
  });

  /// Unique identifier for this snapshot
  final String id;

  /// Bounding box in global coordinates
  final Rect bounds;

  /// Widget type name for display
  final String widgetType;

  /// Depth in widget tree (0 = root)
  final int depth;

  /// Whether this widget is visible
  final bool visible;

  /// Parent widget ID (if any)
  final String? parentId;

  /// Child widget IDs
  final List<String> childIds;

  /// Inspectable design/runtime properties captured from widget/render objects.
  final Map<String, String> properties;

  /// Create snapshot from render object
  static GeometrySnapshot fromRenderObject(
    RenderObject renderObject,
    String id,
    int depth,
  ) {
    final bounds = _getBounds(renderObject);
    final properties = _getProperties(renderObject);
    _collectGeometryProperties(bounds, properties);

    return GeometrySnapshot(
      id: id,
      bounds: bounds,
      widgetType: _getWidgetType(renderObject),
      depth: depth,
      visible: _isVisible(renderObject),
      properties: Map.unmodifiable(properties),
    );
  }

  static String _getWidgetType(RenderObject renderObject) {
    final widget = _debugWidgetFor(renderObject);
    return widget?.runtimeType.toString() ??
        renderObject.runtimeType.toString();
  }

  /// Get bounds from render object safely
  static Rect _getBounds(RenderObject renderObject) {
    try {
      final localBounds = renderObject is RenderBox && renderObject.hasSize
          ? Offset.zero & renderObject.size
          : renderObject.paintBounds;

      // Try to get global position through the render object's localToGlobal
      // This needs to be called from the render object's context
      try {
        final matrix = renderObject.getTransformTo(null);
        final globalPosition = MatrixUtils.transformPoint(matrix, Offset.zero);
        return localBounds.shift(globalPosition);
      } catch (e) {
        // If transform fails, just return local bounds at origin
        return localBounds;
      }
    } catch (e) {
      // Fallback to zero-size rect if bounds unavailable
      return Rect.zero;
    }
  }

  /// Check if render object is visible
  static bool _isVisible(RenderObject renderObject) {
    try {
      // Check if the render object has a layer and is attached
      if (!renderObject.attached) {
        return false;
      }

      // For render boxes, check if they have positive size
      if (renderObject is RenderBox) {
        final box = renderObject;
        final size = box.size;
        return size.width > 0 && size.height > 0;
      }

      return true;
    } catch (e) {
      return true; // Assume visible if can't determine
    }
  }

  static Map<String, String> _getProperties(RenderObject renderObject) {
    final properties = <String, String>{
      'render object': renderObject.runtimeType.toString(),
    };
    final widget = _debugWidgetFor(renderObject);
    final element = _debugElementFor(renderObject);
    if (widget != null) {
      properties['widget'] = widget.runtimeType.toString();
      final key = widget.key;
      if (key != null) {
        properties['key'] = key.toString();
      }
      _collectWidgetProperties(widget, properties);
    }
    if (element != null) {
      _collectElementProperties(element, properties);
    }
    _collectRenderObjectProperties(renderObject, properties);
    return properties;
  }

  static Widget? _debugWidgetFor(RenderObject renderObject) {
    return _debugElementFor(renderObject)?.widget;
  }

  static Element? _debugElementFor(RenderObject renderObject) {
    try {
      final creator = renderObject.debugCreator;
      if (creator is DebugCreator) {
        return creator.element;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static void _collectWidgetProperties(
    Widget widget,
    Map<String, String> properties,
  ) {
    switch (widget) {
      case Text():
        if (widget.data != null) {
          properties['text'] = widget.data!;
        }
        _collectTextStyle(widget.style, properties);
        properties['text align'] = _formatNullable(widget.textAlign);
        properties['max lines'] = _formatNullable(widget.maxLines);
        properties['overflow'] = _formatNullable(widget.overflow);
        break;
      case RichText():
        _collectInlineSpan(widget.text, properties);
        properties['text align'] = widget.textAlign.name;
        properties['max lines'] = _formatNullable(widget.maxLines);
        properties['overflow'] = widget.overflow.name;
        break;
      case Icon():
        properties['icon'] = _formatNullable(widget.icon);
        properties['icon size'] = _formatDouble(widget.size);
        properties['icon color'] = _formatColor(widget.color);
        break;
      case Padding():
        properties['padding'] = widget.padding.toString();
        break;
      case Container():
        properties['width'] = _formatDouble(widget.constraints?.maxWidth);
        properties['height'] = _formatDouble(widget.constraints?.maxHeight);
        properties['padding'] = _formatNullable(widget.padding);
        properties['margin'] = _formatNullable(widget.margin);
        properties['alignment'] = _formatNullable(widget.alignment);
        properties['color'] = _formatColor(widget.color);
        if (widget.decoration != null) {
          properties['decoration'] = _shortType(widget.decoration);
          _collectDecoration(widget.decoration!, properties);
        }
        break;
      case DecoratedBox():
        properties['decoration'] = _shortType(widget.decoration);
        properties['position'] = widget.position.name;
        _collectDecoration(widget.decoration, properties);
        break;
      case SizedBox():
        properties['width'] = _formatDouble(widget.width);
        properties['height'] = _formatDouble(widget.height);
        break;
      case ConstrainedBox():
        properties['constraints'] = widget.constraints.toString();
        break;
      case Center():
        properties['width factor'] = _formatDouble(widget.widthFactor);
        properties['height factor'] = _formatDouble(widget.heightFactor);
        break;
      case Align():
        properties['alignment'] = widget.alignment.toString();
        properties['width factor'] = _formatDouble(widget.widthFactor);
        properties['height factor'] = _formatDouble(widget.heightFactor);
        break;
      case Flex():
        properties['direction'] = widget.direction.name;
        properties['main axis alignment'] = widget.mainAxisAlignment.name;
        properties['cross axis alignment'] = widget.crossAxisAlignment.name;
        properties['main axis size'] = widget.mainAxisSize.name;
        properties['vertical direction'] = widget.verticalDirection.name;
        properties['text direction'] = _formatNullable(widget.textDirection);
        properties['clip behavior'] = widget.clipBehavior.name;
        break;
      case Spacer():
        properties['flex'] = widget.flex.toString();
        properties['layout role'] = 'Spacer';
        break;
      case Flexible():
        properties['flex'] = widget.flex.toString();
        properties['fit'] = widget.fit.name;
        properties['layout role'] =
            widget.fit == FlexFit.tight ? 'Expanded' : 'Flexible';
        break;
      case Positioned():
        properties['left'] = _formatDouble(widget.left);
        properties['top'] = _formatDouble(widget.top);
        properties['right'] = _formatDouble(widget.right);
        properties['bottom'] = _formatDouble(widget.bottom);
        properties['width'] = _formatDouble(widget.width);
        properties['height'] = _formatDouble(widget.height);
        break;
      case Stack():
        properties['alignment'] = widget.alignment.toString();
        properties['fit'] = widget.fit.name;
        properties['clip behavior'] = widget.clipBehavior.name;
        break;
      case Wrap():
        properties['direction'] = widget.direction.name;
        properties['alignment'] = widget.alignment.name;
        properties['spacing'] = _formatDouble(widget.spacing);
        properties['run spacing'] = _formatDouble(widget.runSpacing);
        properties['run alignment'] = widget.runAlignment.name;
        properties['cross axis alignment'] = widget.crossAxisAlignment.name;
        break;
    }
    properties.removeWhere((key, value) => value.isEmpty || value == 'null');
  }

  static void _collectElementProperties(
    Element element,
    Map<String, String> properties,
  ) {
    properties['element'] = element.runtimeType.toString();
    properties['widget path'] = _widgetPath(element);
  }

  static String _widgetPath(Element element) {
    final path = <String>[];
    var current = element;
    while (true) {
      path.add(current.widget.runtimeType.toString());
      Element? parent;
      current.visitAncestorElements((ancestor) {
        parent = ancestor;
        return false;
      });
      if (parent == null || path.length >= 12) break;
      current = parent!;
    }
    return path.reversed.join(' > ');
  }

  static void _collectRenderObjectProperties(
    RenderObject renderObject,
    Map<String, String> properties,
  ) {
    switch (renderObject) {
      case RenderParagraph():
        _collectInlineSpan(renderObject.text, properties);
        properties['text align'] = renderObject.textAlign.name;
        properties['soft wrap'] = renderObject.softWrap.toString();
        properties['overflow'] = renderObject.overflow.name;
        properties['max lines'] = _formatNullable(renderObject.maxLines);
        break;
      case RenderPadding():
        properties['padding'] = renderObject.padding.toString();
        break;
      case RenderDecoratedBox():
        properties['decoration'] = _shortType(renderObject.decoration);
        _collectDecoration(renderObject.decoration, properties);
        break;
      case RenderConstrainedBox():
        properties['additional constraints'] =
            renderObject.additionalConstraints.toString();
        break;
      case RenderFlex():
        properties['direction'] = renderObject.direction.name;
        properties['main axis alignment'] = renderObject.mainAxisAlignment.name;
        properties['cross axis alignment'] =
            renderObject.crossAxisAlignment.name;
        properties['main axis size'] = renderObject.mainAxisSize.name;
        properties['text direction'] =
            _formatNullable(renderObject.textDirection);
        properties['vertical direction'] = renderObject.verticalDirection.name;
        break;
    }

    if (renderObject is RenderBox) {
      properties['has size'] = renderObject.hasSize.toString();
      if (renderObject.hasSize) {
        properties['constraints'] = renderObject.constraints.toString();
        properties['paint bounds'] = _formatRect(renderObject.paintBounds);
        properties['semantic bounds'] =
            _formatRect(renderObject.semanticBounds);
      }
    }

    _collectParentDataProperties(renderObject.parentData, properties);
  }

  static void _collectParentDataProperties(
    ParentData? parentData,
    Map<String, String> properties,
  ) {
    if (parentData == null) return;
    properties['parent data'] = parentData.runtimeType.toString();
    if (parentData is FlexParentData) {
      final flex = parentData.flex;
      final fit = parentData.fit;
      if (flex != null) {
        properties['flex'] = flex.toString();
      }
      if (fit != null) {
        properties['fit'] = fit.name;
      }
      if (flex != null && flex > 0) {
        properties['layout role'] =
            fit == FlexFit.tight ? 'Expanded' : 'Flexible';
      }
      properties['parent offset'] = _formatOffset(parentData.offset);
    } else if (parentData is BoxParentData) {
      properties['parent offset'] = _formatOffset(parentData.offset);
    }
  }

  static void _collectGeometryProperties(
    Rect bounds,
    Map<String, String> properties,
  ) {
    properties['x'] = _formatDouble(bounds.left);
    properties['y'] = _formatDouble(bounds.top);
    properties['left'] = _formatDouble(bounds.left);
    properties['top'] = _formatDouble(bounds.top);
    properties['right'] = _formatDouble(bounds.right);
    properties['bottom'] = _formatDouble(bounds.bottom);
    properties['width precise'] = _formatDouble(bounds.width);
    properties['height precise'] = _formatDouble(bounds.height);
    properties['center'] = _formatOffset(bounds.center);
  }

  static void _collectInlineSpan(
    InlineSpan span,
    Map<String, String> properties,
  ) {
    if (span is TextSpan) {
      final text = span.toPlainText(includeSemanticsLabels: false).trim();
      if (text.isNotEmpty) {
        properties['text'] = text;
      }
      _collectTextStyle(span.style, properties);
    }
  }

  static void _collectTextStyle(
    TextStyle? style,
    Map<String, String> properties,
  ) {
    if (style == null) return;
    properties['font family'] = _formatNullable(style.fontFamily);
    properties['font size'] = _formatDouble(style.fontSize);
    properties['font weight'] = _formatNullable(style.fontWeight);
    properties['font style'] = _formatNullable(style.fontStyle);
    properties['letter spacing'] = _formatDouble(style.letterSpacing);
    properties['line height'] = _formatDouble(style.height);
    properties['text color'] = _formatColor(style.color);
    properties['background color'] = _formatColor(style.backgroundColor);
  }

  static void _collectDecoration(
    Decoration decoration,
    Map<String, String> properties,
  ) {
    if (decoration is BoxDecoration) {
      properties['fill color'] = _formatColor(decoration.color);
      properties['border radius'] = _formatNullable(decoration.borderRadius);
      properties['shape'] = decoration.shape.name;
      if (decoration.border != null) {
        properties['border'] = decoration.border.toString();
      }
    }
  }

  static String _formatColor(Color? color) {
    if (color == null) return '';
    final value = color.toARGB32().toRadixString(16).padLeft(8, '0');
    return '#${value.toUpperCase()}';
  }

  static String _formatDouble(double? value) {
    if (value == null || value.isInfinite) return '';
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  static String _formatOffset(Offset value) {
    return '${_formatDouble(value.dx)}, ${_formatDouble(value.dy)}';
  }

  static String _formatRect(Rect value) {
    return 'x=${_formatDouble(value.left)}, y=${_formatDouble(value.top)}, '
        'w=${_formatDouble(value.width)}, h=${_formatDouble(value.height)}';
  }

  static String _formatNullable(Object? value) {
    return value?.toString() ?? '';
  }

  static String _shortType(Object? value) {
    return value?.runtimeType.toString() ?? '';
  }

  /// Calculate center point
  Offset get center => bounds.center;

  /// Calculate size
  Size get size => bounds.size;

  /// Check if point is inside bounds
  bool contains(Offset point) => bounds.contains(point);

  /// Calculate distance to another snapshot
  double distanceTo(GeometrySnapshot other) {
    final centers = center;
    final otherCenter = other.center;
    return (centers - otherCenter).distance;
  }

  /// Find closest edge point to another snapshot
  Offset closestEdgeTo(GeometrySnapshot other) {
    final otherCenter = other.center;
    final dx = otherCenter.dx.clamp(bounds.left, bounds.right);
    final dy = otherCenter.dy.clamp(bounds.top, bounds.bottom);
    return Offset(dx, dy);
  }

  /// Check if this snapshot intersects with another
  bool intersects(GeometrySnapshot other) {
    return bounds.overlaps(other.bounds);
  }

  /// Calculate parent-child relationship
  bool isParentOf(GeometrySnapshot other) {
    return parentId == other.id || childIds.contains(other.id);
  }

  /// Calculate sibling relationship (same parent)
  bool isSiblingOf(GeometrySnapshot other) {
    return parentId != null && parentId == other.parentId;
  }

  GeometrySnapshot copyWith({
    String? id,
    Rect? bounds,
    String? widgetType,
    int? depth,
    bool? visible,
    String? parentId,
    List<String>? childIds,
    Map<String, String>? properties,
  }) {
    return GeometrySnapshot(
      id: id ?? this.id,
      bounds: bounds ?? this.bounds,
      widgetType: widgetType ?? this.widgetType,
      depth: depth ?? this.depth,
      visible: visible ?? this.visible,
      parentId: parentId ?? this.parentId,
      childIds: childIds ?? this.childIds,
      properties: properties ?? this.properties,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeometrySnapshot &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
