import 'package:flutter/painting.dart';

import 'node.dart';

enum BloomNativeGlassMaterial { regular, clear, identity }

enum BloomNativeGlassShape { roundedRectangle, capsule, circle }

enum BloomNativeGlassTransition { matchedGeometry, materialize, identity }

/// A real SwiftUI glass effect around native child content.
class BloomNativeGlass extends BloomNativeNode {
  BloomNativeGlass({
    super.key,
    required BloomNativeNode child,
    BloomNativeGlassMaterial material = BloomNativeGlassMaterial.regular,
    BloomNativeGlassShape shape = BloomNativeGlassShape.roundedRectangle,
    double cornerRadius = 24,
    Color? tint,
    bool interactive = false,
    String? effectId,
    String? unionId,
    BloomNativeGlassTransition transition =
        BloomNativeGlassTransition.matchedGeometry,
  }) : super(type: 'glass', props: {
          'material': material.name,
          'shape': shape.name,
          'cornerRadius': cornerRadius,
          'tint': tint?.toARGB32(),
          'interactive': interactive,
          'effectId': effectId,
          'unionId': unionId,
          'transition': transition.name,
        }, slots: {
          'content': child
        });
}

/// Shares an iOS glass namespace and effect container between native children.
///
/// Use stable child keys and effect ids when inserting/removing controls to
/// allow native morphing. Separate Flutter platform views cannot share this
/// SwiftUI namespace.
class BloomNativeGlassGroup extends BloomNativeNode {
  BloomNativeGlassGroup({
    super.key,
    required super.children,
    double spacing = 20,
    double layoutSpacing = 12,
    bool animate = true,
    BloomNativeAxis axis = BloomNativeAxis.horizontal,
  }) : super(type: 'glassGroup', props: {
          'spacing': spacing,
          'layoutSpacing': layoutSpacing,
          'axis': axis.name,
          'animate': animate,
        });
}

extension BloomNativeGlassModifiers on BloomNativeNode {
  BloomNativeGlass glass({
    String? key,
    BloomNativeGlassMaterial material = BloomNativeGlassMaterial.regular,
    BloomNativeGlassShape shape = BloomNativeGlassShape.roundedRectangle,
    double cornerRadius = 24,
    Color? tint,
    bool interactive = false,
    String? effectId,
    String? unionId,
    BloomNativeGlassTransition transition =
        BloomNativeGlassTransition.matchedGeometry,
  }) =>
      BloomNativeGlass(
          key: key,
          child: this,
          material: material,
          shape: shape,
          cornerRadius: cornerRadius,
          tint: tint,
          interactive: interactive,
          effectId: effectId,
          unionId: unionId,
          transition: transition);
}
