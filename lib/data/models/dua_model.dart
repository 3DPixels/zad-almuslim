import '../../utils/enums.dart';

class DuaModel {
  final int reps;
  final String dua;
  final String source; // source of ayah/dua
  final String benefit; // the benefit of dua
  final String? benefitSource; // the benefit of dua
  final String? audioPath;
  final String? description;
  final List<DuaTime>? time; // time of dua
  final List<DuaCategories>? categories;

  DuaModel({
    this.reps = 1,
    required this.dua,
    required this.source,
    required this.benefit,
    this.benefitSource,
    this.audioPath,
    this.description,
    this.time,
    this.categories,
  });
}
