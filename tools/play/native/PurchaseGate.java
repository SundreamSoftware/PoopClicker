package pl.sundreamsoftware.store;

import java.util.HashSet;
import java.util.Set;

/** UI thread only. Play's purchase listener and resume query can race for the same token. */
final class PurchaseGate {
    private final Set<String> active = new HashSet<>();
    private final Set<String> settled = new HashSet<>();

    boolean begin(String digest, boolean manualRestore) {
        if (manualRestore) settled.remove(digest);
        return !settled.contains(digest) && active.add(digest);
    }

    void retryLater(String digest) {
        active.remove(digest);
    }

    void complete(String digest) {
        if (active.remove(digest)) settled.add(digest);
    }
}
