package pl.sundreamsoftware.store;

import android.app.Activity;
import android.os.Bundle;
import android.os.SystemClock;
import com.google.firebase.FirebaseApp;
import com.google.firebase.analytics.FirebaseAnalytics;
import com.google.firebase.analytics.FirebaseAnalytics.ConsentStatus;
import com.google.firebase.analytics.FirebaseAnalytics.ConsentType;
import com.google.firebase.appcheck.FirebaseAppCheck;
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory;
import java.util.Collections;
import java.util.EnumMap;
import java.util.Set;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;
import org.json.JSONObject;

/** Single Godot v2 entry point. All Android SDK operations begin on the UI thread. */
public final class StorePlugin extends GodotPlugin {
    private final ShowGate gate = new ShowGate();
    private Ads ads;
    private Billing billing;
    private Cloud cloud;
    private FirebaseAnalytics analytics;
    private boolean collecting;
    private volatile boolean closed;

    public StorePlugin(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "SundreamStore"; }
    @Override public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(new SignalInfo("store_event", String.class, String.class));
    }

    void send(String event, JSONObject body) {
        if (!closed) emitSignal("store_event", event, body.toString());
    }

    static JSONObject object(Object... fields) {
        JSONObject out = new JSONObject();
        try {
            for (int i = 0; i < fields.length; i += 2) out.put((String) fields[i], fields[i+1]);
        } catch (JSONException e) {
            throw new IllegalArgumentException("Invalid SDK event");
        }
        return out;
    }

    @UsedByGodot public void request(String op, String payload) {
        // Invalidate synchronously. Posting cancellation behind show would be too late.
        if ("cancel_interstitial".equals(op)) {
            gate.cancel();
            return;
        }
        final long ticket = "show".equals(op) ? gate.ticket() : 0;
        final long queuedAt = SystemClock.elapsedRealtime();
        runOnUiThread(() -> {
            if (closed) return;
            JSONObject input = null;
            try {
                input = new JSONObject(payload);
                switch (op) {
                    case "start_ads":
                        if (ads != null) return;
                        ads = new Ads(getActivity(), this);
                        ads.consent(false);
                        break;
                    case "start":
                        if (billing != null) return;
                        Activity activity = getActivity();
                        if (FirebaseApp.initializeApp(activity) == null) throw new IllegalStateException();
                        analytics = FirebaseAnalytics.getInstance(activity);
                        collect(false);
                        FirebaseAppCheck.getInstance().installAppCheckProviderFactory(
                                PlayIntegrityAppCheckProviderFactory.getInstance());
                        billing = new Billing(activity, this, input.getJSONArray("skus"));
                        billing.connect();
                        break;
                    case "cloud":
                        if (cloud == null) cloud = new Cloud(getActivity(), this, billing.owner);
                        cloud.sync(input);
                        break;
                    case "resume": billing.connect(); break;
                    case "restore": billing.refresh(true); break;
                    case "buy": billing.buy(input.getString("sku")); break;
                    case "delivery_failed": billing.deliveryFailed(input.getString("digest")); break;
                    case "settle": billing.settle(input.getString("digest")); break;
                    case "sync": billing.sync(input.getJSONArray("hashes")); break;
                    case "privacy": ads.consent(true); break;
                    case "reconcile_interstitial":
                        if (ads != null) ads.reconcileInterstitial(input.getInt("id"));
                        break;
                    case "load": ads.load(input.getBoolean("rewarded"), input.getInt("id"), input.getString("unit")); break;
                    case "show": ads.show(input.getBoolean("rewarded"), input.getInt("id"), queuedAt, gate, ticket); break;
                    case "collect": collect(input.getBoolean("enabled") && ads != null && ads.allowed); break;
                    case "track": if (collecting) track(input); break;
                }
            } catch (JSONException | RuntimeException e) {
                // Never send SDK exceptions, tokens or configuration to logcat.
                if (input != null && ("load".equals(op) || "show".equals(op))) {
                    // A synchronous SDK exception must release the corresponding Godot slot.
                    send("ad", object("event", "failed", "rewarded", input.optBoolean("rewarded"),
                            "id", input.optInt("id", -1)));
                } else {
                    send(("start_ads".equals(op) || "privacy".equals(op)) ?
                            "ads_error" : "failure", object());
                }
            }
        });
    }

    void collect(boolean enabled) {
        if (analytics == null) return;
        EnumMap<ConsentType, ConsentStatus> consent = new EnumMap<>(ConsentType.class);
        for (ConsentType type : ConsentType.values()) consent.put(type, ConsentStatus.DENIED);
        if (enabled) consent.put(ConsentType.ANALYTICS_STORAGE, ConsentStatus.GRANTED);
        analytics.setConsent(consent);
        analytics.setAnalyticsCollectionEnabled(enabled);
        if (collecting && !enabled) analytics.resetAnalyticsData();
        collecting = enabled;
    }

    private void track(JSONObject input) throws JSONException {
        String name = input.getString("name");
        if (!name.matches("[a-z][a-z0-9_]{0,35}")) return;
        JSONObject data = input.getJSONObject("data");
        Bundle params = new Bundle();
        // Only catalog fields or counters. No receipt, save, email or free-form user input.
        for (String key : new String[]{"id", "product", "placement", "type", "count", "sessionsCount", "flush", "seconds", "playSeconds", "fp", "day", "balance", "slots", "metric", "doubled", "gp", "cycle", "ppOrder", "ppUnits"}) {
            Object value = data.opt(key);
            if (value instanceof Number) params.putLong(key, ((Number)value).longValue());
            if (value instanceof String && ((String)value).matches("[a-zA-Z0-9_]{1,60}"))
                params.putString(key, (String)value);
        }
        analytics.logEvent("pc_" + name, params);
    }

    @Override public void onMainPause() {
        gate.cancel();
    }

    @Override public void onMainDestroy() {
        gate.cancel();
        closed = true;
        if (ads != null) runOnUiThread(() -> ads.destroy());
        if (billing != null) billing.close();
        if (cloud != null) cloud.close();
    }
}
