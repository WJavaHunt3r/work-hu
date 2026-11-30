/// The answer of `GET|POST /goal/from-camps`: per user the goal from their camp registrations' prices.
class CampGoalPlan {
  const CampGoalPlan({required this.seasonYear, required this.applied, required this.counts, required this.changes});

  final int seasonYear;
  final bool applied;

  /// Changes per action: CREATE, UPDATE, UNCHANGED, NO_CAMPS.
  final Map<String, int> counts;
  final List<CampGoalChange> changes;

  int count(String action) => counts[action] ?? 0;

  factory CampGoalPlan.fromJson(Map<String, dynamic> json) => CampGoalPlan(
    seasonYear: (json["seasonYear"] as num).toInt(),
    applied: json["applied"] == true,
    counts: {for (final e in ((json["counts"] as Map?) ?? const {}).entries) "${e.key}": (e.value as num).toInt()},
    changes: [for (final c in (json["changes"] as List? ?? const [])) CampGoalChange.fromJson(c as Map<String, dynamic>)],
  );
}

class CampGoalChange {
  const CampGoalChange({required this.action, this.userId, this.name, this.myShareId, this.currentGoal, this.newGoal, this.camps = 0});

  final String action;
  final num? userId;
  final String? name;
  final num? myShareId;
  final num? currentGoal;
  final num? newGoal;
  final int camps;

  factory CampGoalChange.fromJson(Map<String, dynamic> json) => CampGoalChange(
    action: json["action"] as String? ?? "",
    userId: json["userId"] as num?,
    name: json["name"] as String?,
    myShareId: json["myShareId"] as num?,
    currentGoal: json["currentGoal"] as num?,
    newGoal: json["newGoal"] as num?,
    camps: (json["camps"] as num?)?.toInt() ?? 0,
  );
}
