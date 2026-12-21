package pl.sundreamsoftware.store;

import android.app.Activity;
import com.google.android.gms.games.PlayGames;
import com.google.android.gms.games.SnapshotsClient;
import com.google.android.gms.games.snapshot.Snapshot;
import com.google.android.gms.games.snapshot.SnapshotMetadataChange;
import java.nio.charset.StandardCharsets;
import org.json.JSONObject;
import static pl.sundreamsoftware.store.StorePlugin.object;

/** Server CAS is authoritative. Never restore an unverified offline snapshot. */
final class Cloud {
    private final Activity host;
    private final StorePlugin plugin;
    private final ReceiptClient api;
    private final String client;
    private final String owner;

    Cloud(Activity host, StorePlugin plugin, String owner) {
        this.host = host;
        this.plugin = plugin;
        this.owner = owner;
        api = new ReceiptClient(host);
        int id = host.getResources().getIdentifier("pgs_web_client", "string", host.getPackageName());
        client = host.getString(id);
    }

    void sync(JSONObject request) {
        var games = PlayGames.getGamesSignInClient(host);
        var auth = request.optBoolean("interactive") ? games.signIn() : games.isAuthenticated();
        auth.addOnCompleteListener(login -> {
            if (!login.isSuccessful() || !login.getResult().isAuthenticated()) {
                finish(request, null);
                return;
            }
            games.requestServerSideAccess(client, false).addOnCompleteListener(code -> {
                if (!code.isSuccessful()) {
                    finish(request, null);
                    return;
                }
                try {
                    request.put("owner", owner).put("code", code.getResult());
                    api.post("cloud", request, response -> {
                        finish(request, response);
                        if (response != null && response.optBoolean("saved"))
                            mirror(request.optString("blob"), response.optLong("revision"));
                    });
                } catch (Exception e) { finish(request, null); }
            });
        });
    }

    private void finish(JSONObject input, JSONObject response) {
        plugin.send("cloud", object("id", input.optLong("id"), "result",
                response == null ? new JSONObject() : response));
    }

    private void mirror(String blob, long revision) {
        SnapshotsClient saves = PlayGames.getSnapshotsClient(host);
        saves.open("poop-clicker", true, SnapshotsClient.RESOLUTION_POLICY_HIGHEST_PROGRESS)
            .addOnSuccessListener(result -> {
                if (result.isConflict()) return;
                Snapshot snapshot = result.getData();
                if (snapshot == null) return;
                if (snapshot.getMetadata().getProgressValue() >= revision ||
                        !snapshot.getSnapshotContents().writeBytes(blob.getBytes(StandardCharsets.UTF_8))) {
                    saves.discardAndClose(snapshot);
                    return;
                }
                SnapshotMetadataChange metadata = new SnapshotMetadataChange.Builder()
                        .setDescription("PoopClicker").setProgressValue(revision).build();
                saves.commitAndClose(snapshot, metadata);
            });
    }

    void close() { api.close(); }
}
