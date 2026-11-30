import 'package:work_hu/app/framework/base_components/paged_list/list_query.dart';
import 'package:work_hu/app/locator.dart';
import 'package:work_hu/features/goal/data/model/goal_filter.dart';
import 'package:work_hu/features/goal/data/model/goal_model.dart';

import '../../../../api/dio_client.dart';

class GoalApi {
  final DioClient _dioClient = locator<DioClient>();

  GoalApi();

  Future<dynamic> getGoals(ListQuery<GoalFilter> query, int page) async {
    try {
      final res = await _dioClient.dio.get(
        "/goal",
        queryParameters: {...query.filter.toJson(), ...query.pageParams(page)},
      );
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> getGoalByUserAndSeasonYear(num userId, num seasonYear) async {
    try {
      final res = await _dioClient.dio.get(
        "/goal/userSeasonGoal",
        queryParameters: {"userId": userId, "seasonYear": seasonYear},
      );
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> getGoal(num goalId) async {
    try {
      final res = await _dioClient.dio.get("/goal/$goalId");
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> postGoal(GoalModel goal) async {
    try {
      final res = await _dioClient.dio.post("/goal", data: goal.toJson());
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> putGoal(GoalModel goal, num goalId, num userId) async {
    try {
      final res = await _dioClient.dio.put("/goal/$goalId", data: goal.toJson(), queryParameters: {"userId": userId});
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  Future<dynamic> deleteGoal(num goalId, num userId) async {
    try {
      final res = await _dioClient.dio.delete("/goal/$goalId", queryParameters: {"goalId": goalId, "userId": userId});
      return res.data;
    } catch (e) {
      rethrow;
    }
  }

  /// What `applyGoalsFromCamps` would do for the season's camp registrations; writes nothing.
  Future<dynamic> previewGoalsFromCamps(int seasonYear) async {
    final res = await _dioClient.dio.get("/goal/from-camps", queryParameters: {"seasonYear": seasonYear});
    return res.data;
  }

  Future<dynamic> applyGoalsFromCamps(int seasonYear) async {
    final res = await _dioClient.dio.post("/goal/from-camps", queryParameters: {"seasonYear": seasonYear});
    return res.data;
  }
}
