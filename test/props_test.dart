import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:bloom_native_ui/src/native_host.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('panel props omit nulls and encode tint as ARGB', () {
    const panel = BloomGlassPanel(
      title: 'Title',
      tint: Color(0x80445566),
    );
    expect(panel.debugProps(), {
      'title': 'Title',
      'cornerRadius': 24.0,
      'tint': 0x80445566,
    });
  });

  test('button props serialize the style name', () {
    const button = BloomGlassButton(
      label: 'Go',
      style: BloomGlassButtonStyle.prominent,
    );
    expect(button.debugProps(), {
      'label': 'Go',
      'style': 'prominent',
      'enabled': true,
    });
  });

  test('toggle props match the wire keys', () {
    const toggle = BloomGlassToggle(label: 'Wi-Fi', value: true);
    expect(toggle.debugProps(), {
      'label': 'Wi-Fi',
      'value': true,
      'enabled': true,
    });
  });

  test('segmented props match the wire keys', () {
    const control = BloomGlassSegmentedControl(
      segments: ['One', 'Two'],
      selectedIndex: 1,
      enabled: false,
    );
    expect(control.debugProps(), {
      'segments': ['One', 'Two'],
      'selectedIndex': 1,
      'enabled': false,
    });
  });

  test('tab props omit nullable values from item maps', () {
    const tabs = BloomGlassTabBar(
      items: [
        BloomGlassTabItem(id: 'home', label: 'Home', icon: 'house'),
        BloomGlassTabItem(id: 'settings', label: 'Settings'),
      ],
      selectedId: null,
    );
    expect(tabs.debugProps(), {
      'items': [
        {'id': 'home', 'label': 'Home', 'icon': 'house'},
        {'id': 'settings', 'label': 'Settings'},
      ],
    });
  });

  test('pruneNulls removes null entries', () {
    expect(pruneNulls({'present': 1, 'missing': null}), {'present': 1});
  });

  test('deep prop equality compares nested maps and lists', () {
    expect(debugDeepEqual({'a': [1, {'b': true}]}, {'a': [1, {'b': true}]}),
        isTrue);
    expect(debugDeepEqual({'a': [1, 2]}, {'a': [2, 1]}), isFalse);
    expect(debugDeepEqual({'a': 1}, {'a': 1, 'b': 2}), isFalse);
  });
}
