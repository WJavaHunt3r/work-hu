/// The answer of `POST /userCamp/import`: one row per non-empty CSV line with what happens to it.
class CampImportResult {
  const CampImportResult({required this.dryRun, required this.created, required this.counts, required this.rows});

  final bool dryRun;

  /// Registrations written (0 for a dry run).
  final int created;

  /// Rows per status: CREATE, DUPLICATE, UNKNOWN_USER, UNKNOWN_CAMP, INVALID.
  final Map<String, int> counts;
  final List<CampImportRow> rows;

  int count(String status) => counts[status] ?? 0;

  factory CampImportResult.fromJson(Map<String, dynamic> json) => CampImportResult(
    dryRun: json["dryRun"] == true,
    created: (json["created"] as num?)?.toInt() ?? 0,
    counts: {for (final e in ((json["counts"] as Map?) ?? const {}).entries) "${e.key}": (e.value as num).toInt()},
    rows: [for (final r in (json["rows"] as List? ?? const [])) CampImportRow.fromJson(r as Map<String, dynamic>)],
  );
}

class CampImportRow {
  const CampImportRow({
    required this.line,
    required this.text,
    required this.status,
    this.myShareId,
    this.campId,
    this.name,
    this.campName,
    this.price,
    this.under18 = false,
    this.noBirthDate = false,
  });

  final int line;
  final String text;
  final String status;
  final num? myShareId;
  final num? campId;
  final String? name;
  final String? campName;
  final num? price;
  final bool under18;
  final bool noBirthDate;

  factory CampImportRow.fromJson(Map<String, dynamic> json) => CampImportRow(
    line: (json["line"] as num?)?.toInt() ?? 0,
    text: json["text"] as String? ?? "",
    status: json["status"] as String? ?? "",
    myShareId: json["myShareId"] as num?,
    campId: json["campId"] as num?,
    name: json["name"] as String?,
    campName: json["campName"] as String?,
    price: json["price"] as num?,
    under18: json["under18"] == true,
    noBirthDate: json["noBirthDate"] == true,
  );
}
