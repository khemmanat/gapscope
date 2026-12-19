import 'package:flutter/material.dart';
import '../models/story_data.dart';
import '../studio/gapscope_catalog.dart';
import '../studio/gapscope_component.dart';

/// Sidebar for component and story navigation
class ComponentSidebar extends StatefulWidget {
  const ComponentSidebar({
    super.key,
    required this.catalog,
    this.selectedStory,
    required this.onStorySelected,
    this.width = 300,
  });
  final GapScopeCatalog catalog;
  final StoryData? selectedStory;
  final ValueChanged<StoryData> onStorySelected;
  final double width;

  @override
  State<ComponentSidebar> createState() => _ComponentSidebarState();
}

class _ComponentSidebarState extends State<ComponentSidebar> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: Theme.of(context).dividerColor,
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context),
          Expanded(
            child: ListView(
              children: _buildComponentLists(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search components',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) {
                setState(() => _query = value.trim().toLowerCase());
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildComponentLists(BuildContext context) {
    final components = widget.catalog.components.where(_matchesQuery).toList();

    if (widget.catalog.components.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No components available',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      ];
    }

    if (components.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No matches',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      ];
    }

    return components.map<Widget>((component) {
      return _buildComponentExpansionTile(context, component);
    }).toList();
  }

  bool _matchesQuery(GapScopeComponent component) {
    if (_query.isEmpty) return true;

    final componentText = [
      component.name,
      component.description,
      component.id,
    ].whereType<String>().join(' ').toLowerCase();

    if (componentText.contains(_query)) {
      return true;
    }

    return component.stories.any((story) {
      final storyText = [
        story.name,
        story.description,
        story.category,
        story.id,
      ].whereType<String>().join(' ').toLowerCase();
      return storyText.contains(_query);
    });
  }

  Widget _buildComponentExpansionTile(
    BuildContext context,
    GapScopeComponent component,
  ) {
    return ExpansionTile(
      initiallyExpanded: _query.isNotEmpty ||
          component.stories
              .any((story) => widget.selectedStory?.id == story.id),
      title: Text(component.name),
      subtitle: component.description != null
          ? Text(
              component.description!,
              style: Theme.of(context).textTheme.bodySmall,
            )
          : null,
      leading: Icon(
        Icons.folder_outlined,
        color: Theme.of(context).colorScheme.primary,
      ),
      children: _buildStoryList(context, component),
    );
  }

  List<Widget> _buildStoryList(
    BuildContext context,
    GapScopeComponent component,
  ) {
    if (component.stories.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'No stories',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      ];
    }

    final stories = _query.isEmpty
        ? component.stories
        : component.stories.where((story) {
            final storyText = [
              story.name,
              story.description,
              story.category,
              story.id,
            ].whereType<String>().join(' ').toLowerCase();
            return storyText.contains(_query) ||
                component.name.toLowerCase().contains(_query);
          }).toList();

    return stories.map<Widget>((story) {
      final isSelected = widget.selectedStory?.id == story.id;
      return ListTile(
        dense: true,
        title: Text(story.name),
        subtitle: story.description != null
            ? Text(
                story.description!,
                style: Theme.of(context).textTheme.bodySmall,
              )
            : null,
        leading: Icon(
          isSelected ? Icons.check_circle : Icons.circle_outlined,
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        selected: isSelected,
        selectedColor: Theme.of(context).colorScheme.primaryContainer,
        onTap: () => widget.onStorySelected(story),
      );
    }).toList();
  }
}
