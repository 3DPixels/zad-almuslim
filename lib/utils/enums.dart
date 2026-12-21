import 'app_sounds.dart';

enum DuaTime {
  day,
  night,
  afterPrayer,
  beforeSleep,
  afterSleep;

  /// Only morning and evening azkar persist daily progress across sessions
  /// and display completion progress on the home screen.
  bool get canPersistDaily => this == DuaTime.day || this == DuaTime.night;
}

enum DuaType { ayah, dua }

enum DuaCategories {
  anger, // Angry, Irritated, Rage, Hatred, Offended
  anxiety, // Anxious, Scared, Nervous, Uneasy, Overwhelmed, Insecure, Desperate
  sadness, // Sad, Depressed, Hurt, Lonely, Unloved, Defeated, Humiliated
  confusion, // Confused, Indecisive, Doubtful, Lost, Uncertain, Disbelief
  regret, // Guilty, Regret, Weak, Hypocritical
  exhaustion, // Tired, Lazy, Bored
  desire, // Desire, Aroused, Greedy, Impatient, Curious, Anticipation
  envy, // Envious, Jealous, Spiteful, Covetous, Evil Eye, Malice, Heart Purification
  contentment, // Happy, Content, Grateful, Peaceful, Satisfied, Love, Confident, Determined, Nostalgic
  injustice, // Oppressed, Wronged, Victimhood, Betrayed, Injustice
  debt, // Indebted, Financial Hardship, Burdened, Financial Distress, Poverty
  distress, // Despair, Severe Distress, Anguish, Hopelessness, Agony, Suicidal
  healing, // Sick, Unwell, Ailing, Physical Pain, Mental Exhaustion, Afflicted
}

enum PrayerCategories {
  duha,
  wetr,
  janazah,
  jummah,
  eid,
  kusuf,
  khusuf,
  istisqa,
  istikhara,
  taraweeh,
  rawatib,
}

/// Selectable behaviour for prayer time notifications.
enum NotificationBehaviour {
  systemDefault(
    label: 'صوت النظام',
    subtitle: 'نغمة الإشعارات الافتراضية في الهاتف',
  ),
  shortTakbeer(
    label: 'تكبير قصير',
    subtitle: 'تنبيه صوتي قصير عند دخول وقت الصلاة',
  ),
  fullAdhan(
    label: 'أذان كامل',
    subtitle: 'صوت الأذان عند دخول وقت الصلاة',
  );

  final String label;
  final String subtitle;

  const NotificationBehaviour({
    required this.label,
    required this.subtitle,
  });

  /// Returns `true` when this behaviour plays a custom Adhan clip instead of the OS default sound.
  bool get usesCustomAudio => this != NotificationBehaviour.systemDefault;
}

/// Selectable Adhan reciters for [NotificationBehaviour.shortTakbeer] and [NotificationBehaviour.fullAdhan].
enum AdhanReciter {
  // Default reciter: direct replacement for legacy `adhan` / `adhan_short` files.
  naserAlQattamy(
    label: 'ناصر القطامي',
    shortRawResource: AppSounds.adhanNaserAlQattamyShort,
    fullRawResource: AppSounds.adhanNaserAlQattamy,
    channelKey: 'naser_alqattamy',
  ),
  makah(
    label: 'أذان مكة المكرمة',
    shortRawResource: AppSounds.adhanMakahShort,
    fullRawResource: AppSounds.adhanMakah,
    channelKey: 'makah',
  ),
  nakshabandi(
    label: 'سيد النقشبندي',
    shortRawResource: AppSounds.adhanNakshabandiShort,
    fullRawResource: AppSounds.adhanNakshabandi,
    channelKey: 'nakshabandi',
  );

  final String label;

  /// `res/raw/` resource name (no extension) for [NotificationBehaviour.shortTakbeer].
  final String shortRawResource;

  /// `res/raw/` resource name (no extension) for [NotificationBehaviour.fullAdhan].
  final String fullRawResource;

  /// ASCII suffix appended to Android notification channel IDs.
  final String channelKey;

  const AdhanReciter({
    required this.label,
    required this.shortRawResource,
    required this.fullRawResource,
    required this.channelKey,
  });

  /// Returns the `res/raw/` resource name for [behaviour], or `null` for [NotificationBehaviour.systemDefault].
  String? rawResourceFor(NotificationBehaviour behaviour) => switch (behaviour) {
    NotificationBehaviour.systemDefault => null,
    NotificationBehaviour.shortTakbeer => shortRawResource,
    NotificationBehaviour.fullAdhan => fullRawResource,
  };
}
