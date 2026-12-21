package pl.sundreamsoftware.store;

import android.app.Activity;
import com.google.firebase.appcheck.FirebaseAppCheck;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.function.Consumer;
import javax.net.ssl.HttpsURLConnection;
import org.json.JSONObject;

/** No redirects, disk cache, request logging or embedded backend keys. */
final class ReceiptClient {
    private final Activity host;
    private final String origin;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();

    ReceiptClient(Activity host) {
        this.host = host;
        int id = host.getResources().getIdentifier("billing_url", "string", host.getPackageName());
        origin = host.getString(id);
    }

    void post(String path, JSONObject data, Consumer<JSONObject> result) {
        FirebaseAppCheck.getInstance().getAppCheckToken(false).addOnCompleteListener(task -> {
            if (worker.isShutdown()) return;
            if (!task.isSuccessful() || task.getResult().getToken().isEmpty()) {
                result.accept(null);
                return;
            }
            worker.execute(() -> {
                JSONObject response = fetch(path, data, task.getResult().getToken());
                host.runOnUiThread(() -> { if (!worker.isShutdown()) result.accept(response); });
            });
        });
    }

    private JSONObject fetch(String path, JSONObject data, String attestation) {
        HttpsURLConnection connection = null;
        try {
            connection = (HttpsURLConnection) new URL(origin + "/" + path).openConnection();
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(10000);
            connection.setReadTimeout(20000);
            connection.setUseCaches(false);
            connection.setRequestMethod("POST");
            connection.setDoOutput(true);
            connection.setRequestProperty("Content-Type", "application/json");
            connection.setRequestProperty("X-Firebase-AppCheck", attestation);
            try (OutputStream out = connection.getOutputStream()) {
                out.write(data.toString().getBytes(StandardCharsets.UTF_8));
            }
            if (connection.getResponseCode() != 200) return null;
            try (InputStream input = connection.getInputStream()) {
                byte[] chunk = new byte[2048];
                ByteArrayOutputStream bytes = new ByteArrayOutputStream();
                for (int n; (n = input.read(chunk)) != -1;) {
                    if (bytes.size() + n > ("cloud".equals(path) ? 1200000 : 32768)) return null;
                    bytes.write(chunk, 0, n);
                }
                return new JSONObject(bytes.toString("UTF-8"));
            }
        } catch (Exception failure) {
            return null;
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    void close() { worker.shutdownNow(); }
}
