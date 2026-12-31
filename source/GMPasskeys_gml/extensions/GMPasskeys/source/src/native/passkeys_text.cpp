// Texts: the question's lines, base64url, and the answers as JSON.
#include "passkeys.h"

#include <cstdio>

namespace passkeys
{
Question::Question(std::string_view s)
{
    while (!s.empty())
    {
        const auto end = s.find('\n');
        const auto line = s.substr(0, end);
        const auto is = line.find('=');
        if (is != std::string_view::npos) words.emplace(std::string(line.substr(0, is)), std::string(line.substr(is + 1)));
        if (end == std::string_view::npos) break;
        s.remove_prefix(end + 1);
    }
}

std::string Question::one(const std::string& word) const
{
    const auto i = words.find(word);
    return i == words.end() ? std::string() : i->second;
}

std::vector<std::string> Question::all(const std::string& word) const
{
    std::vector<std::string> out;
    const auto range = words.equal_range(word);
    for (auto i = range.first; i != range.second; ++i) out.push_back(i->second);
    return out;
}

std::string to_text(const std::uint8_t* d, std::size_t n)
{
    static const char letters[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    std::string out;
    out.reserve(n * 4 / 3 + 3);
    std::uint32_t bits = 0;
    int have = 0;
    for (std::size_t i = 0; i < n; ++i)
    {
        bits = (bits << 8) | d[i];
        have += 8;
        while (have >= 6)
        {
            have -= 6;
            out += letters[(bits >> have) & 63];
        }
        bits &= (1u << have) - 1;
    }
    if (have > 0) out += letters[(bits << (6 - have)) & 63];
    return out;
}

Bytes from_text(std::string_view s)
{
    Bytes out;
    std::uint32_t bits = 0;
    int have = 0;
    for (const char c : s)
    {
        int v = -1;
        if (c >= 'A' && c <= 'Z') v = c - 'A';
        else if (c >= 'a' && c <= 'z') v = c - 'a' + 26;
        else if (c >= '0' && c <= '9') v = c - '0' + 52;
        else if (c == '-' || c == '+') v = 62;
        else if (c == '_' || c == '/') v = 63;
        else if (c == '=') break;
        if (v < 0) return {};
        bits = (bits << 6) | static_cast<std::uint32_t>(v);
        have += 6;
        if (have >= 8)
        {
            have -= 8;
            out.push_back(static_cast<std::uint8_t>(bits >> have));
            bits &= (1u << have) - 1;
        }
    }
    return out;
}

std::string quoted(std::string_view s)
{
    std::string out = "\"";
    for (const char c : s)
    {
        if (c == '"' || c == '\\')
        {
            out += '\\';
            out += c;
        }
        else if (static_cast<unsigned char>(c) < 32)
        {
            char b[8];
            std::snprintf(b, sizeof b, "\\u%04x", c);
            out += b;
        }
        else out += c;
    }
    return out + "\"";
}

std::string failure(const std::string& error, const std::string& message)
{
    return "{\"error\":" + quoted(error) + ",\"message\":" + quoted(message) + "}";
}

static std::string head(const Bytes& id, const std::string& attachment)
{
    const std::string t = to_text(id.data(), id.size());
    std::string out = "{\"response\":{\"id\":\"" + t + "\",\"rawId\":\"" + t + "\",\"type\":\"public-key\",\"clientExtensionResults\":{},";
    if (!attachment.empty()) out += "\"authenticatorAttachment\":" + quoted(attachment) + ",";
    return out;
}

std::string created(const Bytes& id, const std::string& client, const Bytes& attestation, const std::string& attachment, const std::vector<std::string>& transports)
{
    std::string out = head(id, attachment) + "\"response\":{\"clientDataJSON\":\"" + client + "\",\"attestationObject\":\"" + to_text(attestation.data(), attestation.size()) + "\"";
    if (!transports.empty())
    {
        out += ",\"transports\":[";
        for (std::size_t i = 0; i < transports.size(); ++i) out += (i ? "," : "") + quoted(transports[i]);
        out += "]";
    }
    return out + "}}}";
}

std::string signed_in(const Bytes& id, const std::string& client, const Bytes& data, const Bytes& signature, const Bytes& user, const std::string& attachment)
{
    std::string out = head(id, attachment) + "\"response\":{\"clientDataJSON\":\"" + client + "\",\"authenticatorData\":\"" + to_text(data.data(), data.size()) + "\",\"signature\":\"" + to_text(signature.data(), signature.size()) + "\"";
    if (!user.empty()) out += ",\"userHandle\":\"" + to_text(user.data(), user.size()) + "\"";
    return out + "}}}";
}
}
