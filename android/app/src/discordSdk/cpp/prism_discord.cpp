// JNI glue between DiscordSdk.kt and the Discord Social SDK.
//
// Every SDK call happens on Android's main thread, and the SDK's callbacks
// run inside discordpp::RunCallbacks(), which DiscordSdk.kt calls from a
// main-thread Handler. So callbacks reach Kotlin on the main thread too.
//
// Results go back to Kotlin as DiscordSdk.onResult(id, ok, type, error,
// retryable, retryAfter) / onToken(...) / onStatus(...); nothing is
// reported as done until the SDK says so.

#define DISCORDPP_IMPLEMENTATION
#include "discordpp.h"

#include <jni.h>
#include <android/log.h>

#include <memory>
#include <string>

#define LOG_TAG "PrismDiscord"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)

namespace {

JavaVM* g_vm = nullptr;
jclass g_cls = nullptr;          // com.prismplural.prism.DiscordSdk (global ref)
jmethodID g_onResult = nullptr;  // (JZILjava/lang/String;ZF)V
jmethodID g_onToken = nullptr;   // (JLjava/lang/String;Ljava/lang/String;ILjava/lang/String;)V
jmethodID g_onStatus = nullptr;  // (III)V
std::shared_ptr<discordpp::Client> g_client;

JNIEnv* env() {
    JNIEnv* e = nullptr;
    if (g_vm == nullptr) return nullptr;
    if (g_vm->GetEnv(reinterpret_cast<void**>(&e), JNI_VERSION_1_6) != JNI_OK) {
        g_vm->AttachCurrentThread(&e, nullptr);
    }
    return e;
}

std::string str(JNIEnv* e, jstring s) {
    if (s == nullptr) return {};
    const char* c = e->GetStringUTFChars(s, nullptr);
    std::string out(c ? c : "");
    if (c) e->ReleaseStringUTFChars(s, c);
    return out;
}

jstring jstr(JNIEnv* e, const std::string& s) { return e->NewStringUTF(s.c_str()); }

void clearException(JNIEnv* e) {
    if (e->ExceptionCheck()) {
        e->ExceptionDescribe();
        e->ExceptionClear();
    }
}

template <typename R>
void report(jlong id, const R& result) {
    JNIEnv* e = env();
    if (e == nullptr || g_cls == nullptr) return;
    jstring err = jstr(e, std::string(result.Error()));
    e->CallStaticVoidMethod(g_cls, g_onResult, id, static_cast<jboolean>(result.Successful()),
                            static_cast<jint>(result.Type()), err,
                            static_cast<jboolean>(result.Retryable()),
                            static_cast<jfloat>(result.RetryAfter()));
    e->DeleteLocalRef(err);
    clearException(e);
}

void reportToken(jlong id, const std::string& access, const std::string& refresh, int expiresIn, const std::string& scopes) {
    JNIEnv* e = env();
    if (e == nullptr || g_cls == nullptr) return;
    jstring a = jstr(e, access), r = jstr(e, refresh), s = jstr(e, scopes);
    e->CallStaticVoidMethod(g_cls, g_onToken, id, a, r, static_cast<jint>(expiresIn), s);
    e->DeleteLocalRef(a);
    e->DeleteLocalRef(r);
    e->DeleteLocalRef(s);
    clearException(e);
}

discordpp::Client& client() {
    if (!g_client) {
        g_client = std::make_shared<discordpp::Client>();
        g_client->SetStatusChangedCallback([](auto status, auto error, auto detail) {
            JNIEnv* e = env();
            if (e == nullptr || g_cls == nullptr) return;
            e->CallStaticVoidMethod(g_cls, g_onStatus, static_cast<jint>(status), static_cast<jint>(error),
                                    static_cast<jint>(detail));
            clearException(e);
        });
        LOGI("Discord client created");
    }
    return *g_client;
}

}  // namespace

extern "C" {

JNIEXPORT jint JNI_OnLoad(JavaVM* vm, void*) {
    g_vm = vm;
    return JNI_VERSION_1_6;
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeBind(JNIEnv* e, jclass cls) {
    if (g_cls == nullptr) g_cls = static_cast<jclass>(e->NewGlobalRef(cls));
    g_onResult = e->GetStaticMethodID(g_cls, "onResult", "(JZILjava/lang/String;ZF)V");
    g_onToken = e->GetStaticMethodID(g_cls, "onToken", "(JLjava/lang/String;Ljava/lang/String;ILjava/lang/String;)V");
    g_onStatus = e->GetStaticMethodID(g_cls, "onStatus", "(III)V");
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeRunCallbacks(JNIEnv*, jclass) {
    discordpp::RunCallbacks();
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeSetApplicationId(JNIEnv*, jclass, jlong appId) {
    client().SetApplicationId(static_cast<uint64_t>(appId));
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeUpdatePresence(
    JNIEnv* e, jclass, jlong id, jstring jDetails, jstring jState, jlong startMs, jstring jImage,
    jstring jImageText, jstring jButtonLabel, jstring jButtonUrl, jint partySize) {
    const std::string details = str(e, jDetails), state = str(e, jState), image = str(e, jImage),
                      imageText = str(e, jImageText), buttonLabel = str(e, jButtonLabel),
                      buttonUrl = str(e, jButtonUrl);

    discordpp::Activity activity;
    activity.SetType(discordpp::ActivityTypes::Playing);
    activity.SetDetails(details);
    if (!state.empty()) activity.SetState(state);
    if (startMs > 0) {
        // Seconds: what the Rich Presence guide uses (time(nullptr)); the
        // reference notes small values are read as seconds.
        discordpp::ActivityTimestamps ts;
        ts.SetStart(static_cast<uint64_t>(startMs / 1000));
        activity.SetTimestamps(std::move(ts));
    }
    if (!image.empty()) {
        discordpp::ActivityAssets assets;
        assets.SetLargeImage(image);
        if (!imageText.empty()) assets.SetLargeText(imageText);
        activity.SetAssets(std::move(assets));
    }
    if (partySize > 1) {
        discordpp::ActivityParty party;
        party.SetId("prism-front");
        party.SetCurrentSize(partySize);
        party.SetMaxSize(partySize);
        activity.SetParty(std::move(party));
    }
    if (!buttonLabel.empty() && !buttonUrl.empty()) {
        discordpp::ActivityButton button;
        button.SetLabel(buttonLabel);
        button.SetUrl(buttonUrl);
        activity.AddButton(std::move(button));
    }
    client().UpdateRichPresence(std::move(activity), [id](auto result) { report(id, result); });
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeClearPresence(JNIEnv*, jclass) {
    if (g_client) g_client->ClearRichPresence();
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeAuthorize(JNIEnv*, jclass, jlong id, jlong appId) {
    auto& c = client();
    const uint64_t app = static_cast<uint64_t>(appId);
    auto verifier = c.CreateAuthorizationCodeVerifier();
    const std::string codeVerifier = std::string(verifier.Verifier());
    discordpp::AuthorizationArgs args;
    args.SetClientId(app);
    args.SetScopes(discordpp::Client::GetDefaultPresenceScopes());
    args.SetCodeChallenge(verifier.Challenge());
    c.Authorize(std::move(args), [id, app, codeVerifier](auto result, auto code, auto redirectUri) {
        if (!result.Successful()) {
            report(id, result);
            return;
        }
        if (!g_client) return;
        g_client->GetToken(app, std::string(code), codeVerifier, std::string(redirectUri),
                           [id](auto tokenResult, auto access, auto refresh, auto, auto expiresIn, auto scopes) {
                               if (!tokenResult.Successful()) {
                                   report(id, tokenResult);
                                   return;
                               }
                               reportToken(id, std::string(access), std::string(refresh),
                                           static_cast<int>(expiresIn), std::string(scopes));
                           });
    });
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeRefresh(JNIEnv* e, jclass, jlong id, jlong appId, jstring jRefresh) {
    client().RefreshToken(static_cast<uint64_t>(appId), str(e, jRefresh),
                          [id](auto result, auto access, auto refresh, auto, auto expiresIn, auto scopes) {
                              if (!result.Successful()) {
                                  report(id, result);
                                  return;
                              }
                              reportToken(id, std::string(access), std::string(refresh),
                                          static_cast<int>(expiresIn), std::string(scopes));
                          });
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeUseToken(JNIEnv* e, jclass, jlong id, jstring jToken) {
    client().UpdateToken(discordpp::AuthorizationTokenType::Bearer, str(e, jToken), [id](auto result) {
        if (result.Successful() && g_client) g_client->Connect();
        report(id, result);
    });
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeRevoke(JNIEnv* e, jclass, jlong id, jlong appId, jstring jToken) {
    auto& c = client();
    c.Disconnect();
    c.RevokeToken(static_cast<uint64_t>(appId), str(e, jToken), [id](auto result) { report(id, result); });
}

JNIEXPORT void JNICALL Java_com_prismplural_prism_DiscordSdk_nativeShutdown(JNIEnv*, jclass) {
    if (!g_client) return;
    g_client->ClearRichPresence();
    g_client->Disconnect();
    discordpp::RunCallbacks();
    g_client.reset();
    LOGI("Discord client closed");
}

}  // extern "C"
