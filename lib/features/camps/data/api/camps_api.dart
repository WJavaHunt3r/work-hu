import 'package:work_hu/app/framework/base_components/paged_list/list_query.dart';
import 'package:work_hu/app/locator.dart';
import 'package:work_hu/features/camps/data/model/camp_filter.dart';

import '../../../../api/dio_client.dart';

class CampApi {
  final DioClient _dioClient = locator<DioClient>();

  CampApi();

  Future<dynamic> getCamps(ListQuery<CampFilter> query, int page) async {
    try {
      final res = await _dioClient.dio.get(
        "/camp",
        queryParameters: {...query.filter.toJson(), ...query.pageParams(page)},
      );
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> getCamp(num campId) async {
    try {
      final res = await _dioClient.dio.get("/camp/$campId");
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  /// [camp] is the JSON built by `CampEditDialog` (dates as yyyy-MM-dd, the season by id or by year).
  Future<dynamic> postCamp(Map<String, dynamic> camp) async {
    try {
      final res = await _dioClient.dio.post("/camp", data: camp);
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> putCamp(Map<String, dynamic> camp, num campId) async {
    try {
      final res = await _dioClient.dio.put("/camp/$campId", data: camp);
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> deleteCamp(num campId) async {
    try {
      final res = await _dioClient.dio.delete("/camp/$campId");
      return res.data;
    } catch (e) {
      rethrow;
    }
  }
}
