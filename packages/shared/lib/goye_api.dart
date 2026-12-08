/// Typed Dart client for the Go-Ye API.
///
/// Generated (src/models.dart, src/operations.dart) from `apps/api/openapi.json`,
/// which the NestJS app emits about itself — see `tools/gen_dart_client.py`.
///
/// ```dart
/// Operation names are lowerCamel: the NestJS `operationId`
/// (`AuthController_requestOtp`) becomes `authControllerRequestOtp`.
///
/// ```dart
/// final api = ApiClient(baseUrl: 'https://api.goye.org');
/// final otp = await api.authControllerRequestOtp(
///   body: RequestOtpDto(phone: '+2348012345678'),
/// );
/// final session = await api.authControllerVerifyOtp(
///   body: VerifyOtpDto(phone: '+2348012345678', code: '123456'),
/// );
/// api.bearerToken = session.data.accessToken;
/// final converts = await api.convertsControllerList(pageSize: 25);
/// ```
library;

export 'api_client.dart';
export 'src/error_codes.dart';
export 'src/models.dart';
export 'src/operations.dart';
