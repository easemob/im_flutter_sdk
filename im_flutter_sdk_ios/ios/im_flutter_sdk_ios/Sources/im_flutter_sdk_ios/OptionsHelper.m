//
//  EMOptions+Flutter.m
//  im_flutter_sdk
//
//  Created by 杜洁鹏 on 2020/10/12.
//

#import "OptionsHelper.h"
#import "ChatHeaders.h"

@implementation EMOptions (Helper)
- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"appKey"] = self.appkey;
    data[@"autoLogin"] = @(self.isAutoLogin);
    data[@"debugModel"] = @(self.enableConsoleLog);
    data[@"requireAck"] = @(self.enableRequireReadAck);
    data[@"requireDeliveryAck"] = @(self.enableDeliveryAck);
    data[@"sortMessageByServerTime"] = @(self.sortMessageByServerTime);
    data[@"acceptInvitationAlways"] = @(self.autoAcceptFriendInvitation);
    data[@"autoAcceptGroupInvitation"] = @(self.autoAcceptGroupInvitation);
    data[@"deleteMessagesAsExitGroup"] = @(self.deleteMessagesOnLeaveGroup);
    data[@"deleteMessagesAsExitChatRoom"] = @(self.deleteMessagesOnLeaveChatroom);
    data[@"isAutoDownload"] = @(self.autoDownloadThumbnail);
    data[@"isChatRoomOwnerLeaveAllowed"] = @(self.canChatroomOwnerLeave);
    data[@"serverTransfer"] = @(self.isAutoTransferMessageAttachments);
    data[@"loadEmptyConversations"] = @(self.loadEmptyConversations);
    data[@"usingHttpsOnly"] = @(self.usingHttpsOnly);
    data[@"pushConfig"] = @{@"pushConfig": @{@"apnsCertName": self.apnsCertName}};
    data[@"enableDNSConfig"] = @(self.enableDnsConfig);
    data[@"imPort"] = @(self.chatPort);
    data[@"imServer"] = self.chatServer;
    data[@"webSocketServer"] = self.webSocketServer;
    data[@"webSocketPort"] = @(self.webSocketPort);
    data[@"restServer"] = self.restServer;
    data[@"dnsUrl"] = self.dnsURL;
    data[@"areaCode"] = @(self.area);
    data[@"deviceName"] = self.customDeviceName;
    data[@"osType"] = @(self.customOSType);
    // 450
    data[@"useReplacedMessageContents"] = @(self.useReplacedMessageContents);
    data[@"enableTLS"] = @(self.enableTLSConnection);
    data[@"messagesReceiveCallbackIncludeSend"] = @(self.includeSendMessageInMessageListener);
    data[@"regardImportMessagesAsRead"] = @(self.regardImportMessagesAsRead);
    // 481
    data[@"loginExtensionInfo"] = self.loginExtensionInfo;
    
    return data;
}
+ (EMOptions *)fromJson:(NSDictionary *)aJson {
    EMOptions *options = nil;
    if(aJson[@"appKey"] != nil) {
        options = [EMOptions optionsWithAppkey:aJson[@"appKey"]];
    }else {
#if defined(AgoraChat)
        // shengwang
        options = [EMOptions optionsWithAppId:aJson[@"appId"]];
#endif
    }

    options.platform = EMSDKPlatformFlutter;

    options.isAutoLogin = [aJson[@"autoLogin"] boolValue];
    options.enableConsoleLog = YES;// [aJson[@"debugModel"] boolValue];
    options.enableRequireReadAck = [aJson[@"requireAck"] boolValue];
    options.enableDeliveryAck = [aJson[@"requireDeliveryAck"] boolValue];
    options.sortMessageByServerTime = [aJson[@"sortMessageByServerTime"] boolValue];
    options.autoAcceptFriendInvitation = [aJson[@"acceptInvitationAlways"] boolValue];
    options.autoAcceptGroupInvitation = [aJson[@"autoAcceptGroupInvitation"] boolValue];
    options.deleteMessagesOnLeaveGroup = [aJson[@"deleteMessagesAsExitGroup"] boolValue];
    options.deleteMessagesOnLeaveChatroom = [aJson[@"deleteMessagesAsExitChatRoom"] boolValue];
    options.autoDownloadThumbnail = [aJson[@"isAutoDownload"] boolValue];
    options.canChatroomOwnerLeave = [aJson[@"isChatRoomOwnerLeaveAllowed"] boolValue];
    options.isAutoTransferMessageAttachments = [aJson[@"serverTransfer"] boolValue];
    options.loadEmptyConversations = [aJson[@"loadEmptyConversations"] boolValue];
    options.usingHttpsOnly = [aJson[@"usingHttpsOnly"] boolValue];
    options.apnsCertName = aJson[@"pushConfig"][@"apnsCertName"];
    options.enableDnsConfig = [aJson[@"enableDNSConfig"] boolValue];
    options.chatPort = [aJson[@"imPort"] intValue];
    options.chatServer = aJson[@"imServer"];
    options.webSocketServer = aJson[@"webSocketServer"];
    options.webSocketPort = [aJson[@"webSocketPort"] intValue];
    options.restServer = aJson[@"restServer"];
    // Match Dart ChatOptions.toJson key "dnsUrl" (fallback to legacy "dnsURL") (HIM-24754).
    options.dnsURL = aJson[@"dnsUrl"] ?: aJson[@"dnsURL"];
    options.area = [aJson[@"areaCode"] intValue];
    options.customDeviceName = aJson[@"deviceName"];
    // 450
    options.enableTLSConnection = [aJson[@"enableTLS"] boolValue];
    options.useReplacedMessageContents = [aJson[@"useReplacedMessageContents"] boolValue];
    options.includeSendMessageInMessageListener = [aJson[@"messagesReceiveCallbackIncludeSend"] boolValue];
    options.regardImportMessagesAsRead = [aJson[@"regardImportMessagesAsRead"] boolValue];
    
    if(aJson[@"osType"]) {
        options.customOSType = [aJson[@"osType"] intValue];
    }
    
    // 481
    options.loginExtensionInfo = aJson[@"loginExtensionInfo"];
    
    // 4.10
    options.workPathCopiable = [aJson[@"workPathCopiable"] boolValue];
    // 4.22.0
    options.enableUserInfo = [aJson[@"enableUserInfo"] boolValue];
    options.enableAutoSyncContacts = [aJson[@"enableAutoSyncContacts"] boolValue];
    // 4.24.0
    if (aJson[@"ntpServers"] && ![aJson[@"ntpServers"] isKindOfClass:[NSNull class]]) {
        options.ntpServers = aJson[@"ntpServers"];
    }
    // 4.25.0
    options.enableChatroomConversation = [aJson[@"enableChatroomConversation"] boolValue];
    options.autoLoadConversations = [aJson[@"autoLoadConversations"] boolValue];
    // 4.27.0
    if ([aJson[@"dedicatedDomain"] isKindOfClass:NSString.class]) {
        options.dedicatedDomain = aJson[@"dedicatedDomain"];
    }
    if (aJson[@"useAgoraChatDomain"] && ![aJson[@"useAgoraChatDomain"] isKindOfClass:[NSNull class]]) {
        options.useAgoraChatDomain = [aJson[@"useAgoraChatDomain"] boolValue];
    }
    if (aJson[@"disconnectNotifyThreshold"] && ![aJson[@"disconnectNotifyThreshold"] isKindOfClass:[NSNull class]]) {
        options.disconnectNotifyThreshold = [aJson[@"disconnectNotifyThreshold"] integerValue];
    }
    // The certificate names are initialization options: the native SDK reads them when a device
    // token is bound, and an empty certificate name makes the binding fail with
    // EMErrorUserIllegalArgument. Precedence is: a non-empty notifierName passed to
    // bindDeviceToken at runtime (see PushManagerWrapper) > the top-level apnsCertName option >
    // the legacy pushConfig.apnsCertName written above by the deprecated ChatOptions.enableAPNs
    // setter.
    // The assignment is therefore skipped when the option is absent, which keeps the legacy setter
    // working.
    if (aJson[@"apnsCertName"] && ![aJson[@"apnsCertName"] isKindOfClass:[NSNull class]]) {
        options.apnsCertName = aJson[@"apnsCertName"];
    }
    if (aJson[@"pushKitCertName"] && ![aJson[@"pushKitCertName"] isKindOfClass:[NSNull class]]) {
        options.pushKitCertName = aJson[@"pushKitCertName"];
    }
    return options;
}

+ (NSDictionary *)extSettings:(NSDictionary *)aJson {
    return aJson[@"extSettings"];
}
@end
