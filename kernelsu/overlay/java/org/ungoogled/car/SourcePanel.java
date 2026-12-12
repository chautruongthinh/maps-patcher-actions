package org.ungoogled.car;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.Fragment;
import android.app.FragmentManager;
import android.appwidget.AppWidgetManager;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.Toast;

/** Hosts the upstream consent flows inside the existing Maps activity on a stock manifest. */
public final class SourcePanel extends Fragment {
    private static final int REQUEST_WAZE = 1, REQUEST_WIDGET = 2;
    private int pendingWidget = AppWidgetManager.INVALID_APPWIDGET_ID;
    private String pendingWaze;
    private Button button;

    public static void bindSettingsRow(View row) {
        row.setOnClickListener(v -> {
            Activity host = (Activity) v.getContext();
            FragmentManager fragments = host.getFragmentManager();
            String tag = "customization-speed-source";
            SourcePanel panel = (SourcePanel) fragments.findFragmentByTag(tag);
            if (panel == null) {
                panel = new SourcePanel();
                fragments.beginTransaction().add(panel, tag).commitNow();
            }
            panel.chooseSource();
        });
    }

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        if (state != null) {
            pendingWidget = state.getInt("widget", AppWidgetManager.INVALID_APPWIDGET_ID);
            pendingWaze = state.getString("waze");
        }
    }

    @Override public void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putInt("widget", pendingWidget);
        state.putString("waze", pendingWaze);
    }

    @Override public void onResume() {
        super.onResume();
        if (PhoneSpeedLimit.sourceInCustomization) return;
        Activity activity = getActivity();
        View decor = activity.getWindow().getDecorView();
        if (!(decor instanceof FrameLayout) || button != null) return;
        button = new Button(activity);
        button.setAllCaps(false);
        button.setText("Tốc độ");
        button.setContentDescription("Chọn nguồn tốc độ");
        button.setOnClickListener(view -> chooseSource());
        FrameLayout.LayoutParams params = new FrameLayout.LayoutParams(-2, -2, Gravity.START | Gravity.CENTER_VERTICAL);
        params.setMarginStart(Math.round(8 * activity.getResources().getDisplayMetrics().density));
        ((FrameLayout) decor).addView(button, params);
    }

    @Override public void onPause() {
        if (button != null && button.getParent() instanceof ViewGroup) {
            ((ViewGroup) button.getParent()).removeView(button);
        }
        button = null;
        super.onPause();
    }

    private void chooseSource() {
        Activity activity = getActivity();
        String[] labels = {"VIETMAP LIVE 3.4.3", "Waze Mod (com.waze)",
                "Waze Mod (com.chisadin.wazemod)", "Waze Mod (com.chisadin.linhtinh)"};
        String current = WazeModSource.selected(activity);
        int selected = WazeModSource.VIETMAP.equals(current) ? 0 : -1;
        for (int i = 0; i < WazeModSource.PACKAGES.length; i++) {
            if (WazeModSource.PACKAGES[i].equals(current)) selected = i + 1;
        }
        new AlertDialog.Builder(activity).setTitle("Nguồn thông tin tốc độ")
                .setSingleChoiceItems(labels, selected, (dialog, index) -> {
                    dialog.dismiss();
                    if (index == 0) requestWidget();
                    else requestWaze(WazeModSource.PACKAGES[index - 1]);
                }).setNegativeButton(android.R.string.cancel, null).show();
    }

    private void requestWaze(String pkg) {
        pendingWaze = pkg;
        try {
            startActivityForResult(WazeModSource.requestAccess(pkg), REQUEST_WAZE);
        } catch (ActivityNotFoundException | SecurityException missing) {
            pendingWaze = null;
            message("Không mở được màn hình cấp quyền. Kiểm tra tên gói và Data API của Waze Mod.");
        }
    }

    private void requestWidget() {
        Activity activity = getActivity();
        if (VietmapWidget.allowed(activity)) {
            select(WazeModSource.VIETMAP);
            return;
        }
        discardPendingWidget();
        try {
            pendingWidget = VietmapWidget.get(activity).allocateAppWidgetId();
            Bundle options = VietmapWidget.options();
            if (AppWidgetManager.getInstance(activity).bindAppWidgetIdIfAllowed(pendingWidget, VietmapWidget.PROVIDER, options)) {
                finishWidget(true);
            } else {
                startActivityForResult(new Intent(AppWidgetManager.ACTION_APPWIDGET_BIND)
                        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, pendingWidget)
                        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_PROVIDER, VietmapWidget.PROVIDER)
                        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_OPTIONS, options), REQUEST_WIDGET);
            }
        } catch (RuntimeException unavailable) {
            discardPendingWidget();
            message("Không mở được widget. Kiểm tra VIETMAP LIVE 3.4.3 và mở ứng dụng một lần.");
        }
    }

    @Override public void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request == REQUEST_WIDGET) finishWidget(result == Activity.RESULT_OK);
        if (request == REQUEST_WAZE) {
            if (result == Activity.RESULT_OK && pendingWaze != null) select(pendingWaze);
            else message("Waze Mod chưa cấp quyền chia sẻ tốc độ.");
            pendingWaze = null;
        }
    }

    private void finishWidget(boolean granted) {
        if (granted && VietmapWidget.get(getActivity()).saveBinding(pendingWidget)) {
            pendingWidget = AppWidgetManager.INVALID_APPWIDGET_ID;
            select(WazeModSource.VIETMAP);
        } else {
            discardPendingWidget();
            message("Chưa kết nối được widget VIETMAP LIVE 3.4.3.");
        }
    }

    private void discardPendingWidget() {
        if (pendingWidget != AppWidgetManager.INVALID_APPWIDGET_ID) {
            VietmapWidget.get(getActivity()).discard(pendingWidget);
            pendingWidget = AppWidgetManager.INVALID_APPWIDGET_ID;
        }
    }

    @Override public void onDestroy() {
        if (getActivity().isFinishing()) discardPendingWidget();
        super.onDestroy();
    }

    private void select(String pkg) {
        WazeModSource.select(getActivity(), pkg);
        message("Đã chọn " + pkg);
    }

    private void message(String text) {
        Toast.makeText(getActivity(), text, Toast.LENGTH_LONG).show();
    }
}
