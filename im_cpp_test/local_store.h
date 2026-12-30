#pragma once
#include "bridge.h"

namespace bridge {
void local_chat(ChatManager&, const std::string&, const Json&, Reply);
void local_conversation(ChatManager&, const std::string&, const Json&, Reply);
} // namespace bridge
