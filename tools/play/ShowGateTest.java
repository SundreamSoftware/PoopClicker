package pl.sundreamsoftware.store;

// Run with assertions enabled in a plain JVM. No Android or ad requests.
public final class ShowGateTest {
    public static void main(String[] args) throws InterruptedException {
        ShowGate gate = new ShowGate();
        for (long age : new long[]{149, 150, 151}) {
            long token = gate.ticket();
            assert gate.claim(token, age) == (age < 150);
            assert !gate.claim(token, 0);
        }
        long old = gate.ticket();
        Thread cancel = new Thread(gate::cancel);
        cancel.start();
        cancel.join();
        assert !gate.claim(old, 1);
        long stale = gate.ticket();
        long next = gate.ticket();
        assert !gate.claim(stale, 1);
        assert gate.claim(next, 1);
    }
}
