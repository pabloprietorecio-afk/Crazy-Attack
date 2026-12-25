package com.pabloprieto.crazyattack.games;

import android.app.Activity;
import android.app.ActivityManager;
import android.content.Context;
import android.os.Build;
import android.os.PowerManager;
import android.content.ContentResolver;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.ImageDecoder;
import android.net.Uri;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import com.google.android.gms.games.PlayGames;
import com.google.android.gms.games.leaderboard.LeaderboardVariant;
import com.google.android.gms.games.PlayGamesSdk;
import com.google.android.gms.games.SnapshotsClient;
import com.google.android.gms.games.snapshot.Snapshot;
import com.google.android.gms.games.snapshot.SnapshotMetadataChange;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import java.nio.charset.StandardCharsets;
import java.util.HashSet;
import java.util.Set;

public final class ToyGames extends GodotPlugin {
    private static final String SLOT = "toy-soldier-z-progress-v1";
    public ToyGames(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "ToyGames"; }
    @Override public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("games_result", String.class, String.class));
        signals.add(new SignalInfo("cloud_result", String.class, String.class, String.class, String.class));
        signals.add(new SignalInfo("portrait_result", String.class));
        return signals;
    }
    private static final int PORTRAIT = 9032;

    // Hardware/thermal hints for the game's AUTO graphics policy. No Play Games sign-in,
    // permission, personal identifier, network call or UI interaction is needed.
    private ActivityManager memoryManager() {
        Activity activity = getActivity();
        return activity == null ? null : (ActivityManager) activity.getSystemService(Context.ACTIVITY_SERVICE);
    }

    @UsedByGodot public int deviceRamMb() {
        ActivityManager manager = memoryManager();
        if (manager == null) return 0;
        ActivityManager.MemoryInfo info = new ActivityManager.MemoryInfo();
        manager.getMemoryInfo(info);
        return (int) (info.totalMem / (1024L * 1024L));
    }

    @UsedByGodot public boolean isLowRamDevice() {
        ActivityManager manager = memoryManager();
        return manager != null && manager.isLowRamDevice();
    }

    @UsedByGodot public boolean isMemoryPressure() {
        ActivityManager manager = memoryManager();
        if (manager == null) return false;
        ActivityManager.MemoryInfo info = new ActivityManager.MemoryInfo();
        manager.getMemoryInfo(info);
        return info.lowMemory;
    }

    @UsedByGodot public int thermalStatus() {
        Activity activity = getActivity();
        if (activity == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return -1;
        PowerManager manager = (PowerManager) activity.getSystemService(Context.POWER_SERVICE);
        return manager == null ? -1 : manager.getCurrentThermalStatus();
    }

    private void portraitResult(String jpeg) {
        runOnRenderThread(() -> emitSignal("portrait_result", jpeg));
    }

    // Works without Play Games login or permission to browse the media library.
    @UsedByGodot public void pickPortrait() {
        Activity activity = getActivity();
        if (activity == null) { portraitResult(""); return; }
        activity.runOnUiThread(() -> {
            if (android.os.Build.VERSION.SDK_INT >= 33) {
                try {
                    Intent photos = new Intent(android.provider.MediaStore.ACTION_PICK_IMAGES)
                        .setType("image/*");
                    activity.startActivityForResult(photos, PORTRAIT);
                    return;
                } catch (android.content.ActivityNotFoundException | SecurityException ignored) {
                    // Fall back to the system document picker on devices without Photos.
                }
            }
            try {
                Intent picker = new Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE).setType("image/*");
                activity.startActivityForResult(picker, PORTRAIT);
            } catch (RuntimeException e) {
                portraitResult("");
            }
        });
    }

    @Override public void onMainActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode != PORTRAIT || resultCode != Activity.RESULT_OK) return;
        Activity activity = getActivity();
        if (activity == null || data == null || data.getData() == null) {
            portraitResult("");
            return;
        }
        ContentResolver resolver = activity.getContentResolver();
        Uri uri = data.getData();
        new Thread(() -> {
            try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
                Bitmap bitmap = thumbnail(resolver, uri);
                if (bitmap == null) { portraitResult(""); return; }
                try {
                    if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 94, out)) {
                        portraitResult("");
                        return;
                    }
                    portraitResult(android.util.Base64.encodeToString(out.toByteArray(), android.util.Base64.NO_WRAP));
                } finally {
                    bitmap.recycle();
                }
            } catch (Exception | OutOfMemoryError e) {
                portraitResult("");
            }
        }, "ServicePortrait").start();
    }

    private static Bitmap thumbnail(ContentResolver resolver, Uri uri) throws IOException {
        return ImageDecoder.decodeBitmap(ImageDecoder.createSource(resolver, uri),
                (decoder, info, source) -> {
                    decoder.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
                    int w = info.getSize().getWidth(), h = info.getSize().getHeight();
                    float scale = Math.min(1f, 1280f / Math.max(w, h));
                    decoder.setTargetSize(Math.max(1, Math.round(w * scale)), Math.max(1, Math.round(h * scale)));
                });
    }

    private void report(String event, String value) {
        runOnRenderThread(() -> emitSignal("games_result", event, value));
    }
    private void fail(Exception e) { report("error", ""); }

    @UsedByGodot public int networkSeconds() {
        if (android.os.Build.VERSION.SDK_INT < 33) return 0;
        try { return (int)(android.os.SystemClock.currentNetworkTimeClock().millis()/1000L); }
        catch (RuntimeException e) { return 0; }
    }
    @UsedByGodot public void session(boolean interactive) {
        Activity a = getActivity();
        if (a == null) { report("error", ""); return; }
        a.runOnUiThread(() -> {
            PlayGamesSdk.initialize(a);
            com.google.android.gms.games.GamesSignInClient auth = PlayGames.getGamesSignInClient(a);
            (interactive ? auth.signIn() : auth.isAuthenticated()).addOnSuccessListener(result -> {
                if (!result.isAuthenticated()) { report("error", ""); return; }
                PlayGames.getPlayersClient(a).getCurrentPlayerId()
                    .addOnSuccessListener(id -> report("session", id)).addOnFailureListener(this::fail);
            }).addOnFailureListener(this::fail);
        });
    }
    @UsedByGodot public void unlock(String id) {
        PlayGames.getAchievementsClient(getActivity()).unlock(id);
    }
    @UsedByGodot public void submit(String id, int value) {
        PlayGames.getLeaderboardsClient(getActivity()).submitScore(id, value);
    }
    @UsedByGodot public void showWeekly(String id) {
        Activity a = getActivity();
        PlayGames.getLeaderboardsClient(a)
            .getLeaderboardIntent(id, LeaderboardVariant.TIME_SPAN_WEEKLY, LeaderboardVariant.COLLECTION_PUBLIC)
            .addOnSuccessListener(intent -> a.startActivityForResult(intent, 9031))
            .addOnFailureListener(this::fail);
    }
    private void readRank(String id, String event) {
        Activity a = getActivity();
        if (a == null) return;
        PlayGames.getLeaderboardsClient(a)
            .loadCurrentPlayerLeaderboardScore(id, LeaderboardVariant.TIME_SPAN_WEEKLY, LeaderboardVariant.COLLECTION_PUBLIC)
            .addOnSuccessListener(result -> {
                if (result.isStale()) { report(event + "_error", ""); return; }
                report(event, result.get() == null || result.get().getRank() <= 0
                    ? "" : result.get().getDisplayRank());
            }).addOnFailureListener(e -> report(event + "_error", ""));
    }
    @UsedByGodot public void weeklyRank(String id) {
        readRank(id, "weekly_rank");
    }
    @UsedByGodot public void finishWeekly(String id, int value) {
        PlayGames.getLeaderboardsClient(getActivity()).submitScoreImmediate(id, value)
            .addOnSuccessListener(result -> report("accepted", ""))
            .addOnFailureListener(e -> report("finish_rank_error", ""));
    }
    @UsedByGodot public void showGames(boolean boards) {
        Activity a = getActivity();
        (boards ? PlayGames.getLeaderboardsClient(a).getAllLeaderboardsIntent()
                : PlayGames.getAchievementsClient(a).getAchievementsIntent())
            .addOnSuccessListener(intent -> a.startActivityForResult(intent, 9031))
            .addOnFailureListener(this::fail);
    }
    private void cloud(String request, String event, String player, String data) {
        runOnRenderThread(() -> emitSignal("cloud_result", request, event, player, data));
    }

    // Only the explicit Google Play Games button may prompt for sign-in.
    @UsedByGodot public void snapshot(String request, boolean interactive, String owner,
                                     String expected, String replacement) {
        Activity a = getActivity();
        if (a == null) { cloud(request, "error", "", ""); return; }
        a.runOnUiThread(() -> {
            PlayGamesSdk.initialize(a);
            com.google.android.gms.games.GamesSignInClient auth = PlayGames.getGamesSignInClient(a);
            (interactive ? auth.signIn() : auth.isAuthenticated())
                .addOnFailureListener(e -> cloud(request, "error", "", ""))
                .addOnSuccessListener(result -> {
                    if (!result.isAuthenticated()) { cloud(request, "error", "", ""); return; }
                    PlayGames.getPlayersClient(a).getCurrentPlayerId()
                        .addOnFailureListener(e -> cloud(request, "error", "", ""))
                        .addOnSuccessListener(player -> {
                            if (player == null || player.isEmpty()) {
                                cloud(request, "error", "", "");
                            } else if (!owner.isEmpty() && !owner.equals(player)) {
                                cloud(request, "conflict", "", "");
                            } else {
                                openSnapshot(PlayGames.getSnapshotsClient(a), request, player, expected, replacement);
                            }
                        });
                });
        });
    }

    private void openSnapshot(SnapshotsClient client, String request, String player,
                              String expected, String replacement) {
        client.open(SLOT, true, SnapshotsClient.RESOLUTION_POLICY_MANUAL)
            .addOnFailureListener(e -> cloud(request, "error", player, "")).addOnSuccessListener(result -> {
                if (result.isConflict()) {
                    client.discardAndClose(result.getConflict().getSnapshot());
                    client.discardAndClose(result.getConflict().getConflictingSnapshot());
                    cloud(request, "conflict", player, "");
                    return;
                }
                Snapshot save = result.getData();
                if (save == null) { cloud(request, "error", player, ""); return; }
                try {
                    byte[] bytes = save.getSnapshotContents().readFully();
                    String current = bytes == null ? "" : new String(bytes, StandardCharsets.UTF_8);
                    if (replacement.isEmpty() || !current.equals(expected)) {
                        client.discardAndClose(save);
                        cloud(request, "preview", player, current);
                        return;
                    }
                    if (!save.getSnapshotContents().writeBytes(replacement.getBytes(StandardCharsets.UTF_8))) {
                        client.discardAndClose(save);
                        cloud(request, "error", player, "");
                        return;
                    }
                    client.commitAndClose(save, new SnapshotMetadataChange.Builder()
                        .setDescription("Toy Soldier Z").build())
                        .addOnSuccessListener(meta -> cloud(request, "saved", player, ""))
                        .addOnFailureListener(e -> cloud(request, "error", player, ""));
                } catch (Exception e) {
                    client.discardAndClose(save);
                    cloud(request, "error", player, "");
                }
            });
    }
}
