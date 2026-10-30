import 'dart:convert';

enum AnnouncementType { information, update, reward, event, maintenance, promotion }
enum AnnouncementAudience { all, guests, signedIn, free, premium }
enum AnnouncementStatus { unseen, seen, read, dismissed, dontShowAgain }

class AnnouncementState {
  const AnnouncementState({
    this.showCount = 0,
    this.firstSeenAt,
    this.lastSeenAt,
    this.readAt,
    this.dismissedAt,
    this.dontShowAgainAt,
    this.lastShownLaunchId,
  });
  final int showCount;
  final DateTime? firstSeenAt, lastSeenAt, readAt, dismissedAt, dontShowAgainAt;
  final String? lastShownLaunchId;

  AnnouncementStatus get status {
    if (dontShowAgainAt != null) return AnnouncementStatus.dontShowAgain;
    if (dismissedAt != null) return AnnouncementStatus.dismissed;
    if (readAt != null) return AnnouncementStatus.read;
    return showCount > 0 ? AnnouncementStatus.seen : AnnouncementStatus.unseen;
  }

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.tryParse(value as String);

  factory AnnouncementState.fromRow(Map<String, dynamic> row) =>
      AnnouncementState(
        showCount: (row['show_count'] as num?)?.toInt() ?? 0,
        firstSeenAt: _date(row['first_seen_at']),
        lastSeenAt: _date(row['last_seen_at']),
        readAt: _date(row['read_at']),
        dismissedAt: _date(row['dismissed_at']),
        dontShowAgainAt: _date(row['dont_show_again_at']),
        lastShownLaunchId: row['last_shown_launch_id'] as String?,
      );
}

class AnnouncementContext {
  const AnnouncementContext({
    required this.now,
    required this.launchId,
    required this.language,
    required this.platform,
    required this.appVersion,
    this.signedIn = false,
    this.premium = false,
    this.userSegment,
  });
  final DateTime now;
  final String launchId, language, platform, appVersion;
  final bool signedIn, premium;
  final String? userSegment;
}

class InAppAnnouncement {
  const InAppAnnouncement({
    required this.id,
    required this.titles,
    required this.bodies,
    required this.startsAt,
    required this.createdAt,
    this.expiresAt,
    this.imageUrl,
    this.icon,
    this.primaryButtonText,
    this.primaryButtonAction,
    this.secondaryButtonText,
    this.priority = 0,
    this.showOnce = true,
    this.showOnEveryLaunch = false,
    this.maxShows,
    this.allowDontShowAgain = true,
    this.dismissible = true,
    this.targetLanguage,
    this.targetPlatform = 'all',
    this.minAppVersion,
    this.maxAppVersion,
    this.audience = AnnouncementAudience.all,
    this.targetSegment,
    this.type = AnnouncementType.information,
    this.active = true,
    this.state = const AnnouncementState(),
  });

  final String id;
  final Map<String, String> titles, bodies;
  final String? imageUrl, icon, primaryButtonText, primaryButtonAction;
  final String? secondaryButtonText, targetLanguage, minAppVersion, maxAppVersion;
  final String? targetSegment;
  final String targetPlatform;
  final int priority;
  final DateTime startsAt, createdAt;
  final DateTime? expiresAt;
  final bool showOnce, showOnEveryLaunch, allowDontShowAgain, dismissible, active;
  final int? maxShows;
  final AnnouncementAudience audience;
  final AnnouncementType type;
  final AnnouncementState state;

  String get title => titles['en'] ?? '';
  String get message => bodies['en'] ?? '';
  DateTime get startAt => startsAt;
  DateTime? get endAt => expiresAt;
  bool get read => state.readAt != null;
  bool get suppressed => state.dontShowAgainAt != null;
  String localizedTitle(String language) => titles[language] ?? title;
  String localizedMessage(String language) => bodies[language] ?? message;

  static const safeRoutes = {'/', '/games', '/rewards', '/shop', '/profile'};
  static const rewardAction = 'reward:claim';
  bool get hasSafeAction => primaryButtonAction == null ||
      safeRoutes.contains(primaryButtonAction) ||
      (type == AnnouncementType.reward && primaryButtonAction == rewardAction);

  void validate() {
    final image = imageUrl == null ? null : Uri.tryParse(imageUrl!);
    final versionPattern = RegExp(r'^\d+(\.\d+){0,2}$');
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id) ||
        title.isEmpty || message.isEmpty ||
        !titles.values.every((s) => s.isNotEmpty && s.length <= 120) ||
        !bodies.values.every((s) => s.isNotEmpty && s.length <= 2000) ||
        (imageUrl != null && (image == null ||
            image.scheme != 'https' || image.host.isEmpty || imageUrl!.length > 500)) ||
        !hasSafeAction ||
        (primaryButtonText != null && primaryButtonText!.length > 60) ||
        (secondaryButtonText != null && secondaryButtonText!.length > 60) ||
        (icon != null && icon!.length > 40) ||
        ![minAppVersion, maxAppVersion].whereType<String>()
            .every(versionPattern.hasMatch) ||
        (minAppVersion != null && maxAppVersion != null &&
            versionPattern.hasMatch(minAppVersion!) &&
            versionPattern.hasMatch(maxAppVersion!) &&
            compareAppVersions(minAppVersion!, maxAppVersion!) > 0) ||
        priority < -100 || priority > 100 ||
        (expiresAt != null && !expiresAt!.isAfter(startsAt)) ||
        (maxShows != null && maxShows! <= 0) ||
        (showOnce && showOnEveryLaunch) ||
        (targetPlatform != 'all' &&
            !const {'android', 'ios', 'windows', 'macos', 'linux'}
                .contains(targetPlatform)) ||
        (targetLanguage != null &&
            !RegExp(r'^[a-z]{2}(-[A-Z]{2})?$').hasMatch(targetLanguage!)) ||
        (targetSegment != null && targetSegment!.isEmpty) ||
        (!dismissible && (primaryButtonAction == null ||
            primaryButtonAction == rewardAction))) {
      throw const FormatException('Invalid announcement');
    }
  }

  static Map<String, String> _translations(Object? value) {
    Object? raw = value;
    if (value is String) {
      try {
        raw = jsonDecode(value);
      } catch (_) {
        raw = {'en': value};
      }
    }
    if (raw is! Map) throw const FormatException('Invalid translations');
    return raw.map((key, value) => MapEntry(key as String, value as String));
  }

  factory InAppAnnouncement.fromRow(Map<String, dynamic> row) {
    final notice = InAppAnnouncement(
      id: row['id'] as String,
      titles: _translations(row['title_json']),
      bodies: _translations(row['body_json']),
      startsAt: DateTime.parse(row['starts_at'] as String),
      createdAt: DateTime.parse(row['created_at'] as String),
      expiresAt: row['expires_at'] == null
          ? null : DateTime.parse(row['expires_at'] as String),
      imageUrl: row['image_url'] as String?,
      icon: row['icon'] as String?,
      primaryButtonText: row['primary_button_text'] as String?,
      primaryButtonAction: row['primary_button_action'] as String?,
      secondaryButtonText: row['secondary_button_text'] as String?,
      priority: (row['priority'] as num).toInt(),
      showOnce: row['show_once'] == 1,
      showOnEveryLaunch: row['show_on_every_launch'] == 1,
      maxShows: (row['max_shows'] as num?)?.toInt(),
      allowDontShowAgain: row['allow_dont_show_again'] == 1,
      dismissible: row['dismissible'] == 1,
      targetLanguage: row['target_language'] as String?,
      targetPlatform: row['target_platform'] as String,
      minAppVersion: row['min_app_version'] as String?,
      maxAppVersion: row['max_app_version'] as String?,
      audience: AnnouncementAudience.values.byName(row['audience'] as String),
      targetSegment: row['target_segment'] as String?,
      type: AnnouncementType.values.byName(row['kind'] as String),
      active: row['active'] == 1,
      state: AnnouncementState.fromRow(row),
    );
    notice.validate();
    return notice;
  }

  /// Invalid remote records are discarded without affecting the valid cache.
  static InAppAnnouncement? tryFromPayload(Map<String, dynamic> json) {
    try {
      final notice = InAppAnnouncement(
        id: json['id'] as String,
        titles: _translations(json['title']),
        bodies: _translations(json['message']),
        startsAt: DateTime.parse(json['startAt'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        expiresAt: json['endAt'] == null
            ? null : DateTime.parse(json['endAt'] as String),
        imageUrl: json['imageUrl'] as String?,
        icon: json['icon'] as String?,
        primaryButtonText: json['primaryButtonText'] as String?,
        primaryButtonAction: json['primaryButtonAction'] as String?,
        secondaryButtonText: json['secondaryButtonText'] as String?,
        priority: json['priority'] as int? ?? 0,
        showOnce: json['showOnce'] as bool? ?? true,
        showOnEveryLaunch: json['showOnEveryLaunch'] as bool? ?? false,
        maxShows: json['maxShows'] as int?,
        allowDontShowAgain: json['allowDontShowAgain'] as bool? ?? true,
        dismissible: json['dismissible'] as bool? ?? true,
        targetLanguage: json['targetLanguage'] as String?,
        targetPlatform: json['targetPlatform'] as String? ?? 'all',
        minAppVersion: json['minAppVersion'] as String?,
        maxAppVersion: json['maxAppVersion'] as String?,
        audience: AnnouncementAudience.values.byName(
            json['audience'] as String? ?? 'all'),
        targetSegment: json['targetSegment'] as String?,
        type: AnnouncementType.values.byName(
            json['type'] as String? ?? 'information'),
      );
      notice.validate();
      return notice;
    } catch (_) {
      return null;
    }
  }
}

int compareAppVersions(String a, String b) {
  final left = a.split('+').first.split('.').map(int.parse).toList();
  final right = b.split('+').first.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}

bool announcementTargeted(InAppAnnouncement notice, AnnouncementContext context) {
  if (!notice.active || context.now.isBefore(notice.startsAt) ||
      (notice.expiresAt != null && !context.now.isBefore(notice.expiresAt!)) ||
      (notice.targetPlatform != 'all' && notice.targetPlatform != context.platform) ||
      (notice.targetLanguage != null && notice.targetLanguage != context.language) ||
      (notice.minAppVersion != null &&
          compareAppVersions(context.appVersion, notice.minAppVersion!) < 0) ||
      (notice.maxAppVersion != null &&
          compareAppVersions(context.appVersion, notice.maxAppVersion!) > 0) ||
      (notice.targetSegment != null && notice.targetSegment != context.userSegment)) {
    return false;
  }
  return switch (notice.audience) {
    AnnouncementAudience.all => true,
    AnnouncementAudience.guests => !context.signedIn,
    AnnouncementAudience.signedIn => context.signedIn,
    AnnouncementAudience.free => !context.premium,
    AnnouncementAudience.premium => context.premium,
  };
}

bool announcementEligible(InAppAnnouncement notice, AnnouncementContext context) {
  final state = notice.state;
  return announcementTargeted(notice, context) &&
      state.dontShowAgainAt == null &&
      state.lastShownLaunchId != context.launchId &&
      (!notice.showOnce || state.showCount == 0) &&
      (notice.maxShows == null || state.showCount < notice.maxShows!) &&
      (notice.showOnEveryLaunch ||
          (state.readAt == null && state.dismissedAt == null));
}

// Explicit debug opt-in only. This sample is never shown in production.
final developmentAnnouncement = InAppAnnouncement(
  id: 'dev_announcement_v1',
  titles: const {
    'en': 'Discover BrainLoop offline',
    'fa': 'BrainLoop را بدون اینترنت کشف کنید',
    'ps': 'BrainLoop له انټرنېټ پرته وپېژنئ',
    'ar': 'اكتشف BrainLoop دون اتصال',
    'ur': 'BrainLoop کو آف لائن دریافت کریں',
  },
  bodies: const {
    'en': 'Explore quick games and keep your progress on this device.',
    'fa': 'بازی‌های کوتاه را تجربه کنید و پیشرفت‌تان را در همین دستگاه نگه دارید.',
    'ps': 'لنډې لوبې وکړئ او خپل پرمختګ پر همدې وسیله وساتئ.',
    'ar': 'جرّب الألعاب السريعة واحتفظ بتقدمك على هذا الجهاز.',
    'ur': 'مختصر گیمز کھیلیں اور اپنی پیش رفت اسی ڈیوائس پر محفوظ رکھیں۔',
  },
  startsAt: DateTime.utc(2026, 1),
  createdAt: DateTime.utc(2026, 1),
  primaryButtonAction: '/games',
  primaryButtonText: 'Explore games',
  icon: 'spark',
  type: AnnouncementType.update,
);

const _labels = <String, Map<String, String>>{
  'en': {
    'title': 'Updates', 'later': 'Later', 'hide': "Don't show this again",
    'open': 'Read', 'empty': 'No updates right now',
    'unavailable': 'This reward is unavailable right now.',
  },
  'fa': {
    'title': 'اطلاعیه‌ها', 'later': 'بعداً', 'hide': 'دیگر این پیام را نشان نده',
    'open': 'بخوان', 'empty': 'فعلاً اطلاعیه‌ای نیست',
    'unavailable': 'این جایزه فعلاً در دسترس نیست.',
  },
  'ps': {
    'title': 'خبرتیاوې', 'later': 'وروسته', 'hide': 'دا پیغام بیا مه ښیه',
    'open': 'ولولئ', 'empty': 'اوسمهال خبرتیا نشته',
    'unavailable': 'دا جایزه اوس نشته.',
  },
  'ar': {
    'title': 'التحديثات', 'later': 'لاحقاً', 'hide': 'لا تعرض هذه الرسالة مجدداً',
    'open': 'اقرأ', 'empty': 'لا توجد تحديثات حالياً',
    'unavailable': 'هذه المكافأة غير متاحة الآن.',
  },
  'ur': {
    'title': 'تازہ خبریں', 'later': 'بعد میں', 'hide': 'یہ پیغام دوبارہ نہ دکھائیں',
    'open': 'پڑھیں', 'empty': 'فی الحال کوئی خبر نہیں',
    'unavailable': 'یہ انعام ابھی دستیاب نہیں۔',
  },
};

String announcementLabel(String locale, String key) =>
    _labels[locale]?[key] ?? _labels['en']![key]!;
