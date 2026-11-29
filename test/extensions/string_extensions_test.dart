import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/extensions/string_extensions.dart';

void main() {
  test('normalizeArabic strips diacritics and unifies letter variants', () {
    expect('الإِمَارَات'.normalizeArabic(), 'الامارات');
    expect('أبو ظبي'.normalizeArabic(), 'ابو ظبي');
    expect('المدينة المنورة'.normalizeArabic(), 'المدينه المنوره');
    expect('مكّة  المكرّمة'.normalizeArabic(), 'مكه المكرمه');
    expect('عُمَان'.normalizeArabic(), 'عمان');
    expect('موسى'.normalizeArabic(), 'موسي');
    expect('  United   Kingdom '.normalizeArabic(), 'united kingdom');
  });
}
