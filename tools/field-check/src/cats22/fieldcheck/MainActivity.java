// Copyright 2026 The CAT S22 Flip AOSP Go project
// SPDX-License-Identifier: Apache-2.0
package cats22.fieldcheck;

import android.Manifest;
import android.app.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.hardware.*;
import android.os.*;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.util.*;
import org.json.*;

public final class MainActivity extends Activity implements SensorEventListener {
    LinearLayout body;
    TextView readout;
    SensorManager sensors;
    Sensor selected;
    BufferedWriter sensorOutput;
    String sensorStatus = "Выбери датчик";
    int samples, page;
    long lastWrite;
    boolean resumed;
    final Handler handler = new Handler(Looper.getMainLooper());
    final Runnable refresh = new Runnable() {
        public void run() {
            if (page == 0 && readout != null) {
                GpsRecorder gps = GpsRecorder.active;
                readout.setText(gps == null ? getSharedPreferences("state", 0).getString("last_status", GpsRecorder.lastStatus) : gps.summary());
            }
            handler.postDelayed(this, 500);
        }
    };
    @Override public void onCreate(Bundle state) {
        super.onCreate(state); sensors = getSystemService(SensorManager.class);
        // Preserve the selected tab across rotation; recordings use the service.
        page = state == null ? 0 : state.getInt("page", 0); showPage(page);
    }
    @Override public void onSaveInstanceState(Bundle state) { state.putInt("page", page); super.onSaveInstanceState(state); }
    TextView label(String text, int size) {
        TextView view = new TextView(this); view.setText(text); view.setTextSize(size);
        view.setTextColor(0xff172332); view.setPadding(0, 6, 0, 6); body.addView(view); return view;
    }
    void button(String text, View.OnClickListener action) {
        Button button = new Button(this); button.setText(text); button.setAllCaps(false);
        button.setOnClickListener(action); body.addView(button, new LinearLayout.LayoutParams(-1, -2));
    }
    void showPage(int tab) {
        stopSensor(); page = tab;
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        LinearLayout outer = new LinearLayout(this); outer.setOrientation(1);
        outer.setBackgroundColor(0xfff5f7fa);
        // Fit targetSdk 36 edge-to-edge windows, including 3-button navigation.
        outer.setOnApplyWindowInsetsListener((view, insets) -> {
            android.graphics.Insets bars = insets.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            view.setPadding(bars.left + 12, bars.top, bars.right + 12, bars.bottom); return insets;
        });
        LinearLayout tabs = new LinearLayout(this);
        for (int i=0; i<2; i++) {
            final int which=i; Button b=new Button(this); b.setText(i==0?"GPS":"Датчики"); b.setAllCaps(false);
            b.setOnClickListener(v -> showPage(which)); tabs.addView(b,new LinearLayout.LayoutParams(0,-2,1));
        }
        outer.addView(tabs); ScrollView scroll=new ScrollView(this);
        body=new LinearLayout(this); body.setOrientation(1); scroll.addView(body);
        outer.addView(scroll,new LinearLayout.LayoutParams(-1,0,1)); setContentView(outer);
        getWindow().getInsetsController().setSystemBarsAppearance(
            WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS,
            WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS);
        outer.requestApplyInsets();
        if (tab==0) {
            label("GPS без кабеля",23);
            label("Нажми «Начать», выйди под открытое небо. Запись продолжится без USB и при погашенном экране. Предел — 30 минут.",16);
            button("Начать запись GPS",v -> startGps());
            button("Остановить и сохранить",v -> startService(new Intent(this,GpsRecorder.class).setAction(GpsRecorder.STOP)));
            readout=label("",18);
            label("Журналы хранятся на телефоне. После возвращения подключи USB — заберём запись. Приложение не использует интернет.",15);
        } else {
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            label("Показания датчиков",23);
            label("Выбери датчик и меняй условия: движение, поворот, свет. Показания пишутся, пока открыт этот экран. Это отдельные проверки, не доказательство работы всех датчиков.",16);
            List<Sensor> available = new ArrayList<>();
            for (Sensor s:sensors.getSensorList(Sensor.TYPE_ALL))
                if (s.getReportingMode()!=Sensor.REPORTING_MODE_ONE_SHOT && s.getReportingMode()!=Sensor.REPORTING_MODE_SPECIAL_TRIGGER) available.add(s);
            Spinner picker=new Spinner(this); String[] names=new String[available.size()];
            for(int i=0;i<names.length;i++) {
                Sensor sensor=available.get(i);
                String prefix=sensor.getType()==Sensor.TYPE_LIGHT?"Свет · ":sensor.getType()==Sensor.TYPE_PROXIMITY?"Приближение · ":"";
                names[i]=prefix+sensor.getName();
            }
            ArrayAdapter<String> adapter=new ArrayAdapter<>(this,android.R.layout.simple_spinner_item,names);
            adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item); picker.setAdapter(adapter); body.addView(picker);
            int remembered=getSharedPreferences("state",0).getInt("sensor_index",0);
            if(!available.isEmpty())picker.setSelection(Math.max(0,Math.min(remembered,available.size()-1)));
            readout=label("",18);
            picker.setOnItemSelectedListener(new android.widget.AdapterView.OnItemSelectedListener(){
                public void onItemSelected(AdapterView<?> parent,View view,int position,long id){
                    getSharedPreferences("state",0).edit().putInt("sensor_index",position).apply();
                    selectSensor(available.get(position));
                }
                public void onNothingSelected(AdapterView<?> parent){}
            });
            label("Одноразовые триггеры в этом списке не показаны. Единицы зависят от типа датчика: свет — люкс, давление — гПа, ускорение — м/с².",15);
        }
    }
    void startGps() {
        if(checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)!=PackageManager.PERMISSION_GRANTED){
            requestPermissions(new String[]{Manifest.permission.ACCESS_FINE_LOCATION,Manifest.permission.ACCESS_COARSE_LOCATION,Manifest.permission.POST_NOTIFICATIONS},1);return;
        }
        try { startForegroundService(new Intent(this,GpsRecorder.class)); }
        catch(Exception e){new AlertDialog.Builder(this).setMessage(e.toString()).setPositiveButton("OK",null).show();}
    }
    @Override public void onRequestPermissionsResult(int code,String[] permissions,int[] results){
        super.onRequestPermissionsResult(code,permissions,results);
        if(code==1 && checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)==PackageManager.PERMISSION_GRANTED)startGps();
    }
    void selectSensor(Sensor sensor) {
        stopSensor(); selected=sensor; samples=0; lastWrite=0;
        if ((sensor.getType()==Sensor.TYPE_STEP_COUNTER || sensor.getType()==Sensor.TYPE_STEP_DETECTOR)
            && checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION)!=PackageManager.PERMISSION_GRANTED) {
            readout.setText("Для счётчика шагов разреши распознавание активности, затем выбери датчик ещё раз.");
            requestPermissions(new String[]{Manifest.permission.ACTIVITY_RECOGNITION},2); return;
        }
        try {
            File dir=new File(getExternalFilesDir(null),"sessions");
            if(!dir.isDirectory()&&!dir.mkdirs())throw new IOException("Нет каталога для журнала");
            File file=new File(dir,"sensor-"+System.currentTimeMillis()+"-"+SystemClock.elapsedRealtime()+".jsonl");
            sensorOutput=new BufferedWriter(new OutputStreamWriter(new FileOutputStream(file),"UTF-8"));
            JSONObject o=GpsRecorder.json("event","sensor_start");
            GpsRecorder.put(o,"name",sensor.getName()); GpsRecorder.put(o,"type",sensor.getStringType());
            GpsRecorder.put(o,"vendor",sensor.getVendor()); GpsRecorder.put(o,"resolution",sensor.getResolution());
            sensorOutput.write(o.toString());sensorOutput.newLine();sensorOutput.flush();
            boolean ok=sensors.registerListener(this,sensor,200000);
            readout.setText(ok?"Ожидаем показания…":"Датчик не принял подписку");
        }catch(Exception e){readout.setText("Ошибка: "+e.getMessage());}
    }
    @Override public void onSensorChanged(SensorEvent event) {
        if(selected==null||page!=1)return;
        samples++;
        StringBuilder text=new StringBuilder(selected.getName()+"\n"+selected.getStringType()+"\nСобытий: "+samples+"\nТочность (код): "+event.accuracy+"\n");
        for(int i=0;i<event.values.length;i++)text.append(String.format(Locale.US,"[%d] %.4f\n",i,event.values[i]));
        readout.setText(text);
        long now=SystemClock.elapsedRealtime();
        if(sensorOutput!=null && now-lastWrite>=250)try{
            JSONObject o=GpsRecorder.json("event","sensor");GpsRecorder.put(o,"elapsed_ns",event.timestamp);GpsRecorder.put(o,"accuracy",event.accuracy);
            JSONArray values=new JSONArray();for(float value:event.values)values.put(Float.isFinite(value)?value:JSONObject.NULL);
            GpsRecorder.put(o,"values",values);sensorOutput.write(o.toString());sensorOutput.newLine();sensorOutput.flush();lastWrite=now;
        }catch(Exception e){readout.append("\nОшибка записи: "+e.getMessage());stopSensor();}
    }
    @Override public void onAccuracyChanged(Sensor sensor,int accuracy){}
    void stopSensor(){
        if(sensors!=null)sensors.unregisterListener(this);selected=null;
        if(sensorOutput!=null){try{sensorOutput.close();}catch(IOException ignored){}sensorOutput=null;}
    }
    @Override public void onResume(){super.onResume();resumed=true;handler.post(refresh);if(page==1)showPage(1);}
    @Override public void onPause(){resumed=false;handler.removeCallbacks(refresh);stopSensor();super.onPause();}
}
