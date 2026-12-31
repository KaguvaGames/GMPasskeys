// ##### extgen :: Auto-generated file do not edit!! #####

#include "GMPasskeysInternal_native.h"
#include "GMPasskeysInternal_exports.h"

using namespace gm_structs;
using namespace gm::wire::codec;

GMEXPORT char* __EXT_NATIVE____passkeys_native_info()
{
    static std::string __result;
    __result = __passkeys_native_info();
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE____passkeys_native_start(char* kind, char* question, char* lines)
{
    auto&& __result = __passkeys_native_start(kind, question, lines);
    return static_cast<double>(__result);
}

GMEXPORT char* __EXT_NATIVE____passkeys_native_look()
{
    static std::string __result;
    __result = __passkeys_native_look();
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE____passkeys_native_cancel()
{
    auto&& __result = __passkeys_native_cancel();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE____passkeys_native_end()
{
    __passkeys_native_end();
    return 0;
}

