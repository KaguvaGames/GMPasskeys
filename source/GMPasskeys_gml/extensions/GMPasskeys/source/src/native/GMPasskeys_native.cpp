// The GML functions of the desktop systems (declared from spec.gmidl in code_gen/native).
#include "GMPasskeys_native.h"

#include "passkeys.h"

namespace
{
// Nothing may leave an extension as an exception: the game would close
template <class R, class F>
R safe(R otherwise, F work)
{
    try
    {
        return work();
    }
    catch (...)
    {
        return otherwise;
    }
}
}

std::string __passkeys_native_info()
{
    return safe(std::string(), [] { return passkeys::info(); });
}

double __passkeys_native_start(std::string_view kind, std::string_view, std::string_view lines)
{
    return safe(0.0, [&] { passkeys::start(kind, lines); return 1.0; });
}

std::string __passkeys_native_look()
{
    return safe(std::string(), [] { return passkeys::look(); });
}

double __passkeys_native_cancel()
{
    return safe(0.0, [] { passkeys::cancel(); return 1.0; });
}

void __passkeys_native_end()
{
    safe(0.0, [] { passkeys::end(); return 1.0; });
}
