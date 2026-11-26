# iOS native implementation status

This follow-up extends branch `feat/bloom-native-ui-ios26`, inspected at
`0a28b22`. Existing branch work includes the shared SwiftUI/UIKit tree, Liquid
Glass, navigation, controls, rich text, collections, Charts, maps/media/files,
system sheets, authentication, commerce, widgets and Live Activities. This file
summarizes the additions after that baseline; the complete inventory is in
[IOS_COVERAGE.md](IOS_COVERAGE.md).

## Added in this follow-up

- Native text and URL drag sources, custom native previews, multi-item drop
  destinations, local drop coordinates, targeting callbacks and disabled-state
  rejection. System Transferable interactions require iOS 16+.
- Native scroll target identities, controlled positioning and observed target
  changes, anchor selection, paging and view-aligned snapping (iOS 17+), and
  target visibility callbacks (iOS 18+). Invalid/duplicate IDs and malformed
  events are checked.
- Apple Pay card-change summary updates, coupon entry/repricing and native
  invalid/expired coupon errors, plus merchant-session requests and explicit
  backend success/failure replies. Updates use matching one-shot IDs, ignore
  stale replies, and finish pending callbacks on cancellation or timeout.
- Native TipKit inline and popover tips and Apple's translation presentation, including
  native actions, replacement text and OS availability callbacks. See
  [TIPS_TRANSLATION_IOS.md](TIPS_TRANSLATION_IOS.md) for setup.

## Additional implementation pass

- Expanded native search with suggestions/completions, scopes, submit and cancel
  events, optional controlled presentation/focus, and stable suggestion identity.
  Omitted optional controls preserve local native state during Dart echoes.
  See [SEARCH_IOS.md](SEARCH_IOS.md).
- Added native `LabeledContent`, grouped controls with platform styles,
  `ViewThatFits`, and automatic/grouped/columns form styles, with explicit
  availability behavior and typed reports.
- Added actual SwiftUI Canvas drawing: ordered paths, rectangles, ellipses, text,
  bundled images, SF Symbols, transforms, opacity, clipping, scoped groups and
  clear operations. See [CANVAS_IOS.md](CANVAS_IOS.md).
- Added real `PHLivePhotoView` for matching local still/video resource pairs,
  muted state, scaling, revisioned hint/full/stop playback and lifecycle events.
  Requests/security-scoped access are cleaned up on replacement or teardown.
  No synthetic pause state is exposed. See [LIVE_PHOTO_IOS.md](LIVE_PHOTO_IOS.md).
- Added runnable [feature additions catalog](example/lib/feature_additions_catalog.dart).

## iOS 26-specific implementation pass

- Added native attributed `TextEditor` with styled runs, UTF-16 ranges/carets and
  discontiguous selection, native formatting controls, revision reconciliation,
  and an explicit availability report/plain-text fallback before iOS 26. See
  [RICH_TEXT_EDITOR_IOS.md](RICH_TEXT_EDITOR_IOS.md).
- Added native Chart3D points/rules/rectangles, combined numeric marks and
  interpolated grid surfaces, axes/domains, camera projections and complete
  camera angle callbacks. See [CHARTS_3D_IOS.md](CHARTS_3D_IOS.md).
- Added native shapes, fills/strokes, materials, linear/radial/angular gradients
  and mesh gradients, with versioned availability reports. See
  [GRAPHICS_IOS.md](GRAPHICS_IOS.md).
- Added [iOS 26 catalog](example/lib/ios26_catalog.dart). Phone checks exposed
  ignored UIKit-scoped attributes in the new SwiftUI editor; corrected the
  adapter to use SwiftUI attribute scope and environment-resolved export.
  Existing static rich text was verified and left unchanged.
- Added recorded [search](.argent/e2e/native-search.yaml) and
  [rich editing](.argent/e2e/ios26-rich-editing.yaml) flows. Search replay passed
  all 13 evaluated steps; final rich editing replay passed all 5 evaluated steps.
  Rich editing uses the native editor ID and a focus-aware `type` step; its full
  value check remains intact. See [.argent/e2e/README.md](.argent/e2e/README.md)
  for fixture setup, the search coordinate exception and tree-source details.

## Verified for this follow-up

- Full package `flutter analyze`: no issues.
- Full package `flutter test`: **216 tests passed**.
- All canonical Swift files, copied to an isolated snapshot, typechecked with
  arm64 simulator minimum targets iOS 15.0 and iOS 26.0 using the installed
  iOS 26.5 SDK.
- Fresh CocoaPods source discovery and a debug simulator host build succeeded
  in `/tmp/bloom-ios26verify`, using a frozen copy of the current package.
  The first build exposed stale fixture pod source discovery; rerunning
  `pod install` included the branch's new rich-text and tips sources.
- The built plugin weak-links TipKit and Translation, preserving OS availability
  checks for the iOS 15 minimum. Native deprecation/availability warnings remain
  in earlier commerce, text-interaction and toolbar code.
- iPhone 17 / iOS26.5 simulator: native labeled rows, grouped controls,
  adaptive fitting (compact candidate selected), and Canvas shapes/text rendered.
  The native search suggestion appeared after opening search. Screenshot:
  `/tmp/bloom-next-phone-ready.png`; search: `/tmp/bloom-next-phone-search-typed.png`.
  Argent CLI was subsequently discovered and used for a recorded full replay:
  query text, scope selection and submit roundtrip are now verified. Search's
  idle step reported the expected focused-field caret motion; following state
  checks passed.
- Final iPhone17 catalog rendered the native 3D surface and gradient shape.
  Attributed editor styling was visually verified before and after typing;
  the executable replay proved full edited text reached Dart after native
  callbacks and acknowledgements. Evidence: `/tmp/bloom-ios26-rich-fixed.png`
  and `/tmp/bloom-ios26-rich-edited.png`. Camera gestures, mesh animation and
  native format-menu actions still need dedicated runtime checks.
- `git diff --check` passed. No commits, pushes, payments or messages were made.

## Remaining verification and integration work

- Exercise the new scroll, drag/drop, tips, translation and Live Photo flows on
  the iPhone 17, then check iPad-specific layouts. Search typing, scope selection
  and submit have now passed a recorded replay; cancellation still needs a check. Device testing is separate
  from compilation and Dart protocol tests.
- Verify signed-device and configured-service flows: Apple Pay merchant/backend
  integration, real StoreKit products, passkeys and Apple sign-in, camera/live
  scanning, Wallet, broadcast extensions, and APNs.
- Complete widget/control interaction roundtrips, hardware keyboard and
  assistive-technology checks, plus the documented presentation/PencilKit and
  Picture in Picture follow-ups in the handoff.
- Fine tune visual details and interactions with the stronger-model review the
  user requested. Android remains a subsequent implementation phase.

The coverage ledger is an explicit view/category inventory, not a claim that
all possible Apple framework APIs or every SDK modifier have been wrapped.
Full iOS completion remains unproven until the outstanding coverage and runtime
gates are satisfied.
