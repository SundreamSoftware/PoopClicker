package pl.sundreamsoftware.store;

import static pl.sundreamsoftware.store.StorePlugin.object;
import static com.android.billingclient.api.BillingClient.ProductType.INAPP;
import android.app.Activity;
import android.content.SharedPreferences;
import com.android.billingclient.api.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.*;
import org.json.JSONArray;
import org.json.JSONObject;

/** Play tokens only travel between Play, this in-memory client and the verifier. */
final class Billing implements BillingClientStateListener {
    private final Activity activity;
    private final StorePlugin plugin;
    private final BillingClient client;
    private final ReceiptClient api;
    private final Set<String> skus = new HashSet<>();
    private final Map<String, ProductDetails> offers = new HashMap<>();
    private final Map<String, JSONObject> pending = new HashMap<>();
    private final PurchaseGate gate = new PurchaseGate();
    final String owner;
    private boolean closed;

    Billing(Activity activity, StorePlugin plugin, JSONArray ids) {
        this.activity = activity;
        this.plugin = plugin;
        api = new ReceiptClient(activity);
        for (int i = 0; i < ids.length(); i++) skus.add(ids.optString(i));
        SharedPreferences prefs = activity.getSharedPreferences("billing_install", 0);
        String seed = prefs.getString("seed", null);
        if (seed == null) {
            seed = UUID.randomUUID().toString();
            if (!prefs.edit().putString("seed", seed).commit()) throw new IllegalStateException();
        }
        owner = hash(seed);
        client = BillingClient.newBuilder(activity)
            .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
            .setListener((r, list) -> activity.runOnUiThread(() -> purchases(r, list, false, false)))
            .build();
    }

    private static String hash(String value) {
        try {
            StringBuilder result = new StringBuilder();
            for (byte b : MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)))
                result.append(String.format(Locale.ROOT, "%02x", b & 255));
            return result.toString();
        } catch (NoSuchAlgorithmException e) { throw new IllegalStateException(); }
    }

    void connect() {
        if (closed) return;
        if (client.isReady()) {
            catalog();
            refresh(false);
        } else if (client.getConnectionState() == BillingClient.ConnectionState.DISCONNECTED) {
            client.startConnection(this);
        }
    }

    @Override public void onBillingSetupFinished(BillingResult result) {
        if (result.getResponseCode() == 0) {
            catalog();
            refresh(false);
        } else onBillingServiceDisconnected();
    }

    @Override public void onBillingServiceDisconnected() { plugin.send("offline", object()); }

    private void catalog() {
        List<QueryProductDetailsParams.Product> query = new ArrayList<>();
        for (String sku : skus)
            query.add(QueryProductDetailsParams.Product.newBuilder().setProductId(sku).setProductType(INAPP).build());
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(query).build(),
                (result, products) -> activity.runOnUiThread(() -> {
            offers.clear();
            JSONArray rows = new JSONArray();
            if (result.getResponseCode() != 0) { onBillingServiceDisconnected(); return; }
            for (ProductDetails p : products.getProductDetailsList()) {
                List<ProductDetails.OneTimePurchaseOfferDetails> options = p.getOneTimePurchaseOfferDetailsList();
                if (options == null || options.size() != 1 || !skus.contains(p.getProductId())) continue;
                String price = options.get(0).getFormattedPrice();
                if (price.isEmpty()) continue;
                offers.put(p.getProductId(), p);
                rows.put(object("sku", p.getProductId(), "title", p.getName(),
                                "description", p.getDescription(), "price", price));
            }
            plugin.send("catalog", object("products", rows));
        }));
    }

    void buy(String sku) {
        ProductDetails p = offers.get(sku);
        if (!client.isReady() || p == null) { failed("unavailable"); return; }
        BillingFlowParams.ProductDetailsParams.Builder item =
                BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p);
        String offer = p.getOneTimePurchaseOfferDetailsList().get(0).getOfferToken();
        if (offer != null && !offer.isEmpty()) item.setOfferToken(offer);
        BillingFlowParams.Builder flow = BillingFlowParams.newBuilder()
            .setObfuscatedAccountId(owner)
            .setProductDetailsParamsList(Collections.singletonList(item.build()));
        // Play preserves this profile on pending purchases across app updates.
        if (sku.contains(".gtp_")) flow.setObfuscatedProfileId(hash(owner + ":gtp2"));
        BillingResult result = client.launchBillingFlow(activity, flow.build());
        if (result.getResponseCode() != 0) failed("unavailable");
    }

    void refresh(boolean manual) {
        if (!client.isReady()) { failed("unavailable"); return; }
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(INAPP).build(),
            (result, list) -> activity.runOnUiThread(() -> purchases(result, list, manual, true)));
    }

    private void failed(String reason) { plugin.send("failure", object("reason", reason)); }

    private void purchases(BillingResult result, List<Purchase> list, boolean manual, boolean query) {
        if (closed) return;
        if (result.getResponseCode() != 0 || list == null) {
            failed(result.getResponseCode() == 1 ? "cancelled" : "unavailable");
            return;
        }
        if (manual && list.isEmpty()) plugin.send("restored", object());
        if (!query && list.isEmpty()) failed("unavailable");
        for (Purchase p : list) {
            if (p.getPurchaseState() == Purchase.PurchaseState.PENDING) { failed("pending"); continue; }
            if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED || p.isSuspended()
                    || !activity.getPackageName().equals(p.getPackageName()) || p.getProducts().size() != 1
                    || !skus.contains(p.getProducts().get(0)) || p.getQuantity() != 1 || p.getPurchaseToken().isEmpty()) {
                failed("invalid");
                continue;
            }
            String sku = p.getProducts().get(0);
            String digest = hash(p.getPurchaseToken());
            // Explicit restores must still re-check durable items after a local reset.
            boolean durableRestore = manual && !sku.contains(".gtp_") && !sku.endsWith(".plumber_pass");
            if (!gate.begin(digest, durableRestore)) {
                if (manual) plugin.send("delivery_duplicate", object());
                continue;
            }
            JSONObject request = object("token", p.getPurchaseToken(), "sku", sku, "owner", owner);
            api.post("verify", request, response -> {
                if (response == null || !digest.equals(response.optString("digest"))
                        || !sku.equals(response.optString("sku")) || !response.optBoolean("verified")) {
                    gate.retryLater(digest);
                    failed("unavailable");
                    return;
                }
                pending.put(digest, request);
                plugin.send("verified", object("digest", digest, "sku", sku,
                        "credit", response.optBoolean("credit"), "manual", manual,
                        "packVersion", response.optInt("packVersion", 1)));
            });
        }
    }

    void deliveryFailed(String digest) {
        if (pending.remove(digest) != null) gate.retryLater(digest);
    }

    void settle(String digest) {
        JSONObject request = pending.remove(digest);
        if (request == null) return;
        api.post("settle", request, response -> {
            if (response != null && response.optBoolean("settled")) {
                gate.complete(digest);
            } else {
                gate.retryLater(digest);
                failed("unavailable");
            }
        });
    }

    void sync(JSONArray hashes) {
        for (int start = 0; start < hashes.length(); start += 100) {
            JSONArray chunk = new JSONArray();
            for (int i=start; i<Math.min(hashes.length(), start+100); i++) chunk.put(hashes.optString(i));
            api.post("sync", object("hashes", chunk), response -> {
                if (response != null && response.optJSONArray("revoked") != null) plugin.send("refunds", response);
            });
        }
    }

    void close() {
        closed = true;
        client.endConnection();
        api.close();
        pending.clear();
    }
}
