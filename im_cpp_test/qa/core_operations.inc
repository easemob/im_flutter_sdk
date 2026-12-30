// Included in desktop/sdk/src/core_backend.cpp inside CoreBackend. Invoked
// only by Client::Impl's serial work queue, just like the public operations.
private:
    // Download only objects returned by the *latest* successful Core parse.
    // Never use an attachment path, credential or URL supplied by the caller.
    std::map<std::string, easemob::EMMessagePtr> inner_;
    std::uint64_t inner_generation_ = 0;

    easemob::EMMessagePtr inner_message(const std::string& id) {
        if (inner_generation_ != gate_->login_generation()) inner_.clear();
        const auto found = inner_.find(id);
        return found == inner_.end() ? nullptr : found->second;
    }

    Error test_setting(const TestRequest& input) {
        const auto config = core_->getChatConfigs();
        if (!config) return {ErrorCode::not_initialized, 0, "Missing Core settings"};
        if (input.op == TestOp::login_extension) {
            // Core calls the custom login extension the device reason.
            config->setDeviceReason(input.value);
            if (config->getDeviceReason() == input.value) return {};
            return {ErrorCode::core_failure, 0, "Login extension was not updated"};
        }
        const bool enabled = input.number != 0;
        bool effective;
        switch (input.op) {
        case TestOp::read_ack:
            config->setRequireReadAck(enabled);
            effective = config->getRequireReadAck();
            break;
        case TestOp::delivery_ack:
            config->setRequireDeliveryAck(enabled);
            effective = config->getRequireDeliveryAck();
            break;
        case TestOp::order_by_server_time:
            config->setSortMessageByServerTime(enabled);
            effective = config->getSortMessageByServerTime();
            break;
        case TestOp::accept_friends:
            config->setAutoAcceptFriend(enabled);
            effective = config->getAutoAcceptFriend();
            break;
        case TestOp::accept_groups:
            config->setAutoAcceptGroup(enabled);
            effective = config->getAutoAcceptGroup();
            break;
        case TestOp::download_thumbnail:
            config->setAutoDownloadThumbnail(enabled);
            effective = config->getAutoDownloadThumbnail();
            break;
        case TestOp::delete_on_group_exit:
            config->setDeleteMessageAsExitGroup(enabled);
            effective = config->getDeleteMessageAsExitGroup();
            break;
        case TestOp::delete_on_room_exit:
            config->setDeleteMessageAsExitChatRoom(enabled);
            effective = config->getDeleteMessageAsExitChatRoom();
            break;
        case TestOp::https_only:
            config->setUsingHttpsOnly(enabled);
            effective = config->getUsingHttpsOnly();
            break;
        case TestOp::owner_may_leave:
            config->setIsChatroomOwnerLeaveAllowed(enabled);
            effective = config->getIsChatroomOwnerLeaveAllowed();
            break;
        case TestOp::include_sent:
            config->setIncludeSendMessageInMessageListener(enabled);
            effective = config->isIncludeSendMessageInMessageListener();
            break;
        case TestOp::imports_read:
            config->setRegardImportMsgAsRead(enabled);
            effective = config->regardImportMsgAsRead();
            break;
        default: return {ErrorCode::invalid_argument, 0, "Unknown test operation"};
        }
        if (effective != enabled) return {ErrorCode::core_failure, 0, "Core option was not updated"};
        return {};
    }

public:
    Error test_request(const TestRequest& input, TestResult& out) override {
        if (!core_) return {ErrorCode::not_initialized, 0, "Core is not initialized"};
        easemob::EMError error;
        const auto& value = input.value;
        switch (input.op) {
        case TestOp::change_app_id: return from_core(core_->changeAppId(value));
        case TestOp::change_app_key: return from_core(core_->changeAppkey(value));
        case TestOp::compress_logs:
            out.value = core_->getLogFilesPath(error);
            if (auto failure = from_core(error)) return failure;
            if (!std::filesystem::is_regular_file(out.value))
                return {ErrorCode::core_failure, 0, "Core did not create the log archive"};
            return {};
        case TestOp::acknowledge_if_present:
        case TestOp::mark_read_if_present: {
            if (value.find('\0') != std::string::npos || input.second.find('\0') != std::string::npos)
                return {ErrorCode::invalid_argument, 0, "Invalid message or conversation ID"};
            auto& chat = core_->getChatManager();
            const auto mark = input.op == TestOp::mark_read_if_present;
            if (mark) {
                if (input.second.empty()) return {ErrorCode::invalid_argument, 0, "Conversation ID required"};
                const auto type = to_core_conversation_type(static_cast<ChatType>(input.number));
                const auto conversation = chat.conversationWithType(input.second, type, true, false);
                if (!conversation || conversation->isThread() || conversation->conversationType() != type)
                    return {ErrorCode::not_found, 0, "Conversation not found"};
            }
            // Mobile read and mark commands are idempotent for absent local messages.
            // Do not pass null to Core. Only a confirmed absence is a no-op.
            const auto message = chat.getMessage(value);
            if (!message) return {};
            out.number = 1;
            if (message->isThread()) return {ErrorCode::invalid_argument, 0, "Thread message"};
            if (!mark && input.number == static_cast<int>(ChatType::group)) {
                if (message->conversationId() != input.second)
                    return {ErrorCode::invalid_argument, 0, "Group ID does not match the local message"};
                return send_group_read_ack(value, input.third);
            }
            if (!mark) return send_read_ack(value);
            return mark_message_read(input.second, static_cast<ChatType>(input.number), value);
        }
        case TestOp::conversation_ack:
            core_->getChatManager().sendReadAckForConversation(value, error);
            break;
        case TestOp::clear_messages:
        case TestOp::mark_all_read:
        case TestOp::conversation: {
            if (value.empty()) return {ErrorCode::not_found, 0, "Empty conversation ID"};
            const auto type = to_core_conversation_type(static_cast<ChatType>(input.number));
            const auto row = core_->getChatManager().conversationWithType(value, type, true, false);
            if (input.op == TestOp::clear_messages || input.op == TestOp::mark_all_read) {
                if (!row || row->isThread() || row->conversationType() != type)
                    return {ErrorCode::not_found, 0, "Conversation not found"};
                // An empty message snapshot is not enough. Core also needs
                // to reset the persisted conversation counter across logouts.
                if (input.op == TestOp::mark_all_read) {
                    if (!row->markAllMessagesAsRead(true))
                        return {ErrorCode::core_failure, 0, "Marking conversation read failed"};
                    return {};
                }
                if (!row->clearAllMessages())
                    return {ErrorCode::core_failure, 0, "Clearing local messages failed"};
                return {};
            }
            Conversation snapshot;
            if (!from_core_conversation(row, snapshot))
                return {ErrorCode::not_found, 0, "Conversation not found"};
            out.conversations.push_back(std::move(snapshot));
            return {};
        }
        case TestOp::conversations_page: {
            const auto rows = core_->getChatManager().getConversationsFromServerWithPage(
                error, input.number, input.page_size);
            if (auto failure = from_core(error)) return failure;
            for (const auto& row : rows) {
                Conversation snapshot;
                if (from_core_conversation(row, snapshot)) out.conversations.push_back(std::move(snapshot));
            }
            return {};
        }
        case TestOp::report_message:
            core_->getChatManager().reportMessage(value, input.second, input.third, error);
            break;
        case TestOp::inner_message: {
            const auto item = inner_message(value);
            if (!item) return {ErrorCode::not_found, 0, "Combined message not found in this session"};
            out.message = from_core_message(item);
            return {};
        }
        case TestOp::thread_conversation: {
            if (value.empty()) return {ErrorCode::invalid_argument, 0, "Thread ID is required"};
            const auto conv = core_->getChatManager().conversationWithType(
                value, easemob::EMConversation::GROUPCHAT, true, true);
            if (!conv || !conv->isThread() || conv->conversationType() != easemob::EMConversation::GROUPCHAT)
                return {ErrorCode::not_found, 0, "Thread conversation not found"};
            out.value = conv->conversationId();
            out.number = static_cast<int>(ChatType::group);
            return {};
        }
        case TestOp::clear_groups:
            core_->getGroupManager().cleanAllGroupsFromDB();
            return {};
        case TestOp::push_config: {
            const auto config = core_->getPushManager().getUserConfigsFromServer(error);
            if (auto failure = from_core(error)) return failure;
            if (!config) return {ErrorCode::core_failure, 0, "No push configuration returned"};
            out.value = config->getDisplayName();
            out.number = static_cast<int>(config->getDisplayStyle());
            return {};
        }
        case TestOp::push_name:
            core_->getPushManager().updatePushNickName(value, error);
            break;
        case TestOp::push_style:
            if (input.number != 0 && input.number != 1)
                return {ErrorCode::invalid_argument, 0, "Invalid push display style"};
            core_->getPushManager().updatePushDisplayStyle(
                static_cast<easemob::EMPushConfigs::EMPushDisplayStyle>(input.number), error);
            break;
        case TestOp::push_language:
            core_->getPushManager().setPreferredNotificationLanguage(value, error);
            break;
        case TestOp::get_language:
            out.value = core_->getPushManager().getPreferredNotificationLanguage(error);
            break;
        case TestOp::push_template:
            core_->getPushManager().setPushTemplate(value, error);
            break;
        case TestOp::get_template:
            out.value = core_->getPushManager().getPushTemplate(error);
            break;
        case TestOp::bind_token:
            core_->getPushManager().bindUserDeviceToken(value, input.second, error);
            break;
        default: return test_setting(input);
        }
        return from_core(error);
    }

    void test_download(const std::string& id, TestTransfer kind,
                       const std::function<void(int)>& progress, SendCallback callback) override {
        download_selected(id, kind == TestTransfer::inner_thumbnail, progress, std::move(callback),
                          kind == TestTransfer::big_image, kind != TestTransfer::big_image);
    }
