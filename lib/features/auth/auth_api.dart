import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_client_provider.dart';
import '../../core/network/foodsetu_endpoint.dart';
import '../../core/session/session_state.dart';
import '../../core/session/session_store.dart';

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(apiClientProvider)),
);

typedef SignInDetails = ({String mobile, String password});
typedef RegistrationDetails = ({
  String name,
  String mobile,
  String password,
  StaffRole role,
  String inviteCode,
});

final class StaffIdentity {
  const StaffIdentity(
    this.id,
    this.role, {
    required this.displayName,
    required this.mobileNumber,
  });

  factory StaffIdentity.decode(Object? data) {
    if (data
        case {
          'id': final int id,
          'name': final String name,
          'mobile': final String mobile,
          'role': final String role,
        }
        when id > 0) {
      return StaffIdentity(
        id,
        StaffRole.fromWire(role),
        displayName: name,
        mobileNumber: mobile,
      );
    }
    throw const FormatException('Invalid staff identity');
  }

  final int id;
  final StaffRole role;
  final String displayName;
  final String mobileNumber;
}

final class LoginResult {
  const LoginResult(this.identity, this.credential);

  factory LoginResult.decode(Object? data, DateTime requestStartedAt) {
    if (data
        case {
          'token': final String token,
          'expires_in': final int seconds,
          'user': final Map<String, dynamic> user,
        }
        when seconds == 43200) {
      final credential = SessionCredential(
        token: token,
        expiresAt: requestStartedAt.toUtc().add(Duration(seconds: seconds)),
      );
      final createdAt = user['created_at'];
      if (credential.hasValidToken &&
          createdAt is String &&
          DateTime.tryParse(createdAt)?.isUtc == true) {
        return LoginResult(StaffIdentity.decode(user), credential);
      }
    }
    throw const FormatException('Invalid login response');
  }

  final StaffIdentity identity;
  final SessionCredential credential;
}

final class AuthApi {
  const AuthApi(this._client);

  final ApiClient _client;

  bool get isAvailable => _client.hasTransportFor(FoodSetuOperation.login);

  bool get isRegistrationAvailable =>
      _client.hasTransportFor(FoodSetuOperation.register);

  Future<StaffIdentity> register(
    RegistrationDetails details,
    CancelToken cancellation,
  ) => _client.request(
    FoodSetuEndpoint(FoodSetuOperation.register),
    body: {
      'name': details.name.trim(),
      'mobile': details.mobile,
      'password': details.password,
      'role': details.role.wireName,
      'invite_code': details.inviteCode.trim(),
    },
    decode: StaffIdentity.decode,
    cancelToken: cancellation,
  );

  Future<LoginResult> login(
    SignInDetails details,
    DateTime requestStartedAt,
    CancelToken cancellation,
  ) => _client.request(
    FoodSetuEndpoint(FoodSetuOperation.login),
    body: {'mobile': details.mobile, 'password': details.password},
    decode: (data) => LoginResult.decode(data, requestStartedAt),
    cancelToken: cancellation,
  );

  Future<StaffIdentity> verify(
    AuthorizeRequest authorize,
    CancelToken cancellation,
  ) => _client.verifyCandidate(
    authorize: authorize,
    decode: StaffIdentity.decode,
    cancelToken: cancellation,
  );

  Future<void> logout(CancelToken cancellation) => _client.request<void>(
    FoodSetuEndpoint(FoodSetuOperation.logout),
    decode: (_) {},
    cancelToken: cancellation,
  );
}
