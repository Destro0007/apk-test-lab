package com.demo.crashy;
import android.app.Activity; import android.os.Bundle; import android.view.*; import android.widget.*;
/** Deliberately broken demo app: tapping "Crash now" throws a NullPointerException. */
public class MainActivity extends Activity {
    String name;
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout r = new LinearLayout(this); r.setOrientation(LinearLayout.VERTICAL); r.setGravity(Gravity.CENTER);
        TextView t = new TextView(this); t.setText("Demo app for the test lab"); t.setTextSize(22); r.addView(t);
        Button ok = new Button(this); ok.setText("Safe button"); r.addView(ok);
        Button bad = new Button(this); bad.setText("Crash now");
        bad.setOnClickListener(new View.OnClickListener() { public void onClick(View v) { int n = name.length(); } });
        r.addView(bad); setContentView(r);
    }
}
