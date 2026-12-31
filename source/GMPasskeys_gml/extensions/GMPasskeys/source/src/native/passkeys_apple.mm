// macOS and iOS: AuthenticationServices. The system makes the clientDataJSON itself, with "https://<site>" as the place.
// The game must belong to the site: an "Associated Domains" entitlement in the game (webcredentials:<site>) and a file on the site.
#ifdef __APPLE__
#include <TargetConditionals.h>
#import <AuthenticationServices/AuthenticationServices.h>
#import <LocalAuthentication/LocalAuthentication.h>
#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#else
#import <AppKit/AppKit.h>
#endif

#include "passkeys.h"

#include <mutex>

namespace passkeys
{
static std::mutex lock;
static std::string answer;
static bool is_open = false;

static void give(std::string a)
{
    std::lock_guard<std::mutex> hold(lock);
    answer = std::move(a);
    is_open = false;
}
static NSString* text(const std::string& s) { return [[NSString alloc] initWithBytes:s.data() length:s.size() encoding:NSUTF8StringEncoding] ?: @""; }
static NSData* data(const std::string& s)
{
    const Bytes b = from_text(s);
    return [NSData dataWithBytes:b.data() length:b.size()];
}
static Bytes bytes(NSData* d)
{
    const auto* p = static_cast<const std::uint8_t*>(d.bytes);
    return d.length ? Bytes(p, p + d.length) : Bytes();
}
static std::string client_text(NSData* d) { return to_text(static_cast<const std::uint8_t*>(d.bytes), d.length); }
}

API_AVAILABLE(macos(12.0), ios(15.0))
@interface KaguvaPasskeysWindow : NSObject <ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding>
@property(nonatomic, strong) ASAuthorizationController* controller;
@property(nonatomic) BOOL creating;
@end

@implementation KaguvaPasskeysWindow
- (ASPresentationAnchor)presentationAnchorForAuthorizationController:(ASAuthorizationController*)controller
{
#if TARGET_OS_IPHONE
    for (UIScene* scene in UIApplication.sharedApplication.connectedScenes)
        if ([scene isKindOfClass:UIWindowScene.class])
            for (UIWindow* w in ((UIWindowScene*)scene).windows)
                if (w.isKeyWindow) return w;
    return UIApplication.sharedApplication.windows.firstObject ?: [UIWindow new];
#else
    return NSApp.keyWindow ?: NSApp.mainWindow ?: NSApp.windows.firstObject ?: [NSWindow new];
#endif
}

- (void)authorizationController:(ASAuthorizationController*)controller didCompleteWithAuthorization:(ASAuthorization*)authorization
{
    id c = authorization.credential;
    self.controller = nil;
    if ([c conformsToProtocol:@protocol(ASAuthorizationPublicKeyCredentialRegistration)])
    {
        id<ASAuthorizationPublicKeyCredentialRegistration> r = c;
        const bool key = [c isKindOfClass:ASAuthorizationSecurityKeyPublicKeyCredentialRegistration.class];
        passkeys::give(passkeys::created(passkeys::bytes(r.credentialID), passkeys::client_text(r.rawClientDataJSON), passkeys::bytes(r.rawAttestationObject), key ? "cross-platform" : "platform", key ? std::vector<std::string>{"usb", "nfc"} : std::vector<std::string>{"internal", "hybrid"}));
    }
    else if ([c conformsToProtocol:@protocol(ASAuthorizationPublicKeyCredentialAssertion)])
    {
        id<ASAuthorizationPublicKeyCredentialAssertion> a = c;
        const bool key = [c isKindOfClass:ASAuthorizationSecurityKeyPublicKeyCredentialAssertion.class];
        passkeys::give(passkeys::signed_in(passkeys::bytes(a.credentialID), passkeys::client_text(a.rawClientDataJSON), passkeys::bytes(a.rawAuthenticatorData), passkeys::bytes(a.signature), a.userID ? passkeys::bytes(a.userID) : passkeys::Bytes(), key ? "cross-platform" : "platform"));
    }
    else passkeys::give(passkeys::failure("failed", "Apple gave another kind of answer"));
}

- (void)authorizationController:(ASAuthorizationController*)controller didCompleteWithError:(NSError*)error
{
    self.controller = nil;
    std::string kind = "failed", said = error.localizedDescription.UTF8String ?: "";
    const std::string low = error.localizedDescription.lowercaseString.UTF8String ?: "";
    if ([error.domain isEqualToString:ASAuthorizationErrorDomain])
    {
        if (error.code == ASAuthorizationErrorCanceled) kind = "cancelled";
        else if (error.code == 1006) kind = "exists";                          // ASAuthorizationErrorMatchedExcludedCredential
        else if (low.find("associated") != std::string::npos || low.find("domain") != std::string::npos) kind = "domain";
        else if (error.code == ASAuthorizationErrorNotHandled) kind = "none";
    }
    passkeys::give(passkeys::failure(kind, said + " (" + (error.domain.UTF8String ?: "") + " " + std::to_string(static_cast<long>(error.code)) + ")"));
}
@end

namespace passkeys
{
static id the_window = nil;       // KaguvaPasskeysWindow

static NSString* checked(const std::string& s)
{
    return s == "required" ? ASAuthorizationPublicKeyCredentialUserVerificationPreferenceRequired : s == "discouraged" ? ASAuthorizationPublicKeyCredentialUserVerificationPreferenceDiscouraged : ASAuthorizationPublicKeyCredentialUserVerificationPreferencePreferred;
}

API_AVAILABLE(macos(12.0), ios(15.0))
static void open(const Question& q, bool creating)
{
    NSMutableArray<ASAuthorizationRequest*>* requests = [NSMutableArray array];
    NSString* site = text(q.one("site"));
    NSData* challenge = data(q.one("challenge"));
    const auto keys = q.all("key");
    const std::string place = q.one("place");
    if (place != "cross-platform")
    {
        auto* provider = [[ASAuthorizationPlatformPublicKeyCredentialProvider alloc] initWithRelyingPartyIdentifier:site];
        NSMutableArray* list = [NSMutableArray array];
        for (const auto& k : keys) [list addObject:[[ASAuthorizationPlatformPublicKeyCredentialDescriptor alloc] initWithCredentialID:data(k)]];
        if (creating)
        {
            auto* r = [provider createCredentialRegistrationRequestWithChallenge:challenge name:text(q.one("user_name")) userID:data(q.one("user"))];
            r.userVerificationPreference = checked(q.one("check"));
            if (@available(macOS 13.5, iOS 17.4, *)) if (list.count) r.excludedCredentials = list;
            [requests addObject:r];
        }
        else
        {
            auto* r = [provider createCredentialAssertionRequestWithChallenge:challenge];
            r.userVerificationPreference = checked(q.one("check"));
            r.allowedCredentials = list;
            [requests addObject:r];
        }
    }
    if (place == "cross-platform" || (!creating && !keys.empty() && place != "platform"))      // a security key
    {
        NSArray* ways = @[ ASAuthorizationSecurityKeyPublicKeyCredentialDescriptorTransportUSB, ASAuthorizationSecurityKeyPublicKeyCredentialDescriptorTransportNFC, ASAuthorizationSecurityKeyPublicKeyCredentialDescriptorTransportBluetooth ];
        auto* provider = [[ASAuthorizationSecurityKeyPublicKeyCredentialProvider alloc] initWithRelyingPartyIdentifier:site];
        NSMutableArray* list = [NSMutableArray array];
        for (const auto& k : keys) [list addObject:[[ASAuthorizationSecurityKeyPublicKeyCredentialDescriptor alloc] initWithCredentialID:data(k) transports:ways]];
        if (creating)
        {
            auto* r = [provider createCredentialRegistrationRequestWithChallenge:challenge displayName:text(q.one("user_shown")) name:text(q.one("user_name")) userID:data(q.one("user"))];
            r.credentialParameters = @[ [[ASAuthorizationPublicKeyCredentialParameters alloc] initWithAlgorithm:ASCOSEAlgorithmIdentifierES256] ];
            r.userVerificationPreference = checked(q.one("check"));
            r.excludedCredentials = list;
            [requests addObject:r];
        }
        else
        {
            auto* r = [provider createCredentialAssertionRequestWithChallenge:challenge];
            r.userVerificationPreference = checked(q.one("check"));
            r.allowedCredentials = list;
            [requests addObject:r];
        }
    }
    KaguvaPasskeysWindow* w = [KaguvaPasskeysWindow new];
    w.creating = creating;
    w.controller = [[ASAuthorizationController alloc] initWithAuthorizationRequests:requests];
    w.controller.delegate = w;
    w.controller.presentationContextProvider = w;
    the_window = w;
    [w.controller performRequests];
}

std::string info()
{
    bool ok = false, built_in = false;
    if (@available(macOS 12.0, iOS 15.0, *)) ok = true;
    if (ok) built_in = [[LAContext new] canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:nil];
#if TARGET_OS_IPHONE
    const std::string name = "Apple passkeys", need = "Passkeys need iOS 15 or later";
#else
    const std::string name = "Apple passkeys", need = "Passkeys need macOS 12 or later";
#endif
    return std::string("{\"supported\":") + (ok ? "true" : "false") + ",\"built_in\":" + (built_in ? "true" : "false") + ",\"system\":" + quoted(name) + ",\"reason\":" + quoted(ok ? "" : need) + "}";
}

void start(std::string_view kind, std::string_view lines)
{
    {
        std::lock_guard<std::mutex> hold(lock);
        if (is_open) return;
        is_open = true;
        answer.clear();
    }
    if (@available(macOS 12.0, iOS 15.0, *))
    {
        const Question q(lines);
        const bool creating = kind == "create";
        dispatch_async(dispatch_get_main_queue(), ^{
            @try
            {
                open(q, creating);
            }
            @catch (NSException* e)
            {
                give(failure("question", e.reason.UTF8String ?: "Apple refuses the question"));
            }
        });
    }
    else give(failure("unsupported", "Passkeys need macOS 12 or iOS 15 or later"));
}

std::string look()
{
    std::lock_guard<std::mutex> hold(lock);
    std::string a;
    a.swap(answer);
    return a;
}

void cancel()
{
    if (@available(macOS 13.0, iOS 16.0, *))
        dispatch_async(dispatch_get_main_queue(), ^{
            KaguvaPasskeysWindow* w = the_window;
            [w.controller cancel];
        });
}

void end() { cancel(); }
}
#endif
