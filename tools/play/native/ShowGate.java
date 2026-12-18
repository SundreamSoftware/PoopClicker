package pl.sundreamsoftware.store;

import java.util.concurrent.atomic.AtomicLong;

/** Single-use tickets shared between the Godot caller and the Android UI thread. */
final class ShowGate {
    private final AtomicLong epoch = new AtomicLong();

    long ticket() { return epoch.incrementAndGet(); }
    void cancel() { epoch.incrementAndGet(); }

    boolean claim(long ticket, long ageMs) {
        // Queue freshness only. The result remains modal until the SDK responds.
        return epoch.compareAndSet(ticket, ticket + 1) && ageMs >= 0 && ageMs < 150;
    }
}
