// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#import <Foundation/Foundation.h>

#include <cstdint>
#include <string_view>
#include <vector>
#include <array>
#include <optional>
#include "core/GMExtWire.h"

namespace gm_consts
{
}


namespace gm_enums
{
}


namespace gm_structs
{

}

namespace gm::wire::codec
{
}

namespace gm::wire::details
{
}

@protocol GMPasskeysInterface <NSObject>
- (std::string)__passkeys_native_info;
- (double)__passkeys_native_start:(std::string_view)kind question:(std::string_view)question lines:(std::string_view)lines;
- (std::string)__passkeys_native_look;
- (double)__passkeys_native_cancel;
- (void)__passkeys_native_end;
@end


@interface GMPasskeysInternal : NSObject
- (char*)__EXT_NATIVE____passkeys_native_info;
- (double)__EXT_NATIVE____passkeys_native_start:(char*)kind arg1:(char*)question arg2:(char*)lines;
- (char*)__EXT_NATIVE____passkeys_native_look;
- (double)__EXT_NATIVE____passkeys_native_cancel;
- (double)__EXT_NATIVE____passkeys_native_end;
@end


