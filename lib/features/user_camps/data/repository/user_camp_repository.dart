import 'package:dio/dio.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/features/user_camps/data/model/camp_import_result.dart';
import 'package:work_hu/features/user_camps/data/api/user_camp_api.dart';
import 'package:work_hu/features/user_camps/data/model/user_camp_model.dart';

class UserCampRepository {
  final UserCampApi _userCampApi;

  UserCampRepository(this._userCampApi);

  Future<List<UserCampModel>> getUserCamps({
    required num seasonYear,
    num? userId,
    num? campId,
    bool? participates,
  }) async {
    try {
      final res = await _userCampApi.getUserCamps(seasonYear, userId, campId, participates);
      return res.map((e) => UserCampModel.fromJson(e)).toList();
    } on DioException {
      rethrow;
    }
  }

  Future<UserCampModel> getUserCamp(num userCampId) async {
    try {
      final res = await _userCampApi.getUserCamp(userCampId);
      return UserCampModel.fromJson(res);
    } catch (e) {
      rethrow;
    }
  }

  /// [userCamp]: `{id?, user: {id}, camp: {id}, price?, participates}`; without a price the camp's fee for the
  /// person's age band is used. Failures carry the backend's reason ([ApiException]).
  Future<UserCampModel> postUserCamp(Map<String, dynamic> userCamp) =>
      guardApi(() async => UserCampModel.fromJson(await _userCampApi.postUserCamp(userCamp)));

  Future<UserCampModel> putUserCamp(Map<String, dynamic> userCamp, num userCampId) =>
      guardApi(() async => UserCampModel.fromJson(await _userCampApi.putUserCamp(userCamp, userCampId)));

  Future<void> deleteUserCamp(num userCampId) => guardApi(() => _userCampApi.deleteUserCamp(userCampId));

  Future<CampImportResult> importUserCamps(String csv, {required bool dryRun}) => guardApi(
    () async => CampImportResult.fromJson(await _userCampApi.importUserCamps(csv, dryRun: dryRun) as Map<String, dynamic>),
  );
}
