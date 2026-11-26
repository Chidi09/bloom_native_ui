import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'node.dart';

/// Describes a native feature that needs a newer iOS release than the host.
@immutable
class BloomNativeAvailabilityIssue {
  const BloomNativeAvailabilityIssue({
    required this.feature,
    required this.minimumOSVersion,
    required this.currentOSVersion,
    required this.message,
  });

  final String feature;
  final String minimumOSVersion;
  final String currentOSVersion;
  final String message;

  static BloomNativeAvailabilityIssue? tryParse(Object? value) {
    if (value is! Map ||
        value['feature'] is! String ||
        value['minimumOSVersion'] is! String ||
        value['currentOSVersion'] is! String ||
        value['message'] is! String) {
      return null;
    }
    return BloomNativeAvailabilityIssue(
      feature: value['feature'] as String,
      minimumOSVersion: value['minimumOSVersion'] as String,
      currentOSVersion: value['currentOSVersion'] as String,
      message: value['message'] as String,
    );
  }
}

Map<String, ValueChanged<Object?>> _availabilityEvents(
  ValueChanged<BloomNativeAvailabilityIssue>? callback,
) =>
    {
      if (callback != null)
        'unavailable': (value) {
          final issue = BloomNativeAvailabilityIssue.tryParse(value);
          if (issue != null) callback(issue);
        },
    };

Map<String, ValueChanged<Object?>> _componentChange<T>(
        ValueChanged<T>? callback) =>
    {
      if (callback != null)
        'change': (value) {
          if (value is T) callback(value);
        },
    };

/// A native SwiftUI label with the platform's standard icon and text layout.
///
/// [iconToTitleSpacing] and [reservedIconWidth] are iOS 26 label layout
/// controls; earlier systems ignore them and keep the default spacing.
class BloomNativeLabel extends BloomNativeNode {
  BloomNativeLabel(String title,
      {super.key,
      String? systemImage,
      BloomNativeNode? icon,
      double? iconToTitleSpacing,
      double? reservedIconWidth})
      : super(type: 'label', props: {
          'title': title,
          'systemImage': systemImage,
          'iconToTitleSpacing': iconToTitleSpacing,
          'reservedIconWidth': reservedIconWidth,
        }, slots: {
          if (icon != null) 'icon': icon
        }) {
    if ((systemImage == null) == (icon == null)) {
      throw ArgumentError('Provide exactly one of systemImage or icon.');
    }
    if (systemImage != null && systemImage.isEmpty) {
      throw ArgumentError.value(
          systemImage, 'systemImage', 'Must not be empty.');
    }
    if (iconToTitleSpacing != null &&
        (!iconToTitleSpacing.isFinite || iconToTitleSpacing < 0)) {
      throw ArgumentError.value(iconToTitleSpacing, 'iconToTitleSpacing',
          'Must be finite and non-negative.');
    }
    if (reservedIconWidth != null &&
        (!reservedIconWidth.isFinite || reservedIconWidth < 0)) {
      throw ArgumentError.value(reservedIconWidth, 'reservedIconWidth',
          'Must be finite and non-negative.');
    }
  }
}

/// A native image loaded by SwiftUI's asynchronous image loader.
///
/// [width] and [height] constrain the image view's frame. With
/// [resizable] false, SwiftUI preserves the source image's intrinsic size
/// inside that frame; set it true to scale/crop to the requested dimensions.
class BloomNativeImage extends BloomNativeNode {
  BloomNativeImage({
    super.key,
    Uri? url,
    String? assetName,
    BloomNativeNode? loading,
    BloomNativeNode? error,
    double? width,
    double? height,
    bool resizable = true,
    String? accessibilityLabel,
  }) : super(type: 'asyncImage', props: {
          'url': url?.toString(),
          'assetName': assetName,
          'width': width,
          'height': height,
          'resizable': resizable,
          'accessibilityLabel': accessibilityLabel,
        }, slots: {
          if (loading != null) 'loading': loading,
          if (error != null) 'error': error,
        }) {
    if ((url == null) == (assetName == null)) {
      throw ArgumentError('Provide exactly one of url or assetName.');
    }
    if (url != null &&
        ((url.scheme != 'https' && url.scheme != 'http') || url.host.isEmpty)) {
      throw ArgumentError.value(
          url, 'url', 'Expected an absolute HTTP(S) URL.');
    }
    if (assetName != null && assetName.isEmpty) {
      throw ArgumentError.value(assetName, 'assetName', 'Must not be empty.');
    }
    if ((width != null && (!width.isFinite || width < 0)) ||
        (height != null && (!height.isFinite || height < 0))) {
      throw ArgumentError('Image dimensions must be finite and non-negative.');
    }
  }
}

/// A disclosure group whose expansion is controlled by [expanded].
class BloomNativeDisclosureGroup extends BloomNativeNode {
  BloomNativeDisclosureGroup({
    super.key,
    required String title,
    required bool expanded,
    required BloomNativeNode content,
    ValueChanged<bool>? onExpandedChanged,
  }) : super(
            type: 'disclosureGroup',
            props: {
              'title': title,
              'expanded': expanded,
              'enabled': onExpandedChanged != null,
            },
            slots: {
              'content': content,
            },
            events: _componentChange(onExpandedChanged));
}

/// A lazily-created vertical stack.
class BloomNativeLazyVStack extends BloomNativeNode {
  BloomNativeLazyVStack({
    super.key,
    required super.children,
    double spacing = 8,
    BloomNativeAlignment alignment = BloomNativeAlignment.center,
  }) : super(type: 'lazyVStack', props: {
          'spacing': _validSpacing(spacing),
          'alignment': alignment.name,
        });
}

/// A lazily-created horizontal stack.
class BloomNativeLazyHStack extends BloomNativeNode {
  BloomNativeLazyHStack({
    super.key,
    required super.children,
    double spacing = 8,
    BloomNativeVerticalAlignment alignment =
        BloomNativeVerticalAlignment.center,
  }) : super(type: 'lazyHStack', props: {
          'spacing': _validSpacing(spacing),
          'alignment': alignment.name,
        });
}

enum BloomNativeVerticalAlignment { top, center, bottom }

/// One row inside [BloomNativeGrid].
class BloomNativeGridRow extends BloomNativeNode {
  BloomNativeGridRow({
    super.key,
    required super.children,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
          type: 'gridRow',
          props: {'hasUnavailableHandler': onUnavailable != null},
          events: _availabilityEvents(onUnavailable),
        );
}

/// A native, non-lazy SwiftUI grid. Children should be [BloomNativeGridRow]s.
class BloomNativeGrid extends BloomNativeNode {
  BloomNativeGrid({
    super.key,
    required super.children,
    double horizontalSpacing = 8,
    double verticalSpacing = 8,
    BloomNativeAlignment alignment = BloomNativeAlignment.center,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
            type: 'grid',
            props: {
              'horizontalSpacing': _validSpacing(horizontalSpacing),
              'verticalSpacing': _validSpacing(verticalSpacing),
              'alignment': alignment.name,
              'hasUnavailableHandler': onUnavailable != null,
            },
            events: _availabilityEvents(onUnavailable));
}

/// A native lazy grid with a fixed number of flexible columns or rows.
class BloomNativeLazyGrid extends BloomNativeNode {
  BloomNativeLazyGrid({
    super.key,
    required super.children,
    required int count,
    BloomNativeAxis axis = BloomNativeAxis.vertical,
    double spacing = 8,
  }) : super(type: 'lazyGrid', props: {
          'count': _positive(count, 'count'),
          'axis': axis.name,
          'spacing': _validSpacing(spacing),
        });
}

/// The familiar native gauge. Values are clamped to [min] and [max].
class BloomNativeGauge extends BloomNativeNode {
  BloomNativeGauge({
    super.key,
    required double value,
    double min = 0,
    double max = 1,
    String label = '',
    String currentValueLabel = '',
    String style = 'linear',
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
            type: 'gauge',
            props: {
              'value': value,
              'min': min,
              'max': max,
              'label': label,
              'currentValueLabel': currentValueLabel,
              'style': style,
              if (onUnavailable != null) 'hasUnavailableHandler': true,
            },
            events: _availabilityEvents(onUnavailable)) {
    if (![value, min, max].every((v) => v.isFinite) || min >= max) {
      throw ArgumentError('Gauge requires finite values and min < max.');
    }
    if (!const {'linear', 'accessoryCircular', 'accessoryLinear'}
        .contains(style)) {
      throw ArgumentError.value(style, 'style', 'Unknown native gauge style.');
    }
  }
}

/// A native color panel. The callback receives Flutter-compatible ARGB32.
class BloomNativeColorPicker extends BloomNativeNode {
  BloomNativeColorPicker({
    super.key,
    required String label,
    required Color color,
    ValueChanged<Color>? onChanged,
    bool supportsOpacity = true,
  }) : super(type: 'colorPicker', props: {
          'label': label,
          'value': color.toARGB32(),
          'supportsOpacity': supportsOpacity,
          'enabled': onChanged != null,
        }, events: {
          if (onChanged != null)
            'change': (value) {
              if (value is int) onChanged(Color(value));
            }
        });
}

/// A native calendar that can select multiple dates.
class BloomNativeMultiDatePicker extends BloomNativeNode {
  BloomNativeMultiDatePicker({
    super.key,
    required Set<DateTime> selectedDates,
    ValueChanged<Set<DateTime>>? onChanged,
    DateTime? min,
    DateTime? max,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(type: 'multiDatePicker', props: {
          'selected': selectedDates.map(_dateString).toList()..sort(),
          'min': min == null ? null : _dateString(min),
          'max': max == null ? null : _dateString(max),
          'enabled': onChanged != null,
          'hasUnavailableHandler': onUnavailable != null,
        }, events: {
          ..._availabilityEvents(onUnavailable),
          if (onChanged != null)
            'change': (value) {
              if (value is List && value.every((v) => v is String)) {
                final parsed = <DateTime>{};
                for (final day in value.cast<String>()) {
                  final date = DateTime.tryParse(day);
                  if (date == null) return;
                  parsed.add(DateTime(date.year, date.month, date.day));
                }
                onChanged(Set.unmodifiable(parsed));
              }
            }
        }) {
    if (min != null && max != null && _day(min).isAfter(_day(max))) {
      throw ArgumentError('Multi-date picker min must not be after max.');
    }
  }
}

/// A native hyperlink using the system link styling and behavior.
class BloomNativeLink extends BloomNativeNode {
  BloomNativeLink({
    super.key,
    required String title,
    required Uri url,
  }) : super(type: 'link', props: {'title': title, 'url': url.toString()}) {
    if (!url.hasScheme ||
        (url.host.isEmpty &&
            !const {'mailto', 'tel', 'sms'}.contains(url.scheme)) ||
        (const {'mailto', 'tel', 'sms'}.contains(url.scheme) &&
            url.path.isEmpty)) {
      throw ArgumentError.value(url, 'url', 'Expected an absolute URL.');
    }
  }
}

/// A native swipeable page control backed by SwiftUI's paged TabView.
class BloomNativePage extends BloomNativeNode {
  BloomNativePage({required String id, required BloomNativeNode child})
      : super(type: 'page', key: id, props: {
          'value': id
        }, slots: {
          'content': child,
        }) {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'Must not be empty.');
  }
}

class BloomNativePageView extends BloomNativeNode {
  BloomNativePageView({
    super.key,
    required String selectedId,
    required List<BloomNativePage> pages,
    ValueChanged<String>? onSelected,
    bool showsPageIndicator = true,
  }) : super(
            type: 'pageView',
            props: {
              'value': selectedId,
              'showsPageIndicator': showsPageIndicator,
            },
            children: pages,
            events: {
              if (onSelected != null)
                'select': (value) {
                  if (value is String) onSelected(value);
                }
            }) {
    final ids = pages.map((page) => page.key).toSet();
    if (pages.isEmpty ||
        ids.length != pages.length ||
        !ids.contains(selectedId)) {
      throw ArgumentError(
          'Page view needs unique pages and a valid selectedId.');
    }
  }
}

/// Apple's standard empty, search-empty, or error presentation.
class BloomNativeContentUnavailable extends BloomNativeNode {
  BloomNativeContentUnavailable({
    super.key,
    required String title,
    String? description,
    String? systemImage,
    BloomNativeNode? actions,
    String? searchQuery,
  }) : super(type: 'contentUnavailable', props: {
          'title': title,
          'description': description,
          'systemImage': systemImage,
          'searchQuery': searchQuery,
        }, slots: {
          if (actions != null) 'actions': actions,
        });
}

/// A system table with selectable stable row IDs and sortable column headers.
///
/// Pass [selectedRowIds] with [onSelectionChanged] to control selection from
/// Dart. If [selectedRowIds] is omitted, native selection is local and the
/// callback is only notified. Set [controlsSort] to control header sorting
/// from [sort]; without it, the native table owns sort state and
/// [onSortChanged] observes changes. Native Table selection and sorting need
/// iOS 17.4 or newer; older systems render a native SwiftUI list with working
/// row-selection and sort controls.
class BloomNativeTable extends BloomNativeNode {
  BloomNativeTable({
    super.key,
    required List<BloomNativeTableColumn> columns,
    required List<Map<String, String>> rows,
    List<String>? rowIds,
    Set<String>? selectedRowIds,
    ValueChanged<Set<String>>? onSelectionChanged,
    BloomNativeTableSort? sort,
    bool controlsSort = false,
    ValueChanged<BloomNativeTableSort?>? onSortChanged,
  }) : super(
            type: 'table',
            props: {
              'columns': columns.map((column) => column.toMap()).toList(),
              'rows': rows,
              'rowIds':
                  rowIds ?? List.generate(rows.length, (index) => 'row:$index'),
              'selectedRowIds': selectedRowIds == null
                  ? null
                  : (selectedRowIds.toList()..sort()),
              'selectionEnabled':
                  selectedRowIds != null || onSelectionChanged != null,
              'controlsSelection': selectedRowIds != null,
              'hasSelectionHandler': onSelectionChanged != null,
              'sortColumnId': sort?.columnId,
              'sortAscending': sort?.ascending ?? true,
              'controlsSort': controlsSort,
              'hasSortHandler': onSortChanged != null,
            },
            events: _tableEvents(onSelectionChanged, onSortChanged)) {
    final ids = columns.map((column) => column.id).toSet();
    if (columns.isEmpty || ids.length != columns.length) {
      throw ArgumentError('Table columns need unique ids.');
    }
    for (final row in rows) {
      if (row.keys.any((key) => !ids.contains(key))) {
        throw ArgumentError(
            'Table row contains a value for an unknown column.');
      }
    }
    final resolvedRowIds =
        rowIds ?? List.generate(rows.length, (index) => 'row:$index');
    if (resolvedRowIds.length != rows.length ||
        resolvedRowIds.any((id) => id.isEmpty) ||
        resolvedRowIds.toSet().length != resolvedRowIds.length) {
      throw ArgumentError(
          'Table row IDs need one unique, non-empty ID per row.');
    }
    if (selectedRowIds != null &&
        selectedRowIds.any((id) => !resolvedRowIds.contains(id))) {
      throw ArgumentError('Selected table row IDs must exist in the table.');
    }
    if (selectedRowIds != null && onSelectionChanged == null) {
      throw ArgumentError(
          'Controlled table selection requires onSelectionChanged.');
    }
    if (sort != null && !ids.contains(sort.columnId)) {
      throw ArgumentError('Table sort column must identify a table column.');
    }
    if (controlsSort && onSortChanged == null) {
      throw ArgumentError('Controlled sorting requires onSortChanged.');
    }
  }
}

Map<String, ValueChanged<Object?>> _tableEvents(
  ValueChanged<Set<String>>? onSelectionChanged,
  ValueChanged<BloomNativeTableSort?>? onSortChanged,
) =>
    {
      if (onSelectionChanged != null)
        'selection': (value) {
          if (value is List && value.every((id) => id is String)) {
            onSelectionChanged(Set.unmodifiable(value.cast<String>()));
          }
        },
      if (onSortChanged != null)
        'sort': (value) {
          if (value == null) {
            onSortChanged(null);
          } else if (value is Map &&
              value['columnId'] is String &&
              value['ascending'] is bool) {
            onSortChanged(BloomNativeTableSort(
              columnId: value['columnId'] as String,
              ascending: value['ascending'] as bool,
            ));
          }
        },
    };

class BloomNativeTableColumn {
  const BloomNativeTableColumn({required this.id, required this.title});
  final String id;
  final String title;
  Map<String, String> toMap() => {'id': id, 'title': title};
}

/// Native table sort state. Text columns use locale-aware, natural sorting.
class BloomNativeTableSort {
  const BloomNativeTableSort({required this.columnId, this.ascending = true});

  final String columnId;
  final bool ascending;
}

/// One stable row in [BloomNativeEditableList].
class BloomNativeCollectionRow extends BloomNativeNode {
  BloomNativeCollectionRow({
    required String id,
    required BloomNativeNode content,
  }) : super(type: 'collectionRow', key: id, props: {
          'rowId': id
        }, slots: {
          'content': content,
        }) {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'Must not be empty.');
  }
}

/// A native List with SwiftUI selection, EditButton, delete, and reorder UI.
///
/// Rows keep their stable IDs as selection and mutation payloads. Supply
/// callbacks for the editing operations the app supports; the caller updates
/// [rows] after a delete or move. Controlled selection requires both
/// [selectedIds] and [onSelectionChanged].
class BloomNativeEditableList extends BloomNativeNode {
  BloomNativeEditableList({
    super.key,
    required List<BloomNativeCollectionRow> rows,
    Set<String>? selectedIds,
    ValueChanged<Set<String>>? onSelectionChanged,
    ValueChanged<List<String>>? onDelete,
    ValueChanged<BloomNativeListMove>? onMove,
    bool showsEditButton = true,
  }) : super(
            type: 'editableList',
            props: {
              'rowIds': rows.map((row) => row.key!).toList(),
              'selectedIds':
                  selectedIds == null ? null : (selectedIds.toList()..sort()),
              'selectionEnabled':
                  selectedIds != null || onSelectionChanged != null,
              'controlsSelection': selectedIds != null,
              'showsEditButton': showsEditButton,
              'supportsDelete': onDelete != null,
              'supportsMove': onMove != null,
            },
            children: rows,
            events: _editableListEvents(
              onSelectionChanged,
              onDelete,
              onMove,
            )) {
    final ids = rows.map((row) => row.key!).toList();
    if (ids.toSet().length != ids.length) {
      throw ArgumentError('Editable list rows need unique stable IDs.');
    }
    if (selectedIds != null && onSelectionChanged == null) {
      throw ArgumentError(
          'Controlled list selection requires onSelectionChanged.');
    }
    if (selectedIds != null && selectedIds.any((id) => !ids.contains(id))) {
      throw ArgumentError('Selected list row IDs must exist in the list.');
    }
  }
}

/// Describes a native row move. The parent applies it to the source row list.
class BloomNativeListMove {
  const BloomNativeListMove({required this.rowIds, required this.destination});
  final List<String> rowIds;
  final int destination;
}

Map<String, ValueChanged<Object?>> _editableListEvents(
  ValueChanged<Set<String>>? onSelectionChanged,
  ValueChanged<List<String>>? onDelete,
  ValueChanged<BloomNativeListMove>? onMove,
) =>
    {
      if (onSelectionChanged != null)
        'selection': (value) {
          if (value is List && value.every((id) => id is String)) {
            onSelectionChanged(Set.unmodifiable(value.cast<String>()));
          }
        },
      if (onDelete != null)
        'delete': (value) {
          if (value is List && value.every((id) => id is String)) {
            onDelete(List.unmodifiable(value.cast<String>()));
          }
        },
      if (onMove != null)
        'move': (value) {
          if (value is! Map) return;
          final map = value;
          final ids = map['rowIds'];
          if (ids is List &&
              ids.every((id) => id is String) &&
              map['destination'] is int) {
            onMove(BloomNativeListMove(
              rowIds: List.unmodifiable(ids.cast<String>()),
              destination: map['destination'] as int,
            ));
          }
        },
    };

/// Attaches a native context menu to [child]. Actions emit their stable ids.
class BloomNativeContextMenu extends BloomNativeNode {
  BloomNativeContextMenu({
    super.key,
    required BloomNativeNode child,
    required List<BloomNativeContextAction> actions,
    ValueChanged<String>? onSelected,
  }) : super(type: 'contextMenu', props: {
          'actions': actions.map((action) => action.toMap()).toList(),
        }, slots: {
          'content': child,
        }, events: {
          if (onSelected != null)
            'select': (value) {
              if (value is String) onSelected(value);
            }
        }) {
    if (actions.isEmpty ||
        actions.map((action) => action.id).toSet().length != actions.length) {
      throw ArgumentError('Context menu actions need unique ids.');
    }
  }
}

class BloomNativeContextAction {
  const BloomNativeContextAction({
    required this.id,
    required this.title,
    this.systemImage,
    this.destructive = false,
  });
  final String id;
  final String title;
  final String? systemImage;
  final bool destructive;
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'systemImage': systemImage,
        'destructive': destructive,
      };
}

/// Keeps the native refresh control active while [isRefreshing] is true.
///
/// Set the state to true synchronously in [onRefreshingChanged], start the
/// refresh work, then set it to false when that work completes. SwiftUI awaits
/// the false update before ending its native refresh indicator.
class BloomNativeRefreshable extends BloomNativeNode {
  BloomNativeRefreshable({
    super.key,
    required BloomNativeNode child,
    required bool isRefreshing,
    ValueChanged<bool>? onRefreshingChanged,
  }) : super(type: 'refreshable', props: {
          'isRefreshing': isRefreshing,
          'enabled': onRefreshingChanged != null,
        }, slots: {
          'content': child
        }, events: {
          if (onRefreshingChanged != null)
            'change': (value) {
              if (value is bool) onRefreshingChanged(value);
            }
        });
}

/// A standard native GroupBox for visually grouping related content.
class BloomNativeGroupBox extends BloomNativeNode {
  BloomNativeGroupBox({
    super.key,
    required BloomNativeNode content,
    BloomNativeNode? label,
  }) : super(type: 'groupBox', slots: {
          'content': content,
          if (label != null) 'label': label,
        });
}

/// One identified row in a native hierarchical outline.
class BloomNativeOutlineItem {
  BloomNativeOutlineItem({
    required this.id,
    required this.title,
    this.systemImage,
    List<BloomNativeOutlineItem> children = const [],
  }) : children = List.unmodifiable(children) {
    if (id.isEmpty || title.isEmpty) {
      throw ArgumentError('Outline items require non-empty ids and titles.');
    }
    final childIds = children.map((item) => item.id).toSet();
    if (childIds.length != children.length) {
      throw ArgumentError('Outline sibling ids must be unique under "$id".');
    }
  }

  final String id;
  final String title;
  final String? systemImage;
  final List<BloomNativeOutlineItem> children;

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'systemImage': systemImage,
        'children': children.map((item) => item.toMap()).toList(),
      };
}

/// A native hierarchical OutlineGroup with rows that report the selected id.
class BloomNativeOutlineGroup extends BloomNativeNode {
  BloomNativeOutlineGroup({
    super.key,
    required List<BloomNativeOutlineItem> items,
    ValueChanged<String>? onSelected,
  }) : super(type: 'outlineGroup', props: {
          'items': items.map((item) => item.toMap()).toList(),
        }, events: {
          if (onSelected != null)
            'select': (value) {
              if (value is String) onSelected(value);
            }
        }) {
    final ids = items.map((item) => item.id).toSet();
    if (ids.length != items.length) {
      throw ArgumentError('Outline root ids must be unique.');
    }
  }
}

/// Adds native trailing or leading swipe actions to a row.
class BloomNativeSwipeActions extends BloomNativeNode {
  BloomNativeSwipeActions({
    super.key,
    required BloomNativeNode child,
    required List<BloomNativeContextAction> actions,
    ValueChanged<String>? onSelected,
    bool leading = false,
    bool allowsFullSwipe = true,
  }) : super(type: 'swipeActions', props: {
          'actions': actions.map((action) => action.toMap()).toList(),
          'leading': leading,
          'allowsFullSwipe': allowsFullSwipe,
        }, slots: {
          'content': child,
        }, events: {
          if (onSelected != null)
            'select': (value) {
              if (value is String) onSelected(value);
            }
        }) {
    if (actions.isEmpty ||
        actions.map((action) => action.id).toSet().length != actions.length) {
      throw ArgumentError('Swipe actions need unique ids.');
    }
  }
}

double _validSpacing(double value) {
  if (!value.isFinite || value < 0) {
    throw ArgumentError.value(
        value, 'spacing', 'Must be finite and non-negative.');
  }
  return value;
}

int _positive(int value, String name) {
  if (value <= 0) throw ArgumentError.value(value, name, 'Must be positive.');
  return value;
}

DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);
String _dateString(DateTime date) {
  final day = _day(date);
  return '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

/// A native form row that aligns a label with its value/content (iOS 16+).
class BloomNativeLabeledContent extends BloomNativeNode {
  BloomNativeLabeledContent({
    super.key,
    String? title,
    BloomNativeNode? label,
    required BloomNativeNode child,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
            type: 'labeledContent',
            props: {
              'title': title,
              'hasUnavailableHandler': onUnavailable != null,
            },
            slots: {
              'content': child,
              if (label != null) 'label': label,
            },
            events: _availabilityEvents(onUnavailable)) {
    if ((title == null) == (label == null) ||
        (title != null && title.trim().isEmpty)) {
      throw ArgumentError('Provide one non-empty title or native label.');
    }
  }
}

enum BloomNativeControlGroupStyle {
  automatic,
  navigation,
  menu,
  compactMenu,
  palette,
}

/// Related native controls, using the platform's grouping and menu behavior.
class BloomNativeControlGroup extends BloomNativeNode {
  BloomNativeControlGroup({
    super.key,
    required List<BloomNativeNode> controls,
    BloomNativeNode? label,
    BloomNativeControlGroupStyle style = BloomNativeControlGroupStyle.automatic,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
            type: 'controlGroup',
            children: controls,
            props: {
              'style': style.name,
              'hasUnavailableHandler': onUnavailable != null,
            },
            slots: {
              if (label != null) 'label': label,
            },
            events: _availabilityEvents(onUnavailable)) {
    if (controls.isEmpty) {
      throw ArgumentError.value(controls, 'controls', 'Must not be empty.');
    }
  }
}

enum BloomNativeFittingAxes { horizontal, vertical, both }

/// Chooses the first candidate whose ideal size fits the available space.
///
/// Put the most detailed candidate first and the most compact candidate last.
/// On iOS 15 the first candidate is shown with an availability report.
class BloomNativeViewThatFits extends BloomNativeNode {
  BloomNativeViewThatFits({
    super.key,
    required List<BloomNativeNode> candidates,
    BloomNativeFittingAxes axes = BloomNativeFittingAxes.both,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
            type: 'viewThatFits',
            children: candidates,
            props: {
              'axes': axes.name,
              'hasUnavailableHandler': onUnavailable != null,
            },
            events: _availabilityEvents(onUnavailable)) {
    if (candidates.isEmpty) {
      throw ArgumentError.value(candidates, 'candidates', 'Must not be empty.');
    }
  }
}
