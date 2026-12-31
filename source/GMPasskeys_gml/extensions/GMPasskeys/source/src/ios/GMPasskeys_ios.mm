// The GML functions on iOS. The work is in src/native/passkeys_apple.mm, the same file as on macOS.
#import "GMPasskeys_ios.h"

#include "../native/passkeys.h"

@implementation GMPasskeys
- (std::string)__passkeys_native_info { return passkeys::info(); }
- (double)__passkeys_native_start:(std::string_view)kind question:(std::string_view)question lines:(std::string_view)lines
{
    passkeys::start(kind, lines);
    return 1;
}
- (std::string)__passkeys_native_look { return passkeys::look(); }
- (double)__passkeys_native_cancel
{
    passkeys::cancel();
    return 1;
}
- (void)__passkeys_native_end { passkeys::end(); }
@end
