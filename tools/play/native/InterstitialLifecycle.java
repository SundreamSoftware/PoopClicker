package pl.sundreamsoftware.store;

/** UI-thread state for a single Android interstitial presentation. */
final class InterstitialLifecycle {
    static final long RETURN_GRACE_MS = 1000;
    private int id = -1;
    private boolean active, presented, impressed, lostFocus;
    private long returnedAt = -1;
    private String terminal;

    void begin(int id) {
        this.id = id;
        active = true;
        presented = impressed = lostFocus = false;
        returnedAt = -1;
        terminal = null;
    }

    boolean active(int id) { return active && this.id == id; }
    boolean presenting() { return active && presented; }
    int id() { return id; }

    void presented(int id) {
        if (active(id)) presented = true;
    }

    void impression(int id) {
        if (active(id)) {
            presented = true;
            impressed = true;
        }
    }

    void focus(boolean focused, long now) {
        if (!active) return;
        if (!focused) {
            lostFocus = true;
            returnedAt = -1;
        } else if (lostFocus && presented && returnedAt < 0) {
            returnedAt = now;
        }
    }

    boolean recover(int id, boolean focused, long now) {
        // A resume alone, or a timeout while the ad owns focus, is not dismissal.
        return active(id) && focused && returnedAt >= 0
                && now - returnedAt >= RETURN_GRACE_MS && finish(id, "closed");
    }

    boolean finish(int id, String outcome) {
        if (!active(id)) return false;
        active = false;
        terminal = outcome;
        return true;
    }

    String terminal(int id) { return this.id == id ? terminal : null; }
    boolean impressed(int id) { return this.id == id && impressed; }
}
