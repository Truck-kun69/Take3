package com.brokenskies.riftbilling;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.PurchasesUpdatedListener;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * The "RiftBilling" singleton: Play Billing Library for the coffee unlock (godot/scripts/autoload/entitlement.gd).
 *
 * Contract (entitlement.gd's backend, mirrored by FakeBilling in godot/tests/run_tests.gd):
 *   methods  startConnection(), queryProduct(id), purchase(id), queryOwned()
 *   signals  connected(), disconnected(), product(id: String, price: String), owned(ids: PackedStringArray),
 *            owned_failed(code: int), purchase_result(code: int, message: String)
 *   codes    Play's BillingResponseCode as is: 0 ok, 1 cancelled, 7 already owned, anything else an error.
 * Only a purchase in state PURCHASED is listed in owned() or acknowledged; a PENDING one is neither until Play
 * reports it PURCHASED (onPurchasesUpdated, or a later query). A dropped connection is retried here with a
 * bounded backoff, and connected() is emitted again when it is back: the game never calls startConnection twice.
 *
 * Every BillingClient call and every piece of state below is on the UI thread: Godot calls the methods on its
 * render thread, so each one hops over first (onUi), and so does every listener. emitSignal hands the signal to
 * Godot's render thread itself (GodotPlugin.emitSignal: Godot.runOnRenderThread).
 */
public class RiftBilling extends GodotPlugin implements PurchasesUpdatedListener, BillingClientStateListener {
    private static final String TAG = "RiftBilling";

    private static final SignalInfo CONNECTED = new SignalInfo("connected");
    private static final SignalInfo DISCONNECTED = new SignalInfo("disconnected");
    private static final SignalInfo PRODUCT = new SignalInfo("product", String.class, String.class);
    private static final SignalInfo OWNED = new SignalInfo("owned", String[].class);
    private static final SignalInfo OWNED_FAILED = new SignalInfo("owned_failed", Integer.class);
    private static final SignalInfo PURCHASE_RESULT = new SignalInfo("purchase_result", Integer.class, String.class);

    /** Reconnect delays: 1, 2, 4, ... seconds, at most 60, then give up until the app comes back to the front. */
    private static final int MAX_RETRIES = 8;
    private static final long FIRST_RETRY_MS = 1000L;
    private static final long MAX_RETRY_MS = 60000L;

    private final Handler ui = new Handler(Looper.getMainLooper());
    private final Map<String, ProductDetails> details = new HashMap<>();
    private BillingClient client;
    private boolean wanted;        // the game asked for a connection (startConnection) and the app is not destroyed
    private boolean connecting;    // a startConnection is waiting for onBillingSetupFinished
    private int retries;
    private final Runnable retry = this::connect;

    public RiftBilling(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "RiftBilling";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new LinkedHashSet<>();
        Collections.addAll(s, CONNECTED, DISCONNECTED, PRODUCT, OWNED, OWNED_FAILED, PURCHASE_RESULT);
        return s;
    }

    // ---- the contract's methods (called by Godot on its render thread) ----

    @UsedByGodot
    public void startConnection() {
        onUi(() -> {
            wanted = true;
            if (client == null) {
                client = BillingClient.newBuilder(getContext())
                        .setListener(this)
                        // required since 8.0; a one-time product may be bought with a pending (cash) payment
                        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                        .build();
            }
            retries = 0;
            ui.removeCallbacks(retry);
            connect();
        });
    }

    @UsedByGodot
    public void queryProduct(String id) {
        onUi(() -> fetchDetails(id, null));
    }

    @UsedByGodot
    public void purchase(String id) {
        onUi(() -> {
            if (!ready()) {
                emitSignal(PURCHASE_RESULT, BillingClient.BillingResponseCode.SERVICE_DISCONNECTED, "billing is not connected");
                return;
            }
            ProductDetails pd = details.get(id);
            if (pd != null) launch(pd);
            else fetchDetails(id, id);    // not fetched yet: fetch, then launch (or report why not)
        });
    }

    @UsedByGodot
    public void queryOwned() {
        onUi(this::fetchOwned);
    }

    // ---- connection ----

    /** Run on the UI thread: now when already there, else posted. */
    private void onUi(Runnable r) {
        if (Looper.myLooper() == Looper.getMainLooper()) r.run();
        else ui.post(r);
    }

    /** The offer whose price is shown and bought: the default one, else the first listed. */
    @Nullable
    private static ProductDetails.OneTimePurchaseOfferDetails offerOf(ProductDetails pd) {
        ProductDetails.OneTimePurchaseOfferDetails offer = pd.getOneTimePurchaseOfferDetails();
        if (offer == null && pd.getOneTimePurchaseOfferDetailsList() != null && !pd.getOneTimePurchaseOfferDetailsList().isEmpty()) {
            offer = pd.getOneTimePurchaseOfferDetailsList().get(0);
        }
        return offer;
    }

    /** Never hand Godot a null String: the game's handlers take typed String arguments. */
    private static String text(@Nullable String s) {
        return s != null ? s : "";
    }

    private boolean ready() {
        return client != null && client.isReady();
    }

    private void connect() {
        if (client == null || !wanted || connecting) return;
        if (client.isReady()) {
            emitSignal(CONNECTED);
            return;
        }
        connecting = true;
        client.startConnection(this);
    }

    private void scheduleRetry() {
        if (!wanted || retries >= MAX_RETRIES) {
            if (wanted) Log.w(TAG, "billing setup: giving up after " + retries + " retries until the app resumes");
            return;
        }
        long delay = Math.min(FIRST_RETRY_MS << retries, MAX_RETRY_MS);
        retries++;
        ui.removeCallbacks(retry);
        ui.postDelayed(retry, delay);
    }

    @Override
    public void onBillingSetupFinished(@NonNull BillingResult result) {
        onUi(() -> {
            connecting = false;
            if (result.getResponseCode() == BillingClient.BillingResponseCode.OK) {
                retries = 0;
                emitSignal(CONNECTED);
            } else {
                Log.w(TAG, "billing setup failed: " + result.getResponseCode() + " " + result.getDebugMessage());
                scheduleRetry();
            }
        });
    }

    @Override
    public void onBillingServiceDisconnected() {
        onUi(() -> {
            connecting = false;
            emitSignal(DISCONNECTED);
            scheduleRetry();
        });
    }

    // ---- product details and the purchase flow ----

    /** Fetch the details of a one-time product; emit product(id, price), then launch the flow if launchId is set. */
    private void fetchDetails(String id, @Nullable String launchId) {
        if (!ready()) {
            if (launchId != null) emitSignal(PURCHASE_RESULT, BillingClient.BillingResponseCode.SERVICE_DISCONNECTED, "billing is not connected");
            return;
        }
        List<QueryProductDetailsParams.Product> products = new ArrayList<>();
        products.add(QueryProductDetailsParams.Product.newBuilder()
                .setProductId(id)
                .setProductType(BillingClient.ProductType.INAPP)
                .build());
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(products).build(),
                (result, found) -> onUi(() -> {
                    ProductDetails launchable = null;
                    if (result.getResponseCode() == BillingClient.BillingResponseCode.OK && found != null) {
                        for (ProductDetails pd : found.getProductDetailsList()) {
                            details.put(pd.getProductId(), pd);
                            ProductDetails.OneTimePurchaseOfferDetails offer = offerOf(pd);
                            emitSignal(PRODUCT, pd.getProductId(), offer != null ? text(offer.getFormattedPrice()) : "");
                            if (pd.getProductId().equals(launchId)) launchable = pd;
                        }
                    } else {
                        Log.w(TAG, "product query failed: " + result.getResponseCode() + " " + result.getDebugMessage());
                    }
                    if (launchId == null) return;
                    if (launchable != null) {
                        launch(launchable);
                    } else {
                        int code = result.getResponseCode() == BillingClient.BillingResponseCode.OK
                                ? BillingClient.BillingResponseCode.ITEM_UNAVAILABLE : result.getResponseCode();
                        emitSignal(PURCHASE_RESULT, code, "product " + launchId + " is not available");
                    }
                }));
    }

    private void launch(ProductDetails pd) {
        if (!ready()) {   // the client is null after onMainDestroy, or has dropped
            emitSignal(PURCHASE_RESULT, BillingClient.BillingResponseCode.SERVICE_DISCONNECTED, "billing is not connected");
            return;
        }
        Activity activity = getActivity();
        if (activity == null) {
            emitSignal(PURCHASE_RESULT, BillingClient.BillingResponseCode.ERROR, "no activity");
            return;
        }
        BillingFlowParams.ProductDetailsParams.Builder item = BillingFlowParams.ProductDetailsParams.newBuilder()
                .setProductDetails(pd);
        ProductDetails.OneTimePurchaseOfferDetails offer = offerOf(pd);
        if (offer != null && offer.getOfferToken() != null && !offer.getOfferToken().isEmpty()) {
            item.setOfferToken(offer.getOfferToken());   // the offer whose price product() showed
        }
        List<BillingFlowParams.ProductDetailsParams> items = new ArrayList<>();
        items.add(item.build());
        BillingResult r = client.launchBillingFlow(activity, BillingFlowParams.newBuilder().setProductDetailsParamsList(items).build());
        if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
            emitSignal(PURCHASE_RESULT, r.getResponseCode(), text(r.getDebugMessage()));
        }
        // on OK the outcome arrives in onPurchasesUpdated
    }

    /** The purchase flow's outcome, and any purchase Play updates later (a pending cash payment that completes). */
    @Override
    public void onPurchasesUpdated(@NonNull BillingResult result, @Nullable List<Purchase> purchases) {
        onUi(() -> {
            int code = result.getResponseCode();
            if (code != BillingClient.BillingResponseCode.OK) {
                emitSignal(PURCHASE_RESULT, code, text(result.getDebugMessage()));
                return;
            }
            List<Purchase> list = purchases != null ? purchases : new ArrayList<>();
            boolean pending = false;
            for (Purchase p : list) {
                if (p.getPurchaseState() == Purchase.PurchaseState.PENDING) pending = true;
            }
            final String message = pending ? "pending" : "purchased";
            // acknowledge first, so the game's follow-up queryOwned() sees the purchase settled
            acknowledgeAll(list, () -> emitSignal(PURCHASE_RESULT, BillingClient.BillingResponseCode.OK, message));
        });
    }

    // ---- owned purchases ----

    private void fetchOwned() {
        if (!ready()) {
            emitSignal(OWNED_FAILED, BillingClient.BillingResponseCode.SERVICE_DISCONNECTED);
            return;
        }
        client.queryPurchasesAsync(
                QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build(),
                (result, purchases) -> onUi(() -> {
                    if (result.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                        emitSignal(OWNED_FAILED, result.getResponseCode());
                        return;
                    }
                    final List<Purchase> list = purchases != null ? purchases : new ArrayList<>();
                    acknowledgeAll(list, () -> {
                        // PURCHASED only: a PENDING purchase is not owned. A PURCHASED one whose acknowledgement
                        // failed still is (it is paid for); it is acknowledged again on the next query.
                        LinkedHashSet<String> ids = new LinkedHashSet<>();
                        for (Purchase p : list) {
                            if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) continue;
                            for (Purchase.Product item : p.getProductsList()) ids.add(item.getProductId());
                        }
                        emitSignal(OWNED, (Object) ids.toArray(new String[0]));
                    });
                }));
    }

    /** Acknowledge every PURCHASED, unacknowledged purchase in the list (never a PENDING one), then run done. */
    private void acknowledgeAll(List<Purchase> purchases, Runnable done) {
        List<Purchase> todo = new ArrayList<>();
        for (Purchase p : purchases) {
            if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED && !p.isAcknowledged()) todo.add(p);
        }
        if (todo.isEmpty() || !ready()) {
            done.run();
            return;
        }
        final int[] left = {todo.size()};
        for (Purchase p : todo) {
            client.acknowledgePurchase(
                    AcknowledgePurchaseParams.newBuilder().setPurchaseToken(p.getPurchaseToken()).build(),
                    r -> onUi(() -> {
                        if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                            Log.w(TAG, "acknowledge failed: " + r.getResponseCode() + " " + r.getDebugMessage());
                        }
                        if (--left[0] == 0) done.run();
                    }));
        }
    }

    // ---- app lifecycle ----

    @Override
    public void onMainResume() {
        onUi(() -> {
            if (client == null || !wanted) return;
            if (client.isReady()) {
                fetchOwned();        // a purchase may have completed while the app was away (a pending payment)
            } else if (!connecting) {
                retries = 0;         // back in front after the retries ran out: try again
                ui.removeCallbacks(retry);
                connect();
            }
        });
    }

    @Override
    public void onMainDestroy() {
        onUi(() -> {
            wanted = false;
            ui.removeCallbacks(retry);
            if (client != null) client.endConnection();
            client = null;
            connecting = false;
        });
    }
}
