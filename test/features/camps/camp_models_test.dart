import 'package:flutter_test/flutter_test.dart';
import 'package:work_hu/features/goal/data/model/camp_goal_plan.dart';
import 'package:work_hu/features/user_camps/data/model/camp_import_result.dart';
import 'package:work_hu/features/user_camps/data/model/user_camp_model.dart';

void main() {
  test("a registration reads the backend's user and camp fields", () {
    final userCamp = UserCampModel.fromJson({
      "id": 7,
      "user": {"id": 1, "firstname": "Anna", "lastname": "Kiss", "role": "USER", "changedPassword": true},
      "camp": {
        "id": 5,
        "campName": "Påske",
        "season": {"id": 2, "seasonYear": 2027},
        "campDate": "2027-04-01",
      },
      "price": 160000,
      "participates": true,
    });

    expect(userCamp.userModel.id, 1);
    expect(userCamp.campModel.campName, "Påske");
    expect(userCamp.campModel.season?.seasonYear, 2027);
    expect(userCamp.price, 160000);
    expect(userCamp.participates, isTrue);
  });

  test("the import answer is read with its counts and rows", () {
    final result = CampImportResult.fromJson({
      "dryRun": true,
      "created": 0,
      "counts": {"CREATE": 1, "DUPLICATE": 0, "UNKNOWN_USER": 1, "UNKNOWN_CAMP": 0, "INVALID": 0},
      "rows": [
        {"line": 2, "text": "100001;5", "myShareId": 100001, "campId": 5, "userId": 1, "name": "Kiss Anna",
          "campName": "Påske", "price": 100000, "under18": true, "noBirthDate": false, "status": "CREATE"},
        {"line": 3, "text": "9;5", "myShareId": 9, "campId": 5, "status": "UNKNOWN_USER"},
      ],
    });

    expect(result.dryRun, isTrue);
    expect(result.count("CREATE"), 1);
    expect(result.count("INVALID"), 0);
    expect(result.rows.first.under18, isTrue);
    expect(result.rows.last.name, isNull);
  });

  test("the goal plan is read with its changes", () {
    final plan = CampGoalPlan.fromJson({
      "seasonYear": 2027,
      "applied": false,
      "counts": {"CREATE": 1, "UPDATE": 1, "UNCHANGED": 0, "NO_CAMPS": 0},
      "changes": [
        {"userId": 1, "name": "Kiss Anna", "myShareId": 100001, "currentGoal": null, "newGoal": 160000, "camps": 1,
          "action": "CREATE"},
        {"userId": 2, "name": "Nagy Béla", "currentGoal": 10, "newGoal": 20, "camps": 2, "action": "UPDATE"},
      ],
    });

    expect(plan.seasonYear, 2027);
    expect(plan.count("UPDATE"), 1);
    expect(plan.changes.first.newGoal, 160000);
    expect(plan.changes.last.camps, 2);
  });
}
