//
//  EMClientWrapper.m
//  
//
//  Created by 杜洁鹏 on 2019/10/8.
//

#import "ClientWrapper.h"
#import "MethodKeys.h"
#import "ChatManagerWrapper.h"
#import "ContactManagerWrapper.h"
#import "ConversationWrapper.h"
#import "GroupManagerWrapper.h"
#import "ChatroomManagerWrapper.h"
#import "PushManagerWrapper.h"
#import "DeviceConfigHelper.h"
#import "ErrorHelper.h"
#import "OptionsHelper.h"
#import "UserInfoManagerWrapper.h"
#import "PresenceManagerWrapper.h"
#import "ThreadManagerWrapper.h"
#import "MessageWrapper.h"
#import "ProgressManager.h"
#import "ListenerHandle.h"
#import "EnumTools.h"
#import "OSLogForwarder.h"

static NSString *const disableIosEnterBackground = @"disableIosEnterBackground";

@interface ClientWrapper () <EMClientDelegate, EMMultiDevicesDelegate, FlutterPlugin>
{
    ChatManagerWrapper *_chatManager;
    ContactManagerWrapper *_contactManager;
    ConversationWrapper *_conversationManager;
    GroupManagerWrapper *_groupManager;
    ChatroomManagerWrapper *_roomManager;
    PushManagerWrapper *_pushManager;
    UserInfoManagerWrapper *_userInfoManager;
    PresenceManagerWrapper *_presenceManager;
    ThreadManagerWrapper *_threadManager;
    MessageWrapper *_msgWrapper;
    ProgressManager *_progressManager;
}
@end

@implementation ClientWrapper {
    EMOptions *_options;
}



- (void)sendDataToFlutter:(NSDictionary *)aData {
    if (aData == nil) {
        return;
    }
    [self.channel invokeMethod:ChatSendDataToFlutter
                     arguments:aData];
}


- (instancetype)initWithChannelName:(NSString *)aChannelName
                          registrar:(NSObject<FlutterPluginRegistrar>*)registrar {
    if(self = [super initWithChannelName:aChannelName
                               registrar:registrar]) {
        
    }
    return self;
}

#pragma mark - FlutterPlugin

- (void)handleMethodCall:(FlutterMethodCall*)call result:(FlutterResult)result {
    if ([ChatInit isEqualToString:call.method])
    {
        [self initSDKWithDict:call.arguments
                  channelName:call.method
                       result:result];
    }
    else if ([ChatLogin isEqualToString:call.method])
    {
        [self login:call.arguments
        channelName:call.method
             result:result];
    }
    else if ([ChatLogout isEqualToString:call.method])
    {
        [self logout:call.arguments
         channelName:call.method
              result:result];
    }
    else if ([ChatChangeAppKey isEqualToString:call.method])
    {
        [self changeAppKey:call.arguments
               channelName:call.method
                    result:result];
    }
    else if ([ChatCompressLogs isEqualToString:call.method])
    {
        [self compressLogs:call.arguments
               channelName:call.method
                    result:result];
    }
    else if ([ChatGetLoggedInDevicesFromServer isEqualToString:call.method])
    {
        [self getLoggedInDevicesFromServer:call.arguments
                               channelName:call.method
                                    result:result];
    }
    else if ([ChatKickDevice isEqualToString:call.method])
    {
        [self kickDevice:call.arguments
             channelName:call.method
                  result:result];
    }
    else if ([ChatKickAllDevices isEqualToString:call.method])
    {
        [self kickAllDevices:call.arguments
                 channelName:call.method
                      result:result];
    }
    else if([ChatGetCurrentUser isEqualToString:call.method])
    {
        [self getCurrentUser:call.arguments
                 channelName:call.method
                      result:result];
    }
    else if([ChatGetToken isEqualToString:call.method])
    {
        [self getToken:call.arguments
           channelName:call.method
                result:result];
    }
    else if([ChatGetCurrentDeviceId isEqualToString:call.method])
    {
        [self getCurrentDeviceId:call.arguments
                     channelName:call.method
                          result:result];
    }
    else if([ChatIsConnected isEqualToString:call.method])
    {
        [self isConnected:call.arguments
              channelName:call.method
                   result:result];
    }
    // 5.2.0
    else if([ChatGetConnectionState isEqualToString:call.method])
    {
        [self getConnectionState:call.arguments
                     channelName:call.method
                          result:result];
    }
    else if([ChatFetchRTCTokenInfo isEqualToString:call.method])
    {
        [self fetchRTCTokenInfo:call.arguments
                    channelName:call.method
                         result:result];
    }
    else if([ChatFetchUsersByRtcUids isEqualToString:call.method])
    {
        [self fetchUsersByRtcUids:call.arguments
                      channelName:call.method
                           result:result];
    }
    else if ([ChatRenewToken isEqualToString:call.method]){
        [self renewToken:call.arguments
             channelName:call.method
                  result:result];
    }else if ([ChatStartCallback isEqualToString:call.method]){
        [self startCallBack:call.arguments
                channelName:call.method
                     result:result];
    }
    // 481
    else if ([ChatUpdateUsingHttpsOnlySetting isEqualToString:call.method]){
        [self updateUsingHttpsOnlySetting:call.arguments
                              channelName:call.method
                                   result:result];
    }
    else if ([ChatUpdateLoginExtensionInfo isEqualToString:call.method]){
        [self updateLoginExtensionInfo:call.arguments
                           channelName:call.method
                                result:result];
    }
    else if ([ChatUpdateDeleteMessagesWhenLeaveGroupSetting isEqualToString:call.method]){
        [self updateDeleteMessagesWhenLeaveGroupSetting:call.arguments
                                            channelName:call.method
                                                 result:result];
    }
    else if ([ChatUpdateDeleteMessageWhenLeaveRoomSetting isEqualToString:call.method]){
        [self updateDeleteMessageWhenLeaveRoomSetting:call.arguments
                                          channelName:call.method
                                               result:result];
    }
    else if ([ChatUpdateRoomOwnerCanLeaveSetting isEqualToString:call.method]){
        [self updateRoomOwnerCanLeaveSetting:call.arguments
                                 channelName:call.method
                                      result:result];
    }
    else if ([ChatUpdateAutoAcceptGroupInvitationSetting isEqualToString:call.method]){
        [self updateAutoAcceptGroupInvitationSetting:call.arguments
                                         channelName:call.method
                                              result:result];
    }
    else if ([ChatUpdateAcceptInvitationAlways isEqualToString:call.method]){
        [self updateAcceptInvitationAlways:call.arguments
                               channelName:call.method
                                    result:result];
    }
    else if ([ChatUpdateAutoDownloadAttachmentThumbnailSetting isEqualToString:call.method]){
        [self updateAutoDownloadAttachmentThumbnailSetting:call.arguments
                                               channelName:call.method
                                                    result:result];
    }
    else if ([ChatUpdateDeliveryAckSetting isEqualToString:call.method]){
        [self updateDeliveryAckSetting:call.arguments
                           channelName:call.method
                                result:result];
    }
    else if ([ChatUpdateSortMessageByServerTimeSetting isEqualToString:call.method]){
        [self updateSortMessageByServerTimeSetting:call.arguments
                                       channelName:call.method
                                            result:result];
    }
    else if ([ChatUpdateMessagesReceiveCallbackIncludeSendSetting isEqualToString:call.method]){
        [self updateMessagesReceiveCallbackIncludeSendSetting:call.arguments
                                                  channelName:call.method
                                                       result:result];
    }
    else if ([ChatUpdateRegradeMessagesSetting isEqualToString:call.method]){
        [self updateRegradeMessagesSetting:call.arguments
                               channelName:call.method
                                    result:result];
    }
    else if ([changeAppId isEqual:call.method]) {
        [self changeAppId:call.arguments
              channelName:call.method
                   result:result];
    }
    
    else {
        [super handleMethodCall:call result:result];
    }
}


- (void)analyzeExtSettings:(NSDictionary *)param {
    NSDictionary *extSettings = [EMOptions extSettings:param];
    if(extSettings[@"disableIosEnterBackground"] == nil || [extSettings[@"disableIosEnterBackground"] boolValue] == NO) {
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(enterBackgroundNotification)
                                                     name:UIApplicationDidEnterBackgroundNotification
                                                   object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(enterForegroundNotification)
                                                     name:UIApplicationWillEnterForegroundNotification
                                                   object:nil];
    }
}


- (void)enterBackgroundNotification {
    UIApplication *app = [UIApplication sharedApplication];
    [EMClient.sharedClient applicationDidEnterBackground:app];
}
- (void)enterForegroundNotification {
    UIApplication *app = [UIApplication sharedApplication];
    [EMClient.sharedClient applicationWillEnterForeground:app];
}


#pragma mark - Actions
- (void)initSDKWithDict:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    
    __weak typeof(self) weakSelf = self;
    
    if(_options) {
        [weakSelf wrapperCallBack:result
                      channelName:ChatInit
                            error:nil
                           object:nil];
        return;
    }
    
    _options = [EMOptions fromJson:param];
    [self analyzeExtSettings:param];

    // The Dart-side `debugMode` option gates the unified log forwarding
    // (default off). The wire key is `debugModel` (ChatOptions.toJson).
    // Core's own console output stays disabled regardless
    // (OptionsHelper forces EMOptions.enableConsoleLog = NO).
    [OSLogForwarder setEnabled:[param[@"debugModel"] boolValue]];

    EMError *aError = [EMClient.sharedClient initializeSDKWithOptions:_options];
    if (aError) {
        // When init fails (e.g. invalid appKey format), clear _options,
        // otherwise a retried init returns fake success because _options is non-nil.
        _options = nil;
        [weakSelf wrapperCallBack:result
                      channelName:ChatInit
                            error:aError
                           object:nil];
        return;
    }

    [self registerManagers];
    [weakSelf wrapperCallBack:result
                  channelName:ChatInit
                        error:nil
                       object:nil];
}


- (void)registerManagers {
    [self clearAllListener];
    [EMClient.sharedClient addDelegate:self delegateQueue:nil];
    [EMClient.sharedClient addMultiDevicesDelegate:self delegateQueue:nil];
    _chatManager = [[ChatManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_manager")registrar:self.flutterPluginRegister];
    _contactManager = [[ContactManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_contact_manager") registrar:self.flutterPluginRegister];
    _conversationManager = [[ConversationWrapper alloc] initWithChannelName:EMChannelName(@"chat_conversation") registrar:self.flutterPluginRegister];
    _groupManager = [[GroupManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_group_manager") registrar:self.flutterPluginRegister];
    _groupManager.clientWrapper = self;
    _roomManager =[[ChatroomManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_room_manager") registrar:self.flutterPluginRegister];
    _pushManager =[[PushManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_push_manager") registrar:self.flutterPluginRegister];
    _userInfoManager = [[UserInfoManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_userInfo_manager") registrar:self.flutterPluginRegister];
    _presenceManager = [[PresenceManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_presence_manager") registrar:self.flutterPluginRegister];
    _threadManager = [[ThreadManagerWrapper alloc] initWithChannelName:EMChannelName(@"chat_thread_manager") registrar:self.flutterPluginRegister];

    _msgWrapper = [[MessageWrapper alloc] initWithChannelName:EMChannelName(@"chat_message") registrar:self.flutterPluginRegister];
    
    _progressManager = [[ProgressManager alloc] initWithChannelName:EMChannelName(@"file_progress_manager")  registrar:self.flutterPluginRegister];
}

- (void)clearAllListener {
    [_chatManager unRegisterEaseListener];
    [_contactManager unRegisterEaseListener];
    [_conversationManager unRegisterEaseListener];
    [_groupManager unRegisterEaseListener];
    [_roomManager unRegisterEaseListener];
    [_userInfoManager unRegisterEaseListener];
    [_presenceManager unRegisterEaseListener];
    [_threadManager unRegisterEaseListener];
    [_msgWrapper unRegisterEaseListener];
    [super unRegisterEaseListener];
    [EMClient.sharedClient removeDelegate:self];
    [EMClient.sharedClient removeMultiDevicesDelegate:self];
}

// Called by the superclass; no need to call clearAllListener, every manager is invoked by the superclass.
- (void)unRegisterEaseListener {
    [EMClient.sharedClient removeDelegate:self];
    [EMClient.sharedClient removeMultiDevicesDelegate:self];
}

- (ProgressManager *)progressManager {
    return _progressManager;
}

- (void)login:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    NSString *username = param[@"userId"];
    NSString *token = param[@"token"];
    [EMClient.sharedClient loginWithUsername:username
                                       token:token
                                  completion:^(NSString *aUsername, EMError *aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:EMClient.sharedClient.currentUsername];
    }];
}

- (void)logout:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    BOOL unbindToken = [param[@"unbindToken"] boolValue];
    [EMClient.sharedClient logout:unbindToken completion:^(EMError *aError) {
        if(aError == nil) {
            [ListenerHandle.sharedInstance clearHandle];
        }
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}

- (void)changeAppKey:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    NSString *appKey = param[@"appKey"];
    EMError *aError = [EMClient.sharedClient changeAppkey:appKey];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:aError
                       object:@(!aError)];
}


- (void)getCurrentUser:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString* username = EMClient.sharedClient.currentUsername;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:username];
    
}

- (void)compressLogs:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    [EMClient.sharedClient getLogFilesPathWithCompletion:^(NSString *aPath, EMError *aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:aPath];
    }];
}

- (void)kickDevice:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    NSString *username = param[@"userId"];
    NSString *token = param[@"token"];
    NSString *resource = param[@"resource"];
    [EMClient.sharedClient kickDeviceWithUserId:username token:token resource:resource completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}

- (void)kickAllDevices:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    NSString *username = param[@"userId"];
    NSString *token = param[@"token"];
    [EMClient.sharedClient kickAllDevicesWithUserId:username token:token completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}


- (void)getToken:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    [self wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:EMClient.sharedClient.accessUserToken];
}

- (void)getCurrentDeviceId:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    EMDeviceConfig *currentDeviceConfig = [EMClient.sharedClient getDeviceConfig:nil];

    NSDictionary *deviceInfo;
    if (currentDeviceConfig) {
        // Build the dictionary manually to avoid crashes from nil values
        NSString *resource = currentDeviceConfig.resource ?: @"";
        NSString *deviceUUID = currentDeviceConfig.deviceUUID ?: @"";
        NSString *deviceName = currentDeviceConfig.deviceName ?: @"";

        deviceInfo = @{
            @"resource": resource,
            @"deviceUUID": deviceUUID,
            @"deviceName": deviceName
        };
    } else {
        // Return empty fields when the SDK is uninitialized or the fetch fails
        deviceInfo = @{
            @"resource": @"",
            @"deviceUUID": @"",
            @"deviceName": @""
        };
    }

    [self wrapperCallBack:result
              channelName:aChannelName
                    error:nil
                   object:deviceInfo];
}

- (void)isConnected:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    [self wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:@(EMClient.sharedClient.isConnected)];
}

// 5.2.0
- (void)getConnectionState:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    NSInteger state;
    switch (EMClient.sharedClient.connectionState) {
        case EMConnectionConnected:
            state = 0;
            break;
        case EMConnectionDisconnected:
            state = 1;
            break;
        case EMConnectionConnecting:
            state = 2;
            break;
    }
    [self wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:@(state)];
}

// 5.2.0
- (void)fetchRTCTokenInfo:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    __weak typeof(self)weakSelf = self;
    NSString *channel = param[@"channelName"];
    [EMClient.sharedClient getRTCTokenWithChannel:channel
                                       completion:^(NSUInteger rtcUId, NSString * _Nullable aToken, NSInteger expiredTs, EMError * _Nullable aError) {
        if (aError) {
            [weakSelf wrapperCallBack:result
                          channelName:aChannelName
                                error:aError
                               object:nil];
            return;
        }
        NSDictionary *data = @{
            @"rtcToken": aToken ?: @"",
            @"expireTimeStamp": @(expiredTs),
            @"uid": @(rtcUId)
        };
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:nil
                           object:data];
    }];
}

- (void)fetchUsersByRtcUids:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    __weak typeof(self)weakSelf = self;
    NSArray *uids = param[@"rtcUids"];
    [EMClient.sharedClient getUserIdByRTCUIds:uids
                                   completion:^(NSDictionary<NSNumber*,NSString*> * _Nullable accountInfos, EMError * _Nullable aError) {
        // The channel uses FlutterJSONMethodCodec: JSON object keys must be
        // strings, so convert the NSNumber RTC UIDs explicitly.
        NSMutableDictionary *data = [NSMutableDictionary dictionary];
        [accountInfos enumerateKeysAndObjectsUsingBlock:^(NSNumber *key, NSString *value, BOOL *stop) {
            data[key.stringValue] = value ?: @"";
        }];
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:data];
    }];
}

- (void)renewToken:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    __weak typeof(self)weakSelf = self;
    NSString *token = param[@"token"];
    [EMClient.sharedClient renewToken:token completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}

- (void)getLoggedInDevicesFromServer:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    NSString *username = param[@"userId"];
    NSString *token = param[@"token"];
    [EMClient.sharedClient getLoggedInDevicesFromServerWithUserId:username
                                                            token:token
                                                       completion:^(NSArray<EMDeviceConfig *> * _Nullable aList, EMError * _Nullable aError)
     {
        NSMutableArray *list = [NSMutableArray array];
        for (EMDeviceConfig *deviceInfo in aList) {
            [list addObject:[deviceInfo toJson]];
        }
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:list];
    }];
}

- (void)startCallBack:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result{
    __weak typeof(self)weakSelf = self;
    [ListenerHandle.sharedInstance startCallback];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

#pragma - mark EMClientDelegate

- (void)connectionStateDidChange:(EMConnectionState)aConnectionState {
    BOOL isConnected = aConnectionState == EMConnectionConnected;
    if (isConnected) {
        [self.channel invokeMethod:ChatOnConnected
                         arguments:nil];
    }else {
        // The platform reports this disconnection without a reason code.
        [self emitDisconnectedWithCode:nil params:nil];
    }
}

// 5.0.0
// The single entry point of the disconnection event. The platform expresses the reason
// through different callbacks, which are mapped back to the platform reason code here.
- (void)emitDisconnectedWithCode:(NSNumber *_Nullable)code params:(NSDictionary *_Nullable)extra {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    if (code) {
        data[@"errorCode"] = code;
    }
    if (extra) {
        [data addEntriesFromDictionary:extra];
    }
    [self.channel invokeMethod:ChatOnDisconnected arguments:data];
}

// Agora token will expire soon
- (void)tokenWillExpire:(EMErrorCode)aErrorCode {
    [self.channel invokeMethod:ChatOnTokenWillExpire arguments:nil];
}

// Agora token expired
- (void)tokenDidExpire:(EMErrorCode)aErrorCode {
    [ListenerHandle.sharedInstance clearHandle];
    [self.channel invokeMethod:ChatOnTokenDidExpire
                     arguments:nil];
}

//- (void)userAccountDidLoginFromOtherDevice:(NSString *)aDeviceName {
//    [EMListenerHandle.sharedInstance clearHandle];
//    [self.channel invokeMethod:ChatOnUserDidLoginFromOtherDevice
//                     arguments:@{@"deviceName": aDeviceName}];
//}

- (void)onOfflineMessageSyncStart {
    [self.channel invokeMethod:onOfflineMessageSyncStart
                     arguments:nil];
}

- (void)onOfflineMessageSyncFinish {
    [self.channel invokeMethod:onOfflineMessageSyncFinish
                     arguments:nil];
}

#pragma mark - 5.0.0

- (void)syncDataStartWithType:(EMDataSyncType)type {
    [self.channel invokeMethod:ChatOnDataSyncStart
                     arguments:@{@"type": @(type)}];
}

- (void)syncDataFinished:(EMError *)error type:(EMDataSyncType)type {
    [self.channel invokeMethod:ChatOnDataSyncFinish
                     arguments:@{
        @"type": @(type),
        @"error": error ? [error toJson] : [NSNull null]
    }];
}

- (void)onDatabaseOpened:(EMError *)error username:(NSString *)username {
    [self.channel invokeMethod:ChatOnDatabaseOpened
                     arguments:@{
        @"username": username,
        @"error": error ? [error toJson] : [NSNull null]
    }];
}

- (void)userAccountDidRemoveFromServer {
    [ListenerHandle.sharedInstance clearHandle];
    [self emitDisconnectedWithCode:@(EMErrorUserRemoved) params:nil];
}

- (void)userDidForbidByServer {
    [ListenerHandle.sharedInstance clearHandle];
    [self emitDisconnectedWithCode:@(EMErrorServerServingForbidden) params:nil];
}


- (void)userAccountDidForcedToLogout:(EMError *)aError {
    [ListenerHandle.sharedInstance clearHandle];
    if (!aError) {
        // The reason is unknown, the event is still emitted so that the app is notified.
        [self emitDisconnectedWithCode:nil params:nil];
        return;
    }
    [self emitDisconnectedWithCode:@(aError.code) params:nil];
}

#pragma mark - EMMultiDevicesDelegate

- (void)multiDevicesContactEventDidReceive:(EMMultiDevicesEvent)aEvent
                                  username:(NSString *)aUsername
                                       ext:(NSString *)aExt {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"event"] = @(aEvent);
    data[@"target"] = aUsername;
    data[@"ext"] = aExt;
    [self.channel invokeMethod:ChatOnMultiDeviceContactEvent arguments:data];
}

- (void)multiDevicesGroupEventDidReceive:(EMMultiDevicesEvent)aEvent
                                 groupId:(NSString *)aGroupId
                                     ext:(id)aExt {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"event"] = @(aEvent);
    data[@"target"] = aGroupId;
    data[@"userIds"] = aExt;
    [self.channel invokeMethod:ChatOnMultiDeviceGroupEvent arguments:data];
}

- (void)multiDevicesChatThreadEventDidReceive:(EMMultiDevicesEvent)aEvent
                                 threadId:(NSString *)aThreadId
                                          ext:(id)aExt {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"event"] = @(aEvent);
    data[@"target"] = aThreadId;
    data[@"userIds"] = aExt;
    [self.channel invokeMethod:ChatOnMultiDeviceThreadEvent arguments:data];
}

- (void)multiDevicesMessageBeRemoved:(NSString *)conversationId deviceId:(NSString *)deviceId {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"convId"] = conversationId;
    data[@"deviceId"] = deviceId;
    [self.channel invokeMethod:ChatOnMultiDeviceRemoveMessagesEvent arguments:data];
}

- (void)multiDevicesConversationEvent:(EMMultiDevicesEvent)event
                       conversationId:(NSString *)conversationId
                     conversationType:(EMConversationType)conversationType {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"event"] = @(event);
    data[@"convId"] = conversationId;
    data[@"convType"] = [NSNumber numberWithInteger:[EnumTools conversationTypeToInt:conversationType]];
    [self.channel invokeMethod:ChatOnMultiDevicesConversationEvent arguments:data];
}

//- (void)multiDevicesUndisturbEventNotifyFormOtherDeviceData:(NSString *)undisturbData {
//    
//}


# pragma mark - 481
- (void)userAccountDidLoginFromOtherDeviceWithInfo:(EMLoginExtensionInfo *)info {
    [ListenerHandle.sharedInstance clearHandle];
    NSMutableDictionary *extra = [NSMutableDictionary dictionary];
    if (info.deviceName) {
        extra[@"deviceName"] = info.deviceName;
    }
    if (info.extensionInfo) {
        extra[@"ext"] = info.extensionInfo;
    }
    [self emitDisconnectedWithCode:@(EMErrorUserLoginOnAnotherDevice) params:extra];
}


- (void)updateUsingHttpsOnlySetting:(NSDictionary *)param
                        channelName:(NSString *)aChannelName
                             result:(FlutterResult)result 
{
    __weak typeof(self)weakSelf = self;
    BOOL usingHttpsOnly = [param[@"usingHttpsOnly"] boolValue];
    EMClient.sharedClient.options.usingHttpsOnly = usingHttpsOnly;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateLoginExtensionInfo:(NSDictionary *)param
                     channelName:(NSString *)aChannelName
                          result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    NSString *ext = param[@"extension"];
    EMClient.sharedClient.options.loginExtensionInfo = ext;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateDeleteMessagesWhenLeaveGroupSetting:(NSDictionary *)param
                                      channelName:(NSString *)aChannelName
                                           result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL deleteMessagesWhenLeaveGroup = [param[@"deleteMessagesWhenLeaveGroup"] boolValue];
    EMClient.sharedClient.options.deleteMessagesOnLeaveGroup = deleteMessagesWhenLeaveGroup;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateDeleteMessageWhenLeaveRoomSetting:(NSDictionary *)param
                                    channelName:(NSString *)aChannelName
                                         result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL deleteMessageWhenLeaveRoom = [param[@"deleteMessageWhenLeaveRoom"] boolValue];
    EMClient.sharedClient.options.deleteMessagesOnLeaveChatroom = deleteMessageWhenLeaveRoom;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateRoomOwnerCanLeaveSetting:(NSDictionary *)param
                           channelName:(NSString *)aChannelName
                                result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL roomOwnerCanLeave = [param[@"roomOwnerCanLeave"] boolValue];
    EMClient.sharedClient.options.canChatroomOwnerLeave = roomOwnerCanLeave;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateAutoAcceptGroupInvitationSetting:(NSDictionary *)param
                                   channelName:(NSString *)aChannelName
                                        result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL autoAcceptGroupInvitation = [param[@"autoAcceptGroupInvitation"] boolValue];
    EMClient.sharedClient.options.autoAcceptGroupInvitation = autoAcceptGroupInvitation;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateAcceptInvitationAlways:(NSDictionary *)param
                         channelName:(NSString *)aChannelName
                              result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL acceptInvitationAlways = [param[@"acceptInvitationAlways"] boolValue];
    EMClient.sharedClient.options.autoAcceptFriendInvitation = acceptInvitationAlways;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateAutoDownloadAttachmentThumbnailSetting:(NSDictionary *)param
                                         channelName:(NSString *)aChannelName
                                              result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL autoDownloadThumbnail = [param[@"autoDownloadThumbnail"] boolValue];
    EMClient.sharedClient.options.autoDownloadThumbnail = autoDownloadThumbnail;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateDeliveryAckSetting:(NSDictionary *)param
                     channelName:(NSString *)aChannelName
                          result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL requireDeliveryAck = [param[@"requireDeliveryAck"] boolValue];
    EMClient.sharedClient.options.enableDeliveryAck = requireDeliveryAck;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateSortMessageByServerTimeSetting:(NSDictionary *)param
                                 channelName:(NSString *)aChannelName
                                      result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL sortMessageByServerTime = [param[@"sortMessageByServerTime"] boolValue];
    EMClient.sharedClient.options.sortMessageByServerTime = sortMessageByServerTime;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateMessagesReceiveCallbackIncludeSendSetting:(NSDictionary *)param
                                            channelName:(NSString *)aChannelName
                                                 result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL includeSend = [param[@"includeSend"] boolValue];
    EMClient.sharedClient.options.includeSendMessageInMessageListener = includeSend;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

- (void)updateRegradeMessagesSetting:(NSDictionary *)param
                         channelName:(NSString *)aChannelName
                              result:(FlutterResult)result
{
    __weak typeof(self)weakSelf = self;
    BOOL isRead = [param[@"isRead"] boolValue];
    EMClient.sharedClient.options.regardImportMessagesAsRead = isRead;
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:nil];
}

// shenwang
- (void)changeAppId:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
#if defined(AgoraChat)
    __weak typeof(self)weakSelf = self;
    NSString *appId = param[@"appId"];
    EMError *aError = [EMClient.sharedClient changeAppId:appId];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:aError
                       object:@(!aError)];
#endif
}


@end
