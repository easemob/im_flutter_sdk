import 'package:im_flutter_sdk/src/tools/chat_extension.dart';

/// ~english
/// The ChatRTCTokenInfo class, which contains the Agora RTC token information.
/// ~end
///
/// ~chinese
/// RTC Token 信息类。
/// ~end
class ChatRTCTokenInfo {
  ChatRTCTokenInfo({
    required this.rtcToken,
    required this.expireTimeStamp,
    required this.uid,
  });

  Map toJson() {
    Map data = {};
    data.putIfNotNull("rtcToken", rtcToken);
    data.putIfNotNull("expireTimeStamp", expireTimeStamp);
    data.putIfNotNull("uid", uid);

    return data;
  }

  factory ChatRTCTokenInfo.fromJson(Map map) {
    return ChatRTCTokenInfo(
      rtcToken: map["rtcToken"],
      expireTimeStamp: map["expireTimeStamp"],
      uid: map["uid"],
    );
  }

  /// ~english
  /// The RTC token.
  /// ~end
  ///
  /// ~chinese
  /// RTC Token。
  /// ~end
  final String? rtcToken;

  /// ~english
  /// The Unix timestamp when the RTC token expires, in seconds.
  /// ~end
  ///
  /// ~chinese
  /// RTC Token 过期的 Unix 时间戳，单位为秒。
  /// ~end
  final int? expireTimeStamp;

  /// ~english
  /// The Agora RTC UID matching the current Agora Chat user ID.
  /// ~end
  ///
  /// ~chinese
  /// 当前即时通讯 IM 用户 ID 对应的 RTC UID。
  /// ~end
  final int? uid;
}
