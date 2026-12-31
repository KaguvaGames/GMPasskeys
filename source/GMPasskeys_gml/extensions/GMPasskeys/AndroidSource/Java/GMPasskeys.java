package ${YYAndroidPackageName};

import android.app.Activity;
import android.app.KeyguardManager;
import android.content.Context;
import android.os.Build;
import android.os.CancellationSignal;

import androidx.credentials.CreateCredentialResponse;
import androidx.credentials.CreatePublicKeyCredentialRequest;
import androidx.credentials.CreatePublicKeyCredentialResponse;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.GetPublicKeyCredentialOption;
import androidx.credentials.PublicKeyCredential;
import androidx.credentials.exceptions.CreateCredentialException;
import androidx.credentials.exceptions.GetCredentialException;

import org.json.JSONObject;

/**
 * GMPasskeys for Android: Google's Credential Manager (androidx.credentials), on Android 9 and later. It takes the server's JSON and
 * gives the answer as JSON. The game must belong to the site: the site has a file /.well-known/assetlinks.json with the game's
 * package name and the fingerprint of the key that signs it.
 */
public class GMPasskeys extends GMPasskeysInternal {
    private final Object lock = new Object();
    private String answer = "";
    private boolean open = false;
    private CancellationSignal signal = null;

    private int turn = 0;

    /** Android may still answer a question that the game closed: only the newest one counts. */
    private void give(int mine, String text) {
        synchronized (lock) {
            if (mine != turn || !open) return;
            answer = text;
            open = false;
            signal = null;
        }
    }

    private static String failure(String error, String message) {
        return "{\"error\":" + JSONObject.quote(error) + ",\"message\":" + JSONObject.quote(message == null ? "" : message) + "}";
    }

    /** Android's own names of what went wrong, as GMPasskeys' words. */
    private static String failure(String type, CharSequence text, boolean creating) {
        String t = type == null ? "" : type, m = (text == null ? "" : text.toString()), low = (t + " " + m).toLowerCase();
        String word = "failed";
        if (low.contains("cancel")) word = "cancelled";
        else if (low.contains("invalid_state") || low.contains("invalidstateerror")) word = creating ? "exists" : "none";
        else if (low.contains("no_credential") || low.contains("no credentials")) word = "none";
        else if (low.contains("security_error") || low.contains("securityerror") || low.contains("cannot be validated")) word = "domain";
        else if (low.contains("no_create_options") || low.contains("unsupported") || low.contains("provider_configuration") || low.contains("not_supported")) word = "unsupported";
        else if (low.contains("timeout")) word = "timeout";
        else if (low.contains("data_error") || low.contains("encoding_error") || low.contains("constraint_error")) word = "question";
        return failure(word, m.isEmpty() ? "Android says: " + t : m + " (" + t + ")");
    }

    @Override
    public String __passkeys_native_info() {
        boolean ok = Build.VERSION.SDK_INT >= 28, lockScreen = false;
        try {
            Context c = RunnerActivity.CurrentActivity;
            KeyguardManager k = (KeyguardManager) c.getSystemService(Context.KEYGUARD_SERVICE);
            lockScreen = k != null && k.isDeviceSecure();
        } catch (Throwable ignored) {
        }
        return "{\"supported\":" + ok + ",\"built_in\":" + (ok && lockScreen) + ",\"system\":\"Credential Manager\",\"reason\":\"" + (ok ? "" : "Passkeys need Android 9 or later") + "\"}";
    }

    @Override
    public double __passkeys_native_start(String kind, String question, String lines) {
        final boolean creating = kind.equals("create");
        final CancellationSignal stop = new CancellationSignal();
        final int mine;
        synchronized (lock) {
            if (open) return 0;
            mine = ++turn;
            answer = "";
            if (Build.VERSION.SDK_INT < 28) {
                answer = failure("unsupported", "Passkeys need Android 9 or later");
                return 1;
            }
            open = true;
            signal = stop;
        }
        final Activity a = RunnerActivity.CurrentActivity;
        a.runOnUiThread(() -> {
            try {
                CredentialManager m = CredentialManager.create(a);
                if (creating) {
                    m.createCredentialAsync(a, new CreatePublicKeyCredentialRequest(question), stop, Runnable::run,
                            new CredentialManagerCallback<CreateCredentialResponse, CreateCredentialException>() {
                                @Override
                                public void onResult(CreateCredentialResponse r) {
                                    if (r instanceof CreatePublicKeyCredentialResponse) give(mine, "{\"response\":" + ((CreatePublicKeyCredentialResponse) r).getRegistrationResponseJson() + "}");
                                    else give(mine, failure("failed", "Android gave another kind of answer"));
                                }

                                @Override
                                public void onError(CreateCredentialException e) { give(mine, failure(e.getType(), e.getErrorMessage(), true)); }
                            });
                } else {
                    GetCredentialRequest q = new GetCredentialRequest.Builder().addCredentialOption(new GetPublicKeyCredentialOption(question)).build();
                    m.getCredentialAsync(a, q, stop, Runnable::run,
                            new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                                @Override
                                public void onResult(GetCredentialResponse r) {
                                    Credential c = r.getCredential();
                                    if (c instanceof PublicKeyCredential) give(mine, "{\"response\":" + ((PublicKeyCredential) c).getAuthenticationResponseJson() + "}");
                                    else give(mine, failure("failed", "Android gave another kind of answer"));
                                }

                                @Override
                                public void onError(GetCredentialException e) { give(mine, failure(e.getType(), e.getErrorMessage(), false)); }
                            });
                }
            } catch (IllegalArgumentException e) {
                give(mine, failure("question", e.getMessage()));
            } catch (Throwable e) {
                give(mine, failure("failed", e.toString()));
            }
        });
        return 1;
    }

    @Override
    public String __passkeys_native_look() {
        synchronized (lock) {
            String a = answer;
            answer = "";
            return a;
        }
    }

    @Override
    public double __passkeys_native_cancel() {
        final CancellationSignal s;
        synchronized (lock) { s = signal; }
        if (s != null) {
            s.cancel();
            synchronized (lock) {          // Android doesn't always answer after a cancel
                if (open) { answer = failure("cancelled", "The game closed the question"); open = false; signal = null; }
            }
        }
        return 1;
    }

    @Override
    public void __passkeys_native_end() { __passkeys_native_cancel(); }
}
