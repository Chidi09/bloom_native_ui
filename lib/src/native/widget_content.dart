import 'dart:convert';

import 'node.dart';
import 'system_experiences.dart';
import 'widget_actions.dart';

/// A statically rendered subset of Bloom's native node tree for WidgetKit.
///
/// This serializes data for the host app to share through an App Group. The
/// extension runs independently of Flutter, so this type rejects callbacks,
/// navigation, dynamic controls, and all other unsupported node types. The
/// separate [BloomNativeWidgetButton] and [BloomNativeWidgetToggle] nodes use
/// native App Intents rather than Dart callbacks.
class BloomNativeWidgetContent {
  BloomNativeWidgetContent(this.node) {
    _validateNode(node, 'root');
    // Also enforce the same codec restrictions as native-tree serialization.
    node.toMap();
  }

  final BloomNativeNode node;

  /// Serializes a node tree for the `content` key in a widget or activity
  /// snapshot. Image asset names must exist in the extension's asset catalog.
  Map<String, Object?> toMap() => node.toMap();

  /// Creates the content portion of an ActivityKit snapshot. Existing title and
  /// detail payloads may be supplied to preserve compact-region labels.
  Map<String, Object?> toActivitySnapshot({String? title, String? detail}) => {
        if (title != null) 'title': title,
        if (detail != null) 'detail': detail,
        'content': _activityContentNode(toMap()),
      };
}

Map<String, Object?> _activityContentNode(Map<String, Object?> serialized) {
  final node = Map<String, Object?>.from(serialized);
  final props = Map<String, Object?>.from(node['props'] as Map);
  if (node['type'] == 'widgetButton' || node['type'] == 'widgetToggle') {
    props['activityIntent'] = true;
  }
  final children = node['children'] as List<Object?>? ?? const [];
  final slots = node['slots'] as Map<String, Object?>? ?? const {};
  return {
    ...node,
    'props': props,
    'children': [
      for (final child in children)
        _activityContentNode(child as Map<String, Object?>),
    ],
    'slots': {
      for (final entry in slots.entries)
        entry.key: _activityContentNode(entry.value as Map<String, Object?>),
    },
  };
}

/// Saves statically composed native content for a WidgetKit timeline.
///
/// [title] and [detail] remain available as metadata and as a fallback when an
/// extension template is older and does not render the `content` tree.
Future<void> updateWidgetContent({
  required String appGroupIdentifier,
  required String kind,
  required BloomNativeWidgetContent content,
  String title = 'Bloom',
  String detail = 'No update yet',
  Uri? deepLink,
}) {
  final serializedDeepLink = _validateWidgetDeepLink(deepLink);
  return BloomNativeSystemExperiences.updateWidget(
    appGroupIdentifier: appGroupIdentifier,
    kind: kind,
    snapshot: {
      'title': title,
      'detail': detail,
      'content': content.toMap(),
      if (serializedDeepLink != null) 'deepLink': serializedDeepLink,
    },
  );
}

String? _validateWidgetDeepLink(Uri? uri) {
  if (uri == null) return null;
  final scheme = uri.scheme.toLowerCase();
  final standardWebURL = scheme == 'http' || scheme == 'https';
  if (scheme.isEmpty ||
      const {'file', 'data', 'javascript', 'blob'}.contains(scheme) ||
      (standardWebURL && uri.host.isEmpty) ||
      (!standardWebURL && uri.host.isEmpty && uri.path.isEmpty)) {
    throw ArgumentError.value(
      uri,
      'deepLink',
      'Expected an absolute HTTP(S) or custom URL; file URLs are not allowed.',
    );
  }
  return uri.toString();
}

const _allowedTypes = {
  'text',
  'symbol',
  'row',
  'column',
  'stack',
  'spacer',
  'divider',
  'padding',
  'frame',
  'background',
  'tint',
  'link',
  'progress',
  'gauge',
  'asyncImage',
  'widgetButton',
  'widgetToggle',
};

const _textStyles = {
  'largeTitle',
  'title',
  'title2',
  'title3',
  'headline',
  'subheadline',
  'body',
  'callout',
  'footnote',
  'caption',
  'caption2',
};

const _alignments = {'leading', 'center', 'trailing'};

void _validateNode(BloomNativeNode node, String path) {
  if (!_allowedTypes.contains(node.type)) {
    throw ArgumentError.value(
      node.type,
      'node.type',
      'WidgetKit content does not support this native node at $path.',
    );
  }
  if (node.events.isNotEmpty) {
    throw ArgumentError(
        'WidgetKit content cannot contain Dart callbacks at $path.');
  }

  final allowedProps = switch (node.type) {
    'text' => {'text', 'style', 'bold', 'secondary', 'color', 'maxLines'},
    'symbol' => {'name', 'size', 'color', 'accessibilityLabel'},
    'row' => {'spacing'},
    'column' => {'spacing', 'alignment'},
    'stack' || 'divider' => <String>{},
    'spacer' => {'minLength'},
    'padding' => {'all'},
    'frame' => {'width', 'height', 'expandWidth', 'expandHeight', 'alignment'},
    'background' || 'tint' => {'color'},
    'link' => {'title', 'url'},
    'progress' => {'label', 'value'},
    'gauge' => {'value', 'min', 'max', 'label', 'currentValueLabel', 'style'},
    'asyncImage' => {
        'url',
        'assetName',
        'width',
        'height',
        'resizable',
        'accessibilityLabel'
      },
    'widgetButton' => {'title', 'actionId', 'systemImage', 'payload'},
    'widgetToggle' => {'title', 'sharedKey', 'value', 'systemImage'},
    _ => <String>{},
  };
  final unknownProps = node.props.keys.toSet().difference(allowedProps);
  if (unknownProps.isNotEmpty) {
    throw ArgumentError('Unsupported ${node.type} properties at $path: '
        '${unknownProps.join(', ')}.');
  }

  switch (node.type) {
    case 'text':
      _requireString(node.props['text'], 'text', path);
      final style = node.props['style'] ?? 'body';
      if (style is! String || !_textStyles.contains(style)) {
        throw ArgumentError('Unsupported text style at $path.');
      }
      if (node.props['bold'] != null && node.props['bold'] is! bool ||
          node.props['secondary'] != null && node.props['secondary'] is! bool) {
        throw ArgumentError('Text emphasis values must be booleans at $path.');
      }
      _optionalColor(node.props['color'], path);
      final maxLines = node.props['maxLines'];
      if (maxLines != null && (maxLines is! int || maxLines < 1)) {
        throw ArgumentError.value(
            maxLines, 'maxLines', 'Must be positive at $path.');
      }
    case 'symbol':
      _requireString(node.props['name'], 'name', path);
      _optionalFiniteNumber(node.props['size'], 'size', path, minimum: 0);
      _optionalColor(node.props['color'], path);
      _optionalString(
          node.props['accessibilityLabel'], 'accessibilityLabel', path);
    case 'row':
      _validateChildren(node, path);
      _optionalFiniteNumber(node.props['spacing'], 'spacing', path, minimum: 0);
    case 'column':
      _validateChildren(node, path);
      _optionalFiniteNumber(node.props['spacing'], 'spacing', path, minimum: 0);
      final alignment = node.props['alignment'] ?? 'leading';
      if (alignment is! String || !_alignments.contains(alignment)) {
        throw ArgumentError('Unsupported column alignment at $path.');
      }
    case 'stack':
      _validateChildren(node, path);
    case 'spacer':
      _validateLeaf(node, path);
      _optionalFiniteNumber(node.props['minLength'], 'minLength', path,
          minimum: 0);
    case 'divider':
      _validateLeaf(node, path);
    case 'padding':
      _validateContentSlot(node, path);
      _requireFiniteNumber(node.props['all'], 'all', path, minimum: 0);
    case 'frame':
      _validateContentSlot(node, path);
      _optionalFiniteNumber(node.props['width'], 'width', path, minimum: 0);
      _optionalFiniteNumber(node.props['height'], 'height', path, minimum: 0);
      _optionalBool(node.props['expandWidth'], 'expandWidth', path);
      _optionalBool(node.props['expandHeight'], 'expandHeight', path);
      final alignment = node.props['alignment'] ?? 'center';
      if (alignment is! String || !_alignments.contains(alignment)) {
        throw ArgumentError('Unsupported frame alignment at $path.');
      }
    case 'background' || 'tint':
      _validateContentSlot(node, path);
      _requireColor(node.props['color'], path);
    case 'link':
      _validateLeaf(node, path);
      _requireString(node.props['title'], 'title', path);
      final rawUrl = _requireString(node.props['url'], 'url', path);
      final url = Uri.tryParse(rawUrl);
      if (url == null ||
          !url.hasScheme ||
          (url.host.isEmpty &&
              !(const {'mailto', 'tel', 'sms'}.contains(url.scheme) &&
                  url.path.isNotEmpty))) {
        throw ArgumentError.value(
            rawUrl, 'url', 'Expected an absolute link at $path.');
      }
    case 'progress':
      _validateLeaf(node, path);
      _optionalString(node.props['label'], 'label', path);
      _optionalFiniteNumber(node.props['value'], 'value', path,
          minimum: 0, maximum: 1);
    case 'gauge':
      _validateLeaf(node, path);
      final value = _requireFiniteNumber(node.props['value'], 'value', path);
      final minimum = _finiteNumberOr(node.props['min'], 0, 'min', path);
      final maximum = _finiteNumberOr(node.props['max'], 1, 'max', path);
      if (minimum >= maximum) {
        throw ArgumentError(
            'Gauge minimum must be less than maximum at $path.');
      }
      if (value < minimum || value > maximum) {
        throw ArgumentError('Gauge value must be within its range at $path.');
      }
      _optionalString(node.props['label'], 'label', path);
      _optionalString(
          node.props['currentValueLabel'], 'currentValueLabel', path);
      final style = node.props['style'] ?? 'linear';
      if (style is! String ||
          !const {'linear', 'accessoryCircular', 'accessoryLinear'}
              .contains(style)) {
        throw ArgumentError('Unsupported gauge style at $path.');
      }
    case 'asyncImage':
      _validateLeaf(node, path);
      if (node.props['url'] != null ||
          node.props['assetName'] is! String ||
          (node.props['assetName'] as String).trim().isEmpty) {
        throw ArgumentError(
            'Widget images must use a native asset catalog name at $path.');
      }
      _optionalFiniteNumber(node.props['width'], 'width', path, minimum: 0);
      _optionalFiniteNumber(node.props['height'], 'height', path, minimum: 0);
      _optionalBool(node.props['resizable'], 'resizable', path);
      _optionalString(
          node.props['accessibilityLabel'], 'accessibilityLabel', path);
    case 'widgetButton':
      _validateLeaf(node, path);
      _validateWidgetActionText(node.props['title'], 'title', path);
      _validateWidgetActionText(node.props['actionId'], 'actionId', path);
      if (node.props['systemImage'] != null) {
        _validateWidgetActionText(node.props['systemImage'], 'systemImage', path);
      }
      _validateWidgetActionPayload(node.props['payload'], path);
    case 'widgetToggle':
      _validateLeaf(node, path);
      _validateWidgetActionText(node.props['title'], 'title', path);
      _validateWidgetActionText(node.props['sharedKey'], 'sharedKey', path);
      if (node.props['value'] is! bool) {
        throw ArgumentError('Widget toggle value must be a boolean at $path.');
      }
      if (node.props['systemImage'] != null) {
        _validateWidgetActionText(node.props['systemImage'], 'systemImage', path);
      }
  }

  for (var index = 0; index < node.children.length; index++) {
    _validateNode(node.children[index], '$path/children/$index');
  }
  for (final entry in node.slots.entries) {
    _validateNode(entry.value, '$path/slots/${entry.key}');
  }
}

void _validateWidgetActionPayload(Object? raw, String path) {
  if (raw is! Map<String, Object?> || raw.length > 32) {
    throw ArgumentError('Widget action payload must be a map of at most 32 values at $path.');
  }
  for (final entry in raw.entries) {
    if (entry.key.trim().isEmpty || entry.key.length > 256) {
      throw ArgumentError('Widget action payload keys must be nonempty and at most 256 characters at $path.');
    }
    final value = entry.value;
    if (value is String) {
      if (value.length > 1024) {
        throw ArgumentError('Widget action payload strings are limited to 1024 characters at $path.');
      }
    } else if (value is double) {
      if (!value.isFinite) {
        throw ArgumentError('Widget action payload numbers must be finite at $path.');
      }
    } else if (value is! bool && value is! int) {
      throw ArgumentError('Widget action payload values must be strings, booleans, or numbers at $path.');
    }
  }
  if (utf8.encode(jsonEncode(raw)).length > 8192) {
    throw ArgumentError('Widget action payload is limited to 8192 encoded bytes at $path.');
  }
}

void _validateWidgetActionText(Object? value, String name, String path) {
  if (value is! String || value.trim().isEmpty || value.length > 256) {
    throw ArgumentError('$name must be nonempty and at most 256 characters at $path.');
  }
}

void _validateChildren(BloomNativeNode node, String path) {
  if (node.slots.isNotEmpty) {
    throw ArgumentError('${node.type} accepts children, not slots, at $path.');
  }
}

void _validateLeaf(BloomNativeNode node, String path) {
  if (node.children.isNotEmpty || node.slots.isNotEmpty) {
    throw ArgumentError('${node.type} cannot contain child nodes at $path.');
  }
}

void _validateContentSlot(BloomNativeNode node, String path) {
  if (node.children.isNotEmpty ||
      node.slots.length != 1 ||
      !node.slots.containsKey('content')) {
    throw ArgumentError(
        '${node.type} requires exactly one content child at $path.');
  }
}

String _requireString(Object? value, String name, String path) {
  if (value is! String) throw ArgumentError('$name must be a string at $path.');
  return value;
}

void _optionalString(Object? value, String name, String path) {
  if (value != null && value is! String) {
    throw ArgumentError('$name must be a string at $path.');
  }
}

void _optionalBool(Object? value, String name, String path) {
  if (value != null && value is! bool) {
    throw ArgumentError('$name must be a boolean at $path.');
  }
}

void _optionalColor(Object? value, String path) {
  if (value != null) _requireColor(value, path);
}

void _requireColor(Object? value, String path) {
  if (value is! int || value < 0 || value > 0xffffffff) {
    throw ArgumentError('Colors must be unsigned ARGB32 integers at $path.');
  }
}

num _requireFiniteNumber(Object? value, String name, String path,
    {num? minimum, num? maximum}) {
  if (value is! num ||
      !value.isFinite ||
      (minimum != null && value < minimum) ||
      (maximum != null && value > maximum)) {
    throw ArgumentError('$name is outside its supported range at $path.');
  }
  return value;
}

num _finiteNumberOr(Object? value, num fallback, String name, String path) =>
    value == null ? fallback : _requireFiniteNumber(value, name, path);

void _optionalFiniteNumber(Object? value, String name, String path,
    {num? minimum, num? maximum}) {
  if (value != null) {
    _requireFiniteNumber(value, name, path, minimum: minimum, maximum: maximum);
  }
}
