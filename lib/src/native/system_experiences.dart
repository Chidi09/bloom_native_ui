import 'dart:async';

import 'package:flutter/services.dart';

/// Notification authorization reported by UserNotifications.
enum BloomNativeNotificationStatus {
  notDetermined,
  denied,
  authorized,
  provisional,
  ephemeral,
  unknown,
}

/// Presentation style for a notification action.
enum BloomNativeNotificationActionStyle {
  normal,
  destructive,
  foreground,
  authenticationRequired,
}

/// Interruption behavior requested for a local notification.
/// `critical` alerts require Apple's Critical Alerts entitlement and user
/// authorization. The operating system can still limit presentation.
enum BloomNativeNotificationInterruptionLevel {
  passive,
  active,
  timeSensitive,
  critical,
}

/// A file attachment copied by UserNotifications when the request is added.
class BloomNativeNotificationAttachment {
  const BloomNativeNotificationAttachment({required this.fileUrl});

  final Uri fileUrl;

  Map<String, Object?> toMap() {
    if (!fileUrl.isScheme('file') ||
        fileUrl.host.isNotEmpty ||
        !fileUrl.path.startsWith('/')) {
      throw ArgumentError.value(
        fileUrl,
        'fileUrl',
        'Notification attachments require an absolute local file URL.',
      );
    }
    return {'url': fileUrl.toString()};
  }
}

/// An action displayed in a native notification category.
class BloomNativeNotificationAction {
  const BloomNativeNotificationAction({
    required this.identifier,
    required this.title,
    this.style = BloomNativeNotificationActionStyle.normal,
    this.textInputButtonTitle,
    this.textInputPlaceholder,
  });

  final String identifier;
  final String title;
  final BloomNativeNotificationActionStyle style;
  final String? textInputButtonTitle;
  final String? textInputPlaceholder;

  bool get isTextInput => textInputButtonTitle != null;

  Map<String, Object?> toMap() {
    if (identifier.trim().isEmpty || title.trim().isEmpty) {
      throw ArgumentError(
          'Notification action id and title must not be empty.');
    }
    if ((textInputButtonTitle == null) != (textInputPlaceholder == null)) {
      throw ArgumentError(
        'Text input actions require both a button title and a placeholder.',
      );
    }
    return {
      'identifier': identifier,
      'title': title,
      'style': style.name,
      if (textInputButtonTitle != null)
        'textInputButtonTitle': textInputButtonTitle,
      if (textInputPlaceholder != null)
        'textInputPlaceholder': textInputPlaceholder,
    };
  }
}

/// Native notification action group registered with UNUserNotificationCenter.
class BloomNativeNotificationCategory {
  const BloomNativeNotificationCategory({
    required this.identifier,
    required this.actions,
    this.intentIdentifiers = const [],
    this.customDismissAction = false,
    this.allowInCarPlay = false,
  });

  final String identifier;
  final List<BloomNativeNotificationAction> actions;
  final List<String> intentIdentifiers;
  final bool customDismissAction;
  final bool allowInCarPlay;

  Map<String, Object?> toMap() {
    if (identifier.trim().isEmpty) {
      throw ArgumentError.value(identifier, 'identifier', 'Must not be empty.');
    }
    final actionIds = actions.map((action) => action.identifier).toSet();
    if (actionIds.length != actions.length) {
      throw ArgumentError(
          'Notification action identifiers must be unique per category.');
    }
    return {
      'identifier': identifier,
      'actions': [for (final action in actions) action.toMap()],
      'intentIdentifiers': intentIdentifiers,
      'customDismissAction': customDismissAction,
      'allowInCarPlay': allowInCarPlay,
    };
  }
}

/// Options used when a notification arrives while the app is in the foreground.
class BloomNativeForegroundPresentationOptions {
  const BloomNativeForegroundPresentationOptions({
    this.banner = false,
    this.list = false,
    this.sound = false,
    this.badge = false,
  });

  final bool banner;
  final bool list;
  final bool sound;
  final bool badge;

  Map<String, Object?> toMap() => {
        'banner': banner,
        'list': list,
        'sound': sound,
        'badge': badge,
      };
}

/// Current notification settings from the operating system.
class BloomNativeNotificationSettings {
  const BloomNativeNotificationSettings({
    required this.authorization,
    required this.alertsEnabled,
    required this.badgesEnabled,
    required this.soundsEnabled,
  });

  final BloomNativeNotificationStatus authorization;
  final bool alertsEnabled;
  final bool badgesEnabled;
  final bool soundsEnabled;

  factory BloomNativeNotificationSettings.fromMap(Map<Object?, Object?> map) =>
      BloomNativeNotificationSettings(
        authorization: _notificationStatus(map['authorization']),
        alertsEnabled: map['alertsEnabled'] == true,
        badgesEnabled: map['badgesEnabled'] == true,
        soundsEnabled: map['soundsEnabled'] == true,
      );
}

/// A scheduled local notification returned by the native notification center.
class BloomNativePendingNotification {
  const BloomNativePendingNotification({
    required this.identifier,
    required this.title,
    required this.body,
    this.subtitle = '',
    this.userInfo = const {},
    this.categoryIdentifier = '',
    this.threadIdentifier = '',
    this.interruptionLevel = BloomNativeNotificationInterruptionLevel.active,
    this.relevanceScore = 0,
    this.attachments = const [],
    this.nextFireDate,
  });

  final String identifier;
  final String title;
  final String body;
  final String subtitle;
  final Map<Object?, Object?> userInfo;
  final String categoryIdentifier;
  final String threadIdentifier;
  final BloomNativeNotificationInterruptionLevel interruptionLevel;
  final double relevanceScore;
  final List<Map<Object?, Object?>> attachments;
  final DateTime? nextFireDate;

  factory BloomNativePendingNotification.fromMap(Map<Object?, Object?> map) =>
      BloomNativePendingNotification(
        identifier: map['identifier'] as String? ?? '',
        title: map['title'] as String? ?? '',
        body: map['body'] as String? ?? '',
        subtitle: map['subtitle'] as String? ?? '',
        userInfo: map['userInfo'] is Map ? map['userInfo'] as Map : const {},
        categoryIdentifier: map['categoryIdentifier'] as String? ?? '',
        threadIdentifier: map['threadIdentifier'] as String? ?? '',
        interruptionLevel:
            _notificationInterruptionLevel(map['interruptionLevel']),
        relevanceScore: (map['relevanceScore'] as num?)?.toDouble() ?? 0,
        attachments: [
          for (final value in map['attachments'] is List
              ? map['attachments'] as List
              : const [])
            if (value is Map) value,
        ],
        nextFireDate: map['nextFireDate'] is num
            ? DateTime.fromMillisecondsSinceEpoch(
                (map['nextFireDate'] as num).toInt(),
              )
            : null,
      );
}

/// A native notification or Live Activity lifecycle event.
class BloomNativeSystemEvent {
  const BloomNativeSystemEvent({required this.type, required this.payload});

  final String type;
  final Map<Object?, Object?> payload;

  factory BloomNativeSystemEvent.fromMessage(Object? value) {
    if (value is! Map || value['type'] is! String) {
      throw const FormatException('Malformed native system event.');
    }
    final payload = value['payload'];
    return BloomNativeSystemEvent(
      type: value['type'] as String,
      payload: payload is Map ? payload : const {},
    );
  }
}

/// A Live Activity reported by ActivityKit.
class BloomNativeActivity {
  const BloomNativeActivity({
    required this.id,
    required this.identifier,
    required this.state,
    required this.snapshot,
  });

  final String id;
  final String identifier;
  final String state;
  final Map<Object?, Object?> snapshot;

  factory BloomNativeActivity.fromMap(Map<Object?, Object?> map) =>
      BloomNativeActivity(
        id: map['id'] as String? ?? '',
        identifier: map['identifier'] as String? ?? '',
        state: map['state'] as String? ?? 'unknown',
        snapshot: map['snapshot'] is Map ? map['snapshot'] as Map : const {},
      );
}

/// How long a Live Activity remains visible after it ends.
enum BloomNativeActivityDismissalPolicy {
  /// Let the system choose its normal dismissal time.
  defaultPolicy,

  /// Remove the Live Activity from the Lock Screen immediately.
  immediate,

  /// Keep the ended Live Activity visible until [BloomNativeSystemExperiences.endActivity]
  /// receives a dismissal date.
  afterDate,
}

BloomNativeNotificationStatus _notificationStatus(Object? value) =>
    BloomNativeNotificationStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => BloomNativeNotificationStatus.unknown,
    );

BloomNativeNotificationInterruptionLevel _notificationInterruptionLevel(
  Object? value,
) =>
    BloomNativeNotificationInterruptionLevel.values.firstWhere(
      (level) => level.name == value,
      orElse: () => BloomNativeNotificationInterruptionLevel.active,
    );

/// Native WidgetKit, ActivityKit, App Intent, and notification services.
///
/// This controls services in the host application. Widgets, Live Activities,
/// and Control Center controls still require extension targets in the host
/// Xcode project; Swift templates are in `ios/Extensions/templates`.
abstract final class BloomNativeSystemExperiences {
  static const MethodChannel _channel =
      MethodChannel('dev.bloom.native_ui/system');
  static const EventChannel _eventChannel =
      EventChannel('dev.bloom.native_ui/system/events');

  /// Events from local notifications and ActivityKit state changes.
  static Stream<BloomNativeSystemEvent> get events => _eventChannel
      .receiveBroadcastStream()
      .map(BloomNativeSystemEvent.fromMessage);

  /// Push-token events for one Live Activity. The first event includes its
  /// current token when ActivityKit has already issued one; later events carry
  /// token rotations. Token values are lowercase hexadecimal strings.
  ///
  /// APNs delivery requires the host app's Push Notifications capability and
  /// a server that sends ActivityKit push notifications to APNs. Tokens can be
  /// unavailable until ActivityKit issues them and require a supported signed
  /// iOS device or simulator configuration.
  static Stream<BloomNativeSystemEvent> activityPushTokenUpdates(String id) {
    _requireText(id, 'id');
    return events.where((event) =>
        event.type == 'activity.pushToken' && event.payload['id'] == id);
  }

  /// ActivityKit push-to-start token events, available after explicitly
  /// calling [startPushToStartTokenUpdates].
  static Stream<BloomNativeSystemEvent> get pushToStartTokenUpdates =>
      events.where((event) => event.type == 'activity.pushToStartToken');

  /// Opts in to ActivityKit push-to-start token observation (iOS 17.2+).
  /// The event stream emits the current token, if one exists, then rotations.
  /// The host app must have the Push Notifications capability and a server
  /// configured to send ActivityKit requests to APNs; this package does not
  /// implement or store server credentials.
  static Future<void> startPushToStartTokenUpdates() =>
      _channel.invokeMethod<void>('activity.pushToStartTokenUpdates.start');

  /// Stops the opt-in push-to-start token observation task.
  static Future<void> stopPushToStartTokenUpdates() =>
      _channel.invokeMethod<void>('activity.pushToStartTokenUpdates.stop');

  /// Requests the selected notification permissions and returns the system's
  /// actual grant result. This never assumes the person approved the prompt.
  static Future<bool> requestNotificationAuthorization({
    bool alerts = true,
    bool badges = false,
    bool sounds = true,
    bool provisional = false,
  }) async =>
      await _channel.invokeMethod<bool>('notification.requestAuthorization', {
        'alerts': alerts,
        'badges': badges,
        'sounds': sounds,
        'provisional': provisional,
      }) ??
      false;

  /// Registers native notification categories and their actions.
  static Future<void> registerNotificationCategories(
    List<BloomNativeNotificationCategory> categories,
  ) async {
    final identifiers =
        categories.map((category) => category.identifier).toSet();
    if (identifiers.length != categories.length) {
      throw ArgumentError('Notification category identifiers must be unique.');
    }
    await _channel.invokeMethod<void>('notification.categories', {
      'categories': [for (final category in categories) category.toMap()],
    });
  }

  /// Adds native presentation options for notifications received in foreground.
  /// Options requested by a host app's existing notification delegate remain
  /// in effect.
  static Future<void> setForegroundPresentationOptions(
    BloomNativeForegroundPresentationOptions options,
  ) =>
      _channel.invokeMethod<void>(
        'notification.foregroundPresentation',
        options.toMap(),
      );

  /// Registers this app with APNs. The device token or registration error is
  /// delivered through [events]; APNs entitlement and signing are host-app work.
  static Future<void> registerForRemoteNotifications() =>
      _channel.invokeMethod<void>('notification.apns.register');

  /// Stops future APNs registration callbacks for this app.
  static Future<void> unregisterForRemoteNotifications() =>
      _channel.invokeMethod<void>('notification.apns.unregister');

  /// Reads current authorization and alert, badge, and sound settings.
  static Future<BloomNativeNotificationSettings> notificationSettings() async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'notification.settings',
    );
    if (result == null) {
      throw const FormatException('Native notification settings were empty.');
    }
    return BloomNativeNotificationSettings.fromMap(result);
  }

  /// Schedules a local notification for a future date.
  ///
  /// The method fails when notification permission is not currently allowed.
  /// Reusing [identifier] replaces an existing pending request with that id.
  /// Attachments must be readable local files. The system copies them while
  /// scheduling. Time-sensitive and critical interruption levels still obey
  /// the app's entitlements, authorization, and the person's Focus settings.
  static Future<void> scheduleNotification({
    required String identifier,
    required String title,
    required String body,
    required DateTime fireDate,
    bool playSound = true,
    int? badge,
    String subtitle = '',
    Map<String, Object?> userInfo = const {},
    String? categoryIdentifier,
    String? threadIdentifier,
    BloomNativeNotificationInterruptionLevel interruptionLevel =
        BloomNativeNotificationInterruptionLevel.active,
    double relevanceScore = 0,
    List<BloomNativeNotificationAttachment> attachments = const [],
  }) async {
    _requireText(identifier, 'identifier');
    if (fireDate.isBefore(DateTime.now())) {
      throw ArgumentError.value(fireDate, 'fireDate', 'Must be in the future.');
    }
    if (badge != null && badge < 0) {
      throw ArgumentError.value(badge, 'badge', 'Must be zero or positive.');
    }
    if (!relevanceScore.isFinite || relevanceScore < 0 || relevanceScore > 1) {
      throw ArgumentError.value(relevanceScore, 'relevanceScore',
          'Must be finite and between 0 and 1.');
    }
    if (categoryIdentifier != null) {
      _requireText(categoryIdentifier, 'categoryIdentifier');
    }
    if (threadIdentifier != null) {
      _requireText(threadIdentifier, 'threadIdentifier');
    }
    _validateJson(userInfo, 'userInfo');
    await _channel.invokeMethod<void>('notification.schedule', {
      'identifier': identifier,
      'title': title,
      'body': body,
      'fireDate': fireDate.millisecondsSinceEpoch,
      'playSound': playSound,
      'subtitle': subtitle,
      'userInfo': userInfo,
      if (categoryIdentifier != null) 'categoryIdentifier': categoryIdentifier,
      if (threadIdentifier != null) 'threadIdentifier': threadIdentifier,
      'interruptionLevel': interruptionLevel.name,
      'relevanceScore': relevanceScore,
      'attachments': [for (final attachment in attachments) attachment.toMap()],
      if (badge != null) 'badge': badge,
    });
  }

  /// Lists pending requests from UNUserNotificationCenter.
  static Future<List<BloomNativePendingNotification>>
      pendingNotifications() async {
    final values = await _channel.invokeListMethod<Object?>(
      'notification.pending',
    );
    return [
      for (final value in values ?? const [])
        if (value is Map) BloomNativePendingNotification.fromMap(value),
    ];
  }

  /// Lists notifications already delivered to Notification Center.
  static Future<List<BloomNativePendingNotification>>
      deliveredNotifications() async {
    final values = await _channel.invokeListMethod<Object?>(
      'notification.delivered',
    );
    return [
      for (final value in values ?? const [])
        if (value is Map) BloomNativePendingNotification.fromMap(value),
    ];
  }

  /// Removes delivered notifications with the given identifiers.
  static Future<void> removeDeliveredNotifications(
    List<String> identifiers,
  ) async {
    if (identifiers.any((identifier) => identifier.trim().isEmpty)) {
      throw ArgumentError('Notification identifiers must not be empty.');
    }
    await _channel.invokeMethod<void>('notification.removeDelivered', {
      'identifiers': identifiers,
    });
  }

  /// Removes every delivered notification from Notification Center.
  static Future<void> removeAllDeliveredNotifications() =>
      _channel.invokeMethod<void>('notification.removeAllDelivered');

  /// Cancels a pending local notification by identifier.
  static Future<void> cancelNotification(String identifier) async {
    _requireText(identifier, 'identifier');
    await _channel.invokeMethod<void>('notification.cancel', {
      'identifier': identifier,
    });
  }

  /// Cancels all pending local notification requests.
  static Future<void> cancelAllNotifications() =>
      _channel.invokeMethod<void>('notification.cancelAll');

  /// Checks whether [appGroupIdentifier] is available to the host app.
  ///
  /// The host and every extension that shares data must have the same App
  /// Groups entitlement configured in Xcode.
  static Future<bool> validateAppGroup(String appGroupIdentifier) async {
    _requireAppGroup(appGroupIdentifier);
    return await _channel.invokeMethod<bool>('appGroup.validate', {
          'appGroupIdentifier': appGroupIdentifier,
        }) ??
        false;
  }

  /// Stores a JSON-compatible snapshot for a WidgetKit extension and asks
  /// WidgetKit to reload the matching timeline.
  static Future<void> updateWidget({
    required String appGroupIdentifier,
    required String kind,
    required Map<String, Object?> snapshot,
  }) async {
    _requireAppGroup(appGroupIdentifier);
    _requireText(kind, 'kind');
    _validateJson(snapshot);
    await _channel.invokeMethod<void>('widget.update', {
      'appGroupIdentifier': appGroupIdentifier,
      'kind': kind,
      'snapshot': snapshot,
    });
  }

  /// Requests a WidgetKit timeline reload. Omit [kind] to reload all widgets.
  static Future<void> reloadWidgetTimelines({String? kind}) async {
    if (kind != null) _requireText(kind, 'kind');
    await _channel.invokeMethod<void>('widget.reload', {
      if (kind != null) 'kind': kind,
    });
  }

  /// Reloads iOS 18 Control Center controls registered by the extension.
  /// Older iOS versions return a platform error.
  static Future<void> reloadControls() =>
      _channel.invokeMethod<void>('control.reload');

  /// Reads the shared boolean used by a native Control Widget's value intent.
  /// Read again when the app resumes to observe changes made in Control Center.
  /// The generated extension uses `<extension bundle id>.control.enabled`.
  static Future<bool> readControlValue({
    required String appGroupIdentifier,
    required String key,
  }) async {
    _requireAppGroup(appGroupIdentifier);
    _requireText(key, 'key');
    return await _channel.invokeMethod<bool>('control.read', {
          'appGroupIdentifier': appGroupIdentifier,
          'key': key,
        }) ??
        false;
  }

  /// Updates the shared boolean and reloads native Control Widgets on iOS 18+.
  /// The App Group must also be enabled for the control's extension target.
  static Future<void> updateControlValue({
    required String appGroupIdentifier,
    required String key,
    required bool value,
  }) async {
    _requireAppGroup(appGroupIdentifier);
    _requireText(key, 'key');
    await _channel.invokeMethod<void>('control.update', {
      'appGroupIdentifier': appGroupIdentifier,
      'key': key,
      'value': value,
    });
  }

  /// Starts an ActivityKit Live Activity with a JSON snapshot.
  ///
  /// Set [requestPushToken] to request a per-activity APNs token. The token is
  /// delivered asynchronously through [activityPushTokenUpdates]. Push token
  /// use requires the host app's Push Notifications capability and an APNs
  /// provider server; configure `NSSupportsLiveActivities`, the app's Push
  /// Notifications capability, and APNs signing for the host target.
  /// ActivityKit settings, device support, and Apple's delivery limits still
  /// apply. iOS 16.1 supports Live Activities; stale dates and relevance scores
  /// require iOS 16.2 or later.
  static Future<String> startActivity({
    required String identifier,
    required Map<String, Object?> snapshot,
    bool requestPushToken = false,
    DateTime? staleDate,
    double relevanceScore = 0,
  }) async {
    _requireText(identifier, 'identifier');
    _validateJson(snapshot);
    _validateActivityOptions(relevanceScore: relevanceScore);
    final id = await _channel.invokeMethod<String>('activity.start', {
      'identifier': identifier,
      'snapshot': snapshot,
      'requestPushToken': requestPushToken,
      if (staleDate != null) 'staleDate': staleDate.millisecondsSinceEpoch,
      'relevanceScore': relevanceScore,
    });
    if (id == null || id.isEmpty) {
      throw const FormatException('ActivityKit did not return an activity id.');
    }
    return id;
  }

  /// Updates one active Live Activity by the id returned from [startActivity].
  static Future<void> updateActivity({
    required String id,
    required Map<String, Object?> snapshot,
    DateTime? staleDate,
    double relevanceScore = 0,
  }) async {
    _requireText(id, 'id');
    _validateJson(snapshot);
    _validateActivityOptions(relevanceScore: relevanceScore);
    await _channel.invokeMethod<void>('activity.update', {
      'id': id,
      'snapshot': snapshot,
      if (staleDate != null) 'staleDate': staleDate.millisecondsSinceEpoch,
      'relevanceScore': relevanceScore,
    });
  }

  /// Ends one Live Activity by id. [finalSnapshot] replaces its final content.
  static Future<void> endActivity({
    required String id,
    Map<String, Object?>? finalSnapshot,
    BloomNativeActivityDismissalPolicy dismissalPolicy =
        BloomNativeActivityDismissalPolicy.defaultPolicy,
    DateTime? dismissalDate,
  }) async {
    _requireText(id, 'id');
    if (finalSnapshot != null) _validateJson(finalSnapshot);
    if ((dismissalPolicy == BloomNativeActivityDismissalPolicy.afterDate) !=
        (dismissalDate != null)) {
      throw ArgumentError(
        'dismissalDate is required only when dismissalPolicy is afterDate.',
      );
    }
    await _channel.invokeMethod<void>('activity.end', {
      'id': id,
      if (finalSnapshot != null) 'snapshot': finalSnapshot,
      'dismissalPolicy': dismissalPolicy.name,
      if (dismissalDate != null)
        'dismissalDate': dismissalDate.millisecondsSinceEpoch,
    });
  }

  /// Lists activities owned by this app process and supported attributes type.
  static Future<List<BloomNativeActivity>> activities() async {
    final values = await _channel.invokeListMethod<Object?>('activity.list');
    return [
      for (final value in values ?? const [])
        if (value is Map) BloomNativeActivity.fromMap(value),
    ];
  }

  static void _requireAppGroup(String value) {
    if (!value.startsWith('group.') || value.length <= 'group.'.length) {
      throw ArgumentError.value(
        value,
        'appGroupIdentifier',
        'Must be a configured App Groups identifier beginning with group.',
      );
    }
  }

  static void _requireText(String value, String name) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, name, 'Must not be empty.');
    }
  }

  static void _validateActivityOptions({
    required double relevanceScore,
  }) {
    // ActivityKit treats the score as a relative ordering value. Apple gives
    // examples such as 50 and 100 but doesn't define a fixed scale.
    if (!relevanceScore.isFinite) {
      throw ArgumentError.value(
        relevanceScore,
        'relevanceScore',
        'Must be finite.',
      );
    }
  }

  static void _validateJson(Object? value, [String path = 'snapshot']) {
    if (value == null || value is String || value is bool || value is int) {
      return;
    }
    if (value is double) {
      if (!value.isFinite) {
        throw ArgumentError('$path must contain finite numbers.');
      }
      return;
    }
    if (value is List) {
      for (var i = 0; i < value.length; i++) {
        _validateJson(value[i], '$path[$i]');
      }
      return;
    }
    if (value is Map<String, Object?>) {
      for (final entry in value.entries) {
        _validateJson(entry.value, '$path.${entry.key}');
      }
      return;
    }
    throw ArgumentError(
        '$path requires JSON-compatible values; received ${value.runtimeType}.');
  }
}
