package cats22.cover;

import android.content.Context;
import android.os.Handler;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.telephony.PreciseCallState;
import android.telephony.TelephonyCallback;
import android.telephony.TelephonyManager;
import android.util.Log;

import java.util.function.Consumer;

/**
 * One short vibration when the other side answers an outgoing call, as on the
 * stock firmware ("vibrate_answer" setting). Kept apart from StateTracker's
 * callback: READ_PRECISE_PHONE_STATE comes from the platform certificate. If
 * unavailable, vibration and timing stop while the basic call screen remains.
 */
final class AnswerVibration {
    private static final String TAG = "CatS22Cover";
    private static final long VIBRATION_MS = 80;

    private final Context mContext;
    private final Handler mHandler;
    private final Consumer<PreciseCallState> mOnPreciseCallState;
    private Callback mCallback;
    private TelephonyManager mRegisteredOn;

    AnswerVibration(Context context, Handler handler,
            Consumer<PreciseCallState> onPreciseCallState) {
        mContext = context;
        mHandler = handler;
        mOnPreciseCallState = onPreciseCallState;
    }

    /** Called on the handler thread whenever StateTracker picks a subscription. */
    void register(TelephonyManager tm) {
        if (mCallback != null) mRegisteredOn.unregisterTelephonyCallback(mCallback);
        mCallback = new Callback();
        mRegisteredOn = tm;
        try {
            tm.registerTelephonyCallback(mHandler::post, mCallback);
        } catch (SecurityException e) {
            Log.w(TAG, "precise call state", e);
            mCallback = null;
        }
    }

    private final class Callback extends TelephonyCallback implements
            TelephonyCallback.PreciseCallStateListener {
        private int mForeground = PreciseCallState.PRECISE_CALL_STATE_IDLE;

        @Override
        public void onPreciseCallStateChanged(PreciseCallState state) {
            if (this != mCallback) return;
            int previous = mForeground;
            mForeground = state.getForegroundCallState();
            // The cover timer also needs precise ACTIVE and end-of-call
            // events, regardless of the optional answer vibration setting.
            mOnPreciseCallState.accept(state);
            boolean outgoing = previous == PreciseCallState.PRECISE_CALL_STATE_DIALING
                    || previous == PreciseCallState.PRECISE_CALL_STATE_ALERTING;
            if (outgoing && mForeground == PreciseCallState.PRECISE_CALL_STATE_ACTIVE
                    && Config.prefs(mContext).getBoolean("vibrate_answer", true)) {
                Log.i(TAG, "outgoing call answered: vibrate");
                mContext.getSystemService(Vibrator.class).vibrate(
                        VibrationEffect.createOneShot(VIBRATION_MS,
                                VibrationEffect.DEFAULT_AMPLITUDE));
            }
        }
    }
}
