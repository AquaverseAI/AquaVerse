import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/models.dart';

part 'api_client.g.dart';

/// Typed reads and sign-in calls. Farm records are written through the outbox
/// (see SyncEngine), never directly from here.
@RestApi()
abstract class ApiClient {
  factory ApiClient(Dio dio, {String baseUrl}) = _ApiClient;

  @POST('/v1/auth/otp/request')
  Future<OtpRequested> requestOtp(@Body() Map<String, dynamic> body);

  @POST('/v1/auth/otp/verify')
  Future<SessionTokens> verifyOtp(@Body() Map<String, dynamic> body);

  @POST('/v1/auth/logout')
  Future<void> logout(@Body() Map<String, dynamic> body);

  @GET('/v1/auth/me')
  Future<UserProfile> getMe();

  @PATCH('/v1/auth/me')
  Future<UserProfile> updateMe(@Body() Map<String, dynamic> body);

  /// Raw JSON: pages are stored as received. With [pondId], only its records.
  @GET('/v1/sync')
  Future<dynamic> sync(@Query('since') String? since, {@Query('pond_id') String? pondId});

  /// Officers load a pond's history on demand; it is not part of /sync.
  @GET('/v1/logs')
  Future<dynamic> getLogs(@Query('pond_id') String pondId, @Query('limit') int limit);

  @GET('/v1/ponds/{id}/forecast/do')
  Future<OxygenForecast> getOxygenForecast(@Path('id') String pondId);

  /// The LLM can take most of a minute, so this one gets its own timeout.
  @POST('/v1/chat')
  Future<AssistantAnswer> chat(@Body() Map<String, dynamic> body, @DioOptions() Options options);

  @GET('/v1/ponds/{id}/photos')
  Future<List<PondPhoto>> getPhotos(@Path('id') String pondId);

  @POST('/v1/devices')
  Future<void> registerDevice(@Body() Map<String, dynamic> body);

  @POST('/v1/media/upload-url')
  Future<MediaUploadTarget> createUpload(@Body() Map<String, dynamic> body);

  @POST('/v1/media/{id}/commit')
  Future<void> commitUpload(@Path('id') String mediaId, @Body() Map<String, dynamic> body);
}
