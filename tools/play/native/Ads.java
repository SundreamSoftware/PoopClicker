package pl.sundreamsoftware.store;

import static pl.sundreamsoftware.store.StorePlugin.object;
import android.app.Activity;
import android.content.pm.ApplicationInfo;
import android.os.SystemClock;
import android.os.Handler;
import android.os.Looper;
import android.view.ViewTreeObserver;
import com.google.android.gms.ads.*;
import com.google.android.gms.ads.interstitial.*;
import com.google.android.gms.ads.rewarded.*;
import com.google.android.ump.*;
import java.util.concurrent.atomic.AtomicBoolean;

final class Ads {
    private final Activity activity;
    private final StorePlugin plugin;
    private final ConsentInformation info;
    private final AtomicBoolean initializing = new AtomicBoolean();
    private final InterstitialLifecycle presentation = new InterstitialLifecycle();
    private final Handler ui = new Handler(Looper.getMainLooper());
    private final ViewTreeObserver.OnWindowFocusChangeListener focusListener = this::focusChanged;
    private boolean ready;
    boolean allowed;
    private int generation;
    private RewardedAd reward;
    private InterstitialAd inter;
    private int rewardId, interId;
    private long rewardLoadedAt, interLoadedAt;
    private static final long MAX_AGE_MS = 60 * 60 * 1000L;
    Ads(Activity activity, StorePlugin plugin) {
        this.activity = activity;
        this.plugin = plugin;
        info = UserMessagingPlatform.getConsentInformation(activity);
        activity.getWindow().getDecorView().getViewTreeObserver()
                .addOnWindowFocusChangeListener(focusListener);
    }

    void consent(boolean settings) {
        allowed = false;
        generation++;
        reward = null;
        inter = null;
        plugin.collect(false);
        if (settings) {
            UserMessagingPlatform.showPrivacyOptionsForm(activity, this::updated);
        } else {
            info.requestConsentInfoUpdate(activity, new ConsentRequestParameters.Builder().build(),
                () -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity, this::updated), this::updated);
        }
    }

    private void updated(FormError error) {
        allowed = error == null && info.canRequestAds();
        publish();
        if (allowed && initializing.compareAndSet(false, true)) {
            new Thread(() -> MobileAds.initialize(activity, status -> activity.runOnUiThread(() -> {
                ready = true;
                publish();
            })), "MobileAdsInit").start();
        }
    }

    private void publish() {
        plugin.send("consent", object("allowed", allowed, "ready", allowed && ready,
            "privacy", info.getPrivacyOptionsRequirementStatus() ==
                ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED));
    }

    private void event(String name, boolean rewarded, int id) {
        plugin.send("ad", object("event", name, "rewarded", rewarded, "id", id));
    }

    private void focusChanged(boolean focused) {
        presentation.focus(focused, SystemClock.elapsedRealtime());
        if (!focused || !presentation.presenting()) return;
        int id = presentation.id();
        ui.postDelayed(() -> {
            if (presentation.recover(id, gameFocused(), SystemClock.elapsedRealtime()))
                replayTerminal(id);
        }, InterstitialLifecycle.RETURN_GRACE_MS);
    }

    private boolean gameFocused() {
        return !activity.isFinishing() && !activity.isDestroyed() && activity.hasWindowFocus();
    }

    private void replayTerminal(int id) {
        String terminal = presentation.terminal(id);
        if (terminal == null) return;
        // A lost bridge event must not bypass the cap. Godot deduplicates by ID.
        if (presentation.impressed(id)) event("impression", false, id);
        event(terminal, false, id);
    }

    void reconcileInterstitial(int id) {
        presentation.recover(id, gameFocused(), SystemClock.elapsedRealtime());
        replayTerminal(id);
    }

    void destroy() {
        ui.removeCallbacksAndMessages(null);
        ViewTreeObserver observer = activity.getWindow().getDecorView().getViewTreeObserver();
        if (observer.isAlive()) observer.removeOnWindowFocusChangeListener(focusListener);
    }

    void load(boolean rewarded, int id, String unit) {
        boolean debug = (activity.getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0;
        if (!allowed || !ready || !info.canRequestAds()
                || (debug && !unit.startsWith("ca-app-pub-3940256099942544/"))) {
            event("failed", rewarded, id);
            return;
        }
        final int request = generation;
        AdRequest ad = new AdRequest.Builder().build();
        if (rewarded) {
            reward = null;
            rewardId = id;
            RewardedAd.load(activity, unit, ad, new RewardedAdLoadCallback() {
                @Override public void onAdLoaded(RewardedAd result) {
                    if (generation != request || rewardId != id) return;
                    rewardLoadedAt = SystemClock.elapsedRealtime();
                    reward = result;
                    event("loaded", true, id);
                }
                @Override public void onAdFailedToLoad(LoadAdError error) { event("failed", true, id); }
            });
        } else {
            inter = null;
            interId = id;
            InterstitialAd.load(activity, unit, ad, new InterstitialAdLoadCallback() {
                @Override public void onAdLoaded(InterstitialAd result) {
                    if (generation != request || interId != id) return;
                    interLoadedAt = SystemClock.elapsedRealtime();
                    inter = result;
                    event("loaded", false, id);
                }
                @Override public void onAdFailedToLoad(LoadAdError error) { event("failed", false, id); }
            });
        }
    }

    void show(boolean rewarded, int id, long queuedAt, ShowGate gate, long ticket) {
        long now = SystemClock.elapsedRealtime();
        if (!allowed || !info.canRequestAds() || !gameFocused() || presentation.presenting()
                || now - (rewarded ? rewardLoadedAt : interLoadedAt) >= MAX_AGE_MS
                || (rewarded ? reward == null || id != rewardId : inter == null || id != interId)) {
            event("failed", rewarded, id);
            return;
        }
        FullScreenContentCallback callbacks = new FullScreenContentCallback() {
            @Override public void onAdShowedFullScreenContent() {
                if (!rewarded && presentation.active(id)) {
                    presentation.presented(id);
                    event("shown", false, id);
                }
            }
            @Override public void onAdImpression() {
                if (!rewarded) {
                    if (!presentation.active(id)) return;
                    presentation.impression(id);
                }
                event("impression", rewarded, id);
            }
            @Override public void onAdDismissedFullScreenContent() {
                if (rewarded) event("closed", true, id);
                else if (presentation.finish(id, "closed")) replayTerminal(id);
            }
            @Override public void onAdFailedToShowFullScreenContent(AdError error) {
                if (rewarded) event("failed", true, id);
                else if (presentation.finish(id, "failed")) replayTerminal(id);
            }
        };
        if (rewarded) {
            RewardedAd current = reward;
            reward = null;
            current.setFullScreenContentCallback(callbacks);
            current.show(activity, item -> event("earned", true, id));
        } else {
            InterstitialAd current = inter;
            inter = null;
            current.setFullScreenContentCallback(callbacks);
            if (!gate.claim(ticket, SystemClock.elapsedRealtime() - queuedAt)) {
                event("failed", false, id);
                return;
            }
            presentation.begin(id);
            try {
                current.show(activity);
            } catch (RuntimeException error) {
                if (presentation.finish(id, "failed")) event("failed", false, id);
            }
        }
    }
}
