"""Puts back into GMPasskeys.yy what extgen doesn't know: Android's libraries, Apple's frameworks, and the option with your page.

    python tools/patch_after_extgen.py        (after each run of extgen)
"""
import json, os, re, uuid

P = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "source", "GMPasskeys_gml", "extensions", "GMPasskeys", "GMPasskeys.yy")
d = json.loads(re.sub(r",(\s*[}\]])", r"\1", open(P, encoding="utf-8").read()))


def framework(n):
    return {"$GMExtensionFrameworkEntry": "", "%Name": n, "embed": 0, "name": n, "resourceType": "GMExtensionFrameworkEntry", "resourceVersion": "2.0", "weakReference": False}


def option(name, kind, shown, text="", default=""):
    return {"$GMExtensionOption": "", "%Name": name, "defaultValue": default, "description": text, "displayName": shown, "exportToINI": False, "extensionId": None,
            "guid": str(uuid.uuid5(uuid.NAMESPACE_URL, "gmpasskeys/" + name)), "hidden": False, "listItems": [], "name": name, "optType": kind, "resourceType": "GMExtensionOption", "resourceVersion": "2.0"}


d["description"] = "Passkeys: sign in with the finger, the face or the PIN of the device instead of a password"
d["files"] = [f for f in d["files"] if f["filename"] == "GMPasskeys.ext"]
d["iosThirdPartyFrameworkEntries"] = [f for f in d["iosThirdPartyFrameworkEntries"] if f["name"] == "GMPasskeys.xcframework"]
d["iosSystemFrameworkEntries"] = [framework(n) for n in ("AuthenticationServices.framework", "LocalAuthentication.framework")]
d["androidcodeinjection"] = """
<YYAndroidGradleAndroid>
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
</YYAndroidGradleAndroid>

<YYAndroidGradleDependencies>
    implementation "androidx.credentials:credentials:1.6.0"
    implementation "androidx.credentials:credentials-play-services-auth:1.6.0"
</YYAndroidGradleDependencies>
"""
# Apple asks which page an app belongs to. Without a page nothing is added, and the app can be signed with a free account
d["ioscodeinjection"] = """
<YYIosEntitlements>
<toExpand condition='${YYEXTOPT_GMPasskeys_AppleSite}'>
<key>com.apple.developer.associated-domains</key>
<array><string>webcredentials:${YYEXTOPT_GMPasskeys_Site}</string></array>
</toExpand>
</YYIosEntitlements>
"""
d["options"] = [
    option("__label_apple", 5, "iPhone and iPad"),
    option("AppleSite", 0, "Add the associated domain", "iOS: adds the entitlement that connects the app with your page. It needs the capability Associated Domains on your App ID (developer.apple.com) and a file on your page; see docs/GUIDE.md.", "False"),
    option("Site", 2, "Your page", "The page the passkeys belong to, without https://, for example example.com. The same as \"rp.id\" of your server.", "example.com"),
]
open(P, "w", encoding="utf-8", newline="\n").write(json.dumps(d, indent=2, ensure_ascii=False))
print("ok")
