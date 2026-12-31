// Windows: webauthn.dll, which is part of Windows 10 (1903) and later. It shows its own window, so it runs in a thread of its own.
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

#include <webauthn.h>

#include "passkeys.h"

#include <atomic>
#include <memory>
#include <mutex>
#include <thread>

namespace passkeys
{
namespace
{
struct Library
{
    HMODULE dll = nullptr;
    decltype(&WebAuthNGetApiVersionNumber) version = nullptr;
    decltype(&WebAuthNIsUserVerifyingPlatformAuthenticatorAvailable) built_in = nullptr;
    decltype(&WebAuthNAuthenticatorMakeCredential) make = nullptr;
    decltype(&WebAuthNAuthenticatorGetAssertion) get = nullptr;
    decltype(&WebAuthNFreeCredentialAttestation) free_made = nullptr;
    decltype(&WebAuthNFreeAssertion) free_got = nullptr;
    decltype(&WebAuthNGetCancellationId) cancel_id = nullptr;
    decltype(&WebAuthNCancelCurrentOperation) cancel = nullptr;
    bool ok = false;

    Library()
    {
        dll = LoadLibraryExW(L"webauthn.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
        if (!dll) return;
        get_one(version, "WebAuthNGetApiVersionNumber");
        get_one(built_in, "WebAuthNIsUserVerifyingPlatformAuthenticatorAvailable");
        get_one(make, "WebAuthNAuthenticatorMakeCredential");
        get_one(get, "WebAuthNAuthenticatorGetAssertion");
        get_one(free_made, "WebAuthNFreeCredentialAttestation");
        get_one(free_got, "WebAuthNFreeAssertion");
        get_one(cancel_id, "WebAuthNGetCancellationId");
        get_one(cancel, "WebAuthNCancelCurrentOperation");
        ok = version && built_in && make && get && free_made && free_got && version() >= 1;
    }
    template <class F>
    void get_one(F& f, const char* name) { f = reinterpret_cast<F>(reinterpret_cast<void*>(GetProcAddress(dll, name))); }
};
Library& library()
{
    static Library l;
    return l;
}

// What the thread and the game share. The thread keeps it alive, also when the game has ended
struct Shared
{
    std::mutex lock;
    std::string answer;
    GUID id{};
    bool has_id = false;
    std::atomic<bool> open{false};
};
std::shared_ptr<Shared> shared = std::make_shared<Shared>();

std::wstring wide(const std::string& s)
{
    const int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0);
    std::wstring w(static_cast<std::size_t>(n), L'\0');
    if (n > 0) MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), w.data(), n);
    return w;
}

HWND game_window()
{
    DWORD pid = 0;
    HWND front = GetForegroundWindow();
    if (front) GetWindowThreadProcessId(front, &pid);
    if (front && pid == GetCurrentProcessId()) return front;
    HWND found = nullptr;
    EnumWindows(
        [](HWND h, LPARAM out) -> BOOL {
            DWORD p = 0;
            GetWindowThreadProcessId(h, &p);
            if (p != GetCurrentProcessId() || !IsWindowVisible(h) || GetWindow(h, GW_OWNER)) return TRUE;
            *reinterpret_cast<HWND*>(out) = h;
            return FALSE;
        },
        reinterpret_cast<LPARAM>(&found));
    return found;
}

DWORD how_checked(const std::string& s)
{
    return s == "required" ? WEBAUTHN_USER_VERIFICATION_REQUIREMENT_REQUIRED : s == "discouraged" ? WEBAUTHN_USER_VERIFICATION_REQUIREMENT_DISCOURAGED : WEBAUTHN_USER_VERIFICATION_REQUIREMENT_PREFERRED;
}

std::string trouble(HRESULT hr, bool creating)
{
    char number[80];
    std::snprintf(number, sizeof number, " (Windows says 0x%08lX)", static_cast<unsigned long>(hr));
    const HRESULT cancelled = HRESULT_FROM_WIN32(ERROR_CANCELLED), timeout = HRESULT_FROM_WIN32(ERROR_TIMEOUT), nothing = HRESULT_FROM_WIN32(ERROR_NOT_FOUND);
    if (hr == cancelled || hr == static_cast<HRESULT>(0x80090036L)) return failure("cancelled", std::string("The person closed the window, or it closed itself") + number);
    if (hr == timeout) return failure("timeout", std::string("Nobody answered in time") + number);
    if (creating && hr == static_cast<HRESULT>(0x8009000FL)) return failure("exists", std::string("This device has a passkey for this account already") + number);
    if (!creating && (hr == static_cast<HRESULT>(0x80090011L) || hr == nothing)) return failure("none", std::string("There is no passkey for this account") + number);
    if (hr == static_cast<HRESULT>(0x80090029L)) return failure("unsupported", std::string("This device can't do what the server asks for") + number);
    if (hr == E_INVALIDARG || hr == static_cast<HRESULT>(0x80090027L)) return failure("question", std::string("Windows refuses the question") + number);
    return failure("failed", std::string("It didn't work") + number);
}

struct Keys
{
    std::vector<Bytes> ids;
    std::vector<WEBAUTHN_CREDENTIAL_EX> items;
    std::vector<PWEBAUTHN_CREDENTIAL_EX> pointers;
    WEBAUTHN_CREDENTIAL_LIST list{};
    explicit Keys(const std::vector<std::string>& texts)
    {
        for (const auto& t : texts)
        {
            Bytes b = from_text(t);
            if (!b.empty()) ids.push_back(std::move(b));
        }
        for (auto& b : ids)
        {
            WEBAUTHN_CREDENTIAL_EX c{};
            c.dwVersion = WEBAUTHN_CREDENTIAL_EX_CURRENT_VERSION;
            c.cbId = static_cast<DWORD>(b.size());
            c.pbId = b.data();
            c.pwszCredentialType = WEBAUTHN_CREDENTIAL_TYPE_PUBLIC_KEY;
            items.push_back(c);
        }
        for (auto& c : items) pointers.push_back(&c);
        list.cCredentials = static_cast<DWORD>(pointers.size());
        list.ppCredentials = pointers.data();
    }
};

std::string place(DWORD transport) { return transport == 0 ? "" : transport & WEBAUTHN_CTAP_TRANSPORT_INTERNAL ? "platform" : "cross-platform"; }

std::string create(const Question& q, HWND window, GUID* id)
{
    auto& l = library();
    const std::wstring site = wide(q.one("site")), site_name = wide(q.one("site_name")), name = wide(q.one("user_name")), shown = wide(q.one("user_shown"));
    Bytes user = from_text(q.one("user")), client = from_text(q.one("client"));
    WEBAUTHN_RP_ENTITY_INFORMATION rp{WEBAUTHN_RP_ENTITY_INFORMATION_CURRENT_VERSION, site.c_str(), site_name.c_str(), nullptr};
    WEBAUTHN_USER_ENTITY_INFORMATION who{WEBAUTHN_USER_ENTITY_INFORMATION_CURRENT_VERSION, static_cast<DWORD>(user.size()), user.data(), name.c_str(), nullptr, shown.c_str()};
    std::vector<WEBAUTHN_COSE_CREDENTIAL_PARAMETER> kinds;
    for (const auto& k : q.all("kind")) kinds.push_back({WEBAUTHN_COSE_CREDENTIAL_PARAMETER_CURRENT_VERSION, WEBAUTHN_CREDENTIAL_TYPE_PUBLIC_KEY, std::strtol(k.c_str(), nullptr, 10)});
    WEBAUTHN_COSE_CREDENTIAL_PARAMETERS all_kinds{static_cast<DWORD>(kinds.size()), kinds.data()};
    WEBAUTHN_CLIENT_DATA data{WEBAUTHN_CLIENT_DATA_CURRENT_VERSION, static_cast<DWORD>(client.size()), client.data(), WEBAUTHN_HASH_ALGORITHM_SHA_256};
    Keys keys(q.all("key"));

    WEBAUTHN_AUTHENTICATOR_MAKE_CREDENTIAL_OPTIONS o{};
    o.dwVersion = l.version() >= 3 ? 4 : 3;
    o.dwTimeoutMilliseconds = q.one("timeout").empty() ? 120000 : std::strtoul(q.one("timeout").c_str(), nullptr, 10);
    o.dwAuthenticatorAttachment = q.one("place") == "platform" ? WEBAUTHN_AUTHENTICATOR_ATTACHMENT_PLATFORM : q.one("place") == "cross-platform" ? WEBAUTHN_AUTHENTICATOR_ATTACHMENT_CROSS_PLATFORM : WEBAUTHN_AUTHENTICATOR_ATTACHMENT_ANY;
    o.bRequireResidentKey = q.one("resident") == "required";
    if (o.dwVersion >= 4) o.bPreferResidentKey = q.one("resident") == "preferred";
    o.dwUserVerificationRequirement = how_checked(q.one("check"));
    o.dwAttestationConveyancePreference = q.one("attestation") == "direct" ? WEBAUTHN_ATTESTATION_CONVEYANCE_PREFERENCE_DIRECT : q.one("attestation") == "indirect" ? WEBAUTHN_ATTESTATION_CONVEYANCE_PREFERENCE_INDIRECT : WEBAUTHN_ATTESTATION_CONVEYANCE_PREFERENCE_NONE;
    o.pCancellationId = id;
    if (keys.list.cCredentials > 0) o.pExcludeCredentialList = &keys.list;

    PWEBAUTHN_CREDENTIAL_ATTESTATION made = nullptr;
    const HRESULT hr = l.make(window, &rp, &who, &all_kinds, &data, &o, &made);
    if (FAILED(hr) || !made) return trouble(hr, true);
    const DWORD used = made->dwVersion >= 3 ? made->dwUsedTransport : 0;
    std::vector<std::string> transports;
    if (used & WEBAUTHN_CTAP_TRANSPORT_INTERNAL) transports = {"internal"};
    else
    {
        if (used & WEBAUTHN_CTAP_TRANSPORT_USB) transports.push_back("usb");
        if (used & WEBAUTHN_CTAP_TRANSPORT_NFC) transports.push_back("nfc");
        if (used & WEBAUTHN_CTAP_TRANSPORT_BLE) transports.push_back("ble");
        if (used & 0x20) transports.push_back("hybrid");      // WEBAUTHN_CTAP_TRANSPORT_HYBRID in newer SDKs
    }
    std::string out = created(Bytes(made->pbCredentialId, made->pbCredentialId + made->cbCredentialId), q.one("client"), Bytes(made->pbAttestationObject, made->pbAttestationObject + made->cbAttestationObject), place(used), transports);
    l.free_made(made);
    return out;
}

std::string sign_in(const Question& q, HWND window, GUID* id)
{
    auto& l = library();
    const std::wstring site = wide(q.one("site"));
    Bytes client = from_text(q.one("client"));
    WEBAUTHN_CLIENT_DATA data{WEBAUTHN_CLIENT_DATA_CURRENT_VERSION, static_cast<DWORD>(client.size()), client.data(), WEBAUTHN_HASH_ALGORITHM_SHA_256};
    Keys keys(q.all("key"));
    WEBAUTHN_AUTHENTICATOR_GET_ASSERTION_OPTIONS o{};
    o.dwVersion = 4;
    o.dwTimeoutMilliseconds = q.one("timeout").empty() ? 120000 : std::strtoul(q.one("timeout").c_str(), nullptr, 10);
    o.dwAuthenticatorAttachment = WEBAUTHN_AUTHENTICATOR_ATTACHMENT_ANY;
    o.dwUserVerificationRequirement = how_checked(q.one("check"));
    o.pCancellationId = id;
    if (keys.list.cCredentials > 0) o.pAllowCredentialList = &keys.list;

    PWEBAUTHN_ASSERTION got = nullptr;
    const HRESULT hr = l.get(window, site.c_str(), &data, &o, &got);
    if (FAILED(hr) || !got) return trouble(hr, false);
    std::string out = signed_in(Bytes(got->Credential.pbId, got->Credential.pbId + got->Credential.cbId), q.one("client"), Bytes(got->pbAuthenticatorData, got->pbAuthenticatorData + got->cbAuthenticatorData), Bytes(got->pbSignature, got->pbSignature + got->cbSignature),
        got->pbUserId ? Bytes(got->pbUserId, got->pbUserId + got->cbUserId) : Bytes(), got->dwVersion >= 4 ? place(got->dwUsedTransport) : std::string());
    l.free_got(got);
    return out;
}
}

std::string info()
{
    auto& l = library();
    if (!l.ok) return "{\"supported\":false,\"built_in\":false,\"system\":\"Windows\",\"reason\":\"Passkeys need Windows 10, version 1903, or later\"}";
    BOOL has = FALSE;
    const bool built_in = SUCCEEDED(l.built_in(&has)) && has;
    return std::string("{\"supported\":true,\"built_in\":") + (built_in ? "true" : "false") + ",\"system\":\"Windows Hello\",\"reason\":\"\"}";
}

void start(std::string_view kind, std::string_view lines)
{
    auto s = shared;
    if (s->open) return;
    {
        std::lock_guard<std::mutex> hold(s->lock);
        s->answer.clear();
        s->has_id = library().ok && library().cancel_id && SUCCEEDED(library().cancel_id(&s->id));
        if (!library().ok)
        {
            s->answer = failure("unsupported", "Passkeys need Windows 10, version 1903, or later");
            return;
        }
    }
    s->open = true;
    std::thread([s, creating = kind == "create", q = Question(lines), window = game_window()] {
        std::string a;
        try
        {
            GUID* id = s->has_id ? &s->id : nullptr;
            a = !window ? failure("failed", "The game has no window") : creating ? create(q, window, id) : sign_in(q, window, id);
        }
        catch (...)
        {
            a = failure("failed", "Something went wrong inside GMPasskeys");
        }
        std::lock_guard<std::mutex> hold(s->lock);
        s->answer = std::move(a);
        s->open = false;
    }).detach();
}

std::string look()
{
    std::lock_guard<std::mutex> hold(shared->lock);
    std::string a;
    a.swap(shared->answer);
    return a;
}

void cancel()
{
    if (shared->open && shared->has_id && library().cancel) library().cancel(&shared->id);
}

void end() { cancel(); }
}
#endif
