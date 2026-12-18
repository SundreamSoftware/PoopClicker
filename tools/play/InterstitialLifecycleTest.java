package pl.sundreamsoftware.store;

// Run with -ea in a plain JVM. Simulates Android focus and SDK callbacks.
public final class InterstitialLifecycleTest {
    public static void main(String[] args) {
        InterstitialLifecycle state = new InterstitialLifecycle();
        state.begin(1);
        state.presented(1);
        state.impression(1);
        assert !state.recover(1, true, 60000); // no observed return
        state.focus(false, 60001);
        assert !state.recover(1, false, 90000); // still inside ad or backgrounded
        state.focus(true, 90001);
        assert !state.recover(1, true, 91000); // grace period
        state.focus(false, 91000); // focus bounced during grace
        assert !state.recover(1, true, 92000);
        state.focus(true, 93000);
        assert !state.recover(2, true, 95000); // stale query
        assert !state.recover(1, false, 94000); // actual window still unfocused
        assert state.recover(1, true, 94000);
        assert "closed".equals(state.terminal(1)) && state.impressed(1);
        assert !state.recover(1, true, 95000) && !state.finish(1, "failed");
        assert !state.presenting();

        state.begin(2);
        state.focus(false, 100000);
        state.focus(true, 101000); // no SDK presentation observed
        assert !state.recover(2, true, 110000) && !state.presenting();
        assert state.finish(2, "failed");
        assert "failed".equals(state.terminal(2)) && !state.impressed(2);

        state.begin(3);
        state.focus(false, 120000); // focus loss can precede shown callback
        state.presented(3);
        state.focus(true, 121000);
        assert state.finish(3, "closed"); // normal callback beats fallback
        assert !state.recover(3, true, 123000);

        state.begin(4);
        state.presented(3);
        state.impression(3);
        assert !state.finish(3, "closed");
        assert state.active(4) && !state.presenting();
        assert state.terminal(3) == null && !state.impressed(4);
        state.impression(4); // impression alone is evidence of presentation
        state.focus(false, 130000);
        state.focus(true, 131000);
        assert state.recover(4, true, 132000);
        assert state.impressed(4);
    }
}
