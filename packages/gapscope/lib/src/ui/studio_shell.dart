import 'package:flutter/material.dart';

import '../addons/device_addon.dart';
import '../addons/gapscope_addon.dart';
import '../addons/theme_addon.dart';
import '../inspector/gapscope_controller.dart';
import '../models/story_data.dart';
import '../overlay/overlay_registry.dart';
import '../studio/gapscope_catalog.dart';
import 'addon_panel.dart';
import 'component_sidebar.dart';
import 'overlay_inspector_layer.dart';
import 'story_canvas.dart';

/// Main studio shell for GapScope Studio
///
/// Provides the responsive layout with sidebar, canvas, and addon panel.
class StudioShell extends StatefulWidget {
  const StudioShell({
    super.key,
    required this.title,
    required this.catalog,
    this.addons = const [],
    this.initialStory,
  });
  final String title;
  final GapScopeCatalog catalog;
  final List<GapScopeAddon> addons;
  final StoryData? initialStory;

  @override
  State<StudioShell> createState() => _StudioShellState();
}

class _StudioShellState extends State<StudioShell> {
  StoryData? _selectedStory;
  bool _sidebarVisible = true;
  bool _addonPanelVisible = true;
  late List<GapScopeAddon> _addons;
  late GapScopeController _inspectorController;
  OverlayEntry? _overlayInspectorEntry;

  @override
  void initState() {
    super.initState();
    _selectedStory = widget.initialStory;
    _addons = widget.addons;
    _inspectorController = GapScopeController();
    _inspectorController.addListener(_syncOverlayInspector);
    OverlayRegistry.instance.overlays.addListener(_onOverlayRegistryChanged);
  }

  @override
  void didUpdateWidget(StudioShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.addons != oldWidget.addons) {
      _addons = widget.addons;
    }
  }

  void _selectStory(StoryData story) {
    setState(() {
      _selectedStory = story;
    });
  }

  void _toggleSidebar() {
    setState(() {
      _sidebarVisible = !_sidebarVisible;
    });
  }

  void _toggleAddonPanel() {
    setState(() {
      _addonPanelVisible = !_addonPanelVisible;
    });
  }

  void _setInspectorMode(GapScopeMode mode) {
    setState(() {
      _inspectorController.mode = mode;
    });
  }

  @override
  void dispose() {
    _inspectorController.removeListener(_syncOverlayInspector);
    OverlayRegistry.instance.overlays.removeListener(_onOverlayRegistryChanged);
    _removeOverlayInspector();
    _inspectorController.dispose();
    super.dispose();
  }

  void _syncOverlayInspector() {
    if (_inspectorController.mode == GapScopeMode.overlay) {
      _insertOverlayInspector();
    } else {
      _removeOverlayInspector();
    }
  }

  void _onOverlayRegistryChanged() {
    if (_inspectorController.mode != GapScopeMode.overlay ||
        _overlayInspectorEntry == null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _inspectorController.mode != GapScopeMode.overlay ||
          _overlayInspectorEntry == null) {
        return;
      }

      _removeOverlayInspector();
      _insertOverlayInspector();
    });
  }

  void _insertOverlayInspector() {
    if (_overlayInspectorEntry != null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _inspectorController.mode != GapScopeMode.overlay ||
          _overlayInspectorEntry != null) {
        return;
      }

      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      if (overlay == null) {
        return;
      }

      _overlayInspectorEntry = OverlayEntry(
        builder: (context) => const OverlayInspectorLayer(),
      );
      overlay.insert(_overlayInspectorEntry!);
    });
  }

  void _removeOverlayInspector() {
    _overlayInspectorEntry?.remove();
    _overlayInspectorEntry?.dispose();
    _overlayInspectorEntry = null;
  }

  void _updateAddon(GapScopeAddon addon) {
    setState(() {
      _addons = [
        for (final current in _addons)
          if (current.id == addon.id) addon else current,
      ];
    });
  }

  T? _findAddon<T extends GapScopeAddon>() {
    for (final addon in _addons) {
      if (addon is T) return addon;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final themeState = _findAddon<ThemeAddon>()?.state;
    final deviceState = _findAddon<DeviceAddon>()?.state;

    return Theme(
      data: _themeDataForState(context, themeState),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: _buildAppBar(context),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final showSidebar =
                  _sidebarVisible && constraints.maxWidth >= 720;
              final showAddonPanel =
                  _addonPanelVisible && constraints.maxWidth >= 1120;

              return Row(
                children: [
                  if (showSidebar)
                    ComponentSidebar(
                      catalog: widget.catalog,
                      selectedStory: _selectedStory,
                      onStorySelected: _selectStory,
                      width: 280,
                    ),
                  Expanded(
                    child: _selectedStory != null
                        ? StoryCanvas(
                            story: _selectedStory!,
                            key: ValueKey(_selectedStory!.id),
                            inspectorEnabled:
                                _inspectorController.mode != GapScopeMode.off,
                            inspectorController: _inspectorController,
                            themeState: themeState,
                            deviceState: deviceState,
                          )
                        : _buildEmptyState(),
                  ),
                  if (showAddonPanel)
                    AddonPanel(
                      addons: _addons,
                      width: 320,
                      onAddonChanged: _updateAddon,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  ThemeData _themeDataForState(
    BuildContext context,
    ThemeAddonState? themeState,
  ) {
    if (themeState == null || !themeState.enabled) {
      return Theme.of(context);
    }

    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final useDarkTheme = switch (themeState.themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => platformBrightness == Brightness.dark,
    };

    if (useDarkTheme) {
      return themeState.darkTheme ?? ThemeAddon.defaultDarkTheme;
    }

    return themeState.lightTheme ?? ThemeAddon.defaultLightTheme;
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(_sidebarVisible ? Icons.menu_open : Icons.menu),
            onPressed: _toggleSidebar,
            tooltip: 'Toggle component explorer',
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.title)),
          _InspectorModeTabs(
            selectedMode: _inspectorController.mode,
            onModeSelected: _setInspectorMode,
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(_addonPanelVisible ? Icons.tune : Icons.tune_outlined),
            onPressed: _toggleAddonPanel,
            tooltip: 'Toggle addons',
          ),
          const SizedBox(width: 8),
        ],
      ),
      backgroundColor: Theme.of(context).colorScheme.surface,
      surfaceTintColor: Theme.of(context).colorScheme.surfaceTint,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: Theme.of(context).dividerColor),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.layers_outlined,
            size: 100,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 24),
          Text(
            'Select a Story',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 16),
          const Text('Choose a component story from the sidebar to preview'),
        ],
      ),
    );
  }
}

class _InspectorModeTabs extends StatelessWidget {
  const _InspectorModeTabs({
    required this.selectedMode,
    required this.onModeSelected,
  });

  final GapScopeMode selectedMode;
  final ValueChanged<GapScopeMode> onModeSelected;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<GapScopeMode>(
      showSelectedIcon: false,
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
      segments: const [
        ButtonSegment(
          value: GapScopeMode.off,
          icon: Icon(Icons.visibility_off_outlined),
          tooltip: 'Inspection off',
        ),
        ButtonSegment(
          value: GapScopeMode.bounds,
          icon: Icon(Icons.select_all),
          tooltip: 'Inspect widget bounds',
        ),
        ButtonSegment(
          value: GapScopeMode.spacing,
          icon: Icon(Icons.straighten),
          tooltip: 'Inspect spacing',
        ),
        ButtonSegment(
          value: GapScopeMode.overlay,
          icon: Icon(Icons.layers_outlined),
          tooltip: 'Inspect overlays',
        ),
      ],
      selected: {selectedMode},
      onSelectionChanged: (selection) {
        onModeSelected(selection.first);
      },
    );
  }
}
