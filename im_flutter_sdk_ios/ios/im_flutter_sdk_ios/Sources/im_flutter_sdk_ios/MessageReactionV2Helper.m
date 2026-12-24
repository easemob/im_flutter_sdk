//
//  MessageReactionV2Helper.m
//  im_flutter_sdk
//
//  Reaction V2 helpers (5.3.0)
//

#import "MessageReactionV2Helper.h"
#import "EnumTools.h"
#import "ErrorHelper.h"

@implementation EMMessageReactionDetailV2 (Helper)

- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"messageId"] = self.messageId;
    data[@"userId"] = self.userId;
    data[@"reaction"] = self.reaction;
    data[@"score"] = @(self.score);
    if (self.ext != nil) {
        data[@"ext"] = self.ext;
    }
    data[@"createdAt"] = @(self.createdAt);
    data[@"updatedAt"] = @(self.updatedAt);
    return data;
}

@end

@implementation EMMessageReactionV2 (Helper)

- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"reaction"] = self.reaction;
    data[@"count"] = @(self.count);
    data[@"scoreSum"] = @(self.scoreSum);
    data[@"firstReactionAt"] = @(self.firstReactionAt);
    data[@"lastReactionAt"] = @(self.lastReactionAt);
    if (self.latestUsers != nil) {
        data[@"latestUsers"] = self.latestUsers;
    }
    return data;
}

@end

@implementation EMMessageReactionSummaryV2 (Helper)

- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"messageId"] = self.messageId;
    NSMutableArray *reactions = [NSMutableArray array];
    for (EMMessageReactionV2 *reaction in self.reactions) {
        [reactions addObject:[reaction toJson]];
    }
    data[@"reactions"] = reactions;
    return data;
}

@end

@implementation EMMessageReactionOperationV2 (Helper)

- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"operation"] = @(self.operation);
    if (self.detail != nil) {
        data[@"detail"] = [self.detail toJson];
    }
    return data;
}

@end

@implementation EMMessageReactionChangeV2 (Helper)

- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    data[@"messageId"] = self.messageId;
    data[@"conversationType"] = @([EnumTools chatTypeToInt:self.conversationType]);
    data[@"conversationId"] = self.conversationId;
    if (self.summary != nil) {
        data[@"summary"] = [self.summary toJson];
    }
    if (self.ownReactions != nil) {
        data[@"ownReactions"] = self.ownReactions;
    }
    data[@"changedReactions"] = self.changedReactions ?: @[];
    if (self.operations != nil) {
        NSMutableArray *operations = [NSMutableArray array];
        for (EMMessageReactionOperationV2 *operation in self.operations) {
            [operations addObject:[operation toJson]];
        }
        data[@"operations"] = operations;
    }
    return data;
}

@end

@implementation EMFetchReactionResultV2 (Helper)

- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    if (self.summary != nil) {
        data[@"summary"] = [self.summary toJson];
    }
    if (self.ownReactions != nil) {
        data[@"ownReactions"] = self.ownReactions;
    }
    if (self.error != nil) {
        data[@"errorCode"] = @(self.error.code);
        if (self.error.errorDescription != nil) {
            data[@"errorDescription"] = self.error.errorDescription;
        }
    } else {
        data[@"errorCode"] = @0;
    }
    return data;
}

@end

@implementation EMFetchReactionLatestUsersResultV2 (Helper)

- (NSDictionary *)toJson {
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    if (self.latestUsers != nil) {
        data[@"latestUsers"] = self.latestUsers;
    }
    if (self.error != nil) {
        data[@"errorCode"] = @(self.error.code);
        if (self.error.errorDescription != nil) {
            data[@"errorDescription"] = self.error.errorDescription;
        }
    } else {
        data[@"errorCode"] = @0;
    }
    return data;
}

@end
