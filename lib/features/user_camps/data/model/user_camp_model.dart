import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:work_hu/features/camps/data/model/camp_model.dart';
import 'package:work_hu/features/login/data/model/user_model.dart';

part 'user_camp_model.freezed.dart';
part 'user_camp_model.g.dart';

@freezed
abstract class UserCampModel with _$UserCampModel {
  const factory UserCampModel({
    num? id,
    // The backend's names are `user` and `camp`
    @JsonKey(name: 'user') required UserModel userModel,
    @JsonKey(name: 'camp') required CampModel campModel,
    @Default(0) num price,
    @Default(false) bool participates,
  }) = _UserCampModel;

  factory UserCampModel.fromJson(Map<String, dynamic> json) => _$UserCampModelFromJson(json);
}
