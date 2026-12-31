// What every desktop system gives, and the little things they share.
#pragma once
#include <cstdint>
#include <map>
#include <string>
#include <string_view>
#include <vector>

namespace passkeys
{
using Bytes = std::vector<std::uint8_t>;

std::string info();                                                   // JSON: { supported, built_in, system, reason }
void start(std::string_view kind, std::string_view lines);
std::string look();                                                   // "" or JSON, once
void cancel();
void end();

// "word=value" lines. A word can come more than once
struct Question
{
    std::multimap<std::string, std::string> words;
    explicit Question(std::string_view lines);
    std::string one(const std::string& word) const;
    std::vector<std::string> all(const std::string& word) const;
};

std::string to_text(const std::uint8_t* data, std::size_t bytes);     // base64url
Bytes from_text(std::string_view text);
std::string quoted(std::string_view text);                            // as a JSON string
std::string failure(const std::string& error, const std::string& message);
// The answers in the JSON form of WebAuthn
std::string created(const Bytes& id, const std::string& client, const Bytes& attestation, const std::string& attachment, const std::vector<std::string>& transports);
std::string signed_in(const Bytes& id, const std::string& client, const Bytes& data, const Bytes& signature, const Bytes& user, const std::string& attachment);
}
