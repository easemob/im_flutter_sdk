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
    data[@"debugModel"] = @(self.enableConsoleLog);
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
    // 5.1.0
    data[@"autoLoadConversations"] = @(self.autoLoadConversations);
    data[@"enableChatroomConversation"] = @(self.enableChatroomConversation);
    data[@"usingHttpsOnly"] = @(self.usingHttpsOnly);
    data[@"enableDNSConfig"] = @(self.enableDnsConfig);
    // 5.2.0
    data[@"dohVendor"] = @(self.dohVendor);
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
    data[@"dataSyncType"] = @(self.dataSyncType);
    // 5.0.0
    data[@"apnsCertName"] = self.apnsCertName;
    data[@"pushKitCertName"] = self.pushKitCertName;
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

    // Core stdout (cout) logging is permanently disabled here: it only reaches
    // the Xcode console and duplicates the OSLogForwarder output there. Console
    // observability is provided by OSLogForwarder (unified log), gated by the
    // Dart-side `debugMode` option. The log file is written by core
    // regardless of this switch.
    options.enableConsoleLog = NO;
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
    // 5.1.0
    if (aJson[@"autoLoadConversations"] && ![aJson[@"autoLoadConversations"] isKindOfClass:[NSNull class]]) {
        options.autoLoadConversations = [aJson[@"autoLoadConversations"] boolValue];
    }
    // 5.2.0
    if (aJson[@"disconnectNotifyThreshold"] && ![aJson[@"disconnectNotifyThreshold"] isKindOfClass:[NSNull class]]) {
        options.disconnectNotifyThreshold = [aJson[@"disconnectNotifyThreshold"] integerValue];
    }
    if (aJson[@"enableChatroomConversation"] && ![aJson[@"enableChatroomConversation"] isKindOfClass:[NSNull class]]) {
        options.enableChatroomConversation = [aJson[@"enableChatroomConversation"] boolValue];
    }
    options.usingHttpsOnly = [aJson[@"usingHttpsOnly"] boolValue];
    options.enableDnsConfig = [aJson[@"enableDNSConfig"] boolValue];
    // 5.2.0: effective only when DNS config is enabled; must stay outside any
    // !enableDnsConfig private-deployment gating.
    if (aJson[@"dohVendor"] && ![aJson[@"dohVendor"] isKindOfClass:[NSNull class]]) {
        options.dohVendor = [aJson[@"dohVendor"] integerValue];
    }
    options.chatPort = [aJson[@"imPort"] intValue];
    options.chatServer = aJson[@"imServer"];
    options.webSocketServer = aJson[@"webSocketServer"];
    options.webSocketPort = [aJson[@"webSocketPort"] intValue];
    options.restServer = aJson[@"restServer"];
    options.dnsURL = aJson[@"dnsURL"];
    options.area = (AreaCode)[aJson[@"areaCode"] intValue];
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
    // 4.24.0
    if (aJson[@"ntpServers"] && ![aJson[@"ntpServers"] isKindOfClass:[NSNull class]]) {
        options.ntpServers = aJson[@"ntpServers"];
    }
    // 5.0.0
    if (aJson[@"dataSyncType"] && ![aJson[@"dataSyncType"] isKindOfClass:[NSNull class]]) {
        options.dataSyncType = (EMDataSyncType)[aJson[@"dataSyncType"] integerValue];
    }
    // 5.3.0
    if (aJson[@"autoFetchReactionLatestUsers"] && ![aJson[@"autoFetchReactionLatestUsers"] isKindOfClass:[NSNull class]]) {
        options.autoFetchReactionLatestUsers = [aJson[@"autoFetchReactionLatestUsers"] boolValue];
    }
    // The certificate names can only be set here, at initialization time: both are read by the
    // native SDK when a device token is bound, and must not be modified while the app is running.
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
