/// A mailing that was sent to the members.
class MailingModel {
  const MailingModel({
    required this.id,
    required this.subject,
    required this.sentByName,
    required this.sentDateTime,
    required this.recipientCount,
    required this.failedCount,
  });

  final num id;
  final String subject;
  final String? sentByName;
  final DateTime? sentDateTime;
  final int recipientCount;
  final int failedCount;

  factory MailingModel.fromJson(Map<String, dynamic> json) => MailingModel(
    id: json['id'] as num,
    subject: json['subject'] as String? ?? '',
    sentByName: json['sentByName'] as String?,
    sentDateTime: DateTime.tryParse(json['sentDateTime'] as String? ?? ''),
    recipientCount: (json['recipientCount'] as num?)?.toInt() ?? 0,
    failedCount: (json['failedCount'] as num?)?.toInt() ?? 0,
  );
}

/// How many addresses a mailing reaches, and how many members have no usable e-mail address.
class MailingRecipientsModel {
  const MailingRecipientsModel({
    required this.count,
    required this.members,
    required this.withoutEmail,
    required this.withoutEmailNames,
    this.extra = 0,
  });

  /// All usable addresses a mailing reaches: members and other recipients.
  final int count;

  /// How many of [count] are other recipients outside the app (an address that is also a member's counts as theirs).
  final int extra;

  /// All members, with or without an address.
  final int members;
  final int withoutEmail;

  /// The first few members that have no usable address, so they can be fixed.
  final List<String> withoutEmailNames;

  factory MailingRecipientsModel.fromJson(Map<String, dynamic> json) => MailingRecipientsModel(
    count: (json['count'] as num?)?.toInt() ?? 0,
    extra: (json['extra'] as num?)?.toInt() ?? 0,
    members: (json['members'] as num?)?.toInt() ?? 0,
    withoutEmail: (json['withoutEmail'] as num?)?.toInt() ?? 0,
    withoutEmailNames: (json['withoutEmailNames'] as List? ?? []).map((e) => e.toString()).toList(),
  );
}

/// An address outside the app that gets every mailing.
class MailingExtraRecipientModel {
  const MailingExtraRecipientModel({required this.id, required this.email, this.name});

  final num id;
  final String email;
  final String? name;

  factory MailingExtraRecipientModel.fromJson(Map<String, dynamic> json) => MailingExtraRecipientModel(
    id: json['id'] as num,
    email: json['email'] as String? ?? '',
    name: json['name'] as String?,
  );
}

/// What adding addresses did: how many were added, which were listed already, and which texts are no address.
class MailingExtraAddResult {
  const MailingExtraAddResult({required this.added, required this.alreadyListed, required this.invalid});

  final int added;
  final List<String> alreadyListed;
  final List<String> invalid;

  factory MailingExtraAddResult.fromJson(Map<String, dynamic> json) => MailingExtraAddResult(
    added: (json['added'] as List? ?? []).length,
    alreadyListed: (json['alreadyListed'] as List? ?? []).map((e) => e.toString()).toList(),
    invalid: (json['invalid'] as List? ?? []).map((e) => e.toString()).toList(),
  );
}
