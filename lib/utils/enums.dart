enum DuaTime { day, night, afterPrayer, beforeSleep, afterSleep }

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

/// Selectable sound options for prayer time notifications.
enum PrayerNotificationSound {
  systemDefault(
    label: 'الصوت الافتراضي للنظام',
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

  const PrayerNotificationSound({
    required this.label,
    required this.subtitle,
  });
}
