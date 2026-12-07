import 'package:geolocator/geolocator.dart';

import '../../extensions/string_extensions.dart';
import '../models/preset_location.dart';

/// Curated offline worldwide catalog of countries and major cities for manual
/// location selection when GPS is unavailable or when the user prefers manual mode.
sealed class PresetLocationsRepo {
  /// Worldwide countries ordered with Arab countries first, followed by global regions.
  static const List<PresetCountry> countries = [
    // ==================== Arab Countries ====================
    PresetCountry(
      code: 'EG',
      nameAr: 'مصر',
      nameEn: 'Egypt',
      cities: [
        PresetCity(nameAr: 'القاهرة', nameEn: 'Cairo', latitude: 30.0444, longitude: 31.2357),
        PresetCity(nameAr: 'الإسكندرية', nameEn: 'Alexandria', latitude: 31.2001, longitude: 29.9187),
        PresetCity(nameAr: 'الجيزة', nameEn: 'Giza', latitude: 30.0131, longitude: 31.2089),
        PresetCity(nameAr: 'المنصورة', nameEn: 'Mansoura', latitude: 31.0409, longitude: 31.3785),
        PresetCity(nameAr: 'طنطا', nameEn: 'Tanta', latitude: 30.7865, longitude: 31.0004),
        PresetCity(nameAr: 'الزقازيق', nameEn: 'Zagazig', latitude: 30.5877, longitude: 31.5020),
        PresetCity(nameAr: 'بورسعيد', nameEn: 'Port Said', latitude: 31.2653, longitude: 32.3019),
        PresetCity(nameAr: 'السويس', nameEn: 'Suez', latitude: 29.9668, longitude: 32.5498),
        PresetCity(nameAr: 'الإسماعيلية', nameEn: 'Ismailia', latitude: 30.5965, longitude: 32.2715),
        PresetCity(nameAr: 'أسيوط', nameEn: 'Asyut', latitude: 27.1783, longitude: 31.1859),
        PresetCity(nameAr: 'الأقصر', nameEn: 'Luxor', latitude: 25.6872, longitude: 32.6396),
        PresetCity(nameAr: 'أسوان', nameEn: 'Aswan', latitude: 24.0889, longitude: 32.8998),
        PresetCity(nameAr: 'شرم الشيخ', nameEn: 'Sharm El Sheikh', latitude: 27.9158, longitude: 34.3300),
        PresetCity(nameAr: 'الغردقة', nameEn: 'Hurghada', latitude: 27.2579, longitude: 33.8116),
        PresetCity(nameAr: 'دمياط', nameEn: 'Damietta', latitude: 31.4175, longitude: 31.8144),
        PresetCity(nameAr: 'الفيوم', nameEn: 'Faiyum', latitude: 29.3084, longitude: 30.8428),
        PresetCity(nameAr: 'سوهاج', nameEn: 'Sohag', latitude: 26.5570, longitude: 31.6948),
        PresetCity(nameAr: 'المنيا', nameEn: 'Minya', latitude: 28.1099, longitude: 30.7503),
      ],
    ),
    PresetCountry(
      code: 'SA',
      nameAr: 'السعودية',
      nameEn: 'Saudi Arabia',
      cities: [
        PresetCity(nameAr: 'الرياض', nameEn: 'Riyadh', latitude: 24.7136, longitude: 46.6753),
        PresetCity(nameAr: 'مكة المكرمة', nameEn: 'Makkah', latitude: 21.4225, longitude: 39.8262),
        PresetCity(nameAr: 'المدينة المنورة', nameEn: 'Madinah', latitude: 24.4672, longitude: 39.6112),
        PresetCity(nameAr: 'جدة', nameEn: 'Jeddah', latitude: 21.4858, longitude: 39.1925),
        PresetCity(nameAr: 'الدمام', nameEn: 'Dammam', latitude: 26.4207, longitude: 50.0888),
        PresetCity(nameAr: 'الخبر', nameEn: 'Khobar', latitude: 26.2172, longitude: 50.1971),
        PresetCity(nameAr: 'الطائف', nameEn: 'Taif', latitude: 21.2703, longitude: 40.4158),
        PresetCity(nameAr: 'أبها', nameEn: 'Abha', latitude: 18.2164, longitude: 42.5053),
        PresetCity(nameAr: 'تبوك', nameEn: 'Tabuk', latitude: 28.3835, longitude: 36.5662),
        PresetCity(nameAr: 'بريدة', nameEn: 'Buraidah', latitude: 26.3260, longitude: 43.9750),
        PresetCity(nameAr: 'حائل', nameEn: 'Hail', latitude: 27.5114, longitude: 41.7208),
        PresetCity(nameAr: 'نجران', nameEn: 'Najran', latitude: 17.4924, longitude: 44.1277),
        PresetCity(nameAr: 'جازان', nameEn: 'Jazan', latitude: 16.8894, longitude: 42.5706),
        PresetCity(nameAr: 'ينبع', nameEn: 'Yanbu', latitude: 24.0232, longitude: 38.1900),
        PresetCity(nameAr: 'الأحساء', nameEn: 'Al Ahsa', latitude: 25.3833, longitude: 49.5833),
      ],
    ),
    PresetCountry(
      code: 'AE',
      nameAr: 'الإمارات',
      nameEn: 'United Arab Emirates',
      cities: [
        PresetCity(nameAr: 'دبي', nameEn: 'Dubai', latitude: 25.2048, longitude: 55.2708),
        PresetCity(nameAr: 'أبو ظبي', nameEn: 'Abu Dhabi', latitude: 24.4539, longitude: 54.3773),
        PresetCity(nameAr: 'الشارقة', nameEn: 'Sharjah', latitude: 25.3463, longitude: 55.4209),
        PresetCity(nameAr: 'عجمان', nameEn: 'Ajman', latitude: 25.4052, longitude: 55.5136),
        PresetCity(nameAr: 'العين', nameEn: 'Al Ain', latitude: 24.1302, longitude: 55.8023),
        PresetCity(nameAr: 'رأس الخيمة', nameEn: 'Ras Al Khaimah', latitude: 25.7895, longitude: 55.9432),
        PresetCity(nameAr: 'الفجيرة', nameEn: 'Fujairah', latitude: 25.1288, longitude: 56.3265),
      ],
    ),
    PresetCountry(
      code: 'KW',
      nameAr: 'الكويت',
      nameEn: 'Kuwait',
      cities: [
        PresetCity(nameAr: 'مدينة الكويت', nameEn: 'Kuwait City', latitude: 29.3759, longitude: 47.9774),
        PresetCity(nameAr: 'حولي', nameEn: 'Hawalli', latitude: 29.3330, longitude: 48.0286),
        PresetCity(nameAr: 'السالمية', nameEn: 'Salmiya', latitude: 29.3340, longitude: 48.0760),
        PresetCity(nameAr: 'الجهراء', nameEn: 'Al Jahra', latitude: 29.3375, longitude: 47.6581),
        PresetCity(nameAr: 'الأحمدي', nameEn: 'Al Ahmadi', latitude: 29.0769, longitude: 48.0838),
      ],
    ),
    PresetCountry(
      code: 'QA',
      nameAr: 'قطر',
      nameEn: 'Qatar',
      cities: [
        PresetCity(nameAr: 'الدوحة', nameEn: 'Doha', latitude: 25.2854, longitude: 51.5310),
        PresetCity(nameAr: 'الوكرة', nameEn: 'Al Wakrah', latitude: 25.1715, longitude: 51.6034),
        PresetCity(nameAr: 'الخور', nameEn: 'Al Khor', latitude: 25.6804, longitude: 51.4969),
        PresetCity(nameAr: 'الريان', nameEn: 'Al Rayyan', latitude: 25.2919, longitude: 51.4244),
      ],
    ),
    PresetCountry(
      code: 'BH',
      nameAr: 'البحرين',
      nameEn: 'Bahrain',
      cities: [
        PresetCity(nameAr: 'المنامة', nameEn: 'Manama', latitude: 26.2285, longitude: 50.5860),
        PresetCity(nameAr: 'المحرق', nameEn: 'Muharraq', latitude: 26.2572, longitude: 50.6119),
        PresetCity(nameAr: 'الرفاع', nameEn: 'Riffa', latitude: 26.1300, longitude: 50.5550),
      ],
    ),
    PresetCountry(
      code: 'OM',
      nameAr: 'عُمان',
      nameEn: 'Oman',
      cities: [
        PresetCity(nameAr: 'مسقط', nameEn: 'Muscat', latitude: 23.5880, longitude: 58.3829),
        PresetCity(nameAr: 'صلالة', nameEn: 'Salalah', latitude: 17.0151, longitude: 54.0924),
        PresetCity(nameAr: 'صحار', nameEn: 'Sohar', latitude: 24.3461, longitude: 56.7075),
        PresetCity(nameAr: 'نزوى', nameEn: 'Nizwa', latitude: 22.9333, longitude: 57.5333),
      ],
    ),
    PresetCountry(
      code: 'JO',
      nameAr: 'الأردن',
      nameEn: 'Jordan',
      cities: [
        PresetCity(nameAr: 'عمّان', nameEn: 'Amman', latitude: 31.9454, longitude: 35.9284),
        PresetCity(nameAr: 'إربد', nameEn: 'Irbid', latitude: 32.5568, longitude: 35.8469),
        PresetCity(nameAr: 'الزرقاء', nameEn: 'Zarqa', latitude: 32.0728, longitude: 36.0880),
        PresetCity(nameAr: 'العقبة', nameEn: 'Aqaba', latitude: 29.5321, longitude: 35.0063),
        PresetCity(nameAr: 'السلط', nameEn: 'Salt', latitude: 32.0392, longitude: 35.7272),
      ],
    ),
    PresetCountry(
      code: 'PS',
      nameAr: 'فلسطين',
      nameEn: 'Palestine',
      cities: [
        PresetCity(nameAr: 'القدس', nameEn: 'Jerusalem', latitude: 31.7683, longitude: 35.2137),
        PresetCity(nameAr: 'غزة', nameEn: 'Gaza', latitude: 31.5017, longitude: 34.4668),
        PresetCity(nameAr: 'رام الله', nameEn: 'Ramallah', latitude: 31.9038, longitude: 35.2034),
        PresetCity(nameAr: 'نابلس', nameEn: 'Nablus', latitude: 32.2211, longitude: 35.2544),
        PresetCity(nameAr: 'الخليل', nameEn: 'Hebron', latitude: 31.5326, longitude: 35.0998),
        PresetCity(nameAr: 'حيفا', nameEn: 'Haifa', latitude: 32.7940, longitude: 34.9896),
        PresetCity(nameAr: 'يافا', nameEn: 'Jaffa', latitude: 32.0504, longitude: 34.7522),
      ],
    ),
    PresetCountry(
      code: 'LB',
      nameAr: 'لبنان',
      nameEn: 'Lebanon',
      cities: [
        PresetCity(nameAr: 'بيروت', nameEn: 'Beirut', latitude: 33.8938, longitude: 35.5018),
        PresetCity(nameAr: 'طرابلس', nameEn: 'Tripoli', latitude: 34.4367, longitude: 35.8497),
        PresetCity(nameAr: 'صيدا', nameEn: 'Sidon', latitude: 33.5571, longitude: 35.3729),
        PresetCity(nameAr: 'صور', nameEn: 'Tyre', latitude: 33.2705, longitude: 35.2038),
      ],
    ),
    PresetCountry(
      code: 'SY',
      nameAr: 'سوريا',
      nameEn: 'Syria',
      cities: [
        PresetCity(nameAr: 'دمشق', nameEn: 'Damascus', latitude: 33.5138, longitude: 36.2765),
        PresetCity(nameAr: 'حلب', nameEn: 'Aleppo', latitude: 36.2021, longitude: 37.1343),
        PresetCity(nameAr: 'حمص', nameEn: 'Homs', latitude: 34.7324, longitude: 36.7137),
        PresetCity(nameAr: 'حماة', nameEn: 'Hama', latitude: 35.1318, longitude: 36.7578),
        PresetCity(nameAr: 'اللاذقية', nameEn: 'Latakia', latitude: 35.5317, longitude: 35.7901),
      ],
    ),
    PresetCountry(
      code: 'IQ',
      nameAr: 'العراق',
      nameEn: 'Iraq',
      cities: [
        PresetCity(nameAr: 'بغداد', nameEn: 'Baghdad', latitude: 33.3152, longitude: 44.3661),
        PresetCity(nameAr: 'البصرة', nameEn: 'Basra', latitude: 30.5085, longitude: 47.7804),
        PresetCity(nameAr: 'الموصل', nameEn: 'Mosul', latitude: 36.3350, longitude: 43.1189),
        PresetCity(nameAr: 'أربيل', nameEn: 'Erbil', latitude: 36.1911, longitude: 44.0092),
        PresetCity(nameAr: 'النجف', nameEn: 'Najaf', latitude: 32.0000, longitude: 44.3360),
        PresetCity(nameAr: 'كربلاء', nameEn: 'Karbala', latitude: 32.6160, longitude: 44.0249),
        PresetCity(nameAr: 'السليمانية', nameEn: 'Sulaymaniyah', latitude: 35.5650, longitude: 45.4329),
      ],
    ),
    PresetCountry(
      code: 'YE',
      nameAr: 'اليمن',
      nameEn: 'Yemen',
      cities: [
        PresetCity(nameAr: 'صنعاء', nameEn: 'Sanaa', latitude: 15.3694, longitude: 44.1910),
        PresetCity(nameAr: 'عدن', nameEn: 'Aden', latitude: 12.7855, longitude: 45.0187),
        PresetCity(nameAr: 'تعز', nameEn: 'Taiz', latitude: 13.5795, longitude: 44.0209),
        PresetCity(nameAr: 'الحديدة', nameEn: 'Al Hudaydah', latitude: 14.7978, longitude: 42.9545),
        PresetCity(nameAr: 'المكلا', nameEn: 'Mukalla', latitude: 14.5425, longitude: 49.1242),
      ],
    ),
    PresetCountry(
      code: 'LY',
      nameAr: 'ليبيا',
      nameEn: 'Libya',
      cities: [
        PresetCity(nameAr: 'طرابلس', nameEn: 'Tripoli', latitude: 32.8872, longitude: 13.1913),
        PresetCity(nameAr: 'بنغازي', nameEn: 'Benghazi', latitude: 32.1194, longitude: 20.0868),
        PresetCity(nameAr: 'مصراتة', nameEn: 'Misrata', latitude: 32.3754, longitude: 15.0925),
        PresetCity(nameAr: 'سبها', nameEn: 'Sabha', latitude: 27.0377, longitude: 14.4283),
      ],
    ),
    PresetCountry(
      code: 'TN',
      nameAr: 'تونس',
      nameEn: 'Tunisia',
      cities: [
        PresetCity(nameAr: 'تونس', nameEn: 'Tunis', latitude: 36.8065, longitude: 10.1815),
        PresetCity(nameAr: 'صفاقس', nameEn: 'Sfax', latitude: 34.7406, longitude: 10.7603),
        PresetCity(nameAr: 'سوسة', nameEn: 'Sousse', latitude: 35.8256, longitude: 10.6411),
        PresetCity(nameAr: 'القيروان', nameEn: 'Kairouan', latitude: 35.6781, longitude: 10.0963),
      ],
    ),
    PresetCountry(
      code: 'DZ',
      nameAr: 'الجزائر',
      nameEn: 'Algeria',
      cities: [
        PresetCity(nameAr: 'الجزائر', nameEn: 'Algiers', latitude: 36.7538, longitude: 3.0588),
        PresetCity(nameAr: 'وهران', nameEn: 'Oran', latitude: 35.6969, longitude: -0.6331),
        PresetCity(nameAr: 'قسنطينة', nameEn: 'Constantine', latitude: 36.3650, longitude: 6.6147),
        PresetCity(nameAr: 'عنابة', nameEn: 'Annaba', latitude: 36.9000, longitude: 7.7667),
        PresetCity(nameAr: 'تلمسان', nameEn: 'Tlemcen', latitude: 34.8783, longitude: -1.3150),
      ],
    ),
    PresetCountry(
      code: 'MA',
      nameAr: 'المغرب',
      nameEn: 'Morocco',
      cities: [
        PresetCity(nameAr: 'الرباط', nameEn: 'Rabat', latitude: 34.0209, longitude: -6.8416),
        PresetCity(nameAr: 'الدار البيضاء', nameEn: 'Casablanca', latitude: 33.5731, longitude: -7.5898),
        PresetCity(nameAr: 'مراكش', nameEn: 'Marrakesh', latitude: 31.6295, longitude: -7.9811),
        PresetCity(nameAr: 'فاس', nameEn: 'Fes', latitude: 34.0181, longitude: -5.0078),
        PresetCity(nameAr: 'طنجة', nameEn: 'Tangier', latitude: 35.7595, longitude: -5.8340),
        PresetCity(nameAr: 'أكادير', nameEn: 'Agadir', latitude: 30.4278, longitude: -9.5981),
      ],
    ),
    PresetCountry(
      code: 'SD',
      nameAr: 'السودان',
      nameEn: 'Sudan',
      cities: [
        PresetCity(nameAr: 'الخرطوم', nameEn: 'Khartoum', latitude: 15.5007, longitude: 32.5599),
        PresetCity(nameAr: 'أم درمان', nameEn: 'Omdurman', latitude: 15.6445, longitude: 32.4777),
        PresetCity(nameAr: 'بورتسودان', nameEn: 'Port Sudan', latitude: 19.6158, longitude: 37.2164),
        PresetCity(nameAr: 'ود مدني', nameEn: 'Wad Madani', latitude: 14.4012, longitude: 33.5199),
      ],
    ),
    PresetCountry(
      code: 'MR',
      nameAr: 'موريتانيا',
      nameEn: 'Mauritania',
      cities: [
        PresetCity(nameAr: 'نواكشوط', nameEn: 'Nouakchott', latitude: 18.0735, longitude: -15.9582),
        PresetCity(nameAr: 'نواذيبو', nameEn: 'Nouadhibou', latitude: 20.9333, longitude: -17.0333),
      ],
    ),
    PresetCountry(
      code: 'SO',
      nameAr: 'الصومال',
      nameEn: 'Somalia',
      cities: [
        PresetCity(nameAr: 'مقديشو', nameEn: 'Mogadishu', latitude: 2.0469, longitude: 45.3182),
        PresetCity(nameAr: 'هرجيسا', nameEn: 'Hargeisa', latitude: 9.5624, longitude: 44.0770),
      ],
    ),
    PresetCountry(
      code: 'DJ',
      nameAr: 'جيبوتي',
      nameEn: 'Djibouti',
      cities: [
        PresetCity(nameAr: 'جيبوتي', nameEn: 'Djibouti City', latitude: 11.5721, longitude: 43.1456),
      ],
    ),
    PresetCountry(
      code: 'KM',
      nameAr: 'جزر القمر',
      nameEn: 'Comoros',
      cities: [
        PresetCity(nameAr: 'موروني', nameEn: 'Moroni', latitude: -11.7172, longitude: 43.2473),
      ],
    ),

    // ==================== Asia ====================
    PresetCountry(
      code: 'TR',
      nameAr: 'تركيا',
      nameEn: 'Turkey',
      cities: [
        PresetCity(nameAr: 'إسطنبول', nameEn: 'Istanbul', latitude: 41.0082, longitude: 28.9784),
        PresetCity(nameAr: 'أنقرة', nameEn: 'Ankara', latitude: 39.9334, longitude: 32.8597),
        PresetCity(nameAr: 'إزمير', nameEn: 'Izmir', latitude: 38.4237, longitude: 27.1428),
        PresetCity(nameAr: 'بورصة', nameEn: 'Bursa', latitude: 40.1885, longitude: 29.0610),
        PresetCity(nameAr: 'أنطاليا', nameEn: 'Antalya', latitude: 36.8969, longitude: 30.7133),
        PresetCity(nameAr: 'قونية', nameEn: 'Konya', latitude: 37.8746, longitude: 32.4932),
      ],
    ),
    PresetCountry(
      code: 'PK',
      nameAr: 'باكستان',
      nameEn: 'Pakistan',
      cities: [
        PresetCity(nameAr: 'إسلام آباد', nameEn: 'Islamabad', latitude: 33.6844, longitude: 73.0479),
        PresetCity(nameAr: 'كراتشي', nameEn: 'Karachi', latitude: 24.8607, longitude: 67.0011),
        PresetCity(nameAr: 'لاهور', nameEn: 'Lahore', latitude: 31.5204, longitude: 74.3587),
        PresetCity(nameAr: 'فيصل آباد', nameEn: 'Faisalabad', latitude: 31.4504, longitude: 73.1350),
        PresetCity(nameAr: 'بيشاور', nameEn: 'Peshawar', latitude: 34.0151, longitude: 71.5249),
      ],
    ),
    PresetCountry(
      code: 'IN',
      nameAr: 'الهند',
      nameEn: 'India',
      cities: [
        PresetCity(nameAr: 'نيودلهي', nameEn: 'New Delhi', latitude: 28.6139, longitude: 77.2090),
        PresetCity(nameAr: 'مومباي', nameEn: 'Mumbai', latitude: 19.0760, longitude: 72.8777),
        PresetCity(nameAr: 'حيدر آباد', nameEn: 'Hyderabad', latitude: 17.3850, longitude: 78.4867),
        PresetCity(nameAr: 'بنغالور', nameEn: 'Bengaluru', latitude: 12.9716, longitude: 77.5946),
        PresetCity(nameAr: 'كولكاتا', nameEn: 'Kolkata', latitude: 22.5726, longitude: 88.3639),
        PresetCity(nameAr: 'لكناو', nameEn: 'Lucknow', latitude: 26.8467, longitude: 80.9462),
      ],
    ),
    PresetCountry(
      code: 'BD',
      nameAr: 'بنغلاديش',
      nameEn: 'Bangladesh',
      cities: [
        PresetCity(nameAr: 'دكا', nameEn: 'Dhaka', latitude: 23.8103, longitude: 90.4125),
        PresetCity(nameAr: 'شيتاغونغ', nameEn: 'Chittagong', latitude: 22.3569, longitude: 91.7832),
        PresetCity(nameAr: 'سيلهيت', nameEn: 'Sylhet', latitude: 24.8949, longitude: 91.8687),
      ],
    ),
    PresetCountry(
      code: 'ID',
      nameAr: 'إندونيسيا',
      nameEn: 'Indonesia',
      cities: [
        PresetCity(nameAr: 'جاكرتا', nameEn: 'Jakarta', latitude: -6.2088, longitude: 106.8456),
        PresetCity(nameAr: 'سورابايا', nameEn: 'Surabaya', latitude: -7.2575, longitude: 112.7521),
        PresetCity(nameAr: 'باندونغ', nameEn: 'Bandung', latitude: -6.9175, longitude: 107.6191),
        PresetCity(nameAr: 'ميدان', nameEn: 'Medan', latitude: 3.5952, longitude: 98.6722),
        PresetCity(nameAr: 'ماكاسار', nameEn: 'Makassar', latitude: -5.1477, longitude: 119.4327),
      ],
    ),
    PresetCountry(
      code: 'MY',
      nameAr: 'ماليزيا',
      nameEn: 'Malaysia',
      cities: [
        PresetCity(nameAr: 'كوالالمبور', nameEn: 'Kuala Lumpur', latitude: 3.1390, longitude: 101.6869),
        PresetCity(nameAr: 'بينانغ', nameEn: 'Penang', latitude: 5.4141, longitude: 100.3288),
        PresetCity(nameAr: 'جوهور باهرو', nameEn: 'Johor Bahru', latitude: 1.4927, longitude: 103.7414),
        PresetCity(nameAr: 'كوتا كينابالو', nameEn: 'Kota Kinabalu', latitude: 5.9804, longitude: 116.0735),
      ],
    ),
    PresetCountry(
      code: 'SG',
      nameAr: 'سنغافورة',
      nameEn: 'Singapore',
      cities: [
        PresetCity(nameAr: 'سنغافورة', nameEn: 'Singapore', latitude: 1.3521, longitude: 103.8198),
      ],
    ),
    PresetCountry(
      code: 'BN',
      nameAr: 'بروناي',
      nameEn: 'Brunei',
      cities: [
        PresetCity(nameAr: 'بندر سري بكاوان', nameEn: 'Bandar Seri Begawan', latitude: 4.9031, longitude: 114.9398),
      ],
    ),
    PresetCountry(
      code: 'IR',
      nameAr: 'إيران',
      nameEn: 'Iran',
      cities: [
        PresetCity(nameAr: 'طهران', nameEn: 'Tehran', latitude: 35.6892, longitude: 51.3890),
        PresetCity(nameAr: 'مشهد', nameEn: 'Mashhad', latitude: 36.2605, longitude: 59.6168),
        PresetCity(nameAr: 'أصفهان', nameEn: 'Isfahan', latitude: 32.6539, longitude: 51.6660),
        PresetCity(nameAr: 'شيراز', nameEn: 'Shiraz', latitude: 29.5918, longitude: 52.5837),
      ],
    ),
    PresetCountry(
      code: 'AF',
      nameAr: 'أفغانستان',
      nameEn: 'Afghanistan',
      cities: [
        PresetCity(nameAr: 'كابول', nameEn: 'Kabul', latitude: 34.5553, longitude: 69.2075),
        PresetCity(nameAr: 'قندهار', nameEn: 'Kandahar', latitude: 31.6289, longitude: 65.7372),
        PresetCity(nameAr: 'هرات', nameEn: 'Herat', latitude: 34.3529, longitude: 62.2040),
      ],
    ),
    PresetCountry(
      code: 'AZ',
      nameAr: 'أذربيجان',
      nameEn: 'Azerbaijan',
      cities: [
        PresetCity(nameAr: 'باكو', nameEn: 'Baku', latitude: 40.4093, longitude: 49.8671),
      ],
    ),
    PresetCountry(
      code: 'KZ',
      nameAr: 'كازاخستان',
      nameEn: 'Kazakhstan',
      cities: [
        PresetCity(nameAr: 'أستانا', nameEn: 'Astana', latitude: 51.1694, longitude: 71.4491),
        PresetCity(nameAr: 'ألماتي', nameEn: 'Almaty', latitude: 43.2220, longitude: 76.8512),
      ],
    ),
    PresetCountry(
      code: 'UZ',
      nameAr: 'أوزبكستان',
      nameEn: 'Uzbekistan',
      cities: [
        PresetCity(nameAr: 'طشقند', nameEn: 'Tashkent', latitude: 41.2995, longitude: 69.2401),
        PresetCity(nameAr: 'سمرقند', nameEn: 'Samarkand', latitude: 39.6542, longitude: 66.9597),
        PresetCity(nameAr: 'بخارى', nameEn: 'Bukhara', latitude: 39.7681, longitude: 64.4556),
      ],
    ),
    PresetCountry(
      code: 'KG',
      nameAr: 'قيرغيزستان',
      nameEn: 'Kyrgyzstan',
      cities: [
        PresetCity(nameAr: 'بيشكيك', nameEn: 'Bishkek', latitude: 42.8746, longitude: 74.5698),
      ],
    ),
    PresetCountry(
      code: 'TJ',
      nameAr: 'طاجيكستان',
      nameEn: 'Tajikistan',
      cities: [
        PresetCity(nameAr: 'دوشنبه', nameEn: 'Dushanbe', latitude: 38.5598, longitude: 68.7870),
      ],
    ),
    PresetCountry(
      code: 'TM',
      nameAr: 'تركمانستان',
      nameEn: 'Turkmenistan',
      cities: [
        PresetCity(nameAr: 'عشق آباد', nameEn: 'Ashgabat', latitude: 37.9601, longitude: 58.3261),
      ],
    ),
    PresetCountry(
      code: 'MV',
      nameAr: 'المالديف',
      nameEn: 'Maldives',
      cities: [
        PresetCity(nameAr: 'ماليه', nameEn: 'Male', latitude: 4.1755, longitude: 73.5093),
      ],
    ),
    PresetCountry(
      code: 'LK',
      nameAr: 'سريلانكا',
      nameEn: 'Sri Lanka',
      cities: [
        PresetCity(nameAr: 'كولومبو', nameEn: 'Colombo', latitude: 6.9271, longitude: 79.8612),
      ],
    ),
    PresetCountry(
      code: 'NP',
      nameAr: 'نيبال',
      nameEn: 'Nepal',
      cities: [
        PresetCity(nameAr: 'كاتماندو', nameEn: 'Kathmandu', latitude: 27.7172, longitude: 85.3240),
      ],
    ),
    PresetCountry(
      code: 'TH',
      nameAr: 'تايلاند',
      nameEn: 'Thailand',
      cities: [
        PresetCity(nameAr: 'بانكوك', nameEn: 'Bangkok', latitude: 13.7563, longitude: 100.5018),
        PresetCity(nameAr: 'بوكيت', nameEn: 'Phuket', latitude: 7.8804, longitude: 98.3923),
      ],
    ),
    PresetCountry(
      code: 'PH',
      nameAr: 'الفلبين',
      nameEn: 'Philippines',
      cities: [
        PresetCity(nameAr: 'مانيلا', nameEn: 'Manila', latitude: 14.5995, longitude: 120.9842),
        PresetCity(nameAr: 'دافاو', nameEn: 'Davao', latitude: 7.1907, longitude: 125.4553),
      ],
    ),
    PresetCountry(
      code: 'CN',
      nameAr: 'الصين',
      nameEn: 'China',
      cities: [
        PresetCity(nameAr: 'بكين', nameEn: 'Beijing', latitude: 39.9042, longitude: 116.4074),
        PresetCity(nameAr: 'شنغهاي', nameEn: 'Shanghai', latitude: 31.2304, longitude: 121.4737),
        PresetCity(nameAr: 'قوانغتشو', nameEn: 'Guangzhou', latitude: 23.1291, longitude: 113.2644),
        PresetCity(nameAr: 'أورومتشي', nameEn: 'Urumqi', latitude: 43.8256, longitude: 87.6168),
      ],
    ),
    PresetCountry(
      code: 'JP',
      nameAr: 'اليابان',
      nameEn: 'Japan',
      cities: [
        PresetCity(nameAr: 'طوكيو', nameEn: 'Tokyo', latitude: 35.6762, longitude: 139.6503),
        PresetCity(nameAr: 'أوساكا', nameEn: 'Osaka', latitude: 34.6937, longitude: 135.5023),
      ],
    ),
    PresetCountry(
      code: 'KR',
      nameAr: 'كوريا الجنوبية',
      nameEn: 'South Korea',
      cities: [
        PresetCity(nameAr: 'سيول', nameEn: 'Seoul', latitude: 37.5665, longitude: 126.9780),
        PresetCity(nameAr: 'بوسان', nameEn: 'Busan', latitude: 35.1796, longitude: 129.0756),
      ],
    ),
    PresetCountry(
      code: 'VN',
      nameAr: 'فيتنام',
      nameEn: 'Vietnam',
      cities: [
        PresetCity(nameAr: 'هانوي', nameEn: 'Hanoi', latitude: 21.0278, longitude: 105.8342),
        PresetCity(nameAr: 'هو تشي منه', nameEn: 'Ho Chi Minh City', latitude: 10.8231, longitude: 106.6297),
      ],
    ),
    PresetCountry(
      code: 'CY',
      nameAr: 'قبرص',
      nameEn: 'Cyprus',
      cities: [
        PresetCity(nameAr: 'نيقوسيا', nameEn: 'Nicosia', latitude: 35.1856, longitude: 33.3823),
        PresetCity(nameAr: 'ليماسول', nameEn: 'Limassol', latitude: 34.7071, longitude: 33.0226),
      ],
    ),
    PresetCountry(
      code: 'GE',
      nameAr: 'جورجيا',
      nameEn: 'Georgia',
      cities: [
        PresetCity(nameAr: 'تبليسي', nameEn: 'Tbilisi', latitude: 41.7151, longitude: 44.8271),
      ],
    ),

    // ==================== Europe ====================
    PresetCountry(
      code: 'GB',
      nameAr: 'المملكة المتحدة',
      nameEn: 'United Kingdom',
      cities: [
        PresetCity(nameAr: 'لندن', nameEn: 'London', latitude: 51.5074, longitude: -0.1278),
        PresetCity(nameAr: 'برمنغهام', nameEn: 'Birmingham', latitude: 52.4862, longitude: -1.8904),
        PresetCity(nameAr: 'مانشستر', nameEn: 'Manchester', latitude: 53.4808, longitude: -2.2426),
        PresetCity(nameAr: 'ليدز', nameEn: 'Leeds', latitude: 53.8008, longitude: -1.5491),
        PresetCity(nameAr: 'غلاسكو', nameEn: 'Glasgow', latitude: 55.8642, longitude: -4.2518),
        PresetCity(nameAr: 'ليفربول', nameEn: 'Liverpool', latitude: 53.4084, longitude: -2.9916),
        PresetCity(nameAr: 'إدنبرة', nameEn: 'Edinburgh', latitude: 55.9533, longitude: -3.1883),
      ],
    ),
    PresetCountry(
      code: 'FR',
      nameAr: 'فرنسا',
      nameEn: 'France',
      cities: [
        PresetCity(nameAr: 'باريس', nameEn: 'Paris', latitude: 48.8566, longitude: 2.3522),
        PresetCity(nameAr: 'مرسيليا', nameEn: 'Marseille', latitude: 43.2965, longitude: 5.3698),
        PresetCity(nameAr: 'ليون', nameEn: 'Lyon', latitude: 45.7640, longitude: 4.8357),
        PresetCity(nameAr: 'تولوز', nameEn: 'Toulouse', latitude: 43.6047, longitude: 1.4442),
        PresetCity(nameAr: 'ليل', nameEn: 'Lille', latitude: 50.6292, longitude: 3.0573),
        PresetCity(nameAr: 'نيس', nameEn: 'Nice', latitude: 43.7102, longitude: 7.2620),
      ],
    ),
    PresetCountry(
      code: 'DE',
      nameAr: 'ألمانيا',
      nameEn: 'Germany',
      cities: [
        PresetCity(nameAr: 'برلين', nameEn: 'Berlin', latitude: 52.5200, longitude: 13.4050),
        PresetCity(nameAr: 'ميونخ', nameEn: 'Munich', latitude: 48.1351, longitude: 11.5820),
        PresetCity(nameAr: 'فرانكفورت', nameEn: 'Frankfurt', latitude: 50.1109, longitude: 8.6821),
        PresetCity(nameAr: 'هامبورغ', nameEn: 'Hamburg', latitude: 53.5511, longitude: 9.9937),
        PresetCity(nameAr: 'كولونيا', nameEn: 'Cologne', latitude: 50.9375, longitude: 6.9603),
        PresetCity(nameAr: 'شتوتغارت', nameEn: 'Stuttgart', latitude: 48.7758, longitude: 9.1829),
        PresetCity(nameAr: 'دوسلدورف', nameEn: 'Dusseldorf', latitude: 51.2277, longitude: 6.7735),
      ],
    ),
    PresetCountry(
      code: 'ES',
      nameAr: 'إسبانيا',
      nameEn: 'Spain',
      cities: [
        PresetCity(nameAr: 'مدريد', nameEn: 'Madrid', latitude: 40.4168, longitude: -3.7038),
        PresetCity(nameAr: 'برشلونة', nameEn: 'Barcelona', latitude: 41.3874, longitude: 2.1686),
        PresetCity(nameAr: 'إشبيلية', nameEn: 'Seville', latitude: 37.3891, longitude: -5.9845),
        PresetCity(nameAr: 'فالنسيا', nameEn: 'Valencia', latitude: 39.4699, longitude: -0.3763),
        PresetCity(nameAr: 'غرناطة', nameEn: 'Granada', latitude: 37.1773, longitude: -3.5986),
        PresetCity(nameAr: 'قرطبة', nameEn: 'Cordoba', latitude: 37.8882, longitude: -4.7794),
      ],
    ),
    PresetCountry(
      code: 'IT',
      nameAr: 'إيطاليا',
      nameEn: 'Italy',
      cities: [
        PresetCity(nameAr: 'روما', nameEn: 'Rome', latitude: 41.9028, longitude: 12.4964),
        PresetCity(nameAr: 'ميلانو', nameEn: 'Milan', latitude: 45.4642, longitude: 9.1900),
        PresetCity(nameAr: 'نابولي', nameEn: 'Naples', latitude: 40.8518, longitude: 14.2681),
        PresetCity(nameAr: 'تورينو', nameEn: 'Turin', latitude: 45.0703, longitude: 7.6869),
        PresetCity(nameAr: 'البندقية', nameEn: 'Venice', latitude: 45.4408, longitude: 12.3155),
      ],
    ),
    PresetCountry(
      code: 'NL',
      nameAr: 'هولندا',
      nameEn: 'Netherlands',
      cities: [
        PresetCity(nameAr: 'أمستردام', nameEn: 'Amsterdam', latitude: 52.3676, longitude: 4.9041),
        PresetCity(nameAr: 'روتردام', nameEn: 'Rotterdam', latitude: 51.9244, longitude: 4.4777),
        PresetCity(nameAr: 'لاهاي', nameEn: 'The Hague', latitude: 52.0705, longitude: 4.3007),
        PresetCity(nameAr: 'أوتريخت', nameEn: 'Utrecht', latitude: 52.0907, longitude: 5.1214),
      ],
    ),
    PresetCountry(
      code: 'BE',
      nameAr: 'بلجيكا',
      nameEn: 'Belgium',
      cities: [
        PresetCity(nameAr: 'بروكسل', nameEn: 'Brussels', latitude: 50.8503, longitude: 4.3517),
        PresetCity(nameAr: 'أنتويرب', nameEn: 'Antwerp', latitude: 51.2194, longitude: 4.4025),
        PresetCity(nameAr: 'غنت', nameEn: 'Ghent', latitude: 51.0543, longitude: 3.7174),
      ],
    ),
    PresetCountry(
      code: 'SE',
      nameAr: 'السويد',
      nameEn: 'Sweden',
      cities: [
        PresetCity(nameAr: 'ستوكهولم', nameEn: 'Stockholm', latitude: 59.3293, longitude: 18.0686),
        PresetCity(nameAr: 'غوتنبرغ', nameEn: 'Gothenburg', latitude: 57.7089, longitude: 11.9746),
        PresetCity(nameAr: 'مالمو', nameEn: 'Malmo', latitude: 55.6050, longitude: 13.0038),
      ],
    ),
    PresetCountry(
      code: 'NO',
      nameAr: 'النرويج',
      nameEn: 'Norway',
      cities: [
        PresetCity(nameAr: 'أوسلو', nameEn: 'Oslo', latitude: 59.9139, longitude: 10.7522),
        PresetCity(nameAr: 'برغن', nameEn: 'Bergen', latitude: 60.3913, longitude: 5.3221),
      ],
    ),
    PresetCountry(
      code: 'DK',
      nameAr: 'الدنمارك',
      nameEn: 'Denmark',
      cities: [
        PresetCity(nameAr: 'كوبنهاغن', nameEn: 'Copenhagen', latitude: 55.6761, longitude: 12.5683),
        PresetCity(nameAr: 'آرهوس', nameEn: 'Aarhus', latitude: 56.1629, longitude: 10.2039),
      ],
    ),
    PresetCountry(
      code: 'FI',
      nameAr: 'فنلندا',
      nameEn: 'Finland',
      cities: [
        PresetCity(nameAr: 'هلسنكي', nameEn: 'Helsinki', latitude: 60.1699, longitude: 24.9384),
      ],
    ),
    PresetCountry(
      code: 'AT',
      nameAr: 'النمسا',
      nameEn: 'Austria',
      cities: [
        PresetCity(nameAr: 'فيينا', nameEn: 'Vienna', latitude: 48.2082, longitude: 16.3738),
        PresetCity(nameAr: 'غراتس', nameEn: 'Graz', latitude: 47.0707, longitude: 15.4395),
      ],
    ),
    PresetCountry(
      code: 'CH',
      nameAr: 'سويسرا',
      nameEn: 'Switzerland',
      cities: [
        PresetCity(nameAr: 'زيورخ', nameEn: 'Zurich', latitude: 47.3769, longitude: 8.5417),
        PresetCity(nameAr: 'جنيف', nameEn: 'Geneva', latitude: 46.2044, longitude: 6.1432),
        PresetCity(nameAr: 'برن', nameEn: 'Bern', latitude: 46.9480, longitude: 7.4474),
      ],
    ),
    PresetCountry(
      code: 'RU',
      nameAr: 'روسيا',
      nameEn: 'Russia',
      cities: [
        PresetCity(nameAr: 'موسكو', nameEn: 'Moscow', latitude: 55.7558, longitude: 37.6173),
        PresetCity(nameAr: 'سانت بطرسبرغ', nameEn: 'Saint Petersburg', latitude: 59.9311, longitude: 30.3609),
        PresetCity(nameAr: 'قازان', nameEn: 'Kazan', latitude: 55.7961, longitude: 49.1064),
        PresetCity(nameAr: 'غروزني', nameEn: 'Grozny', latitude: 43.3189, longitude: 45.6981),
      ],
    ),
    PresetCountry(
      code: 'UA',
      nameAr: 'أوكرانيا',
      nameEn: 'Ukraine',
      cities: [
        PresetCity(nameAr: 'كييف', nameEn: 'Kyiv', latitude: 50.4501, longitude: 30.5234),
        PresetCity(nameAr: 'خاركيف', nameEn: 'Kharkiv', latitude: 49.9935, longitude: 36.2304),
      ],
    ),
    PresetCountry(
      code: 'PL',
      nameAr: 'بولندا',
      nameEn: 'Poland',
      cities: [
        PresetCity(nameAr: 'وارسو', nameEn: 'Warsaw', latitude: 52.2297, longitude: 21.0122),
        PresetCity(nameAr: 'كراكوف', nameEn: 'Krakow', latitude: 50.0647, longitude: 19.9450),
      ],
    ),
    PresetCountry(
      code: 'GR',
      nameAr: 'اليونان',
      nameEn: 'Greece',
      cities: [
        PresetCity(nameAr: 'أثينا', nameEn: 'Athens', latitude: 37.9838, longitude: 23.7275),
        PresetCity(nameAr: 'سالونيك', nameEn: 'Thessaloniki', latitude: 40.6401, longitude: 22.9444),
      ],
    ),
    PresetCountry(
      code: 'PT',
      nameAr: 'البرتغال',
      nameEn: 'Portugal',
      cities: [
        PresetCity(nameAr: 'لشبونة', nameEn: 'Lisbon', latitude: 38.7223, longitude: -9.1393),
        PresetCity(nameAr: 'بورتو', nameEn: 'Porto', latitude: 41.1579, longitude: -8.6291),
      ],
    ),
    PresetCountry(
      code: 'IE',
      nameAr: 'أيرلندا',
      nameEn: 'Ireland',
      cities: [
        PresetCity(nameAr: 'دبلن', nameEn: 'Dublin', latitude: 53.3498, longitude: -6.2603),
        PresetCity(nameAr: 'كورك', nameEn: 'Cork', latitude: 51.8985, longitude: -8.4756),
      ],
    ),
    PresetCountry(
      code: 'BA',
      nameAr: 'البوسنة والهرسك',
      nameEn: 'Bosnia and Herzegovina',
      cities: [
        PresetCity(nameAr: 'سراييفو', nameEn: 'Sarajevo', latitude: 43.8563, longitude: 18.4131),
        PresetCity(nameAr: 'موستار', nameEn: 'Mostar', latitude: 43.3438, longitude: 17.8078),
      ],
    ),
    PresetCountry(
      code: 'AL',
      nameAr: 'ألبانيا',
      nameEn: 'Albania',
      cities: [
        PresetCity(nameAr: 'تيرانا', nameEn: 'Tirana', latitude: 41.3275, longitude: 19.8187),
      ],
    ),
    PresetCountry(
      code: 'XK',
      nameAr: 'كوسوفو',
      nameEn: 'Kosovo',
      cities: [
        PresetCity(nameAr: 'بريشتينا', nameEn: 'Pristina', latitude: 42.6629, longitude: 21.1655),
      ],
    ),
    PresetCountry(
      code: 'MK',
      nameAr: 'مقدونيا الشمالية',
      nameEn: 'North Macedonia',
      cities: [
        PresetCity(nameAr: 'إسكوبية', nameEn: 'Skopje', latitude: 41.9973, longitude: 21.4280),
      ],
    ),
    PresetCountry(
      code: 'RS',
      nameAr: 'صربيا',
      nameEn: 'Serbia',
      cities: [
        PresetCity(nameAr: 'بلغراد', nameEn: 'Belgrade', latitude: 44.7866, longitude: 20.4489),
      ],
    ),
    PresetCountry(
      code: 'RO',
      nameAr: 'رومانيا',
      nameEn: 'Romania',
      cities: [
        PresetCity(nameAr: 'بوخارست', nameEn: 'Bucharest', latitude: 44.4268, longitude: 26.1025),
      ],
    ),
    PresetCountry(
      code: 'BG',
      nameAr: 'بلغاريا',
      nameEn: 'Bulgaria',
      cities: [
        PresetCity(nameAr: 'صوفيا', nameEn: 'Sofia', latitude: 42.6977, longitude: 23.3219),
      ],
    ),
    PresetCountry(
      code: 'CZ',
      nameAr: 'التشيك',
      nameEn: 'Czechia',
      cities: [
        PresetCity(nameAr: 'براغ', nameEn: 'Prague', latitude: 50.0755, longitude: 14.4378),
      ],
    ),
    PresetCountry(
      code: 'HU',
      nameAr: 'المجر',
      nameEn: 'Hungary',
      cities: [
        PresetCity(nameAr: 'بودابست', nameEn: 'Budapest', latitude: 47.4979, longitude: 19.0402),
      ],
    ),

    // ==================== Americas ====================
    PresetCountry(
      code: 'US',
      nameAr: 'الولايات المتحدة',
      nameEn: 'United States',
      cities: [
        PresetCity(nameAr: 'نيويورك', nameEn: 'New York', latitude: 40.7128, longitude: -74.0060),
        PresetCity(nameAr: 'واشنطن', nameEn: 'Washington, D.C.', latitude: 38.9072, longitude: -77.0369),
        PresetCity(nameAr: 'شيكاغو', nameEn: 'Chicago', latitude: 41.8781, longitude: -87.6298),
        PresetCity(nameAr: 'لوس أنجلوس', nameEn: 'Los Angeles', latitude: 34.0522, longitude: -118.2437),
        PresetCity(nameAr: 'هيوستن', nameEn: 'Houston', latitude: 29.7604, longitude: -95.3698),
        PresetCity(nameAr: 'دالاس', nameEn: 'Dallas', latitude: 32.7767, longitude: -96.7970),
        PresetCity(nameAr: 'ديترويت', nameEn: 'Detroit', latitude: 42.3314, longitude: -83.0458),
        PresetCity(nameAr: 'ميامي', nameEn: 'Miami', latitude: 25.7617, longitude: -80.1918),
        PresetCity(nameAr: 'بوسطن', nameEn: 'Boston', latitude: 42.3601, longitude: -71.0589),
        PresetCity(nameAr: 'سياتل', nameEn: 'Seattle', latitude: 47.6062, longitude: -122.3321),
        PresetCity(nameAr: 'أتلانتا', nameEn: 'Atlanta', latitude: 33.7490, longitude: -84.3880),
        PresetCity(nameAr: 'سان فرانسيسكو', nameEn: 'San Francisco', latitude: 37.7749, longitude: -122.4194),
        PresetCity(nameAr: 'فيلادلفيا', nameEn: 'Philadelphia', latitude: 39.9526, longitude: -75.1652),
      ],
    ),
    PresetCountry(
      code: 'CA',
      nameAr: 'كندا',
      nameEn: 'Canada',
      cities: [
        PresetCity(nameAr: 'تورونتو', nameEn: 'Toronto', latitude: 43.6532, longitude: -79.3832),
        PresetCity(nameAr: 'مونتريال', nameEn: 'Montreal', latitude: 45.5017, longitude: -73.5673),
        PresetCity(nameAr: 'أوتاوا', nameEn: 'Ottawa', latitude: 45.4215, longitude: -75.6972),
        PresetCity(nameAr: 'فانكوفر', nameEn: 'Vancouver', latitude: 49.2827, longitude: -123.1207),
        PresetCity(nameAr: 'كالغاري', nameEn: 'Calgary', latitude: 51.0447, longitude: -114.0719),
        PresetCity(nameAr: 'إدمونتون', nameEn: 'Edmonton', latitude: 53.5461, longitude: -113.4938),
      ],
    ),
    PresetCountry(
      code: 'MX',
      nameAr: 'المكسيك',
      nameEn: 'Mexico',
      cities: [
        PresetCity(nameAr: 'مكسيكو سيتي', nameEn: 'Mexico City', latitude: 19.4326, longitude: -99.1332),
        PresetCity(nameAr: 'مونتيري', nameEn: 'Monterrey', latitude: 25.6866, longitude: -100.3161),
      ],
    ),
    PresetCountry(
      code: 'BR',
      nameAr: 'البرازيل',
      nameEn: 'Brazil',
      cities: [
        PresetCity(nameAr: 'ساو باولو', nameEn: 'Sao Paulo', latitude: -23.5505, longitude: -46.6333),
        PresetCity(nameAr: 'ريو دي جانيرو', nameEn: 'Rio de Janeiro', latitude: -22.9068, longitude: -43.1729),
        PresetCity(nameAr: 'برازيليا', nameEn: 'Brasilia', latitude: -15.8267, longitude: -47.9218),
      ],
    ),
    PresetCountry(
      code: 'AR',
      nameAr: 'الأرجنتين',
      nameEn: 'Argentina',
      cities: [
        PresetCity(nameAr: 'بوينس آيرس', nameEn: 'Buenos Aires', latitude: -34.6037, longitude: -58.3816),
      ],
    ),
    PresetCountry(
      code: 'CO',
      nameAr: 'كولومبيا',
      nameEn: 'Colombia',
      cities: [
        PresetCity(nameAr: 'بوغوتا', nameEn: 'Bogota', latitude: 4.7110, longitude: -74.0721),
      ],
    ),
    PresetCountry(
      code: 'CL',
      nameAr: 'تشيلي',
      nameEn: 'Chile',
      cities: [
        PresetCity(nameAr: 'سانتياغو', nameEn: 'Santiago', latitude: -33.4489, longitude: -70.6693),
      ],
    ),
    PresetCountry(
      code: 'PE',
      nameAr: 'بيرو',
      nameEn: 'Peru',
      cities: [
        PresetCity(nameAr: 'ليما', nameEn: 'Lima', latitude: -12.0464, longitude: -77.0428),
      ],
    ),
    PresetCountry(
      code: 'VE',
      nameAr: 'فنزويلا',
      nameEn: 'Venezuela',
      cities: [
        PresetCity(nameAr: 'كاراكاس', nameEn: 'Caracas', latitude: 10.4806, longitude: -66.9036),
      ],
    ),

    // ==================== Sub-Saharan Africa ====================
    PresetCountry(
      code: 'NG',
      nameAr: 'نيجيريا',
      nameEn: 'Nigeria',
      cities: [
        PresetCity(nameAr: 'لاغوس', nameEn: 'Lagos', latitude: 6.5244, longitude: 3.3792),
        PresetCity(nameAr: 'أبوجا', nameEn: 'Abuja', latitude: 9.0765, longitude: 7.3986),
        PresetCity(nameAr: 'كانو', nameEn: 'Kano', latitude: 12.0022, longitude: 8.5920),
      ],
    ),
    PresetCountry(
      code: 'ZA',
      nameAr: 'جنوب أفريقيا',
      nameEn: 'South Africa',
      cities: [
        PresetCity(nameAr: 'جوهانسبرغ', nameEn: 'Johannesburg', latitude: -26.2041, longitude: 28.0473),
        PresetCity(nameAr: 'كيب تاون', nameEn: 'Cape Town', latitude: -33.9249, longitude: 18.4241),
        PresetCity(nameAr: 'ديربان', nameEn: 'Durban', latitude: -29.8587, longitude: 31.0218),
      ],
    ),
    PresetCountry(
      code: 'KE',
      nameAr: 'كينيا',
      nameEn: 'Kenya',
      cities: [
        PresetCity(nameAr: 'نيروبي', nameEn: 'Nairobi', latitude: -1.2921, longitude: 36.8219),
        PresetCity(nameAr: 'مومباسا', nameEn: 'Mombasa', latitude: -4.0435, longitude: 39.6682),
      ],
    ),
    PresetCountry(
      code: 'ET',
      nameAr: 'إثيوبيا',
      nameEn: 'Ethiopia',
      cities: [
        PresetCity(nameAr: 'أديس أبابا', nameEn: 'Addis Ababa', latitude: 9.0320, longitude: 38.7469),
      ],
    ),
    PresetCountry(
      code: 'SN',
      nameAr: 'السنغال',
      nameEn: 'Senegal',
      cities: [
        PresetCity(nameAr: 'داكار', nameEn: 'Dakar', latitude: 14.7167, longitude: -17.4677),
      ],
    ),
    PresetCountry(
      code: 'GH',
      nameAr: 'غانا',
      nameEn: 'Ghana',
      cities: [
        PresetCity(nameAr: 'أكرا', nameEn: 'Accra', latitude: 5.6037, longitude: -0.1870),
      ],
    ),
    PresetCountry(
      code: 'TZ',
      nameAr: 'تنزانيا',
      nameEn: 'Tanzania',
      cities: [
        PresetCity(nameAr: 'دار السلام', nameEn: 'Dar es Salaam', latitude: -6.7924, longitude: 39.2083),
        PresetCity(nameAr: 'زنجبار', nameEn: 'Zanzibar', latitude: -6.1659, longitude: 39.2026),
      ],
    ),
    PresetCountry(
      code: 'UG',
      nameAr: 'أوغندا',
      nameEn: 'Uganda',
      cities: [
        PresetCity(nameAr: 'كمبالا', nameEn: 'Kampala', latitude: 0.3476, longitude: 32.5825),
      ],
    ),
    PresetCountry(
      code: 'ML',
      nameAr: 'مالي',
      nameEn: 'Mali',
      cities: [
        PresetCity(nameAr: 'باماكو', nameEn: 'Bamako', latitude: 12.6392, longitude: -8.0029),
      ],
    ),
    PresetCountry(
      code: 'NE',
      nameAr: 'النيجر',
      nameEn: 'Niger',
      cities: [
        PresetCity(nameAr: 'نيامي', nameEn: 'Niamey', latitude: 13.5116, longitude: 2.1254),
      ],
    ),
    PresetCountry(
      code: 'TD',
      nameAr: 'تشاد',
      nameEn: 'Chad',
      cities: [
        PresetCity(nameAr: 'انجامينا', nameEn: 'N\'Djamena', latitude: 12.1348, longitude: 15.0557),
      ],
    ),
    PresetCountry(
      code: 'CM',
      nameAr: 'الكاميرون',
      nameEn: 'Cameroon',
      cities: [
        PresetCity(nameAr: 'ياوندي', nameEn: 'Yaounde', latitude: 3.8480, longitude: 11.5021),
        PresetCity(nameAr: 'دوالا', nameEn: 'Douala', latitude: 4.0511, longitude: 9.7679),
      ],
    ),
    PresetCountry(
      code: 'CI',
      nameAr: 'ساحل العاج',
      nameEn: 'Ivory Coast',
      cities: [
        PresetCity(nameAr: 'أبيدجان', nameEn: 'Abidjan', latitude: 5.3600, longitude: -4.0083),
      ],
    ),
    PresetCountry(
      code: 'GN',
      nameAr: 'غينيا',
      nameEn: 'Guinea',
      cities: [
        PresetCity(nameAr: 'كوناكري', nameEn: 'Conakry', latitude: 9.6412, longitude: -13.5784),
      ],
    ),
    PresetCountry(
      code: 'GM',
      nameAr: 'غامبيا',
      nameEn: 'Gambia',
      cities: [
        PresetCity(nameAr: 'بانجول', nameEn: 'Banjul', latitude: 13.4549, longitude: -16.5790),
      ],
    ),
    PresetCountry(
      code: 'ER',
      nameAr: 'إريتريا',
      nameEn: 'Eritrea',
      cities: [
        PresetCity(nameAr: 'أسمرة', nameEn: 'Asmara', latitude: 15.3229, longitude: 38.9251),
      ],
    ),

    // ==================== Oceania ====================
    PresetCountry(
      code: 'AU',
      nameAr: 'أستراليا',
      nameEn: 'Australia',
      cities: [
        PresetCity(nameAr: 'سيدني', nameEn: 'Sydney', latitude: -33.8688, longitude: 151.2093),
        PresetCity(nameAr: 'ملبورن', nameEn: 'Melbourne', latitude: -37.8136, longitude: 144.9631),
        PresetCity(nameAr: 'بريزبان', nameEn: 'Brisbane', latitude: -27.4698, longitude: 153.0251),
        PresetCity(nameAr: 'بيرث', nameEn: 'Perth', latitude: -31.9505, longitude: 115.8605),
        PresetCity(nameAr: 'أديلايد', nameEn: 'Adelaide', latitude: -34.9285, longitude: 138.6007),
        PresetCity(nameAr: 'كانبيرا', nameEn: 'Canberra', latitude: -35.2809, longitude: 149.1300),
      ],
    ),
    PresetCountry(
      code: 'NZ',
      nameAr: 'نيوزيلندا',
      nameEn: 'New Zealand',
      cities: [
        PresetCity(nameAr: 'أوكلاند', nameEn: 'Auckland', latitude: -36.8509, longitude: 174.7645),
        PresetCity(nameAr: 'ويلينغتون', nameEn: 'Wellington', latitude: -41.2865, longitude: 174.7762),
        PresetCity(nameAr: 'كرايستشيرش', nameEn: 'Christchurch', latitude: -43.5321, longitude: 172.6362),
      ],
    ),
  ];

  /// Searches both Arabic (normalized) and English city/country names as well as
  /// exact 2-letter ISO country codes, returning matching city+country pairs.
  static List<PresetLocationMatch> search(
    String rawQuery, // Raw user search text typed into LocationPickerSheet.
  ) {
    // Normalize the query and exit early if empty to avoid iterating the full catalog.
    final query = rawQuery.normalizeArabic(); // Normalized search term used for comparisons.
    if (query.isEmpty) return const [];

    // Separate direct city hits from country-wide matches so city matches rank first.
    final cityMatches = <PresetLocationMatch>[]; // Results whose city name matched directly.
    final countryOnlyMatches = <PresetLocationMatch>[]; // Cities included because their parent country matched.

    // Scan every preset country and its cities against the normalized query.
    for (final country in countries) {
      // Check if the query matches the country's Arabic name, English name, or exact ISO-2 code.
      final countryMatched =
          country.nameAr.normalizeArabic().contains(query) ||
          country.nameEn.normalizeArabic().contains(query) ||
          country.code.toLowerCase() == query;

      // Check each city in the country for a direct city name match or parent country match.
      for (final city in country.cities) {
        final cityMatched =
            city.nameAr.normalizeArabic().contains(query) ||
            city.nameEn.normalizeArabic().contains(query);

        if (cityMatched) {
          cityMatches.add(PresetLocationMatch(country: country, city: city));
        } else if (countryMatched) {
          countryOnlyMatches.add(
            PresetLocationMatch(country: country, city: city),
          );
        }
      }
    }

    // Return direct city matches first, followed by remaining cities of matched countries.
    return [...cityMatches, ...countryOnlyMatches];
  }

  /// Finds the nearest preset city to [latitude]/[longitude] within [maxDistanceKm],
  /// or `null` if no catalog city lies within that radius.
  static PresetLocationMatch? findNearestCity(
    double latitude,
    double longitude, {
    double maxDistanceKm = 100.0,
  }) {
    PresetLocationMatch? bestMatch;
    double bestDistanceKm = double.infinity;

    for (final country in countries) {
      for (final city in country.cities) {
        final distanceKm =
            Geolocator.distanceBetween(latitude, longitude, city.latitude, city.longitude) / 1000.0;
        if (distanceKm < bestDistanceKm) {
          bestDistanceKm = distanceKm;
          bestMatch = PresetLocationMatch(country: country, city: city);
        }
      }
    }

    if (bestMatch != null && bestDistanceKm <= maxDistanceKm) {
      return bestMatch;
    }
    return null;
  }
}
