package pl.sundreamsoftware.store;

public final class PurchaseGateTest {
    public static void main(String[] args) {
        PurchaseGate gate = new PurchaseGate();
        assert gate.begin("first", false);
        assert !gate.begin("first", false); // resume during verification
        assert gate.begin("second", false); // same product, new token
        assert !gate.begin("first", false); // during settlement
        gate.complete("first");
        assert !gate.begin("first", false); // late query result
        gate.retryLater("second");
        assert gate.begin("second", false); // transient failure
        gate.complete("second");
        assert !gate.begin("second", false);
        assert gate.begin("durable", false);
        assert !gate.begin("durable", true);
        gate.complete("durable");
        assert gate.begin("durable", true);
    }
}
