import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';

void main() {
  test('EMError preserves the native code and description', () {
    final error = EMError.fromJson(<String, Object>{
      'code': 201,
      'description': 'User is not logged in',
    });

    expect(error.code, 201);
    expect(error.description, 'User is not logged in');
  });

  test('hasErrorFromResult throws the native EMError', () {
    expect(
      () => EMError.hasErrorFromResult(<String, Object>{
        'error': <String, Object>{
          'code': 201,
          'description': 'platform-specific text',
        },
      }),
      throwsA(
        isA<EMError>().having((error) => error.code, 'code', 201).having(
              (error) => error.description,
              'description',
              'platform-specific text',
            ),
      ),
    );
  });

  test('hasErrorFromResult accepts a successful result', () {
    expect(
      () => EMError.hasErrorFromResult(<String, Object>{'result': true}),
      returnsNormally,
    );
  });

  test('Reaction V2 error codes match the contract', () {
    expect(ChatError.REACTION_NOT_ENABLED, 1303);
    expect(ChatError.REACTION_EXT_TOO_LARGE, 1307);
    expect(ChatError.REACTION_UPDATE_TARGET_NOT_FOUND, 1309);
    expect(ChatError.REACTION_MESSAGE_NOT_ALLOWED, 1311);
  });
}
