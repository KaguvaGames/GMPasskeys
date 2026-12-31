// Linux has no window for passkeys that games could open.
#if defined(__linux__) && !defined(__ANDROID__)
#include "passkeys.h"

namespace passkeys
{
static std::string answer;

std::string info()
{
    return "{\"supported\":false,\"built_in\":false,\"system\":\"Linux\",\"reason\":\"Linux has no passkey window that a game could open. Offer another way to sign in\"}";
}
void start(std::string_view, std::string_view) { answer = failure("unsupported", "Linux has no passkey window that a game could open"); }
std::string look()
{
    std::string a;
    a.swap(answer);
    return a;
}
void cancel() {}
void end() {}
}
#endif
