//
//  EMChatManagerWrapper.m
//
//
//  Created by 杜洁鹏 on 2019/10/8.
//

#import "ChatManagerWrapper.h"
#import "MethodKeys.h"
#import "NSArray+Helper.h"
#import "MessageHelper.h"
#import "ConversationHelper.h"
#import "GroupReadReceiptHelper.h"
#import "MessageReadReceiptHelper.h"
#import "ErrorHelper.h"
#import "CursorResultHelper.h"
#import "MessageReactionHelper.h"
#import "MessageReactionChangeHelper.h"
#import "MessageReactionV2Helper.h"
#import "FetchServerMessagesOptionHelper.h"
#import "MessagePinInfoHelper.h"
#import "RecallInfoHelper.h"
#import "EnumTools.h"
#import "Helper.h"
#import "PageResultHelper.h"
#import "SearchServerMessageResultHelper.h"

@interface ChatManagerWrapper () <EMChatManagerDelegate, EMConversationDelegate>
@property (nonatomic, strong) FlutterMethodChannel *messageChannel;

@end

@implementation ChatManagerWrapper
- (instancetype)initWithChannelName:(NSString *)aChannelName
                          registrar:(NSObject<FlutterPluginRegistrar>*)registrar {
    if(self = [super initWithChannelName:aChannelName
                               registrar:registrar]) {
        [EMClient.sharedClient.chatManager addDelegate:self delegateQueue:nil];
        [EMClient.sharedClient.chatManager addConversationDelegate:self delegateQueue:nil];
        FlutterJSONMethodCodec *codec = [FlutterJSONMethodCodec sharedInstance];
        self.messageChannel = [FlutterMethodChannel methodChannelWithName:@"com.chat.im/chat_message"
                                                          binaryMessenger:[registrar messenger]
                                                                    codec:codec];
        
    }
    return self;
}


- (void)unRegisterEaseListener {
    [EMClient.sharedClient.chatManager removeDelegate:self];
    [EMClient.sharedClient.chatManager removeConversationDelegate:self];
}

#pragma mark - FlutterPlugin

- (void)handleMethodCall:(FlutterMethodCall*)call
                  result:(FlutterResult)result {
    if ([ChatSendMessage isEqualToString:call.method]) {
        [self sendMessage:call.arguments
              channelName:call.method
                   result:result];
    } else if ([ChatResendMessage isEqualToString:call.method]) {
        [self resendMessage:call.arguments
                channelName:call.method
                     result:result];
    } else if ([ChatSendMessageReadReceipts isEqualToString:call.method]) {
        [self sendMessageReadReceipts:call.arguments channelName:call.method result:result];
    } else if ([ChatClearConversationUnreadMessageCount isEqualToString:call.method]) {
        [self clearConversationUnreadMessageCount:call.arguments channelName:call.method result:result];
    } else if ([ChatClearAllConversationUnreadMessageCount isEqualToString:call.method]) {
        [self clearAllConversationUnreadMessageCount:call.arguments channelName:call.method result:result];
    } else if ([ChatGetGroupMessageReadReceipts isEqualToString:call.method]) {
        [self getGroupMessageReadReceipts:call.arguments channelName:call.method result:result];
    } else if ([ChatFetchGroupMessageReadReceipts isEqualToString:call.method]) {
        [self fetchGroupMessageReadReceipts:call.arguments channelName:call.method result:result];
    } else if ([ChatRecallMessage isEqualToString:call.method]) {
        [self recallMessage:call.arguments
                channelName:call.method
                     result:result];
    } else if ([ChatGetConversation isEqualToString:call.method]) {
        [self getConversation:call.arguments
                  channelName:call.method
                       result:result];
    } else if ([ChatGetThreadConversation isEqualToString:call.method]) {
        [self getThreadConversation:call.arguments
                        channelName:call.method
                             result:result];
    } else if ([ChatGetMessage isEqualToString:call.method]) {
        [self getMessageWithMessageId:call.arguments
                          channelName:call.method
                               result:result];
    } else if ([ChatGetUnreadMessageCount isEqualToString:call.method]) {
        [self getUnreadMessageCount:call.arguments
                        channelName:call.method
                             result:result];
    } else if ([ChatUpdateChatMessage isEqualToString:call.method]) {
        [self updateChatMessage:call.arguments
                    channelName:call.method
                         result:result];
    } else if ([ChatDownloadAttachment isEqualToString:call.method]) {
        [self downloadAttachment:call.arguments
                     channelName:call.method
                          result:result];
    } else if ([ChatDownloadThumbnail isEqualToString:call.method]) {
        [self downloadThumbnail:call.arguments
                    channelName:call.method
                         result:result];
    } else if ([ChatDownloadMessageAttachmentInCombine isEqualToString:call.method]) {
        [self downloadMessageAttachmentInCombine:call.arguments
                                     channelName:call.method
                                          result:result];
    } else if ([ChatDownloadMessageThumbnailInCombine isEqualToString:call.method]) {
        [self downloadMessageThumbnailInCombine:call.arguments
                                    channelName:call.method
                                         result:result];
    } else if ([ChatImportMessages isEqualToString:call.method]) {
        [self importMessages:call.arguments
                 channelName:call.method
                      result:result];
    } else if ([ChatLoadAllConversations isEqualToString:call.method]) {
        [self loadAllConversations:call.arguments
                       channelName:call.method
                            result:result];
    } else if ([ChatGetConversationsFromDB isEqualToString:call.method]) {
        [self getConversationsFromDB:call.arguments
                        channelName:call.method
                             result:result];
    } else if ([ChatDeleteConversation isEqualToString:call.method]) {
        [self deleteConversation:call.arguments
                     channelName:call.method
                          result:result];
    } else if ([ChatDeleteConversations isEqualToString:call.method]) {
        [self deleteConversations:call.arguments
                      channelName:call.method
                           result:result];
    } else if ([ChatFetchHistoryMessagesByOptions isEqualToString:call.method]) {
        [self fetchHistoryMessagesByOptions:call.arguments
                                channelName:call.method
                                     result:result];
    } else if ([ChatSearchChatMsgFromDB isEqualToString:call.method]) {
        [self searchChatMsgFromDB:call.arguments
                      channelName:call.method
                           result:result];
    } else if ([ChatDeleteRemoteConversation isEqualToString:call.method]){
        [self deleteRemoteConversation:call.arguments
                           channelName:call.method
                                result:result];
    } else if ([ChatDeleteMessagesBeforeTimestamp isEqualToString:call.method]){
        [self deleteMessagesBeforeTimestamp:call.arguments
                                channelName:call.method
                                     result:result];
    } else if ([ChatTranslateMessage isEqualToString:call.method]) {
        [self translateMessage:call.arguments
                   channelName:call.method
                        result:result];
    } else if ([ChatFetchSupportedLanguages isEqualToString:call.method]) {
        [self fetchSupportLanguages:call.arguments
                        channelName:call.method
                             result:result];
    } else if ([ChatAddReaction isEqualToString:call.method]) {
        [self addReaction:call.arguments
              channelName:call.method
                   result:result];
    } else if ([ChatRemoveReaction isEqualToString:call.method]) {
        [self removeReaction:call.arguments
                 channelName:call.method
                      result:result];
    } else if ([ChatFetchReactionList isEqualToString:call.method]) {
        [self fetchReactionList:call.arguments
                    channelName:call.method
                         result:result];
    } else if ([ChatFetchReactionDetail isEqualToString:call.method]) {
        [self fetchReactionDetail:call.arguments
                      channelName:call.method
                           result:result];
    } else if ([ChatAddReactionV2 isEqualToString:call.method]) {
        [self addReactionV2:call.arguments
                channelName:call.method
                     result:result];
    } else if ([ChatUpdateReactionV2 isEqualToString:call.method]) {
        [self updateReactionV2:call.arguments
                   channelName:call.method
                        result:result];
    } else if ([ChatRemoveReactionV2 isEqualToString:call.method]) {
        [self removeReactionV2:call.arguments
                   channelName:call.method
                        result:result];
    } else if ([ChatGetReactionListV2 isEqualToString:call.method]) {
        [self getReactionListV2:call.arguments
                    channelName:call.method
                         result:result];
    } else if ([ChatGetReactionLatestUsersV2 isEqualToString:call.method]) {
        [self getReactionLatestUsersV2:call.arguments
                           channelName:call.method
                                result:result];
    } else if ([ChatGetReactionDetailV2 isEqualToString:call.method]) {
        [self getReactionDetailV2:call.arguments
                      channelName:call.method
                           result:result];
    } else if ([ChatGetLocalReactionSummaryV2 isEqualToString:call.method]) {
        [self getLocalReactionSummaryV2:call.arguments
                            channelName:call.method
                                 result:result];
    } else if ([ChatGetLocalOwnReactionsV2 isEqualToString:call.method]) {
        [self getLocalOwnReactionsV2:call.arguments
                         channelName:call.method
                              result:result];
    } else if ([ChatGetOwnReactionStateV2 isEqualToString:call.method]) {
        [self getOwnReactionStateV2:call.arguments
                        channelName:call.method
                             result:result];
    } else if ([ChatRemoveMessagesFromServerWithMsgIds isEqualToString: call.method]) {
        [self removeMessagesFromServerWithMsgIds:call.arguments
                                     channelName:call.method
                                          result:result];
    } else if ([ChatRemoveMessagesFromServerWithTs isEqualToString: call.method]) {
        [self removeMessagesFromServerWithTs:call.arguments
                                 channelName:call.method
                                      result:result];
    } else if ([PinConversation isEqualToString:call.method]) {
        [self pinConversation:call.arguments channelName:call.method result:result];
    } else if ([modifyMessage isEqualToString:call.method]) {
        [self modifyMessage:call.arguments channelName:call.method result:result];
    } else if ([downloadAndParseCombineMessage isEqualToString:call.method]) {
        [self downloadAndParseCombineMessage:call.arguments channelName:call.method result:result];
    }
    // 450
    else if([addRemoteAndLocalConversationsMark isEqualToString:call.method]) {
        [self addRemoteAndLocalConversationsMark:call.arguments channelName:call.method result:result];
    }
    else if([deleteRemoteAndLocalConversationsMark isEqualToString:call.method]) {
        [self deleteRemoteAndLocalConversationsMark:call.arguments channelName:call.method result:result];
    }
    else if([deleteAllMessageAndConversation isEqualToString:call.method]) {
        [self deleteAllMessageAndConversation:call.arguments channelName:call.method result:result];
    }
    else if([pinMessage isEqualToString:call.method]) {
        [self pinMessage:call.arguments channelName:call.method result:result];
    }
    else if([unpinMessage isEqualToString:call.method]) {
        [self unpinMessage:call.arguments channelName:call.method result:result];
    }
    else if([fetchPinnedMessages isEqualToString:call.method]) {
        [self fetchPinnedMessages:call.arguments channelName:call.method result:result];
    }
    // 481
    else if ([ChatSearchMsgsByOptions isEqualToString:call.method]) {
        [self searchMsgsByOptions:call.arguments channelName:call.method result:result];
    }
    // 4.10
    else if ([getMessageCount isEqualToString:call.method]) {
        [self getMessageCount:call.arguments channelName:call.method result:result];
    }
    // 4.15.2
    else if ([loadConversationMessagesWithKeyword isEqualToString:call.method]) {
        [self loadConversationMessagesWithKeyword:call.arguments channelName:call.method result:result];
    }
    else if ([ChatLoadMessagesWithIds isEqualToString:call.method]) {
        [self loadMessagesWithIds:call.arguments channelName:call.method result:result];
    }
    // 4.24.0
    else if ([searchMessagesFromServer isEqualToString:call.method]) {
        [self searchMessagesFromServer:call.arguments channelName:call.method result:result];
    }
    // 4.22.0
    else if ([ChatDownloadBigImage isEqualToString:call.method]) {
        [self downloadBigImage:call.arguments channelName:call.method result:result];
    }
    else if ([ChatVoiceMessageToText isEqualToString:call.method]) {
        [self voiceMessageToText:call.arguments channelName:call.method result:result];
    }
    else if ([ChatVoiceFileToText isEqualToString:call.method]) {
        [self voiceFileToText:call.arguments channelName:call.method result:result];
    }
    else {
        [super handleMethodCall:call result:result];
    }
}

+ (void)registerWithRegistrar:(nonnull NSObject<FlutterPluginRegistrar> *)registrar {
    
}


#pragma mark - Actions

- (void)sendMessage:(NSDictionary *)param
        channelName:(NSString *)aChannelName
             result:(FlutterResult)result {
    
    __weak typeof(self) weakSelf = self;
    __block EMChatMessage *msg = [EMChatMessage fromJson:param];
    __block NSString *msgId = msg.messageId;
    
    [EMClient.sharedClient.chatManager sendMessage:msg
                                          progress:^(int progress) {
        [weakSelf.messageChannel invokeMethod:ChatOnMessageProgressUpdate
                                    arguments:@{
            @"progress":@(progress),
            @"localId":msgId
        }];
    } completion:^(EMChatMessage *message, EMError *error) {
        if (error) {
            [weakSelf.messageChannel invokeMethod:ChatOnMessageError
                                        arguments:@{
                @"error":[error toJson],
                @"localId":msgId,
                @"message":[message toJson]
            }];
        }else {
            [weakSelf.messageChannel invokeMethod:ChatOnMessageSuccess
                                        arguments:@{
                @"message":[message toJson],
                @"localId":msgId
            }];
        }
    }];
    
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:[msg toJson]];
}

- (void)resendMessage:(NSDictionary *)param
          channelName:(NSString *)aChannelName
               result:(FlutterResult)result {
    
    __weak typeof(self) weakSelf = self;
    __block EMChatMessage *msg = [EMChatMessage fromJson:param];
    __block NSString *msgId = msg.messageId;
    [EMClient.sharedClient.chatManager sendMessage:msg
                                          progress:^(int progress) {
        [weakSelf.messageChannel invokeMethod:ChatOnMessageProgressUpdate
                                    arguments:@{
            @"progress":@(progress),
            @"localId":msgId
        }];
    } completion:^(EMChatMessage *message, EMError *error) {
        if (error) {
            [weakSelf.messageChannel invokeMethod:ChatOnMessageError
                                        arguments:@{
                @"error":[error toJson],
                @"localId":msgId,
                @"message":[message toJson]
            }];
        }else {
            [weakSelf.messageChannel invokeMethod:ChatOnMessageSuccess
                                        arguments:@{
                @"message":[message toJson],
                @"localId":msgId
            }];
        }
    }];
    
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:[msg toJson]];
}


- (NSArray<EMChatMessage *> *)messagesWithIds:(NSArray<NSString *> *)messageIds {
    NSMutableArray<EMChatMessage *> *messages = [NSMutableArray array];
    for (NSString *messageId in messageIds) {
        EMChatMessage *message = [EMClient.sharedClient.chatManager getMessageWithMessageId:messageId];
        if (message) {
            [messages addObject:message];
        }
    }
    return messages;
}

- (EMError *)invalidMessagesErrorIfNeeded:(NSArray<NSString *> *)messageIds
                                 messages:(NSArray<EMChatMessage *> *)messages {
    if (messageIds.count == 0 || messageIds.count != messages.count) {
        return [EMError errorWithDescription:@"One or more messages were not found"
                                        code:EMErrorMessageInvalid];
    }
    return nil;
}

#pragma mark - 5.0.0

- (void)sendMessageReadReceipts:(NSDictionary *)param
                    channelName:(NSString *)aChannelName
                         result:(FlutterResult)result {
    NSArray<NSString *> *messageIds = param[@"msgIds"];
    NSArray<EMChatMessage *> *messages = [self messagesWithIds:messageIds];

    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager sendMessageReadReceipts:messages
                                                    completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result channelName:aChannelName error:aError object:nil];
    }];
}

- (void)clearConversationUnreadMessageCount:(NSDictionary *)param
                                channelName:(NSString *)aChannelName
                                     result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *conversationId = param[@"conversationId"];
    [EMClient.sharedClient.chatManager clearConversationUnreadMessageCount:conversationId
                                                                completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result channelName:aChannelName error:aError object:nil];
    }];
}

- (void)clearAllConversationUnreadMessageCount:(NSDictionary *)param
                                   channelName:(NSString *)aChannelName
                                        result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager clearAllConversationUnreadMessageCount:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result channelName:aChannelName error:aError object:nil];
    }];
}

- (void)getGroupMessageReadReceipts:(NSDictionary *)param
                        channelName:(NSString *)aChannelName
                             result:(FlutterResult)result {
    NSArray<NSString *> *messageIds = param[@"msgIds"];
    NSArray<EMChatMessage *> *messages = [self messagesWithIds:messageIds];

    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager getGroupMessageReadReceipts:messages
                                                       completion:^(NSArray<EMMessageReadReceipt *> * _Nullable receipts, EMError * _Nullable aError) {
        NSMutableArray *list = [NSMutableArray array];
        for (EMMessageReadReceipt *receipt in receipts) {
            [list addObject:[receipt toJson]];
        }
        [weakSelf wrapperCallBack:result channelName:aChannelName error:aError object:list];
    }];
}

- (void)fetchGroupMessageReadReceipts:(NSDictionary *)param
                          channelName:(NSString *)aChannelName
                               result:(FlutterResult)result {
    NSString *messageId = param[@"messageId"];
    NSString *groupId = param[@"groupId"];
    NSString *cursor = param[@"cursor"] ?: @"";
    int pageSize = [param[@"pageSize"] intValue];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager asyncFetchGroupMessageReadUsersFromServer:messageId
                                                                        groupId:groupId
                                                                  readReceiptId:cursor
                                                                       pageSize:pageSize
                                                                     completion:^(EMCursorResult<EMGroupReadReceipt *> * _Nullable aResult, EMError * _Nullable aError, int totalCount) {
        NSMutableDictionary *data = [[aResult toJson] mutableCopy] ?: [NSMutableDictionary dictionary];
        data[@"totalCount"] = @(totalCount);
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:data];
    }];
}

- (void)recallMessage:(NSDictionary *)param
          channelName:(NSString *)aChannelName
               result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *msgId = param[@"msgId"];
    NSString *ext = param[@"ext"];
    EMChatMessage *msg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msgId];
    if (!msg) {
        EMError *error = [EMError errorWithDescription:@"The message was not found" code:EMErrorMessageInvalid];
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:@(!error)];
        return;
    }
    [EMClient.sharedClient.chatManager recallMessageWithMessageId:msgId
                                                              ext:ext
                                                       completion:^(EMError *aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}

- (void)getMessageWithMessageId:(NSDictionary *)param
                    channelName:(NSString *)aChannelName
                         result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *msgId = param[@"msgId"];
    EMChatMessage *msg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msgId];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:[msg toJson]];
}

- (void)getConversation:(NSDictionary *)param
            channelName:(NSString *)aChannelName
                 result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *conId = param[@"convId"];
    EMConversationType type = [EnumTools conversationTypeFromInt:[param[@"type"] intValue]];
    BOOL needCreate = [param[@"createIfNeed"] boolValue];
    EMConversation *con = [EMClient.sharedClient.chatManager getConversation:conId
                                                                        type:type
                                                            createIfNotExist:needCreate];
    
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:[con toJson]];
}

- (void)getThreadConversation:(NSDictionary *)param
                  channelName:(NSString *)aChannelName
                       result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *conId = param[@"convId"];
    EMConversation *conversation = [EMClient.sharedClient.chatManager getConversation:conId
                                                                                 type:EMConversationTypeGroupChat
                                                                     createIfNotExist:YES
                                                                             isThread:YES];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:[conversation toJson]];
}

- (void)getUnreadMessageCount:(NSDictionary *)param
                  channelName:(NSString *)aChannelName
                       result:(FlutterResult)result {
    NSInteger unreadCount = [EMClient.sharedClient.chatManager getUnreadMessageCount];
    [self wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:@(unreadCount)];
}

- (void)updateChatMessage:(NSDictionary *)param
              channelName:(NSString *)aChannelName
                   result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    EMChatMessage *dbMsg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msg.messageId];
    if(dbMsg == nil) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:[EMError errorWithDescription:@"The message is invalid." code:EMErrorMessageInvalid]
                           object:nil];
        return;
    }
    [Helper mergeMessage:msg withDBMessage:dbMsg];
    [EMClient.sharedClient.chatManager updateMessage:dbMsg
                                          completion:^(EMChatMessage *aMessage, EMError *aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:[aMessage toJson]];
    }];
}

- (void)importMessages:(NSDictionary *)param
           channelName:(NSString *)aChannelName
                result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSArray *dictAry = param[@"messages"];
    NSMutableArray *messages = [NSMutableArray array];
    for (NSDictionary *dict in dictAry) {
        [messages addObject:[EMChatMessage fromJson:dict]];
    }
    [[EMClient sharedClient].chatManager importMessages:messages
                                             completion:^(EMError *aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}


- (void)downloadMessageAttachmentInCombine:(NSDictionary *)param
                               channelName:(NSString *)aChannelName
                                    result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    __block EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    [EMClient.sharedClient.chatManager downloadMessageAttachment:msg
                                                        progress:^(int progress)
     {
        [weakSelf.messageChannel invokeMethod:ChatOnMessageProgressUpdate
                                    arguments:@{
            @"progress":@(progress),
            @"localId": msg.messageId
        }];
    } completion:^(EMChatMessage *message, EMError *error)
     {
        if (error) {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusFailed message:message thumbnail:NO];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageError
                                        arguments:@{
                @"error":[error toJson],
                @"localId":msg.messageId,
                @"message":msgDict
            }];
        }else {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusSucceed message:message thumbnail:NO];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageSuccess
                                        arguments:@{
                @"message": msgDict,
                @"localId": msg.messageId
            }];
        }
    }];
    
    NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusDownloading message:msg thumbnail:NO];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:msgDict];
}

- (void)downloadMessageThumbnailInCombine:(NSDictionary *)param
                              channelName:(NSString *)aChannelName
                                   result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    __block EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    [EMClient.sharedClient.chatManager downloadMessageThumbnail:msg
                                                       progress:^(int progress)
     {
        [weakSelf.messageChannel invokeMethod:ChatOnMessageProgressUpdate
                                    arguments:@{
            @"progress":@(progress),
            @"localId":msg.messageId
        }];
    } completion:^(EMChatMessage *message, EMError *error)
     {
        if (error) {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusFailed message:message thumbnail:YES];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageError
                                        arguments:@{
                @"error":[error toJson],
                @"localId":msg.messageId,
                @"message":msgDict
            }];
        }else {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusSucceed message:message thumbnail:YES];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageSuccess
                                        arguments:@{
                @"message":msgDict,
                @"localId":msg.messageId
            }];
        }
    }];
    NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusDownloading message:msg thumbnail:YES];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:msgDict];
}

- (void)downloadAttachment:(NSDictionary *)param
               channelName:(NSString *)aChannelName
                    result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    __block EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    EMChatMessage *tmpMsg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msg.messageId];
    NSLog(@"downloadAttachment msg: %@", tmpMsg);
    [EMClient.sharedClient.chatManager downloadMessageAttachment:tmpMsg
                                                        progress:^(int progress)
     {
        [weakSelf.messageChannel invokeMethod:ChatOnMessageProgressUpdate
                                    arguments:@{
            @"progress":@(progress),
            @"localId": msg.messageId
        }];
    } completion:^(EMChatMessage *message, EMError *error)
     {
        if (error) {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusFailed message:message thumbnail:NO];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageError
                                        arguments:@{
                @"error":[error toJson],
                @"localId": msg.messageId,
                @"message":msgDict
            }];
        }else {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusSucceed message:message thumbnail:NO];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageSuccess
                                        arguments:@{
                @"message":msgDict,
                @"localId": msg.messageId
            }];
        }
    }];
    
    NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusDownloading message:msg thumbnail:NO];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:msgDict];
}

- (void)downloadThumbnail:(NSDictionary *)param
              channelName:(NSString *)aChannelName
                   result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    __block EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    EMChatMessage *tmpMsg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msg.messageId];
    [EMClient.sharedClient.chatManager downloadMessageThumbnail:tmpMsg
                                                       progress:^(int progress)
     {
        [weakSelf.messageChannel invokeMethod:ChatOnMessageProgressUpdate
                                    arguments:@{
            @"progress":@(progress),
            @"localId":msg.messageId
        }];
    } completion:^(EMChatMessage *message, EMError *error)
     {
        if (error) {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusFailed message:message thumbnail:YES];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageError
                                        arguments:@{
                @"error":[error toJson],
                @"localId":msg.messageId,
                @"message":msgDict
            }];
        }else {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusSucceed message:message thumbnail:YES];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageSuccess
                                        arguments:@{
                @"message":msgDict,
                @"localId":msg.messageId
            }];
        }
    }];
    NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusDownloading message:msg thumbnail:YES];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:msgDict];
}

// Used to update the download status.
- (NSDictionary *)updateDownloadStatus:(EMDownloadStatus)status
                               message:(EMChatMessage *)msg
                             thumbnail:(BOOL)isThumbnail
{
    BOOL canUpdate = NO;
    switch(msg.body.type){
        case EMMessageBodyTypeFile:
        case EMMessageBodyTypeVoice:{
            if(isThumbnail) {
                break;
            }
        }
        case EMMessageBodyTypeVideo:
        case EMMessageBodyTypeImage:{
            canUpdate = YES;
        }
            break;
        default:
            break;
    }
    
    if(canUpdate) {
        EMMessageBody *body = msg.body;
        if(msg.body.type == EMMessageBodyTypeFile) {
            EMFileMessageBody *tmpBody = (EMFileMessageBody *)body;
            tmpBody.downloadStatus = status;
            body = tmpBody;
        }else if(msg.body.type == EMMessageBodyTypeVoice) {
            EMVoiceMessageBody *tmpBody = (EMVoiceMessageBody *)body;
            tmpBody.downloadStatus = status;
            body = tmpBody;
        }else if(msg.body.type == EMMessageBodyTypeImage) {
            EMImageMessageBody *tmpBody = (EMImageMessageBody *)body;
            if(isThumbnail) {
                tmpBody.thumbnailDownloadStatus = status;
            }else {
                tmpBody.downloadStatus = status;
            }
            body = tmpBody;
        }else if(msg.body.type == EMMessageBodyTypeVideo) {
            EMVideoMessageBody *tmpBody = (EMVideoMessageBody *)body;
            if(isThumbnail) {
                tmpBody.thumbnailDownloadStatus = status;
            }else {
                tmpBody.downloadStatus = status;
            }
            body = tmpBody;
        }
        msg.body = body;
    }
    return [msg toJson];
}

- (void)loadAllConversations:(NSDictionary *)param
                 channelName:(NSString *)aChannelName
                      result:(FlutterResult)result {
    // 5.1.0
    BOOL isSort = param[@"isSort"] ? [param[@"isSort"] boolValue] : YES;
    NSArray *conversations = [EMClient.sharedClient.chatManager getAllConversations:isSort];
    
    NSMutableArray *conList = [NSMutableArray array];
    for (EMConversation *conversation in conversations) {
        [conList addObject:[conversation toJson]];
    }
    
    [self wrapperCallBack:result
              channelName:aChannelName
                    error:nil
                   object:conList];
}

// 5.1.0
- (void)getConversationsFromDB:(NSDictionary *)param
                  channelName:(NSString *)aChannelName
                       result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *cursor = param[@"cursor"];
    if ([cursor isKindOfClass:[NSNull class]]) {
        cursor = nil;
    }
    NSInteger pageSize = [param[@"pageSize"] integerValue];
    [EMClient.sharedClient.chatManager getConversationsFromDBWithCursor:cursor
                                                             pageSize:pageSize
                                                           completion:^(EMCursorResult<EMConversation *> *aResult, EMError *aError) {
        [weakSelf wrapperCallBack:result
                     channelName:aChannelName
                           error:aError
                          object:[aResult toJson]];
    }];
}

- (void)deleteConversation:(NSDictionary *)param
               channelName:(NSString *)aChannelName
                    result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    NSString *conversationId = param[@"convId"];
    BOOL isDeleteMsgs = [param[@"deleteMessages"] boolValue];
    [EMClient.sharedClient.chatManager deleteConversation:conversationId
                                         isDeleteMessages:isDeleteMsgs
                                               completion:^(NSString *aConversationId, EMError *aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}

// 5.0.0
- (void)deleteConversations:(NSDictionary *)param
                channelName:(NSString *)aChannelName
                     result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSArray *convIds = param[@"convIds"];
    BOOL isDeleteMsgs = [param[@"deleteMessages"] boolValue];
    NSMutableArray *conversations = [NSMutableArray array];
    for (NSString *convId in convIds) {
        EMConversation *conversation =
            [EMClient.sharedClient.chatManager getConversationWithConvId:convId];
        if (conversation) {
            [conversations addObject:conversation];
        }
    }
    if (convIds.count > 0 && conversations.count == 0) {
        // Conversation IDs that do not exist are skipped, aligning with Android.
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:nil
                           object:@(YES)];
        return;
    }
    [EMClient.sharedClient.chatManager deleteConversations:conversations
                                          isDeleteMessages:isDeleteMsgs
                                                completion:^(EMError *aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}

- (void)fetchHistoryMessagesByOptions:(NSDictionary *)param
                          channelName:(NSString *)aChannelName
                               result:(FlutterResult)result {
    __weak typeof(self)weakSelf = self;
    NSString *conversationId = param[@"convId"];
    EMConversationType type = [EnumTools conversationTypeFromInt:[param[@"type"] intValue]];
    int pageSize = [param[@"pageSize"] intValue];
    NSString *cursor = param[@"cursor"];
    EMFetchServerMessagesOption *options;
    if(param[@"options"]) {
        options = [EMFetchServerMessagesOption fromJson:param[@"options"]];
    }
    [EMClient.sharedClient.chatManager fetchMessagesFromServerBy:conversationId conversationType:type cursor:cursor pageSize:pageSize option:options completion:^(EMCursorResult<EMChatMessage *> * _Nullable aResult, EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:[aResult toJson]];
    }];
}


- (void)searchChatMsgFromDB:(NSDictionary *)param
                channelName:(NSString *)aChannelName
                     result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *keywords = param[@"keywords"];
    long long timestamp = [param[@"timestamp"] longLongValue];
    int maxCount = [param[@"count"] intValue];
    NSString *from = param[@"from"];
    EMMessageSearchScope scope = (EMMessageSearchScope)[param[@"searchScope"] integerValue];
    EMMessageSearchDirection direction = [EnumTools searchDirectionFromInt:[param[@"direction"] integerValue]];
    
    
    [EMClient.sharedClient.chatManager loadMessagesWithKeyword:keywords timestamp:timestamp count:maxCount fromUser:from searchDirection:direction scope:scope completion:^(NSArray<EMChatMessage *> *aMessages, EMError *aError) {
        NSMutableArray *msgList = [NSMutableArray array];
        for (EMChatMessage *msg in aMessages) {
            [msgList addObject:[msg toJson]];
        }
        
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:msgList];
    }] ;
}


- (void)deleteRemoteConversation:(NSDictionary *)param
                     channelName:(NSString *)aChannelName
                          result:(FlutterResult)result
{
    __weak typeof(self) weakSelf = self;
    NSString *conversationId = param[@"convId"];
    EMConversationType type = [EnumTools conversationTypeFromInt:[param[@"conversationType"] intValue]];
    BOOL isDeleteRemoteMessage = [param[@"isDeleteRemoteMessage"] boolValue];
    
    [EMClient.sharedClient.chatManager deleteServerConversation:conversationId
                                               conversationType:type
                                         isDeleteServerMessages:isDeleteRemoteMessage
                                                     completion:^(NSString *aConversationId, EMError *aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}

- (void)deleteMessagesBeforeTimestamp:(NSDictionary *)param
                          channelName:(NSString *)aChannelName
                               result:(FlutterResult)result
{
    long timestamp = [param[@"timestamp"] longValue];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager deleteMessagesBefore:timestamp completion:^(EMError *error) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:@(!error)];
    }];
}

- (void)translateMessage:(NSDictionary *)param
             channelName:(NSString *)aChannelName
                  result:(FlutterResult)result{
    EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    
    NSArray *languages = param[@"languages"];
    
    EMChatMessage *dbMsg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msg.messageId];
    
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager translateMessage:dbMsg
                                        targetLanguages:languages completion:^(EMChatMessage *message, EMError *error)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:[message toJson]];
    }];
}

- (void)fetchSupportLanguages:(NSDictionary *)param
                  channelName:(NSString *)aChannelName
                       result:(FlutterResult)result{
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager fetchSupportedLanguages:^(NSArray<EMTranslateLanguage *> * _Nullable languages, EMError * _Nullable error) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:[languages toJsonArray]];
    }];
}

- (void)addReaction:(NSDictionary *)param
        channelName:(NSString *)aChannelName
             result:(FlutterResult)result {
    NSString *reaction = param[@"reaction"];
    NSString *msgId = param[@"msgId"];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager addReaction:reaction
                                         toMessage:msgId
                                        completion:^(EMError * error)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:nil];
    }];
}

- (void)removeReaction:(NSDictionary *)param
           channelName:(NSString *)aChannelName
                result:(FlutterResult)result {
    NSString *reaction = param[@"reaction"];
    NSString *msgId = param[@"msgId"];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager removeReaction:reaction fromMessage:msgId completion:^(EMError * error) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:nil];
    }];
}

- (void)fetchReactionList:(NSDictionary *)param
              channelName:(NSString *)aChannelName
                   result:(FlutterResult)result {
    NSArray *msgIds = param[@"msgIds"];
    NSString *groupId = param[@"groupId"];
    EMChatType type = [EnumTools chatTypeFromInt:[param[@"chatType"] integerValue]];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager getReactionList:msgIds
                                               groupId:groupId
                                              chatType:type
                                            completion:^(NSDictionary<NSString *,NSArray *> * dic, EMError * error)
     {
        NSMutableDictionary *dictionary = [NSMutableDictionary dictionary];
        for (NSString *key in dic.allKeys) {
            NSArray *ary = dic[key];
            NSMutableArray *list = [NSMutableArray array];
            for (EMMessageReaction *reaction in ary) {
                [list addObject:[reaction toJson]];
            }
            dictionary[key] = list;
        }
        
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:dictionary];
    }];
}

- (void)fetchReactionDetail:(NSDictionary *)param
                channelName:(NSString *)aChannelName
                     result:(FlutterResult)result {
    NSString *msgId = param[@"msgId"];
    NSString *reaction = param[@"reaction"];
    NSString *cursor = param[@"cursor"];
    int pageSize = [param[@"pageSize"] intValue];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager getReactionDetail:msgId
                                                reaction:reaction
                                                  cursor:cursor
                                                pageSize:pageSize
                                              completion:^(EMMessageReaction * reaction, NSString * _Nullable cursor, EMError * error)
     {
        EMCursorResult *cursorResult = nil;
        if (error == nil && reaction != nil) {
            cursorResult = [EMCursorResult cursorResultWithList:@[reaction] andCursor:cursor];
        }
        
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:[cursorResult toJson]];
    }];
}

#pragma mark - 5.3.0 Reaction V2

static NSString *ReactionV2String(id value) {
    if (value == nil || value == [NSNull null]) {
        return @"";
    }
    if ([value isKindOfClass:[NSString class]]) {
        return value;
    }
    return [value description];
}

static NSString *ReactionV2NullableString(id value) {
    if (value == nil || value == [NSNull null]) {
        return nil;
    }
    if ([value isKindOfClass:[NSString class]]) {
        return value;
    }
    return [value description];
}

- (void)addReactionV2:(NSDictionary *)param
          channelName:(NSString *)aChannelName
               result:(FlutterResult)result {
    NSString *messageId = ReactionV2String(param[@"messageId"]);
    NSDictionary *inputJson = [param[@"input"] isKindOfClass:[NSDictionary class]] ? param[@"input"] : nil;
    EMReactionInputV2 *input = [[EMReactionInputV2 alloc] initWithReaction:ReactionV2String(inputJson[@"reaction"])];
    if (inputJson[@"score"] != nil && inputJson[@"score"] != [NSNull null]) {
        input.score = [inputJson[@"score"] intValue];
    }
    if (inputJson[@"ext"] != nil && inputJson[@"ext"] != [NSNull null]) {
        input.ext = ReactionV2String(inputJson[@"ext"]);
    }
    EMAddReactionOptionV2 *option = nil;
    NSDictionary *optionJson = [param[@"option"] isKindOfClass:[NSDictionary class]] ? param[@"option"] : nil;
    if (optionJson != nil) {
        option = [[EMAddReactionOptionV2 alloc] init];
        if (optionJson[@"enforceUnique"] != nil) {
            option.enforceUnique = [optionJson[@"enforceUnique"] boolValue];
        }
        if (optionJson[@"offlinePush"] != nil) {
            option.offlinePush = [optionJson[@"offlinePush"] boolValue];
        }
    }
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager addReactionV2:input
                                           toMessage:messageId
                                              option:option
                                          completion:^(EMError * _Nullable error) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:nil];
    }];
}

- (void)updateReactionV2:(NSDictionary *)param
             channelName:(NSString *)aChannelName
                  result:(FlutterResult)result {
    NSString *messageId = ReactionV2String(param[@"messageId"]);
    NSDictionary *updateJson = [param[@"update"] isKindOfClass:[NSDictionary class]] ? param[@"update"] : nil;
    EMReactionUpdateV2 *update = [[EMReactionUpdateV2 alloc] initWithReaction:ReactionV2String(updateJson[@"reaction"])];
    if (updateJson[@"score"] != nil && updateJson[@"score"] != [NSNull null]) {
        update.score = [updateJson[@"score"] intValue];
    }
    if (updateJson[@"ext"] != nil && updateJson[@"ext"] != [NSNull null]) {
        update.ext = ReactionV2String(updateJson[@"ext"]);
    }
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager updateReactionV2:update
                                              inMessage:messageId
                                             completion:^(EMMessageReactionDetailV2 * _Nullable aDetail, EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:[aDetail toJson]];
    }];
}

- (void)removeReactionV2:(NSDictionary *)param
             channelName:(NSString *)aChannelName
                  result:(FlutterResult)result {
    NSString *messageId = ReactionV2String(param[@"messageId"]);
    NSString *reaction = ReactionV2String(param[@"reaction"]);
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager removeReactionV2:reaction
                                            fromMessage:messageId
                                             completion:^(EMMessageReactionDetailV2 * _Nullable aDetail, EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:[aDetail toJson]];
    }];
}

- (void)getReactionListV2:(NSDictionary *)param
              channelName:(NSString *)aChannelName
                   result:(FlutterResult)result {
    NSArray *messageIds = [param[@"messageIds"] isKindOfClass:[NSArray class]] ? param[@"messageIds"] : @[];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager getReactionListV2:messageIds
                                              completion:^(NSDictionary<NSString *, EMFetchReactionResultV2 *> * _Nullable aResult, EMError * _Nullable aError) {
        NSMutableDictionary *dictionary = [NSMutableDictionary dictionary];
        for (NSString *key in aResult.allKeys) {
            EMFetchReactionResultV2 *item = aResult[key];
            if (item != nil) {
                dictionary[key] = [item toJson];
            }
        }
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:dictionary];
    }];
}

- (void)getReactionLatestUsersV2:(NSDictionary *)param
                     channelName:(NSString *)aChannelName
                          result:(FlutterResult)result {
    NSArray *messageIds = [param[@"messageIds"] isKindOfClass:[NSArray class]] ? param[@"messageIds"] : @[];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager getReactionLatestUsersV2:messageIds
                                                     completion:^(NSDictionary<NSString *, EMFetchReactionLatestUsersResultV2 *> * _Nullable aResult, EMError * _Nullable aError) {
        NSMutableDictionary *dictionary = [NSMutableDictionary dictionary];
        for (NSString *key in aResult.allKeys) {
            EMFetchReactionLatestUsersResultV2 *item = aResult[key];
            if (item != nil) {
                dictionary[key] = [item toJson];
            }
        }
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:dictionary];
    }];
}

- (void)getReactionDetailV2:(NSDictionary *)param
                channelName:(NSString *)aChannelName
                     result:(FlutterResult)result {
    NSString *messageId = ReactionV2String(param[@"messageId"]);
    NSString *reaction = ReactionV2NullableString(param[@"reaction"]);
    NSString *cursor = ReactionV2NullableString(param[@"cursor"]);
    NSInteger pageSize = param[@"pageSize"] != nil ? [param[@"pageSize"] integerValue] : 20;
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager getReactionDetailV2:messageId
                                                 reaction:reaction
                                                   cursor:cursor
                                                 pageSize:pageSize
                                               completion:^(EMCursorResult<EMMessageReactionDetailV2 *> * _Nullable aResult, EMError * _Nullable aError) {
        NSMutableDictionary *data = [NSMutableDictionary dictionary];
        NSMutableArray *list = [NSMutableArray array];
        if (aResult != nil) {
            for (EMMessageReactionDetailV2 *detail in aResult.list) {
                [list addObject:[detail toJson]];
            }
        }
        data[@"list"] = list;
        // iOS returns nil cursor on the last page; normalize to "" to match Android (contract §14).
        data[@"cursor"] = aResult.cursor ?: @"";
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:data];
    }];
}

- (void)getLocalReactionSummaryV2:(NSDictionary *)param
                     channelName:(NSString *)aChannelName
                          result:(FlutterResult)result {
    NSString *messageId = ReactionV2String(param[@"messageId"]);
    EMMessageReactionSummaryV2 *summary = [EMClient.sharedClient.chatManager getLocalReactionSummaryV2:messageId];
    [self wrapperCallBack:result
              channelName:aChannelName
                    error:nil
                   object:[summary toJson]];
}

- (void)getLocalOwnReactionsV2:(NSDictionary *)param
                   channelName:(NSString *)aChannelName
                        result:(FlutterResult)result {
    NSString *messageId = ReactionV2String(param[@"messageId"]);
    NSArray<NSString *> *reactions = [EMClient.sharedClient.chatManager getLocalOwnReactionsV2:messageId];
    [self wrapperCallBack:result
              channelName:aChannelName
                    error:nil
                   object:reactions];
}

- (void)getOwnReactionStateV2:(NSDictionary *)param
                  channelName:(NSString *)aChannelName
                       result:(FlutterResult)result {
    NSString *messageId = ReactionV2String(param[@"messageId"]);
    NSString *reaction = ReactionV2String(param[@"reaction"]);
    EMOwnReactionStateV2 state = [EMClient.sharedClient.chatManager getOwnReactionStateV2:reaction inMessage:messageId];
    [self wrapperCallBack:result
              channelName:aChannelName
                    error:nil
                   object:@(state)];
}

- (void)removeMessagesFromServerWithMsgIds:(NSDictionary *)param
                               channelName:(NSString *)aChannelName
                                    result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSArray *msgIds = param[@"msgIds"];
    NSString *convId = param[@"convId"];
    EMConversationType type = [EnumTools conversationTypeFromInt:[param[@"type"] intValue]];
    
    if(!EMClient.sharedClient.isLoggedIn) {
        EMError *e = [EMError errorWithDescription:@"Not login" code:EMErrorUserNotLogin];
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:e
                           object:@(!e)];
        return;
    }
    
    
    if(convId == nil || convId.length == 0 || msgIds.count == 0 || type == EMConversationTypeChatRoom) {
        EMError *e = [EMError errorWithDescription:@"Invalid parameter" code:EMErrorInvalidParam];
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:e
                           object:@(!e)];
        return;
    }
    
    
    EMConversation *conversation = [EMClient.sharedClient.chatManager getConversation:convId type:type createIfNotExist:YES];
    
    [conversation removeMessagesFromServerMessageIds:msgIds completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}

- (void)removeMessagesFromServerWithTs:(NSDictionary *)param
                           channelName:(NSString *)aChannelName
                                result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *convId = param[@"convId"];
    EMConversationType type = [EnumTools conversationTypeFromInt:[param[@"type"] intValue]];
    long timestamp = [param[@"timestamp"] longValue];
    
    if(!EMClient.sharedClient.isLoggedIn) {
        EMError *e = [EMError errorWithDescription:@"Not login" code:EMErrorUserNotLogin];
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:e
                           object:@(!e)];
        return;
    }
    
    if(convId == nil || convId.length == 0 || type == EMConversationTypeChatRoom || timestamp <= 0) {
        EMError *e = [EMError errorWithDescription:@"Invalid parameter" code:EMErrorInvalidParam];
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:e
                           object:@(!e)];
        return;
    }
    
    EMConversation *conversation = [EMClient.sharedClient.chatManager getConversation:convId type:type createIfNotExist:YES];
    [conversation removeMessagesFromServerWithTimeStamp:timestamp completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(!aError)];
    }];
}

- (void)pinConversation:(NSDictionary *)param
            channelName:(NSString *)aChannelName
                 result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *convId = param[@"convId"];
    BOOL isPinned = [param[@"isPinned"] boolValue];
    [EMClient.sharedClient.chatManager pinConversation:convId isPinned:isPinned completionBlock:^(EMError * _Nullable error) {
        [weakSelf wrapperCallBack:result channelName:aChannelName error:error object:@(!error)];
    }];
}

- (void)modifyMessage:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *msgId = param[@"msgId"];
    EMMessageBody *body = (param[@"msgBody"] && ![param[@"msgBody"] isKindOfClass:[NSNull class]])
    ? [EMMessageBody fromJson:param[@"msgBody"]]
    : nil;
    NSDictionary *ext = (param[@"attributes"] && ![param[@"attributes"] isKindOfClass:[NSNull class]])
    ? param[@"attributes"]
    : nil;
    [EMClient.sharedClient.chatManager modifyMessage:msgId
                                                body:body
                                                 ext:ext
                                          completion:^(EMError * _Nullable error, EMChatMessage * _Nullable message)
     {
        if(error) {
            [weakSelf wrapperCallBack:result
                          channelName:aChannelName
                                error:error
                               object:nil];
        }else {
            [weakSelf wrapperCallBack:result
                          channelName:aChannelName
                                error:error
                               object:[message toJson]];
        }
        
    }];
}

- (void)downloadAndParseCombineMessage:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    
    [EMClient.sharedClient.chatManager downloadAndParseCombineMessage:msg
                                                           completion:^(NSArray<EMChatMessage *> * _Nullable messages, EMError * _Nullable error)
     {
        NSMutableArray *msgJsonAry = [NSMutableArray array];
        for (EMChatMessage *msg in messages) {
            [msgJsonAry addObject:[msg toJson]];
        }
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:error
                           object:msgJsonAry];
    }];
}

#pragma mark - 450
- (void)addRemoteAndLocalConversationsMark:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSArray *conversationIds = param[@"convIds"];
    EMMarkType mark = (EMMarkType)[param[@"mark"] integerValue];
    [EMClient.sharedClient.chatManager addConversationMark:conversationIds mark:mark completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}


- (void)deleteRemoteAndLocalConversationsMark:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSArray *conversationIds = param[@"convIds"];
    EMMarkType mark = (EMMarkType)[param[@"mark"] integerValue];
    [EMClient.sharedClient.chatManager removeConversationMark:conversationIds mark:mark completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}

- (void)deleteAllMessageAndConversation:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    BOOL clearServerData = [param[@"clearServerData"] boolValue];
    [EMClient.sharedClient.chatManager deleteAllMessagesAndConversations:clearServerData completion:^(EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}

- (void)pinMessage:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *msgId = param[@"msgId"];
    [EMClient.sharedClient.chatManager pinMessage:msgId
                                       completion:^(EMChatMessage * _Nullable message, EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}


- (void)unpinMessage:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *msgId = param[@"msgId"];
    [EMClient.sharedClient.chatManager unpinMessage:msgId
                                         completion:^(EMChatMessage * _Nullable message, EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:nil];
    }];
}


- (void)fetchPinnedMessages:(NSDictionary *)param channelName:(NSString *)aChannelName result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *conversationId = param[@"convId"];
    [EMClient.sharedClient.chatManager getPinnedMessagesFromServer:conversationId completion:^(NSArray<EMChatMessage *> * _Nullable messages, EMError * _Nullable aError) {
        NSMutableArray *msgList = [NSMutableArray array];
        for (EMChatMessage *msg in messages) {
            [msgList addObject:[msg toJson]];
        }
        
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:msgList];
    }];
}




#pragma mark - EMChatManagerDelegate


- (void)conversationListDidUpdate:(NSArray *)aConversationList {
    [self.channel invokeMethod:ChatOnConversationUpdate
                     arguments:nil];
}

- (void)messagesDidReceive:(NSArray *)aMessages {
    NSMutableArray *msgList = [NSMutableArray array];
    for (EMChatMessage *msg in aMessages) {
        
        [msgList addObject:[msg toJson]];
    }
    [self.channel invokeMethod:ChatOnMessagesReceived
                     arguments:msgList];
}

- (void)onStreamMessagesReceived:(NSArray *)aMessages {
    NSMutableArray *msgList = [NSMutableArray array];
    for (EMChatMessage *msg in aMessages) {
        [msgList addObject:[msg toJson]];
    }
    [self.channel invokeMethod:ChatOnStreamMessagesReceived
                     arguments:msgList];
}

- (void)cmdMessagesDidReceive:(NSArray *)aCmdMessages {
    NSMutableArray *cmdMsgList = [NSMutableArray array];
    for (EMChatMessage *msg in aCmdMessages) {
        [cmdMsgList addObject:[msg toJson]];
    }
    
    [self.channel invokeMethod:ChatOnCmdMessagesReceived
                     arguments:cmdMsgList];
}

- (void)messagesDidDeliver:(NSArray *)aMessages {
    NSMutableArray *list = [NSMutableArray array];
    for (EMChatMessage *msg in aMessages) {
        NSDictionary *json = [msg toJson];
        [list addObject:json];
    }
    
    [self.channel invokeMethod:ChatOnMessagesDelivered
                     arguments:list];
}


- (void)onMessageReadReceipts:(NSArray<EMMessageReadReceipt *> *)aReceipts {
    NSMutableArray *list = [NSMutableArray array];
    for (EMMessageReadReceipt *receipt in aReceipts) {
        [list addObject:[receipt toJson]];
    }
    [self.channel invokeMethod:ChatOnMessageReadReceipts
                     arguments:@{@"receipts": list}];
}


- (void)messageReactionDidChange:(NSArray<EMMessageReactionChange *> *)changes {
    NSMutableArray *list = [NSMutableArray array];
    for (EMMessageReactionChange *change in changes) {
        [list addObject:[change toJson]];
    }
    
    [self.channel invokeMethod:ChatOnMessageReactionDidChange
                     arguments:list];
}

- (void)messageReactionDidChangeV2:(NSArray<EMMessageReactionChangeV2 *> *)changes {
    NSMutableArray *list = [NSMutableArray array];
    for (EMMessageReactionChangeV2 *change in changes) {
        [list addObject:[change toJson]];
    }
    [self.channel invokeMethod:ChatOnReactionChangedV2
                     arguments:list];
}


- (void)onMessageContentChanged:(EMChatMessage *)message operatorId:(NSString *)operatorId operationTime:(NSUInteger)operationTime {
    NSDictionary *dict = @{
        @"message": [message toJson],
        @"operator": operatorId,
        @"operationTime": @(operationTime)
    };
    
    [self.channel invokeMethod:onMessageContentChanged
                     arguments:dict];
}

- (void)onMessagePinChanged:(NSString *)messageId
             conversationId:(NSString *)conversationId
                  operation:(EMMessagePinOperation)pinOperation
                    pinInfo:(EMMessagePinInfo *)pinInfo{
    NSDictionary *dict = @{
        @"msgId": messageId,
        @"convId": conversationId,
        @"pinOperation": @(pinOperation),
        @"pinInfo": [pinInfo toJson]
    };
    
    [self.channel invokeMethod:onMessagePinChanged
                     arguments:dict];
}

- (void)messageAttachmentStatusDidChange:(EMChatMessage *)aMessage error:(EMError *)aError {
    
}


#pragma mark 460
- (void)messagesInfoDidRecall:(NSArray<EMRecallMessageInfo *> *)aRecallMessagesInfo {
    NSMutableArray *list = [NSMutableArray array];
    for (EMRecallMessageInfo *info in aRecallMessagesInfo) {
        [list addObject:[info toJson]];
    }
    
    [self.channel invokeMethod:onMessagesRecalledInfo
                     arguments:list];
}

#pragma mark 481
- (void)searchMsgsByOptions:(NSDictionary *)param
                channelName:(NSString *)aChannelName
                     result:(FlutterResult)result {
    NSArray *types = param[@"types"];
    NSMutableArray *searchTypes = [NSMutableArray array];
    for (int i = 0; i < types.count; i++) {
        EMMessageBodyType type = [EnumTools messageBodyTypeFromInt:[types[i] integerValue]];
        [searchTypes addObject:@(type)];
    }
    
    long long ts = [param[@"ts"] longLongValue];
    int count = [param[@"count"] intValue];
    NSString *from = param[@"from"];
    EMMessageSearchDirection direction = [EnumTools searchDirectionFromInt:[param[@"direction"] integerValue]];
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager searchMessagesWithTypes:searchTypes
                                                     timestamp:ts
                                                         count:count
                                                      fromUser:from
                                               searchDirection:direction
                                                    completion:^(NSArray<EMChatMessage *> * _Nullable aMessages, EMError * _Nullable aError)
     {
        NSMutableArray *msgJsonAry = [NSMutableArray array];
        for (EMChatMessage *msg in aMessages) {
            [msgJsonAry addObject:[msg toJson]];
        }
        
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:msgJsonAry];
    }];
}

#pragma mark 4.10

- (void)getMessageCount:(NSDictionary *)param
                channelName:(NSString *)aChannelName
                 result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    [EMClient.sharedClient.chatManager getMessageCountWithCompletion:^(NSInteger count, EMError * _Nullable aError) {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@(count)];
    }];
}

#pragma mark 4.15.2

- (void)loadConversationMessagesWithKeyword:(NSDictionary *)param
                                channelName:(NSString *)aChannelName
                                     result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *keyword = ([param[@"keyword"] isKindOfClass:[NSNull class]] || param[@"keyword"] == nil) ? nil : param[@"keyword"];
    long long timestamp = [param[@"timestamp"] longLongValue];
    NSString *sender = ([param[@"sender"] isKindOfClass:[NSNull class]] || param[@"sender"] == nil) ? nil : param[@"sender"];
    EMMessageSearchDirection direction = [EnumTools searchDirectionFromInt:[param[@"direction"] integerValue]];
    EMMessageSearchScope scope = (EMMessageSearchScope)[param[@"scope"] integerValue];

    [EMClient.sharedClient.chatManager loadConversationMessagesWithKeyword:keyword
                                                                timestamp:timestamp
                                                                 fromUser:sender
                                                          searchDirection:direction
                                                                    scope:scope
                                                               completion:^(NSDictionary<NSString *,NSArray<NSString *> *> * _Nullable aConversationMessages, EMError * _Nullable aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:aConversationMessages];
    }];
}

- (void)loadMessagesWithIds:(NSDictionary *)param
                channelName:(NSString *)aChannelName
                     result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSArray *messageIds = param[@"messageIds"];
    NSString *conversationId = param[@"conversationId"];

    [EMClient.sharedClient.chatManager getMessages:messageIds
                              withConversationId:conversationId
                                      completion:^(NSArray<EMChatMessage *> * _Nullable aMessages, EMError * _Nullable aError)
     {
        NSMutableArray *msgList = [NSMutableArray array];
        for (EMChatMessage *msg in aMessages) {
            [msgList addObject:[msg toJson]];
        }

        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:msgList];
    }];
}

#pragma mark 4.24.0

- (void)searchMessagesFromServer:(NSDictionary *)param
                     channelName:(NSString *)aChannelName
                          result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSDictionary *optionJson = param[@"option"];
    NSInteger pageSize = [param[@"pageSize"] integerValue];
    NSInteger pageNum = [param[@"pageNum"] integerValue];

    EMMessageSearchOption *option = [[EMMessageSearchOption alloc] init];
    option.keywordList = optionJson[@"keywordList"];
    option.keywordMatchType = (EMKeywordListMatchType)[optionJson[@"keywordMatchType"] integerValue];
    option.conversationId = ([optionJson[@"conversationId"] isKindOfClass:[NSNull class]] || optionJson[@"conversationId"] == nil) ? nil : optionJson[@"conversationId"];

    if (optionJson[@"msgTypes"] && ![optionJson[@"msgTypes"] isKindOfClass:[NSNull class]]) {
        NSMutableArray *msgTypes = [NSMutableArray array];
        for (NSNumber *type in optionJson[@"msgTypes"]) {
            [msgTypes addObject:@([EnumTools messageBodyTypeFromInt:[type integerValue]])];
        }
        option.msgTypes = msgTypes;
    }

    NSNumber *startTime = optionJson[@"startTime"];
    NSNumber *endTime = optionJson[@"endTime"];
    if (startTime && ![startTime isKindOfClass:[NSNull class]] &&
        endTime && ![endTime isKindOfClass:[NSNull class]]) {
        option.startTime = [startTime integerValue];
        option.endTime = [endTime integerValue];
    }

    option.searchScope = (EMMessageSearchScope)[optionJson[@"searchScope"] integerValue];

    [EMClient.sharedClient.chatManager searchMessagesFromServerWithOption:option
                                                                 pageSize:pageSize
                                                                   pageNum:pageNum
                                                                completion:^(EMPageResult<EMSearchServerMessageResult *> * _Nullable aResult, EMError * _Nullable aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:[aResult toJson]];
    }];
}

#pragma mark 4.22.0

- (void)downloadBigImage:(NSDictionary *)param
             channelName:(NSString *)aChannelName
                  result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    __block EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    EMChatMessage *tmpMsg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msg.messageId];
    [EMClient.sharedClient.chatManager downloadBigImageAttachment:tmpMsg
                                                         progress:^(int progress)
     {
        [weakSelf.messageChannel invokeMethod:ChatOnMessageProgressUpdate
                                    arguments:@{
            @"progress":@(progress),
            @"localId": msg.messageId
        }];
    } completion:^(EMChatMessage *message, EMError *error)
     {
        if (error) {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusFailed message:message thumbnail:NO];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageError
                                        arguments:@{
                @"error":[error toJson],
                @"localId": msg.messageId,
                @"message":msgDict
            }];
        }else {
            NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusSucceed message:message thumbnail:NO];
            [weakSelf.messageChannel invokeMethod:ChatOnMessageSuccess
                                        arguments:@{
                @"message":msgDict,
                @"localId": msg.messageId
            }];
        }
    }];

    NSDictionary *msgDict = [self updateDownloadStatus:EMDownloadStatusDownloading message:msg thumbnail:NO];
    [weakSelf wrapperCallBack:result
                  channelName:aChannelName
                        error:nil
                       object:msgDict];
}

- (void)voiceMessageToText:(NSDictionary *)param
               channelName:(NSString *)aChannelName
                    result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    EMChatMessage *msg = [EMChatMessage fromJson:param[@"message"]];
    EMChatMessage *tmpMsg = [EMClient.sharedClient.chatManager getMessageWithMessageId:msg.messageId];
    [EMClient.sharedClient.chatManager voiceMessageToText:tmpMsg
                                               completion:^(NSString * _Nullable text, EMError * _Nullable aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@{@"text": text ?: [NSNull null]}];
    }];
}

- (void)voiceFileToText:(NSDictionary *)param
            channelName:(NSString *)aChannelName
                 result:(FlutterResult)result {
    __weak typeof(self) weakSelf = self;
    NSString *filePath = param[@"filePath"];
    NSDictionary *voiceParamJson = param[@"voiceParam"];
    EMVoiceParam *voiceParam = nil;
    if (voiceParamJson && ![voiceParamJson isKindOfClass:[NSNull class]]) {
        voiceParam = [[EMVoiceParam alloc] init];
        NSString *format = voiceParamJson[@"format"];
        if ([format isEqualToString:@"pcm"]) {
            voiceParam.format = EMVoiceFormatPCM;
        } else if ([format isEqualToString:@"mp3"]) {
            voiceParam.format = EMVoiceFormatMP3;
        } else if ([format isEqualToString:@"amr"]) {
            voiceParam.format = EMVoiceFormatAMR;
        }
        voiceParam.sampleRate = [voiceParamJson[@"sampleRate"] integerValue];
        voiceParam.bitsPerSample = [voiceParamJson[@"bitsPerSample"] integerValue];
        voiceParam.channels = [voiceParamJson[@"channels"] integerValue];
    }
    [EMClient.sharedClient.chatManager voiceFileToText:filePath
                                            voiceParam:voiceParam
                                            completion:^(NSString * _Nullable text, EMError * _Nullable aError)
     {
        [weakSelf wrapperCallBack:result
                      channelName:aChannelName
                            error:aError
                           object:@{@"text": text ?: [NSNull null]}];
    }];
}


@end
