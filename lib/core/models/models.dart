import 'package:json_annotation/json_annotation.dart';

part 'models.g.dart';

/// Contracts with the AquaVerse API (see openapi.yaml).
///
/// Anything the server may leave out is nullable here, so a screen has to
/// decide what to show when it is missing.
const _json = JsonSerializable(fieldRename: FieldRename.snake, createToJson: false);

/// Answers that are also saved on the phone.
const _savedJson = JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true);

/// The one place backend role names become app roles.
enum UserRole {
  farmer,
  officer;

  /// Null for roles this app has no workspace for.
  static UserRole? fromApi(String role) => switch (role) {
        'farmer' => farmer,
        'staff' => officer,
        _ => null,
      };
}

/// Ordered most urgent first.
enum PondStatus { critical, watch, unknown, good }

// ── Sign-in ────────────────────────────────────────────────────────────────
@_json
class OtpRequested {
  const OtpRequested({
    required this.requestId,
    required this.expiresInSeconds,
    required this.resendAfterSeconds,
    this.devOtp,
  });

  final String requestId;
  final int expiresInSeconds;
  final int resendAfterSeconds;

  /// Sent only by development and demo servers that have no SMS provider.
  final String? devOtp;

  factory OtpRequested.fromJson(Map<String, dynamic> json) => _$OtpRequestedFromJson(json);
}

@_json
class SessionTokens {
  const SessionTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.role,
  });

  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final String role;

  factory SessionTokens.fromJson(Map<String, dynamic> json) => _$SessionTokensFromJson(json);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class UserProfile {
  const UserProfile({
    required this.sub,
    required this.role,
    this.name,
    this.phone,
    this.district,
    this.village,
    this.preferredLanguage = 'ta',
    this.profileComplete = false,
  });

  final String sub;
  final String role;
  final String? name;
  final String? phone;
  final String? district;
  final String? village;
  final String preferredLanguage;
  final bool profileComplete;

  UserRole? get appRole => UserRole.fromApi(role);

  factory UserProfile.fromJson(Map<String, dynamic> json) => _$UserProfileFromJson(json);
  Map<String, dynamic> toJson() => _$UserProfileToJson(this);
}

// ── Ponds ──────────────────────────────────────────────────────────────────
@_json
class Pond {
  const Pond({
    required this.id,
    required this.name,
    required this.district,
    this.village,
    this.areaHectares,
    this.depthMeters,
    this.species,
  });

  final String id;
  final String name;
  final String district;
  final String? village;
  final double? areaHectares;
  final double? depthMeters;
  final String? species;

  factory Pond.fromJson(Map<String, dynamic> json) => _$PondFromJson(json);
}

@_json
class Crop {
  const Crop({
    required this.id,
    required this.pondId,
    required this.species,
    required this.stockingDate,
    required this.status,
    this.postLarvaeCount,
    this.targetHarvestDate,
    this.actualHarvestDate,
  });

  final String id;
  final String pondId;
  final String species;
  final DateTime stockingDate;
  final String status;
  final int? postLarvaeCount;
  final DateTime? targetHarvestDate;
  final DateTime? actualHarvestDate;

  int dayOfCulture(DateTime now) => now.difference(stockingDate).inDays;

  factory Crop.fromJson(Map<String, dynamic> json) => _$CropFromJson(json);
}

@_savedJson
class Reading {
  const Reading({required this.value, required this.recordedAt, required this.source});

  final double value;
  final DateTime recordedAt;
  final String source;

  factory Reading.fromJson(Map<String, dynamic> json) => _$ReadingFromJson(json);
  Map<String, dynamic> toJson() => _$ReadingToJson(this);
}

@_json
class RiskSummary {
  const RiskSummary({
    this.score,
    this.level,
    this.unavailableReason,
    this.missingInputs = const [],
    this.topFactors = const [],
  });

  final double? score;
  final String? level;
  final String? unavailableReason;
  final List<String> missingInputs;
  final List<String> topFactors;

  factory RiskSummary.fromJson(Map<String, dynamic> json) => _$RiskSummaryFromJson(json);
}

@_json
class PondSummary {
  const PondSummary({
    required this.pond,
    required this.status,
    required this.latest,
    required this.isStale,
    required this.hasSimulatedData,
    required this.risk,
    required this.openAlerts,
    this.ownerName,
    this.ownerPhone,
    this.crop,
    this.lastReadingAt,
    this.feedKg7d,
    this.deaths7d,
  });

  /// Matches the server's rule for how long a reading describes "now".
  static const freshFor = Duration(hours: 4);

  final Pond pond;
  final String? ownerName;
  final String? ownerPhone;
  final Crop? crop;

  /// As judged by the server when it was fetched. Screens want [statusAt].
  @JsonKey(unknownEnumValue: PondStatus.unknown)
  final PondStatus status;
  final Map<String, Reading> latest;
  final DateTime? lastReadingAt;
  final bool isStale;
  final bool hasSimulatedData;
  final RiskSummary risk;
  final int openAlerts;

  @JsonKey(name: 'feed_kg_7d')
  final double? feedKg7d;

  @JsonKey(name: 'deaths_7d')
  final int? deaths7d;

  /// Status rests on oxygen, so only an oxygen reading keeps it current: a new
  /// pH value says nothing about whether the animals can breathe.
  bool isStaleAt(DateTime now) {
    final oxygen = latest['dissolved_oxygen_mgl'];
    return isStale || oxygen == null || now.difference(oxygen.recordedAt) > freshFor;
  }

  /// A cached "good" stops being true once its readings are old. A cached
  /// warning stays until the server clears it.
  PondStatus statusAt(DateTime now) =>
      isStaleAt(now) && (status == PondStatus.good || status == PondStatus.watch)
          ? PondStatus.unknown
          : status;

  PondSummary copyWith({
    Map<String, Reading>? latest,
    PondStatus? status,
    DateTime? lastReadingAt,
    bool? isStale,
  }) =>
      PondSummary(
        pond: pond,
        status: status ?? this.status,
        latest: latest ?? this.latest,
        isStale: isStale ?? this.isStale,
        hasSimulatedData: hasSimulatedData,
        risk: risk,
        openAlerts: openAlerts,
        ownerName: ownerName,
        ownerPhone: ownerPhone,
        crop: crop,
        lastReadingAt: lastReadingAt ?? this.lastReadingAt,
        feedKg7d: feedKg7d,
        deaths7d: deaths7d,
      );

  factory PondSummary.fromJson(Map<String, dynamic> json) => _$PondSummaryFromJson(json);
}

// ── Records ────────────────────────────────────────────────────────────────
@_json
class PondLog {
  const PondLog({
    required this.id,
    required this.pondId,
    required this.recordedAt,
    required this.source,
    this.temperatureC,
    this.dissolvedOxygenMgl,
    this.ph,
    this.salinityPpt,
    this.ammoniaNh3Mgl,
    this.notes,
  });

  final String id;
  final String pondId;
  final DateTime recordedAt;
  final String source;
  final double? temperatureC;
  final double? dissolvedOxygenMgl;
  final double? ph;
  final double? salinityPpt;
  @JsonKey(name: 'ammonia_nh3_mgl')
  final double? ammoniaNh3Mgl;
  final String? notes;

  double? value(String key) => switch (key) {
        'dissolved_oxygen_mgl' => dissolvedOxygenMgl,
        'ph' => ph,
        'temperature_c' => temperatureC,
        'salinity_ppt' => salinityPpt,
        'ammonia_nh3_mgl' => ammoniaNh3Mgl,
        _ => null,
      };

  factory PondLog.fromJson(Map<String, dynamic> json) => _$PondLogFromJson(json);
}

@_json
class FeedingRecord {
  const FeedingRecord({
    required this.pondId,
    required this.recordedAt,
    required this.quantityKg,
    required this.source,
    this.feedType,
    this.trayStatus,
    this.notes,
  });

  final String pondId;
  final DateTime recordedAt;
  final double quantityKg;
  final String source;
  final String? feedType;
  final String? trayStatus;
  final String? notes;

  factory FeedingRecord.fromJson(Map<String, dynamic> json) => _$FeedingRecordFromJson(json);
}

@_json
class MortalityRecord {
  const MortalityRecord({
    required this.pondId,
    required this.recordedAt,
    required this.count,
    required this.source,
    this.signs,
  });

  final String pondId;
  final DateTime recordedAt;
  final int count;
  final String source;
  final String? signs;

  factory MortalityRecord.fromJson(Map<String, dynamic> json) => _$MortalityRecordFromJson(json);
}

@_json
class PondAlert {
  const PondAlert({
    required this.id,
    required this.pondId,
    required this.alertType,
    required this.severity,
    required this.title,
    required this.message,
    required this.suppressed,
    required this.acked,
    required this.createdAt,
    this.pondName,
    this.parameter,
    this.measuredValue,
    this.thresholdValue,
    this.suppressionReason,
    this.feedbackUseful,
  });

  final String id;
  final String pondId;
  final String? pondName;
  final String alertType;
  final String severity;
  final String title;
  final String message;
  final String? parameter;
  final double? measuredValue;
  final double? thresholdValue;
  final bool suppressed;
  final String? suppressionReason;
  final bool acked;
  final bool? feedbackUseful;
  final DateTime createdAt;

  bool get isUrgent => severity == 'critical' || severity == 'high';

  factory PondAlert.fromJson(Map<String, dynamic> json) => _$PondAlertFromJson(json);
}

@_json
class FieldVisit {
  const FieldVisit({
    required this.id,
    required this.pondId,
    required this.status,
    required this.scheduledFor,
    this.completedAt,
    this.purpose,
    this.observations,
    this.recommendations,
    this.followUpOn,
    this.updatedAt,
  });

  final String id;
  final String pondId;
  final String status;
  final DateTime scheduledFor;
  final DateTime? completedAt;
  final String? purpose;
  final String? observations;
  final String? recommendations;
  final DateTime? followUpOn;

  /// Null until the server has the visit.
  final DateTime? updatedAt;

  factory FieldVisit.fromJson(Map<String, dynamic> json) => _$FieldVisitFromJson(json);
}

@_json
class Intervention {
  const Intervention({
    required this.id,
    required this.pondId,
    required this.kind,
    required this.instructions,
    required this.status,
    this.dueAt,
    this.outcomeNote,
    this.resolvedAt,
  });

  final String id;
  final String pondId;
  final String kind;
  final String instructions;
  final String status;
  final DateTime? dueAt;
  final String? outcomeNote;
  final DateTime? resolvedAt;

  factory Intervention.fromJson(Map<String, dynamic> json) => _$InterventionFromJson(json);
}

@_json
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.severity,
    this.pondId,
    this.readAt,
    this.pushedAt,
  });

  final String id;
  final String kind;
  final String? severity;
  final String title;
  final String body;
  final String? pondId;
  final DateTime? readAt;

  /// Set once a push was accepted for delivery to one of the user's phones.
  final DateTime? pushedAt;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) => _$AppNotificationFromJson(json);
}

@_json
class Advisory {
  const Advisory({
    required this.id,
    required this.title,
    required this.body,
    required this.issuedAt,
    this.severity,
    this.expiresAt,
  });

  final String id;
  final String title;
  final String body;
  final String? severity;
  final DateTime issuedAt;
  final DateTime? expiresAt;

  factory Advisory.fromJson(Map<String, dynamic> json) => _$AdvisoryFromJson(json);
}

// ── Online-only answers ────────────────────────────────────────────────────
@_savedJson
class ForecastPoint {
  const ForecastPoint({
    required this.forecastedAt,
    required this.p10,
    required this.p50,
    required this.p90,
  });

  final DateTime forecastedAt;
  final double p10;
  final double p50;
  final double p90;

  factory ForecastPoint.fromJson(Map<String, dynamic> json) => _$ForecastPointFromJson(json);
  Map<String, dynamic> toJson() => _$ForecastPointToJson(this);
}

@_savedJson
class OxygenForecast {
  const OxygenForecast({required this.points, required this.uncertaintyNote});

  final List<ForecastPoint> points;
  final String uncertaintyNote;

  factory OxygenForecast.fromJson(Map<String, dynamic> json) => _$OxygenForecastFromJson(json);
  Map<String, dynamic> toJson() => _$OxygenForecastToJson(this);
}

@_json
class AnswerFact {
  const AnswerFact({
    required this.key,
    required this.value,
    required this.unit,
    required this.source,
    this.recordedAt,
  });

  final String key;
  final double value;
  final String unit;
  final String source;
  final DateTime? recordedAt;

  factory AnswerFact.fromJson(Map<String, dynamic> json) => _$AnswerFactFromJson(json);
}

@_json
class AssistantAnswer {
  const AssistantAnswer({
    required this.answer,
    required this.topic,
    required this.facts,
    required this.missing,
    required this.contactOfficer,
    required this.composedBy,
  });

  final String answer;
  final String topic;
  final List<AnswerFact> facts;
  final List<String> missing;
  final bool contactOfficer;

  /// `records`, `llm`, or `device` for the built-in offline guide.
  final String composedBy;

  factory AssistantAnswer.fromJson(Map<String, dynamic> json) => _$AssistantAnswerFromJson(json);
}

/// A photo with what the pond's sensors measured when it was taken.
@_savedJson
class PondPhoto {
  const PondPhoto({
    required this.mediaId,
    required this.takenAt,
    required this.url,
    required this.readings,
  });

  final String mediaId;
  final DateTime takenAt;

  /// Works for a few minutes only.
  final String url;
  final Map<String, Reading> readings;

  factory PondPhoto.fromJson(Map<String, dynamic> json) => _$PondPhotoFromJson(json);
  Map<String, dynamic> toJson() => _$PondPhotoToJson(this);
}

@_json
class MediaUploadTarget {
  const MediaUploadTarget({required this.mediaId, this.uploadUrl});

  final String mediaId;

  /// Null when the server already has the photo.
  final String? uploadUrl;

  factory MediaUploadTarget.fromJson(Map<String, dynamic> json) =>
      _$MediaUploadTargetFromJson(json);
}
