// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

OtpRequested _$OtpRequestedFromJson(Map<String, dynamic> json) => OtpRequested(
  requestId: json['request_id'] as String,
  expiresInSeconds: (json['expires_in_seconds'] as num).toInt(),
  resendAfterSeconds: (json['resend_after_seconds'] as num).toInt(),
  devOtp: json['dev_otp'] as String?,
);

SessionTokens _$SessionTokensFromJson(Map<String, dynamic> json) =>
    SessionTokens(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      expiresIn: (json['expires_in'] as num).toInt(),
      role: json['role'] as String,
    );

UserProfile _$UserProfileFromJson(Map<String, dynamic> json) => UserProfile(
  sub: json['sub'] as String,
  role: json['role'] as String,
  name: json['name'] as String?,
  phone: json['phone'] as String?,
  district: json['district'] as String?,
  village: json['village'] as String?,
  preferredLanguage: json['preferred_language'] as String? ?? 'ta',
  profileComplete: json['profile_complete'] as bool? ?? false,
);

Map<String, dynamic> _$UserProfileToJson(UserProfile instance) =>
    <String, dynamic>{
      'sub': instance.sub,
      'role': instance.role,
      'name': instance.name,
      'phone': instance.phone,
      'district': instance.district,
      'village': instance.village,
      'preferred_language': instance.preferredLanguage,
      'profile_complete': instance.profileComplete,
    };

Pond _$PondFromJson(Map<String, dynamic> json) => Pond(
  id: json['id'] as String,
  name: json['name'] as String,
  district: json['district'] as String,
  village: json['village'] as String?,
  areaHectares: (json['area_hectares'] as num?)?.toDouble(),
  depthMeters: (json['depth_meters'] as num?)?.toDouble(),
  species: json['species'] as String?,
);

Crop _$CropFromJson(Map<String, dynamic> json) => Crop(
  id: json['id'] as String,
  pondId: json['pond_id'] as String,
  species: json['species'] as String,
  stockingDate: DateTime.parse(json['stocking_date'] as String),
  status: json['status'] as String,
  postLarvaeCount: (json['post_larvae_count'] as num?)?.toInt(),
  targetHarvestDate: json['target_harvest_date'] == null
      ? null
      : DateTime.parse(json['target_harvest_date'] as String),
  actualHarvestDate: json['actual_harvest_date'] == null
      ? null
      : DateTime.parse(json['actual_harvest_date'] as String),
);

Reading _$ReadingFromJson(Map<String, dynamic> json) => Reading(
  value: (json['value'] as num).toDouble(),
  recordedAt: DateTime.parse(json['recorded_at'] as String),
  source: json['source'] as String,
);

Map<String, dynamic> _$ReadingToJson(Reading instance) => <String, dynamic>{
  'value': instance.value,
  'recorded_at': instance.recordedAt.toIso8601String(),
  'source': instance.source,
};

RiskSummary _$RiskSummaryFromJson(Map<String, dynamic> json) => RiskSummary(
  score: (json['score'] as num?)?.toDouble(),
  level: json['level'] as String?,
  unavailableReason: json['unavailable_reason'] as String?,
  missingInputs:
      (json['missing_inputs'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  topFactors:
      (json['top_factors'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
);

PondSummary _$PondSummaryFromJson(Map<String, dynamic> json) => PondSummary(
  pond: Pond.fromJson(json['pond'] as Map<String, dynamic>),
  status: $enumDecode(
    _$PondStatusEnumMap,
    json['status'],
    unknownValue: PondStatus.unknown,
  ),
  latest: (json['latest'] as Map<String, dynamic>).map(
    (k, e) => MapEntry(k, Reading.fromJson(e as Map<String, dynamic>)),
  ),
  isStale: json['is_stale'] as bool,
  hasSimulatedData: json['has_simulated_data'] as bool,
  risk: RiskSummary.fromJson(json['risk'] as Map<String, dynamic>),
  openAlerts: (json['open_alerts'] as num).toInt(),
  ownerName: json['owner_name'] as String?,
  ownerPhone: json['owner_phone'] as String?,
  crop: json['crop'] == null
      ? null
      : Crop.fromJson(json['crop'] as Map<String, dynamic>),
  lastReadingAt: json['last_reading_at'] == null
      ? null
      : DateTime.parse(json['last_reading_at'] as String),
  feedKg7d: (json['feed_kg_7d'] as num?)?.toDouble(),
  deaths7d: (json['deaths_7d'] as num?)?.toInt(),
);

const _$PondStatusEnumMap = {
  PondStatus.critical: 'critical',
  PondStatus.watch: 'watch',
  PondStatus.unknown: 'unknown',
  PondStatus.good: 'good',
};

PondLog _$PondLogFromJson(Map<String, dynamic> json) => PondLog(
  id: json['id'] as String,
  pondId: json['pond_id'] as String,
  recordedAt: DateTime.parse(json['recorded_at'] as String),
  source: json['source'] as String,
  temperatureC: (json['temperature_c'] as num?)?.toDouble(),
  dissolvedOxygenMgl: (json['dissolved_oxygen_mgl'] as num?)?.toDouble(),
  ph: (json['ph'] as num?)?.toDouble(),
  salinityPpt: (json['salinity_ppt'] as num?)?.toDouble(),
  ammoniaNh3Mgl: (json['ammonia_nh3_mgl'] as num?)?.toDouble(),
  notes: json['notes'] as String?,
);

FeedingRecord _$FeedingRecordFromJson(Map<String, dynamic> json) =>
    FeedingRecord(
      pondId: json['pond_id'] as String,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
      quantityKg: (json['quantity_kg'] as num).toDouble(),
      source: json['source'] as String,
      feedType: json['feed_type'] as String?,
      trayStatus: json['tray_status'] as String?,
      notes: json['notes'] as String?,
    );

MortalityRecord _$MortalityRecordFromJson(Map<String, dynamic> json) =>
    MortalityRecord(
      pondId: json['pond_id'] as String,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
      count: (json['count'] as num).toInt(),
      source: json['source'] as String,
      signs: json['signs'] as String?,
    );

PondAlert _$PondAlertFromJson(Map<String, dynamic> json) => PondAlert(
  id: json['id'] as String,
  pondId: json['pond_id'] as String,
  alertType: json['alert_type'] as String,
  severity: json['severity'] as String,
  title: json['title'] as String,
  message: json['message'] as String,
  suppressed: json['suppressed'] as bool,
  acked: json['acked'] as bool,
  createdAt: DateTime.parse(json['created_at'] as String),
  pondName: json['pond_name'] as String?,
  parameter: json['parameter'] as String?,
  measuredValue: (json['measured_value'] as num?)?.toDouble(),
  thresholdValue: (json['threshold_value'] as num?)?.toDouble(),
  suppressionReason: json['suppression_reason'] as String?,
  feedbackUseful: json['feedback_useful'] as bool?,
);

FieldVisit _$FieldVisitFromJson(Map<String, dynamic> json) => FieldVisit(
  id: json['id'] as String,
  pondId: json['pond_id'] as String,
  status: json['status'] as String,
  scheduledFor: DateTime.parse(json['scheduled_for'] as String),
  completedAt: json['completed_at'] == null
      ? null
      : DateTime.parse(json['completed_at'] as String),
  purpose: json['purpose'] as String?,
  observations: json['observations'] as String?,
  recommendations: json['recommendations'] as String?,
  followUpOn: json['follow_up_on'] == null
      ? null
      : DateTime.parse(json['follow_up_on'] as String),
  updatedAt: json['updated_at'] == null
      ? null
      : DateTime.parse(json['updated_at'] as String),
);

Intervention _$InterventionFromJson(Map<String, dynamic> json) => Intervention(
  id: json['id'] as String,
  pondId: json['pond_id'] as String,
  kind: json['kind'] as String,
  instructions: json['instructions'] as String,
  status: json['status'] as String,
  dueAt: json['due_at'] == null
      ? null
      : DateTime.parse(json['due_at'] as String),
  outcomeNote: json['outcome_note'] as String?,
  resolvedAt: json['resolved_at'] == null
      ? null
      : DateTime.parse(json['resolved_at'] as String),
);

AppNotification _$AppNotificationFromJson(Map<String, dynamic> json) =>
    AppNotification(
      id: json['id'] as String,
      kind: json['kind'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      severity: json['severity'] as String?,
      pondId: json['pond_id'] as String?,
      readAt: json['read_at'] == null
          ? null
          : DateTime.parse(json['read_at'] as String),
      pushedAt: json['pushed_at'] == null
          ? null
          : DateTime.parse(json['pushed_at'] as String),
    );

Advisory _$AdvisoryFromJson(Map<String, dynamic> json) => Advisory(
  id: json['id'] as String,
  title: json['title'] as String,
  body: json['body'] as String,
  issuedAt: DateTime.parse(json['issued_at'] as String),
  severity: json['severity'] as String?,
  expiresAt: json['expires_at'] == null
      ? null
      : DateTime.parse(json['expires_at'] as String),
);

ForecastPoint _$ForecastPointFromJson(Map<String, dynamic> json) =>
    ForecastPoint(
      forecastedAt: DateTime.parse(json['forecasted_at'] as String),
      p10: (json['p10'] as num).toDouble(),
      p50: (json['p50'] as num).toDouble(),
      p90: (json['p90'] as num).toDouble(),
    );

Map<String, dynamic> _$ForecastPointToJson(ForecastPoint instance) =>
    <String, dynamic>{
      'forecasted_at': instance.forecastedAt.toIso8601String(),
      'p10': instance.p10,
      'p50': instance.p50,
      'p90': instance.p90,
    };

OxygenForecast _$OxygenForecastFromJson(Map<String, dynamic> json) =>
    OxygenForecast(
      points: (json['points'] as List<dynamic>)
          .map((e) => ForecastPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      uncertaintyNote: json['uncertainty_note'] as String,
    );

Map<String, dynamic> _$OxygenForecastToJson(OxygenForecast instance) =>
    <String, dynamic>{
      'points': instance.points.map((e) => e.toJson()).toList(),
      'uncertainty_note': instance.uncertaintyNote,
    };

AnswerFact _$AnswerFactFromJson(Map<String, dynamic> json) => AnswerFact(
  key: json['key'] as String,
  value: (json['value'] as num).toDouble(),
  unit: json['unit'] as String,
  source: json['source'] as String,
  recordedAt: json['recorded_at'] == null
      ? null
      : DateTime.parse(json['recorded_at'] as String),
);

AssistantAnswer _$AssistantAnswerFromJson(Map<String, dynamic> json) =>
    AssistantAnswer(
      answer: json['answer'] as String,
      topic: json['topic'] as String,
      facts: (json['facts'] as List<dynamic>)
          .map((e) => AnswerFact.fromJson(e as Map<String, dynamic>))
          .toList(),
      missing: (json['missing'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      contactOfficer: json['contact_officer'] as bool,
      composedBy: json['composed_by'] as String,
    );

PondPhoto _$PondPhotoFromJson(Map<String, dynamic> json) => PondPhoto(
  mediaId: json['media_id'] as String,
  takenAt: DateTime.parse(json['taken_at'] as String),
  url: json['url'] as String,
  readings: (json['readings'] as Map<String, dynamic>).map(
    (k, e) => MapEntry(k, Reading.fromJson(e as Map<String, dynamic>)),
  ),
);

Map<String, dynamic> _$PondPhotoToJson(PondPhoto instance) => <String, dynamic>{
  'media_id': instance.mediaId,
  'taken_at': instance.takenAt.toIso8601String(),
  'url': instance.url,
  'readings': instance.readings.map((k, e) => MapEntry(k, e.toJson())),
};

MediaUploadTarget _$MediaUploadTargetFromJson(Map<String, dynamic> json) =>
    MediaUploadTarget(
      mediaId: json['media_id'] as String,
      uploadUrl: json['upload_url'] as String?,
    );
